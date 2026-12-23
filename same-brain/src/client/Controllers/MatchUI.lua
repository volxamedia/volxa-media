--!strict
--[[
	MatchUI  (ModuleScript, client)
	Draws every match screen. The server says which screen to show and how long for;
	this module only displays what it is given and sends back the player's own answer.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))
local Scenery = require(script.Parent:WaitForChild("Scenery"))
local Toasts = require(script.Parent:WaitForChild("Toasts"))

local MatchUI = {}

local COLORS = Kit.Colors
local new, text, button, box, tween = Kit.new, Kit.text, Kit.button, Kit.box, Kit.tween
local myId = tostring(Players.LocalPlayer.UserId)

local layer: Frame
local chipRow: Frame
local emoteBar: Frame
local panel: Frame? = nil

type State = { id: number, kind: string, duration: number, endsAt: number, data: any, canAnswer: boolean }
local state: State? = nil
local token = 0 -- goes up with every new screen so old animations know to stop
local sent = false
local draft: any = nil -- what the player has typed or tapped so far
local autoSend: (() -> ())? = nil
local lastTick = 0
local timerFill: Frame? = nil
local timerText: TextLabel? = nil
local roster: { any } = {}
local answered: { [string]: boolean } = {}

-- The Blender model that stars on each rule card.
local ROUND_MESHES: { [string]: string } = {
	["Brain Match"] = "Brainy", ["Hot Seat"] = "Throne", ["Floor Flip"] = "Slimey", ["Secret Scale"] = "Scales",
	["Fake Brain"] = "Sneaky", ["Chaos Draw"] = "Palette", ["SYNC RUSH"] = "Bolt",
}
local ROUND_COLORS: { [string]: Color3 } = {
	["Brain Match"] = COLORS.Blue, ["Hot Seat"] = COLORS.Pink, ["Floor Flip"] = COLORS.Orange, ["Secret Scale"] = COLORS.Green,
	["Fake Brain"] = COLORS.Red, ["Chaos Draw"] = Color3.fromRGB(120, 200, 255), ["SYNC RUSH"] = COLORS.Pink,
}

function MatchUI.roundMesh(name: string): string?
	return ROUND_MESHES[name]
end

local render: (State) -> ()

---------------------------------------------------------------- SHARED PIECES

local WIDTH, HEIGHT = 760, 380
local INNER = WIDTH - 32

local function clearPanel()
	if panel then
		panel:Destroy()
	end
	panel, timerFill, timerText, autoSend = nil, nil, nil, nil
end

-- where: "bottom" (above emotes if they show), "top" (under the player chips) or "middle".
local function makePanel(width: number, height: number, where: string, animate: boolean?): Frame
	clearPanel()
	local frame = box({ Name = "Panel", BackgroundColor3 = COLORS.Panel, Size = UDim2.fromOffset(width, height), Parent = layer }, 24, 5)
	if where == "top" then
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.new(0.5, 0, 0, 6) -- the chips are hidden on these screens
	elseif where == "middle" then
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.new(0.5, 0, 0.5, 14)
	else
		frame.AnchorPoint = Vector2.new(0.5, 1)
		frame.Position = UDim2.new(0.5, 0, 1, if emoteBar.Visible then -66 else -8)
	end
	new("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 195, 235)),
		Rotation = 90,
		Parent = frame,
	})
	Kit.decorate(frame, width, height)
	if animate ~= false then
		Kit.popIn(frame)
	end
	panel = frame
	return frame
end

local function header(frame: Frame, title: string)
	local width = frame.Size.X.Offset
	text({ Text = title, Size = UDim2.fromOffset(width - 110, 26), Position = UDim2.fromOffset(16, 9), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.Yellow, Parent = frame }, 24, true)
	timerText = text({ Text = "", Size = UDim2.fromOffset(70, 28), Position = UDim2.fromOffset(width - 86, 8), TextXAlignment = Enum.TextXAlignment.Right, Parent = frame }, 28, true)
	local track = box({ BackgroundColor3 = COLORS.Ink, Size = UDim2.fromOffset(width - 32, 10), Position = UDim2.fromOffset(16, 39), Parent = frame }, 5, 0)
	timerFill = box({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromScale(1, 1), Parent = track }, 5, 0)
end

local function submit(value: any)
	local now = state
	if now and not sent and now.canAnswer then
		sent = true
		Net.get("Submit"):FireServer(now.id, value)
		render(now)
	end
end

-- "What has been said so far" for Fake Brain.
local function historyGrid(parent: Frame, history: { any }, y: number, height: number)
	local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(INNER, height), Parent = parent })
	if #history == 0 then
		text({ Text = "Clues will appear here…", TextTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = holder }, 20)
		return
	end
	local columns = if #history <= 4 then 4 else 6
	local shown = math.max(#history, columns)
	for index, item in history do
		local size, position = Kit.grid(shown, columns, index, INNER, height, 6)
		local cell = box({ BackgroundColor3 = COLORS.Cream, Size = size, Position = position, Parent = holder }, 10, 2)
		text({ Text = item.name, TextColor3 = COLORS.Pink, Size = UDim2.new(1, -8, 0.4, 0), Position = UDim2.fromOffset(4, 1), Parent = cell }, 15)
		text({ Text = item.clue, TextColor3 = COLORS.Ink, Size = UDim2.new(1, -8, 0.56, 0), Position = UDim2.new(0, 4, 0.4, 0), Parent = cell }, 24)
	end
end

-- Title, timer, optional secret badge, prompt and hint. Everything below y = 150 belongs to the screen.
local function questionPanel(now: State, height: number?): Frame
	local data: any = now.data
	local frame = makePanel(WIDTH, height or HEIGHT, "bottom", not sent)
	header(frame, data.title)
	local left = 16
	if data.badge then
		local badge = box({ BackgroundColor3 = COLORS.Yellow, Size = UDim2.fromOffset(180, 70), Position = UDim2.fromOffset(16, 56), Parent = frame }, 16, 4)
		text({ Text = data.badgeLabel, TextColor3 = COLORS.Ink, Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(6, 5), Parent = badge }, 15)
		text({ Text = data.badge, TextColor3 = COLORS.Ink, Size = UDim2.new(1, -12, 0, 42), Position = UDim2.fromOffset(6, 24), Parent = badge }, 42)
		left = 208
	end
	text({ Text = data.prompt, Size = UDim2.fromOffset(WIDTH - left - 16, 68), Position = UDim2.fromOffset(left, 56), Parent = frame }, 34, true)
	if data.hint then
		text({ Text = data.hint, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(INNER, 20), Position = UDim2.fromOffset(16, 128), Parent = frame }, 19)
	end
	return frame
end

local function lockedIn(frame: Frame, what: string)
	local card = box({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(460, 110), Position = UDim2.fromOffset((WIDTH - 460) / 2, 180), Parent = frame }, 20, 4)
	text({ Text = "✅ LOCKED IN!", Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 10), Parent = card }, 36, true)
	text({ Text = what, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 58), Parent = card }, 26, true)
	Kit.popIn(card)
