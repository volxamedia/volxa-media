--!strict
--[[ LobbyUI  (ModuleScript, client): HUD, Quick Play, private rooms, shop and daily reward. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchUI = require(script.Parent:WaitForChild("MatchUI"))
local Scenery = require(script.Parent:WaitForChild("Scenery"))
local Toasts = require(script.Parent:WaitForChild("Toasts"))

local LobbyUI = {}

local COLORS = Kit.Colors
local new, text, button, box = Kit.new, Kit.text, Kit.button, Kit.box

local layer: Frame
local dock: Frame -- bottom centre: play buttons, queue banner or room panel
local modal: Frame? = nil
local modalKind = ""
local coinLabel: TextLabel
local levelLabel: TextLabel
local levelBar: Frame
local dailyButton: TextButton
local emotes: Frame
local banner: TextLabel? = nil
local profile: any = nil
local lobby: any = { slots = {} }
local shopTab = "Trail"
local dailyOffered = false

local function send(action: string, value: any?)
	Net.get("Lobby"):FireServer(action, value)
end

---------------------------------------------------------------- MODALS

local function closeModal()
	if modal then
		modal:Destroy()
	end
	modal, modalKind = nil, ""
end

local function openModal(kind: string, title: string, width: number, height: number): Frame
	local wasOpen = modalKind == kind
	closeModal()
	modalKind = kind
	local frame = box({
		Name = "Modal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		ZIndex = 20,
		Active = true,
		Parent = layer,
	}, 24, 5)
	Kit.decorate(frame, width, height)
	Scenery.portrait(frame, "Brainy", { Size = UDim2.fromOffset(104, 116), Position = UDim2.fromOffset(-38, -46), ZIndex = 5 })
	text({ Text = title, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(width - 160, 44), Position = UDim2.fromOffset(80, 10), Parent = frame }, 40, true)
	button({ BackgroundColor3 = COLORS.Red, Size = UDim2.fromOffset(52, 48), Position = UDim2.fromOffset(width - 64, 10), Parent = frame }, "X", 28, closeModal)
	if not wasOpen then
		Kit.popIn(frame)
	end
	modal = frame
	return frame
end

local function openRooms()
	local frame = openModal("rooms", "PRIVATE ROOM", 560, 300)
	local create = button({ BackgroundColor3 = COLORS.Pink, Size = UDim2.fromOffset(520, 80), Position = UDim2.fromOffset(20, 68), Parent = frame }, "Create a room", 36, function()
		closeModal()
		send("createRoom")
	end)
	text({ Text = "…or join a friend in this server:", Size = UDim2.fromOffset(520, 30), Position = UDim2.fromOffset(20, 160), Parent = frame }, 24, true)
	local input: TextBox = new("TextBox", {
		BackgroundColor3 = COLORS.Cream,
		TextColor3 = COLORS.Ink,
		PlaceholderText = "CODE",
		PlaceholderColor3 = COLORS.Gray,
		Font = Enum.Font.FredokaOne,
		TextSize = 40,
		Text = "",
		ClearTextOnFocus = false,
		Size = UDim2.fromOffset(300, 76),
		Position = UDim2.fromOffset(20, 200),
		Parent = frame,
	}, { Kit.corner(16), Kit.stroke(4) })
	input:GetPropertyChangedSignal("Text"):Connect(function()
		local tidy = input.Text:upper():gsub("[^%w]", ""):sub(1, 4)
		if tidy ~= input.Text then
			input.Text = tidy
		end
	end)
	local function join()
		if #input.Text == 4 then
			send("joinRoom", input.Text)
			closeModal()
		else
			Toasts.show("Room codes have 4 characters.", "bad")
		end
	end
	input.FocusLost:Connect(function(enter)
		if enter then
			join()
		end
	end)
	button({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(208, 76), Position = UDim2.fromOffset(332, 200), Parent = frame }, "JOIN", 38, join)
	Kit.focus(create)
end

local function openShop()
	local frame = openModal("shop", "SHOP", 780, 440)
	local coins = if profile then profile.coins else 0
	text({ Text = `🪙 {coins}`, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(150, 34), Position = UDim2.fromOffset(64, 14), Parent = frame }, 28, true)
	local tabs = { { "Trail", "Trails" }, { "NameColor", "Name colors" }, { "WinEffect", "Win effects" } }
	for index, tab in tabs do
		local size, position = Kit.grid(3, 3, index, 740, 50, 10)
		button({ BackgroundColor3 = if shopTab == tab[1] then COLORS.Yellow else COLORS.PanelLight, Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 64), Parent = frame }, tab[2], 26, function()
			shopTab = tab[1]
			openShop()
		end)
	end
	local items = {}
	for _, item in Config.Shop do
		if item.kind == shopTab then
			table.insert(items, item)
		end
	end
	local first: TextButton? = nil
	for index, item in items do
		local size, position = Kit.grid(6, 3, index, 740, 300, 10)
		local card = box({ BackgroundColor3 = COLORS.Ink, Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 126 + position.Y.Offset), Parent = frame }, 16, 3)
		local swatch = box({ BackgroundColor3 = COLORS.White, Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 10), Parent = card }, 10, 2)
		local points = {}
		for at, color in item.colors do
			table.insert(points, ColorSequenceKeypoint.new((at - 1) / math.max(1, #item.colors - 1), color))
		end
		if #points == 1 then
			table.insert(points, ColorSequenceKeypoint.new(1, item.colors[1]))
		end
		new("UIGradient", { Color = ColorSequence.new(points), Parent = swatch })
		text({ Text = item.name, Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 48), Parent = card }, 24, true)
		local owned = profile and profile.owned[item.id]
		local worn = profile and profile.equipped[item.kind] == item.id
		local caption, color = `🪙 {item.price}`, if coins >= item.price then COLORS.Green else COLORS.Gray
		if worn then
			caption, color = "Take off", COLORS.Orange
		elseif owned then
			caption, color = "Equip", COLORS.Blue
		end
		local buy = button({ BackgroundColor3 = color, Size = UDim2.new(1, -20, 0, 50), Position = UDim2.new(0, 10, 1, -58), Parent = card }, caption, 26, function()
			Net.get("Shop"):FireServer(if owned then "equip" else "buy", item.id)
		end)
		first = first or buy
	end
	Kit.focus(first)
end

local function openDaily()
	local frame = openModal("daily", "DAILY REWARD", 780, 290)
	local streak = if profile then profile.streak else 0
	local canClaim = profile and profile.canClaim
	-- The tile that today's claim fills in (day 7 repeats once you get there).
	local today = math.min(if canClaim then streak + 1 else math.max(1, streak), #Config.Rewards.Daily)
	for day, amount in Config.Rewards.Daily do
		local size, position = Kit.grid(7, 7, day, 740, 110, 8)
		local claimed = day < today or (day == today and not canClaim and streak > 0)
		local color = if claimed then COLORS.Green elseif day == today then COLORS.Yellow else COLORS.PanelLight
		local tile = box({ BackgroundColor3 = color, Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 70), Parent = frame }, 14, 3)
		text({ Text = `Day {day}`, Size = UDim2.new(1, -8, 0, 26), Position = UDim2.fromOffset(4, 8), Parent = tile }, 20, true)
		text({ Text = if claimed then "✅" else "🪙", Size = UDim2.new(1, -8, 0, 34), Position = UDim2.fromOffset(4, 36), Parent = tile }, 30)
		text({ Text = `+{amount}`, Size = UDim2.new(1, -8, 0, 28), Position = UDim2.fromOffset(4, 74), Parent = tile }, 24, true)
	end
	local caption = `CLAIM +{Config.Rewards.Daily[today]}`
	if not profile or not profile.loaded then
		caption = "Loading your save…"
	elseif not canClaim then
		caption = `{streak} day streak! Come back tomorrow`
	end
	local claim = button({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(500, 72), Position = UDim2.fromOffset(140, 200), Parent = frame }, caption, 34, function()
		Net.get("Shop"):FireServer("daily")
	end)
	if not canClaim then
		Kit.disable(claim)
	else
		Kit.focus(claim)
	end
end

---------------------------------------------------------------- DOCK

local function invite(code: string)
	task.spawn(function()
		local player = Players.LocalPlayer
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not ok or not can then
			Toasts.show("Invites aren't available here. Share the code: " .. code, "info")
			return
		end
		pcall(function()
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = "Invite friends to your Same Brain room!"
			options.LaunchData = code -- joining this server through the invite enters the room automatically
			SocialService:PromptGameInvite(player, options)
		end)
	end)
end

local function drawDock()
	dock:ClearAllChildren()
	banner = nil
	local room = lobby.room
	if room then
		local frame = box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(520, 196), Parent = dock }, 22, 5)
		text({ Text = "ROOM CODE", TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(150, 22), Position = UDim2.fromOffset(16, 10), Parent = frame }, 20)
		text({ Text = room.code, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(150, 52), Position = UDim2.fromOffset(16, 32), Parent = frame }, 52, true)
		for index, name in room.members do
			local size, position = Kit.grid(6, 2, index, 330, 84, 4)
			local chip = box({ BackgroundColor3 = Config.PlayerColors[index], Size = size, Position = UDim2.fromOffset(176 + position.X.Offset, 10 + position.Y.Offset), Parent = frame }, 10, 2)
			text({ Text = (if name == room.host then "👑 " else "") .. name, Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), Parent = chip }, 18, true)
		end
		button({ BackgroundColor3 = COLORS.Red, Size = UDim2.fromOffset(110, 78), Position = UDim2.fromOffset(16, 102), Parent = frame }, "Leave", 24, function()
			send("leaveRoom")
		end)
		button({ BackgroundColor3 = COLORS.Blue, Size = UDim2.fromOffset(170, 78), Position = UDim2.fromOffset(134, 102), Parent = frame }, "Invite Friends", 26, function()
			invite(room.code)
		end)
		local start = button({ BackgroundColor3 = COLORS.Green, Size = UDim2.fromOffset(194, 78), Position = UDim2.fromOffset(312, 102), Parent = frame }, if room.isHost then "START" else "Waiting for host", if room.isHost then 40 else 24, function()
			send("startRoom")
		end)
		if not room.isHost then
			Kit.disable(start)
		end
	elseif lobby.slot then
		local frame = box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(520, 92), Parent = dock }, 22, 5)
		banner = text({ Text = "", Size = UDim2.fromOffset(350, 72), Position = UDim2.fromOffset(16, 10), Parent = frame }, 28, true)
		button({ BackgroundColor3 = COLORS.Red, Size = UDim2.fromOffset(128, 64), Position = UDim2.fromOffset(378, 13), Parent = frame }, "Leave", 28, function()
			send("leaveQueue")
		end)
	else
		button({ BackgroundColor3 = COLORS.Green, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -6, 1, 0), Size = UDim2.fromOffset(260, 84), Parent = dock }, "QUICK PLAY", 38, function()
			send("quick")
		end)
		button({ BackgroundColor3 = COLORS.Pink, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 6, 1, 0), Size = UDim2.fromOffset(240, 84), Parent = dock }, "PRIVATE ROOM", 32, openRooms)
	end