end

---------------------------------------------------------------- ANSWER SCREENS

local screens: { [string]: (State) -> () } = {}

screens.text = function(now)
	local data: any = now.data
	local frame = questionPanel(now)
	local history: any = data.history
	if not now.canAnswer then
		historyGrid(frame, history or {}, 156, 210)
		return
	elseif sent then
		lockedIn(frame, "Waiting for the others…")
		return
	end
	local input: TextBox = new("TextBox", {
		BackgroundColor3 = COLORS.Cream,
		TextColor3 = COLORS.Ink,
		PlaceholderText = if data.oneWord then "Type ONE word…" else "Type your answer…",
		PlaceholderColor3 = COLORS.Gray,
		Font = Enum.Font.FredokaOne,
		TextSize = 28,
		Text = if type(draft) == "string" then draft else "",
		ClearTextOnFocus = false,
		Size = UDim2.fromOffset(540, 58),
		Position = UDim2.fromOffset(16, 154),
		Parent = frame,
	}, { Kit.corner(16), Kit.stroke(4), new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 60) }) })
	local counter = text({ Text = "", TextColor3 = COLORS.Gray, Size = UDim2.fromOffset(46, 20), Position = UDim2.fromOffset(502, 173), ZIndex = 3, Parent = frame }, 17)
	local limit = Config.Match.AnswerLength
	local function onType()
		local length = utf8.len(input.Text)
		if length and length > limit then
			input.Text = input.Text:sub(1, utf8.offset(input.Text, limit + 1) :: number - 1)
			return -- this handler runs again for the shortened text
		end
		draft = input.Text
		counter.Text = `{utf8.len(input.Text) or 0}/{limit}`
	end
	input:GetPropertyChangedSignal("Text"):Connect(onType)
	onType()
	local function send()
		if input.Text:match("%S") then
			submit({ text = input.Text })
		end
	end
	input.FocusLost:Connect(function(enter)
		if enter then
			send()
		end
	end)
	button({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(176, 58), Position = UDim2.fromOffset(568, 154), Parent = frame }, "SEND", 32, send)
	autoSend = send

	-- Or just tap one of these.
	local presets = data.presets or {}
	local crowded = history ~= nil
	local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 224), Size = UDim2.fromOffset(INNER, if crowded then 54 else 142), Parent = frame })
	local first: TextButton? = nil
	for index, preset in presets do
		local size, position = Kit.grid(#presets, if crowded then 6 else 3, index, INNER, if crowded then 54 else 142, 8)
		local choice = button({ BackgroundColor3 = Kit.Answers[(index - 1) % #Kit.Answers + 1], Size = size, Position = position, Parent = holder }, preset, 25, function()
			submit({ preset = index })
		end)
		first = first or choice
	end
	if crowded then
		historyGrid(frame, history, 286, 84)
	end
	Kit.focus(first)
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled and not Kit.usingGamepad() then
		task.defer(function()
			if input.Parent then
				input:CaptureFocus()
			end
		end)
	end
end

screens.choice = function(now)
	local data: any = now.data
	local frame = questionPanel(now)
	if sent then
		lockedIn(frame, data.options[draft] or "Waiting for the others…")
		return
	end
	local count = #data.options
	local columns = if count <= 3 then count elseif count == 4 then 2 else 3
	local height = if data.history then 122 else 214
	local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 154), Size = UDim2.fromOffset(INNER, height), Parent = frame })
	local first: TextButton? = nil
	for index, option in data.options do
		local size, position = Kit.grid(count, columns, index, INNER, height, 10)
		local choice = button({ BackgroundColor3 = Kit.Answers[(index - 1) % #Kit.Answers + 1], Size = size, Position = position, Parent = holder }, option, 32, function()
			draft = index
			submit(index)
		end)
		if data.blocked == index then
			Kit.disable(choice)
		else
			first = first or choice
		end
	end
	if data.history then
		historyGrid(frame, data.history, 286, 84)
	end
	Kit.focus(first)
end

screens.icons = function(now)
	local data: any = now.data
	local frame = questionPanel(now)
	local picks: { number } = if type(draft) == "table" then draft else {}
	draft = picks
	if sent then
		local names = {}
		for index, pick in picks do
			names[index] = data.icons[pick]
		end
		lockedIn(frame, table.concat(names, "  "))
		return
	end
	local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 154), Size = UDim2.fromOffset(INNER, 154), Parent = frame })
	local confirm: TextButton
	local tiles: { TextButton } = {}
	local function refresh()
		for index, tile in tiles do
			Kit.recolor(tile, if table.find(picks, index) then COLORS.Yellow else COLORS.PanelLight)
		end
		confirm.Active = #picks == data.picks
		Kit.recolor(confirm, if confirm.Active then COLORS.Green else COLORS.Gray)
		Kit.caption(confirm).Text = if confirm.Active then "LOCK IT IN!" else `Pick {data.picks - #picks} more`
	end
	for index, icon in data.icons do
		local size, position = Kit.grid(#data.icons, 5, index, INNER, 154, 8)
		tiles[index] = button({ BackgroundColor3 = COLORS.PanelLight, Size = size, Position = position, Parent = holder }, icon, 50, function()
			local at = table.find(picks, index)
			if at then
				table.remove(picks, at)
			else
				if #picks >= data.picks then
					table.remove(picks, 1) -- tapping a fourth icon swaps out the oldest
				end
				table.insert(picks, index)
			end
			refresh()
		end)
	end
	local function send()
		if #picks == data.picks then
			submit(table.clone(picks))
		end
	end
	confirm = button({ BackgroundColor3 = COLORS.Gray, Size = UDim2.fromOffset(300, 52), Position = UDim2.fromOffset((WIDTH - 300) / 2, 318), Parent = frame }, "", 28, send)
	autoSend = send
	refresh()
	Kit.focus(tiles[1])
end

screens.order = function(now)
	local data: any = now.data
	local frame = questionPanel(now)
	local order: { number } = if type(draft) == "table" then draft else {}
	draft = order
	if sent then
		lockedIn(frame, "Your order is in!")
		return
	end
	text({ Text = "⬇️ LOW: " .. data.low, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(INNER / 2 - 8, 22), Position = UDim2.fromOffset(16, 152), Parent = frame }, 20, true)
	text({ Text = "HIGH: " .. data.high .. " ⬆️", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(INNER / 2 - 8, 22), Position = UDim2.fromOffset(16 + INNER / 2 + 8, 152), Parent = frame }, 20, true)
	local count = #data.clues
	local columns = if count == 4 or count == 2 then 2 else 3
	local holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 180), Size = UDim2.fromOffset(INNER, 134), Parent = frame })
	local tiles: { TextButton } = {}
	local confirm: TextButton
	local function refresh()
		for index, tile in tiles do
			local rank = table.find(order, index)
			Kit.recolor(tile, if rank then COLORS.Pink else COLORS.PanelLight)
			Kit.caption(tile).Text = if rank then `{rank}. {data.clues[index]}` else data.clues[index]
		end
		confirm.Active = #order == count
		Kit.recolor(confirm, if confirm.Active then COLORS.Green else COLORS.Gray)
		Kit.caption(confirm).Text = if confirm.Active then "LOCK IT IN!" else `Tap number {#order + 1}`
	end
	for index in data.clues do
		local size, position = Kit.grid(count, columns, index, INNER, 134, 8)
		tiles[index] = button({ BackgroundColor3 = COLORS.PanelLight, Size = size, Position = position, Parent = holder }, "", 27, function()
			local at = table.find(order, index)
			if at then
				table.remove(order, at)
			else
				table.insert(order, index)
			end
			refresh()
		end)
	end
	local function send()
		if #order == count then
			submit(table.clone(order))
		end
	end
	button({ BackgroundColor3 = COLORS.Orange, Size = UDim2.fromOffset(190, 50), Position = UDim2.fromOffset(16, 322), Parent = frame }, "Start over", 24, function()
		table.clear(order)
		refresh()
	end)
	confirm = button({ BackgroundColor3 = COLORS.Gray, Size = UDim2.fromOffset(INNER - 200, 50), Position = UDim2.fromOffset(216, 322), Parent = frame }, "", 28, send)
	autoSend = send
	refresh()
	Kit.focus(tiles[1])