end

local function drawProfile()
	if not profile then
		return
	end
	coinLabel.Text = `🪙 {profile.coins}`
	levelLabel.Text = `Level {profile.level}  •  {profile.wins} wins`
	Kit.tween(levelBar, 0.4, { Size = UDim2.fromScale(math.clamp(profile.xpAlpha, 0.03, 1), 1) })
	Kit.recolor(dailyButton, if profile.canClaim then COLORS.Orange else COLORS.PanelLight)
	if modalKind == "shop" then
		openShop()
	elseif modalKind == "daily" then
		openDaily()
	end
end

local function bigNumber(value: number)
	local label = text({
		Text = tostring(value),
		TextColor3 = COLORS.Yellow,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromOffset(260, 220),
		ZIndex = 40,
		Parent = layer,
	}, 200, true)
	Kit.popIn(label)
	Fx.sound("Tick", 1.8 - value * 0.2, 1.4)
	Fx.shake(0.25)
	Kit.tween(label, 0.85, { TextTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.delay(0.9, function()
		label:Destroy()
	end)
end

---------------------------------------------------------------- PUBLIC

function LobbyUI.onProfile(data: any)
	profile = data
	drawProfile()
	if data.canClaim and not dailyOffered and layer.Visible and modalKind == "" then
		dailyOffered = true
		openDaily()
	end
end

function LobbyUI.onLobby(data: any)
	local before = lobby
	lobby = data
	local sameRoom = before.room and data.room and before.room.code == data.room.code
	if data.inMatch then
		closeModal()
	elseif modalKind == "rooms" and data.room then
		closeModal()
	end
	-- Redraw only when the dock itself changes, so buttons are never rebuilt under a finger.
	local changed = before.slot ~= data.slot or (before.room == nil) ~= (data.room == nil) or dock:FindFirstChildWhichIsA("GuiObject") == nil
	if sameRoom then
		changed = changed or before.room.isHost ~= data.room.isHost or table.concat(before.room.members, "\n") ~= table.concat(data.room.members, "\n")
	elseif data.room then
		changed = true
	end
	if changed then
		drawDock()
	end
end

function LobbyUI.setVisible(visible: boolean)
	if layer.Visible ~= visible then
		layer.Visible = visible
		if not visible then
			closeModal()
		end
		Fx.music(if visible then "LobbyMusic" else "MatchMusic")
	end
end

function LobbyUI.init()
	layer = new("Frame", { Name = "Lobby", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = Kit.root() })

	local hud = box({ Name = "Hud", Size = UDim2.fromOffset(210, 74), Position = UDim2.fromOffset(6, 6), Parent = layer }, 18, 4)
	coinLabel = text({ Text = "🪙 0", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(186, 30), Position = UDim2.fromOffset(12, 4), Parent = hud }, 28, true)
	levelLabel = text({ Text = "Level 1", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(186, 18), Position = UDim2.fromOffset(12, 35), Parent = hud }, 17)
	local track = box({ BackgroundColor3 = COLORS.Ink, Size = UDim2.fromOffset(186, 10), Position = UDim2.fromOffset(12, 57), Parent = hud }, 5, 0)
	levelBar = box({ BackgroundColor3 = COLORS.Yellow, Size = UDim2.fromScale(0.03, 1), Parent = track }, 5, 0)

	button({ BackgroundColor3 = COLORS.Blue, Size = UDim2.fromOffset(101, 54), Position = UDim2.fromOffset(6, 90), Parent = layer }, "Shop", 26, openShop)
	dailyButton = button({ BackgroundColor3 = COLORS.PanelLight, Size = UDim2.fromOffset(101, 54), Position = UDim2.fromOffset(115, 90), Parent = layer }, "Daily", 26, openDaily)

	-- Top right: emotes and music.
	local music: TextButton
	music = button({ BackgroundColor3 = COLORS.PanelLight, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(54, 52), Parent = layer }, "🎵", 28, function()
		Kit.caption(music).Text = if Fx.toggleMusic() then "🎵" else "🔇"
	end)
	emotes = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 66),
		Size = UDim2.fromOffset(116, 232),
		Visible = false,
		Parent = layer,
	})
	for index, emote in Config.Emotes do
		local size, position = Kit.grid(#Config.Emotes, 2, index, 116, 232, 6)
		button({ BackgroundColor3 = COLORS.PanelLight, Size = size, Position = position, Parent = emotes }, emote.icon, 30, function()
			MatchUI.emote(index)
		end)
	end
	button({ BackgroundColor3 = COLORS.PanelLight, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -68, 0, 6), Size = UDim2.fromOffset(54, 52), Parent = layer }, "😂", 28, function()
		emotes.Visible = not emotes.Visible
	end)

	dock = new("Frame", {
		Name = "Dock",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(540, 200),
		Parent = layer,
	})
	drawDock()

	-- Live countdown text in the queue banner, with a giant 3, 2, 1 at the end.
	local lastBig = 0
	task.spawn(function()
		while true do
			local label, slot = banner, lobby.slot and lobby.slots[lobby.slot]
			if label and slot then
				local status = "Waiting for one more player…"
				if slot.endsAt then
					local seconds = math.max(0, math.ceil(slot.endsAt - workspace:GetServerTimeNow()))
					status = `Starting in {seconds}!`
					if seconds ~= lastBig and seconds >= 1 and seconds <= 3 then
						bigNumber(seconds)
					end
					lastBig = seconds
				end
				label.Text = `Arena {lobby.slot}: {slot.count}/{Config.Queue.MaxPlayers} players\n{status}`
			end
			task.wait(0.2)
		end
	end)
end

return LobbyUI