end

screens.rush = function(now)
	local data: any = now.data
	local frame = makePanel(WIDTH, 214, "bottom", false)
	header(frame, `⚡ {data.title}   Bridge {data.built}/{data.needed}{if data.combo > 1 then `   COMBO x{data.combo}` else ""}`)
	local last = data.last
	local message, color = "Match the group!", COLORS.Cream
	if last then
		if last.unanimous then
			message, color = `SAME BRAIN! {last.winner}!`, COLORS.Yellow
		elseif last.winner then
			message = `Most said {last.winner}`
		else
			message = "It was a tie!"
		end
		if data.lastEarned > 0 then
			message ..= `   +{data.lastEarned}`
		end
	end
	local feedback = text({ Text = message, TextColor3 = color, Size = UDim2.fromOffset(INNER, 34), Position = UDim2.fromOffset(16, 54), Parent = frame }, 28, true)
	Kit.popIn(feedback)
	if last and not sent then
		Fx.sound(if last.unanimous then "Good" else "Pop", if last.unanimous then 1 + data.combo * 0.06 else 0.8)
	end
	local first: TextButton? = nil
	for index, option in data.options do
		local size, position = Kit.grid(2, 2, index, INNER, 108, 14)
		local chosen = sent and draft == index
		local choice = button({
			BackgroundColor3 = if sent and not chosen then COLORS.Gray else Kit.Answers[index],
			Size = size,
			Position = UDim2.fromOffset(16 + position.X.Offset, 94),
			Parent = frame,
		}, if chosen then "✅ " .. option else option, 42, function()
			draft = index
			submit(index)
		end)
		if sent then
			choice.Active = false
		end
		first = first or choice
	end
	Kit.focus(first)
end

screens.run = function(now)
	local data: any = now.data
	local frame = makePanel(700, 136, "top")
	header(frame, data.title .. ": RUN!")
	text({ Text = data.prompt, Size = UDim2.fromOffset(668, 36), Position = UDim2.fromOffset(16, 52), Parent = frame }, 32, true)
	for index, option in data.options do
		local size, position = Kit.grid(#data.options, #data.options, index, 668, 34, 8)
		local tag = box({ BackgroundColor3 = Config.PlayerColors[index], Size = size, Position = UDim2.fromOffset(16 + position.X.Offset, 92), Parent = frame }, 10, 3)
		text({ Text = option, Size = UDim2.new(1, -10, 1, -4), Position = UDim2.fromOffset(5, 2), Parent = tag }, 22, true)
	end
end

screens.after = function(now)
	local data: any = now.data
	local frame = makePanel(560, 210, "bottom")
	header(frame, data.title)
	if sent then
		text({ Text = if draft == 1 then "Waiting for your friends…" else "Back to the lobby!", Size = UDim2.fromOffset(528, 100), Position = UDim2.fromOffset(16, 70), Parent = frame }, 32, true)
		return
	end
	local again = button({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(330, 116), Position = UDim2.fromOffset(16, 70), Parent = frame }, "PLAY AGAIN", 40, function()
		draft = 1
		submit(1)
	end)
	button({ BackgroundColor3 = COLORS.Orange, Size = UDim2.fromOffset(184, 116), Position = UDim2.fromOffset(360, 70), Parent = frame }, "Lobby", 32, function()
		draft = 2
		submit(2)
	end)
	Kit.focus(again)
end

---------------------------------------------------------------- SHOW SCREENS

screens.intro = function(now)
	local frame = makePanel(640, 190, "bottom")
	Scenery.portrait(frame, "Brainy", { Size = UDim2.fromOffset(150, 170), Position = UDim2.fromOffset(-62, -58), ZIndex = 5 })
	Scenery.portrait(frame, "Brainy", { Size = UDim2.fromOffset(150, 170), Position = UDim2.fromOffset(552, -58), ZIndex = 5 })
	text({ Text = "SAME BRAIN", TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(608, 86), Position = UDim2.fromOffset(16, 14), Parent = frame }, 78, true)
	text({ Text = `{now.data.rounds} silly rounds, then the SYNC RUSH finale!`, Size = UDim2.fromOffset(608, 34), Position = UDim2.fromOffset(16, 104), Parent = frame }, 26, true)
	text({ Text = "Think like everyone else to win.", TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(608, 28), Position = UDim2.fromOffset(16, 144), Parent = frame }, 22)
	Fx.sound("Win")
	Fx.confetti(40)
end

screens.rule = function(now)
	local data: any = now.data
	local frame = makePanel(760, 330, "middle")
	header(frame, data.title)
	-- The round's star on a spotlight, with the emoji as a badge (and as the picture if meshes are off).
	local glow = box({ BackgroundColor3 = ROUND_COLORS[data.name] or COLORS.Pink, Size = UDim2.fromOffset(236, 226), Position = UDim2.fromOffset(20, 64), Parent = frame }, 28, 4)
	new("UIGradient", { Color = ColorSequence.new(COLORS.White, Color3.fromRGB(150, 130, 190)), Rotation = 90, Parent = glow })
	local mesh = ROUND_MESHES[data.name]
	local has3d = mesh ~= nil and Meshes.get(mesh) ~= nil
	if mesh then
		Scenery.portrait(frame, mesh, { Size = UDim2.fromOffset(270, 270), Position = UDim2.fromOffset(3, 38), ZIndex = 3 })
	end
	local icon = text({
		Text = data.icon,
		Size = if has3d then UDim2.fromOffset(64, 60) else UDim2.fromOffset(150, 130),
		Position = if has3d then UDim2.fromOffset(204, 246) else UDim2.fromOffset(63, 112),
		ZIndex = 4,
		Parent = frame,
	}, if has3d then 54 else 120)
	text({ Text = data.name:upper(), TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(460, 66), Position = UDim2.fromOffset(280, 66), Parent = frame }, 62, true)
	text({ Text = data.text, Size = UDim2.fromOffset(450, 120), Position = UDim2.fromOffset(285, 140), Parent = frame }, 34, true)
	if data.twist then
		local tag = box({ BackgroundColor3 = COLORS.Pink, Size = UDim2.fromOffset(300, 38), Position = UDim2.fromOffset(360, 274), Parent = frame }, 12, 3)
		text({ Text = data.twist, Size = UDim2.new(1, -12, 1, -6), Position = UDim2.fromOffset(6, 3), Parent = tag }, 24, true)
	end
	Fx.sound("Whoosh")
	task.spawn(function()
		local mine = token
		while token == mine and icon.Parent do
			tween(icon, 0.3, { Rotation = 12 }, Enum.EasingStyle.Sine)
			task.wait(0.3)
			tween(icon, 0.3, { Rotation = -12 }, Enum.EasingStyle.Sine)
			task.wait(0.3)
		end
	end)
end

screens.twist = function(now)
	local data: any = now.data
	local frame = makePanel(580, 250, "middle")
	frame.BackgroundColor3 = COLORS.Pink
	Scenery.portrait(frame, "Brainy", { Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(-50, -56), ZIndex = 5 })
	text({ Text = if data.by then `{data.by}'s TWIST!` else "TWIST TIME!", TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(548, 50), Position = UDim2.fromOffset(16, 14), Parent = frame }, 46, true)
	local spinner = text({ Text = "", Size = UDim2.fromOffset(548, 90), Position = UDim2.fromOffset(16, 72), Parent = frame }, 60, true)
	local detail = text({ Text = "", Size = UDim2.fromOffset(548, 54), Position = UDim2.fromOffset(16, 176), Parent = frame }, 28, true)
	local mine = token
	task.spawn(function()
		-- The server already chose; this is just the suspense.
		local steps = 16
		for step = 1, steps do
			if token ~= mine then
				return
			end
			spinner.Text = data.spin[(step - 1) % #data.spin + 1]
			Fx.sound("Tick", 0.9 + step * 0.03, 0.7)
			task.wait(now.duration * 0.45 / steps * (0.5 + step / steps))
		end
		if token ~= mine then
			return
		end
		spinner.Text = `{data.icon} {data.name}!`
		detail.Text = data.text
		Kit.popIn(spinner)
		Fx.sound("Boing")
		Fx.shake(0.5)
	end)
end

local function pointsPopup(amount: number)
	local label = text({
		Text = `+{amount}`,
		TextColor3 = COLORS.Yellow,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(320, 110),
		ZIndex = 45,
		Parent = Kit.root(),
	}, 100, true)
	Kit.popIn(label)
	Fx.sound("Coin")
	task.delay(0.9, function()
		tween(label, 0.6, { Position = UDim2.fromScale(0.5, 0.2), TextTransparency = 1 })
		task.wait(0.6)
		label:Destroy()
	end)
end

screens.reveal = function(now)
	local data: any = now.data
	local compact = data.compact
	local width, height = if compact then 620 else WIDTH, if compact then 232 else HEIGHT
	local frame = makePanel(width, height, if compact then "top" else "bottom")
	local inner = width - 32
	text({ Text = data.title, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(inner, 28), Position = UDim2.fromOffset(16, 10), Parent = frame }, 24)
	local headline = text({ Text = "…", TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(inner, 54), Position = UDim2.fromOffset(16, 40), Parent = frame }, 42, true)
	local mine = token
	task.spawn(function()
		if not data.quick then
			headline.Text = "🥁 🥁 🥁"
			Fx.drumroll(math.min(1.5, now.duration * 0.2))
			if token ~= mine then
				return
			end
		end
		headline.Text = data.headline
		Kit.popIn(headline)
		Fx.sound(if data.big then "Win" else "Boing")
		if data.big then
			Fx.confetti(45)
			Fx.shake(0.45)
		end
		local top = 102
		if data.scale then
			-- Secret Scale: the true order, numbers and all.
			local count = #data.scale
			for index, clue in data.scale do
				local size, position = Kit.grid(count, count, index, inner, 92, 6)
				local card = box({ BackgroundColor3 = clue.color, Size = size, Position = UDim2.fromOffset(16 + position.X.Offset, top), Parent = frame }, 12, 3)
				text({ Text = tostring(clue.number), Size = UDim2.new(1, -8, 0, 36), Position = UDim2.fromOffset(4, 2), Parent = card }, 34, true)
				text({ Text = clue.text, Size = UDim2.new(1, -8, 0, 32), Position = UDim2.fromOffset(4, 38), Parent = card }, 18, true)
				text({ Text = clue.name, Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 72), Parent = card }, 14)
				Kit.popIn(card, index * 0.15)
			end
			top += 100
		end
		local rows = data.rows
		local space = height - top - 12
		-- Crowded reveals use two columns so the text stays big enough on a phone.
		local columns = if (data.scale or compact) and #rows > 3 then 2 else 1
		local lineCount = math.max(1, math.ceil(#rows / columns))
		local rowHeight = math.min(44, (space - 5 * (lineCount - 1)) / lineCount)
		local rowWidth = (inner - 8 * (columns - 1)) / columns
		for index, row in rows do
			if token ~= mine then
				return
			end
			local color = if row.good then COLORS.Green else COLORS.PanelLight
			if row.group and row.good then
				color = Kit.Answers[(row.group - 1) % #Kit.Answers + 1]
			end
			local line = box({
				BackgroundColor3 = color,
				Size = UDim2.fromOffset(rowWidth, rowHeight),
				Position = UDim2.fromOffset(16 + (index - 1) % columns * (rowWidth + 8), top + math.floor((index - 1) / columns) * (rowHeight + 5)),
				Parent = frame,
			}, 12, 2)
			local function cell(content: string, x: number, w: number, tint: Color3, align: Enum.TextXAlignment)
				text({ Text = content, TextColor3 = tint, TextXAlignment = align, Size = UDim2.new(0, w, 1, -4), Position = UDim2.fromOffset(x, 2), Parent = line }, 25, true)
			end
			cell(row.left, 12, rowWidth * 0.4 - 16, if row.id == myId then COLORS.Yellow else COLORS.White, Enum.TextXAlignment.Left)
			cell(row.right or "", rowWidth * 0.4, rowWidth * 0.42, COLORS.White, Enum.TextXAlignment.Center)
			if row.points then
				cell(if row.points > 0 then `+{row.points}` else "0", rowWidth * 0.83, rowWidth * 0.17 - 12, if row.points > 0 then COLORS.Yellow else COLORS.Cream, Enum.TextXAlignment.Right)
			end
			Kit.popIn(line)
			Fx.sound("Pop", 0.9 + index * 0.06)
			if row.id and row.right and not compact then
				Fx.bubble(row.id, row.right, math.max(2, now.duration - 3), true)
			end
			task.wait(0.16)
		end
		task.wait(0.2)
		local earned = data.earned[myId]
		if token == mine and earned and earned > 0 then
			pointsPopup(earned)
		end
	end)
end

screens.scores = function(now)
	local data: any = now.data
	local frame = makePanel(680, 370, "bottom")
	text({ Text = data.title, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(648, 42), Position = UDim2.fromOffset(16, 8), Parent = frame }, 38, true)
	local rows = data.rows
	local step = math.min(52, 304 / #rows)
	local highest = 1
	for _, row in rows do
		highest = math.max(highest, row.after)
	end
	-- Start in the old order, then everybody races to their new place.
	local old: { any } = table.clone(rows)
	table.sort(old, function(a: any, b: any)
		if a.before ~= b.before then
			return a.before > b.before
		end
		return a.id < b.id
	end)
	local lines: { [string]: any } = {}
	for place, row: any in old do
		local line = box({ BackgroundColor3 = COLORS.Ink, Size = UDim2.fromOffset(648, step - 6), Position = UDim2.fromOffset(16, 56 + (place - 1) * step), Parent = frame }, 12, if row.id == myId then 4 else 2)
		if row.id == myId then
			(line:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = COLORS.Yellow
		end
		local bar = box({ BackgroundColor3 = row.color, Size = UDim2.fromScale(0.02 + 0.98 * (row.before :: number) / highest, 1), Parent = line }, 12, 0)
		text({ Text = row.name, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0, 330, 1, -6), Position = UDim2.fromOffset(14, 3), ZIndex = 3, Parent = line }, 28, true)
		local score = text({ Text = tostring(row.before), TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0, 130, 1, -6), Position = UDim2.fromOffset(504, 3), ZIndex = 3, Parent = line }, 30, true)
		local gain = text({ Text = `+{row.after - row.before}`, TextColor3 = COLORS.Yellow, Size = UDim2.new(0, 130, 1, -6), Position = UDim2.fromOffset(366, 3), ZIndex = 3, Parent = line }, 26, true)
		lines[row.id] = { line = line, bar = bar, score = score, gain = gain, row = row }
	end
	local mine = token
	task.spawn(function()
		task.wait(0.9)
		local started = os.clock()
		local length = 1.2
		while token == mine do
			local alpha = math.min(1, (os.clock() - started) / length)
			for _, item in lines do
				local value = item.row.before + (item.row.after - item.row.before) * alpha
				item.score.Text = tostring(math.floor(value + 0.5))
				item.bar.Size = UDim2.fromScale(0.02 + 0.98 * value / highest, 1)
			end
			Fx.sound("Tick", 1 + alpha, 0.4)
			if alpha >= 1 then
				break
			end
			task.wait(0.05)
		end
		if token ~= mine then
			return
		end
		for place, row in rows do
			local item = lines[row.id]
			tween(item.line, 0.5, { Position = UDim2.fromOffset(16, 56 + (place - 1) * step) }, Enum.EasingStyle.Back)
		end
		Fx.sound("Whoosh")
	end)
end

screens.podium = function(now)
	local data: any = now.data
	local tagRows = if #data.ranking > 3 then 2 else 1
	local extra = (tagRows - 1) * 38
	local frame = makePanel(700, 176 + extra, "bottom")
	local names = {}
	local iWon = false
	for _, entry in data.ranking do
		if entry.won then
			table.insert(names, entry.name)
			iWon = iWon or entry.id == myId
		end
	end
	Scenery.portrait(frame, "Trophy", { Size = UDim2.fromOffset(130, 150), Position = UDim2.fromOffset(-66, -48), ZIndex = 5 })
	text({ Text = data.title, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(668, 26), Position = UDim2.fromOffset(16, 8), Parent = frame }, 24, true)
	text({ Text = "🏆 " .. (if #names > 0 then table.concat(names, " & ") else "Nobody?!") .. " 🏆", TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(668, 50), Position = UDim2.fromOffset(16, 34), Parent = frame }, 46, true)
	for place, entry in data.ranking do
		local size, position = Kit.grid(#data.ranking, math.min(3, #data.ranking), place, 668, 36 + extra, 6)
		local tag = box({ BackgroundColor3 = entry.color, Size = size, Position = UDim2.fromOffset(16 + position.X.Offset, 90 + position.Y.Offset), Parent = frame }, 10, 3)
		text({ Text = `{place}. {entry.name}  {entry.score}`, Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), Parent = tag }, 20, true)
	end
	local reward = data.rewards[myId]
	if reward then
		text({
			Text = `🪙 +{reward.coins} coins     ⭐ +{reward.xp} XP{if reward.levelUp then "     LEVEL UP!" else ""}`,
			Size = UDim2.fromOffset(668, 32),
			Position = UDim2.fromOffset(16, 134 + extra),
			Parent = frame,
		}, 28, true)
	end
	Fx.sound("Win")
	Fx.confetti(90)
	local mine = token
	task.spawn(function()
		local dances = { "dance", "dance2", "dance3" }
		task.wait(0.4)
		Fx.dance(if iWon then dances[math.random(1, 3)] else "cheer")
		for _ = 1, 3 do
			task.wait(2.5)
			if token ~= mine then
				return
			end
			Fx.confetti(40)
		end
	end)
end

---------------------------------------------------------------- CHIPS, EMOTES, TIMER

local function drawChips()
	for _, child in chipRow:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, person in roster do
		local done = answered[person.id]
		local chip = box({
			BackgroundColor3 = if person.active then person.color else COLORS.Gray,
			BackgroundTransparency = if person.active then 0 else 0.4,
			Size = UDim2.fromOffset(118, 34),
			LayoutOrder = index,
			Parent = chipRow,
		}, 12, 3)
		text({
			Text = (if not person.active then "💨 " elseif done then "✅ " else "") .. person.name,
			Size = UDim2.new(1, -10, 1, -6),
			Position = UDim2.fromOffset(5, 3),
			Parent = chip,
		}, 19, true)
	end
end

local EMOTE_SCREENS = { intro = true, rule = true, twist = true, reveal = true, scores = true, podium = true, after = true }

render = function(now: State)
	local screen = screens[now.kind]
	if screen then
		screen(now)
	end
end

local function everyFrame()
	local now = state
	if not now or now.kind == "lobby" then
		return
	end
	local left = math.max(0, now.endsAt - workspace:GetServerTimeNow())
	local fill, label = timerFill, timerText
	if fill and label then
		local alpha = math.clamp(left / math.max(0.1, now.duration), 0, 1)
		fill.Size = UDim2.fromScale(alpha, 1)
		fill.BackgroundColor3 = if alpha > 0.5 then COLORS.Green elseif alpha > 0.25 then COLORS.Yellow else COLORS.Red
		label.Text = tostring(math.ceil(left))
	end
	local whole = math.ceil(left)
	if whole ~= lastTick then
		lastTick = whole
		if whole > 0 and whole <= 5 and (now.kind == "run" or (now.canAnswer and not sent and now.kind ~= "rush")) then
			Fx.sound("Tick", if whole <= 2 then 1.5 else 1.1)
		end
	end
	-- Send whatever is ready just before time runs out.
	if left <= 0.25 and now.canAnswer and not sent and autoSend then
		local send = autoSend
		autoSend = nil
		send()
	end
end

---------------------------------------------------------------- PUBLIC

local function setTouchControls(on: boolean)
	pcall(function()
		GuiService.TouchControlsEnabled = on
	end)
end

function MatchUI.onState(now: State)
	token += 1
	sent, draft, lastTick = false, nil, 0
	answered = {}
	state = now
	if now.kind == "intro" then
		-- Get the 3D pictures for the rule cards ready while the title plays.
		for _, name in ROUND_MESHES do
			Meshes.request(name, true)
		end
		for _, name in { "Coin", "Donut" } do
			Meshes.request(name) -- used by win effects
		end
	end
	if now.kind == "lobby" then
		clearPanel()
		roster = {}
		layer.Visible = false
		setTouchControls(true)
		GuiService.SelectedObject = nil
		return
	end
	layer.Visible = true
	emoteBar.Visible = EMOTE_SCREENS[now.kind] == true
	chipRow.Visible = not (now.kind == "run" or (now.kind == "reveal" and now.data.compact))
	setTouchControls(now.kind == "run" or now.kind == "reveal" and now.data.compact == true)
	drawChips()
	render(now)
end

function MatchUI.inMatch(): boolean
	return layer.Visible
end

function MatchUI.onRoster(list: { any })
	roster = list
	drawChips()
end

function MatchUI.onAnswered(info: any)
	local now = state
	if now and now.id == info.phase then
		answered[info.id] = true
		drawChips()
	end
end

-- The server refused the answer (two words, too long...). Let the player try again.
function MatchUI.onRejected(info: any)
	local now = state
	if now and now.id == info.phase and sent then
		sent = false
		Toasts.show(info.reason, "bad")
		render(now)
	end
end

function MatchUI.emote(index: number)
	Net.get("Emote"):FireServer(index)
	local emote = Config.emote(index)
	if emote then
		Fx.dance(emote.anim)
	end
end

-- Eight emotes at a time. Emote Pack owners get a button that flips to the next page.
local pages, page = 1, 0
local function drawEmotes()
	for _, child in emoteBar:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for place = 1, 8 do
		local index = page * 8 + place
		local emote = Config.emote(index)
		if emote then
			button({ BackgroundColor3 = COLORS.PanelLight, Size = UDim2.fromOffset(56, 52), LayoutOrder = place, Parent = emoteBar }, emote.icon, 32, function()
				MatchUI.emote(index)
			end)
		end
	end
	if pages > 1 then
		button({ BackgroundColor3 = COLORS.Pink, Size = UDim2.fromOffset(56, 52), LayoutOrder = 9, Parent = emoteBar }, "➡️", 28, function()
			page = (page + 1) % pages
			drawEmotes()
		end)
	end
end

function MatchUI.onProfile(data: any)
	local count = if data.passes.EmotePack then math.ceil((#Config.Emotes + #Config.PackEmotes) / 8) else 1
	if count ~= pages then
		pages, page = count, 0
		drawEmotes()
	end
end

function MatchUI.init()
	layer = new("Frame", { Name = "Match", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = Kit.root() })
	chipRow = new("Frame", {
		Name = "Chips",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(740, 36),
		Parent = layer,
	})
	Kit.list(chipRow, Enum.FillDirection.Horizontal, 6)
	emoteBar = new("Frame", {
		Name = "Emotes",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.fromOffset(580, 54),
		Visible = false,
		Parent = layer,
	})
	Kit.list(emoteBar, Enum.FillDirection.Horizontal, 8)
	drawEmotes()
	-- Two taps to leave, so nobody quits by accident.
	local armed = false
	local leave: TextButton
	leave = button({ BackgroundColor3 = COLORS.Red, Size = UDim2.fromOffset(66, 34), Position = UDim2.fromOffset(4, 4), Parent = layer }, "Leave", 18, function()
		if armed then
			armed = false
			Kit.caption(leave).Text = "Leave"
			Net.get("Lobby"):FireServer("leaveMatch")
			return
		end
		armed = true
		Kit.caption(leave).Text = "Sure?"
		task.delay(3, function()
			armed = false
			Kit.caption(leave).Text = "Leave"
		end)
	end)
	-- Keyboard shortcuts 1 to 8 for emotes.
	local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight }
	UserInputService.InputBegan:Connect(function(input, processed)
		local index = table.find(keys, input.KeyCode)
		if index and not processed and layer.Visible and emoteBar.Visible then
			if Config.emote(page * 8 + index) then
				MatchUI.emote(page * 8 + index)
			end
		end
	end)
	RunService.Heartbeat:Connect(everyFrame)
end

return MatchUI
