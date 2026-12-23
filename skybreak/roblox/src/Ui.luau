--!nocheck
-- Menus and the heads-up display. Menu actions go back to the game through Ui.press(name, value).
local Players, GuiService, StarterGui = game:GetService("Players"), game:GetService("GuiService"), game:GetService("StarterGui")
local Input, Poses, Build = require(script.Parent.Input), require(script.Parent.Poses), require(script.Parent.Build)
local ShopUi, FxConfig, Effects, Score = require(script.Parent.ShopUi), require(script.Parent.EffectsConfig), require(script.Parent.Effects), require(script.Parent.Score)
local TagUi, LevelConfig = require(script.Parent.TagUi), require(script.Parent.LevelConfig)
local Extras = require(script.Parent.Extras)
local Ui = {}
local RGB = Color3.fromRGB
local CY, PK, DIM, INK = RGB(89, 242, 255), RGB(255, 77, 154), RGB(150, 160, 185), RGB(12, 14, 28)
local WHITE = Color3.new(1, 1, 1)
Ui.MED = {{"DIAMOND", RGB(140, 242, 255)}, {"GOLD", RGB(255, 199, 38)}, {"SILVER", RGB(199, 209, 230)}, {"BRONZE", RGB(217, 122, 56)}}
local MED = Ui.MED
function Ui.clock(t) return string.format("%d:%05.2f", math.floor(t / 60), t % 60) end
function Ui.medal(T, t) for i, v in T do if t <= v then return i end end return 5 end
local HINT = {
	"%s twice for a double jump, %s to slide. Jump at monkey bars and dotted walls to grab on", "Wall run: jump at a striped wall and hold forward",
	"Wall jump: press %s against a wall, again and again", "Air dash: %s in the air, refreshed by touching a wall", "Grapple: hold %s near an anchor, let go to launch",
	"Grind: land on a rail, %s and lean to hop to the next", "Slam: %s in the air, higher falls bounce higher", "Gravity pads: run onto one to flip to the ceiling",
	"Time slow: %s slows every machine for 2 seconds", "Phase dash: %s straight through glowing walls"}
local USES = {{"jump", "slide"}, {}, {"jump"}, {"dash"}, {"grapple"}, {"jump"}, {"slide"}, {}, {"slow"}, {"dash"}}
function Ui.hint(w)
	local a = {}
	for i, k in USES[w] do a[i] = Input.label(k) end
	return string.format(HINT[w], table.unpack(a))
end

local function mk(class, props, kids)
	local o = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do o[k] = v end
	for _, c in kids or {} do c.Parent = o end
	o.Parent = parent
	return o
end
local function text(props)
	local d = {BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextColor3 = WHITE, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center, Size = UDim2.fromOffset(200, 20), Text = "", RichText = true}
	for k, v in props do d[k] = v end
	return mk("TextLabel", d)
end
local function list(dir, gap, props)
	local d = {FillDirection = dir, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder}
	for k, v in props or {} do d[k] = v end
	return mk("UIListLayout", d)
end
local function hex(c) return "#" .. c:ToHex() end
local ROW, COL = Enum.FillDirection.Horizontal, Enum.FillDirection.Vertical
local MID = Enum.HorizontalAlignment.Center
local CENTER = Enum.TextXAlignment.Center

local hud, back, menu, page, foot, scale, hudScale
local H = {}
local lines = {}
function Ui.build(player)
	local gui = player:WaitForChild("PlayerGui")
	back = mk("ScreenGui", {Name = "SkybreakBack", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = 1, Parent = gui})
	H.tint = mk("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = back})
	H.flash = mk("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = back})
	H.hook = mk("TextLabel", {AnchorPoint = Vector2.new(.5, .5), Size = UDim2.fromOffset(38, 38), BackgroundTransparency = 1, TextColor3 = WHITE, Font = Enum.Font.GothamBold,
		TextSize = 14, Text = "", Visible = false, Parent = back}, {mk("UICorner", {CornerRadius = UDim.new(1, 0)}), mk("UIStroke", {Color = CY, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})})
	for i = 1, 26 do
		lines[i] = mk("Frame", {AnchorPoint = Vector2.new(.5, .5), BorderSizePixel = 0, BackgroundColor3 = WHITE, Visible = false, Parent = back})
	end
	hud = mk("ScreenGui", {Name = "SkybreakHud", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, DisplayOrder = 2, Enabled = false, Parent = gui})
	Input.build(hud)
	local root = mk("Frame", {Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = hud})
	hudScale = mk("UIScale", {Parent = root})
	H.root = root
	H.time = text({Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(120, 32), TextSize = 28, Parent = root})
	H.pace = text({Position = UDim2.fromOffset(136, 10), Size = UDim2.fromOffset(90, 26), TextSize = 15, Parent = root})
	H.lvl = text({Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(280, 18), TextSize = 14, Parent = root})
	H.cp = text({Position = UDim2.fromOffset(16, 56), Size = UDim2.fromOffset(280, 16), TextSize = 12, TextColor3 = DIM, Parent = root})
	H.speed = text({AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -34), Size = UDim2.fromOffset(170, 44), TextSize = 44, TextXAlignment = Enum.TextXAlignment.Right, Parent = root})
	local function bar(props, col)
		local b = mk("Frame", {BackgroundColor3 = INK, BackgroundTransparency = .35, BorderSizePixel = 0})
		for k, v in props do b[k] = v end
		return mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = col, BorderSizePixel = 0, Parent = b})
	end
	H.gauge = bar({AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -24), Size = UDim2.fromOffset(170, 7), Parent = root}, CY)
	H.mom = bar({AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -16), Size = UDim2.fromOffset(170, 4), Parent = root}, RGB(255, 207, 64))
	H.flow = bar({AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -16), Size = UDim2.fromOffset(280, 7), Parent = root}, PK)
	H.fs = text({AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -26), Size = UDim2.fromOffset(280, 26), TextSize = 22, TextXAlignment = CENTER, Parent = root})
	H.combo = text({AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -20, .4, 0), Size = UDim2.fromOffset(200, 60), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, Parent = root})
	H.pop = text({AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, .36, 0), Size = UDim2.fromOffset(400, 90), TextSize = 20, TextXAlignment = CENTER, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = root})
	H.toast = text({AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, .27, 0), Size = UDim2.fromOffset(500, 40), TextSize = 32, TextXAlignment = CENTER, Parent = root})
	H.moves = mk("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -34), Size = UDim2.fromOffset(400, 44), BackgroundTransparency = 1, Parent = root}, {list(ROW, 6)})
	ShopUi.build({mk = mk, text = text}, root, function(a, b) Ui.press(a, b) end)
	TagUi.build({mk = mk, text = text}, root, function(a, b) Ui.press(a, b) end)
	H.card = mk("CanvasGroup", {AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 78), Size = UDim2.new(.9, 0, 0, 120), BackgroundColor3 = INK, BackgroundTransparency = .45, BorderSizePixel = 0, Parent = root},
		{list(COL, 4, {HorizontalAlignment = MID, VerticalAlignment = Enum.VerticalAlignment.Center}), mk("UISizeConstraint", {MaxSize = Vector2.new(640, 120)})})
	local function line(n, size, col, h)
		local t = text({LayoutOrder = n, Size = UDim2.new(1, -20, 0, h), TextSize = size, TextColor3 = col, TextXAlignment = CENTER, TextWrapped = true, Parent = H.card})
		return t
	end
	H.c1, H.c2, H.c3 = line(1, 28, WHITE, 32), line(2, 15, WHITE, 20), line(3, 14, CY, 36)
	menu = mk("ScreenGui", {Name = "SkybreakMenu", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, DisplayOrder = 3, Parent = gui})
	H.shade = mk("Frame", {Size = UDim2.new(1, 0, 1, 200), Position = UDim2.fromOffset(0, -100), BackgroundColor3 = INK, BorderSizePixel = 0, Parent = menu})
	page = mk("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ClipsDescendants = true, Selectable = false, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = menu})
	-- the way back stands still under the page, inside the safe part of every screen
	foot = mk("Frame", {Name = "Foot", AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Visible = false, Parent = menu})
	Ui.resize()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() Ui.resize() if Ui.again then Ui.again() end end)
end
function Ui.resize()
	local v = workspace.CurrentCamera.ViewportSize
	Ui.wide = v.X > v.Y * 1.1
	Ui.s = math.clamp(math.min(v.X / (if Ui.wide then 760 else 540), v.Y / 520), .55, 1.7)
	hudScale.Scale = math.clamp(math.min(v.X / 640, v.Y / 460), .6, 1.6)
	Ui.corner()
end

-- ------------------------------------------------------------------ menus
local function button(parent, name, value, label, sub, o)
	o = o or {}
	local s = Ui.s
	local w = if type(o.w) == "number" then UDim2.fromOffset(o.w * s, (o.h or 44) * s) else (o.w or UDim2.fromOffset(300 * s, (o.h or 44) * s))
	local b = mk("TextButton", {Name = name .. (if value ~= nil then ":" .. tostring(value) else ""), Size = w, LayoutOrder = o.order or 0, AutoButtonColor = not o.off, Active = not o.off, Selectable = not o.off,
		BackgroundColor3 = if o.on then (o.color or PK) else INK, BackgroundTransparency = if o.on then .1 else .25, BorderSizePixel = 0, RichText = true, Font = Enum.Font.GothamBold,
		TextSize = (o.size or 16) * s, TextColor3 = if o.off then DIM else WHITE, TextTransparency = if o.off then .4 else 0,
		Text = label .. (if sub then string.format('\n<font size="%d" color="%s">%s</font>', math.floor(11 * s), o.tone or hex(RGB(190, 200, 220)), sub) else ""), Parent = parent})
	mk("Frame", {Size = UDim2.new(0, 3 * s, 1, 0), BackgroundColor3 = o.color or CY, BackgroundTransparency = if o.off then .6 else 0, BorderSizePixel = 0, Parent = b})
	if not o.off then b.Activated:Connect(function() Ui.press(name, value) end) end
	return b
end
-- buttons at the bottom that never scroll away: {{name, value, label, options, sub}}
local FOOT = 52
local function footer(items, mid)
	local s = Ui.s
	foot.Visible = true
	mk("UIPadding", {PaddingLeft = UDim.new(0, 28 * s), PaddingRight = UDim.new(0, 20 * s), PaddingTop = UDim.new(0, 5 * s), PaddingBottom = UDim.new(0, 7 * s), Parent = foot})
	list(ROW, 6 * s, {VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = if mid then MID else Enum.HorizontalAlignment.Left}).Parent = foot
	for i, q in items do
		local o = q[4] or {}
		o.order, o.h = i, 40
		button(foot, q[1], q[2], q[3], q[5], o)
	end
	page.Size -= UDim2.fromOffset(0, FOOT * s)
end
local function row(order, h, gap, wrap)
	local s = Ui.s
	local f = mk("Frame", {LayoutOrder = order, Size = UDim2.new(1, 0, 0, h * s), BackgroundTransparency = 1, Parent = page})
	if wrap then
		f.AutomaticSize = Enum.AutomaticSize.Y
		mk("UIGridLayout", {CellSize = wrap, CellPadding = UDim2.fromOffset(6 * s, 6 * s), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f})
	else
		list(ROW, gap * s, {VerticalAlignment = Enum.VerticalAlignment.Center}).Parent = f
	end
	return f
end
local function label(order, t, size, col, h)
	return text({LayoutOrder = order, Size = UDim2.new(1, 0, 0, (h or size * 1.4) * Ui.s), TextSize = size * Ui.s, Text = t, TextColor3 = col or WHITE, TextWrapped = true, Parent = page})
end

function Ui.draw(screen, st)                    -- st: everything the menus show
	local had = GuiService.SelectedObject and GuiService.SelectedObject.Name
	local keep = page.CanvasPosition
	page:ClearAllChildren()
	foot:ClearAllChildren()
	foot.Visible = false
	Extras.reset()
	Ui.sum = nil
	-- a page with a live preview leaves room for it: beside the page, or above it on an upright phone
	local split = Extras.split(screen)
	local half = screen == "char" or screen == "podium"      -- the character stands beside the page, or above it
	split = split or half
	page.Size = if not split then UDim2.fromScale(1, 1) elseif Ui.wide then UDim2.fromScale(.56, 1) else UDim2.fromScale(1, .62)
	page.Position = if split and not Ui.wide then UDim2.fromScale(0, .38) else UDim2.new()
	foot.Size, foot.Position = UDim2.new(page.Size.X.Scale, 0, 0, FOOT * Ui.s), UDim2.fromScale(0, 1)
	H.shade.Size = if split and Ui.wide then UDim2.new(.56, 200, 1, 200) else UDim2.new(1, 400, 1, 200)
	H.shade.Position = if split and Ui.wide then UDim2.fromOffset(-200, -100) elseif split then UDim2.new(0, -200, .38, 0) else UDim2.fromOffset(-200, -100)
	menu.Enabled = screen ~= "play"
	hud.Enabled = screen == "play"
	Ui.again = nil
	if screen == "play" then GuiService.SelectedObject = nil return end
	Ui.again = function() Ui.draw(screen, st) end
	local s, save, mid = Ui.s, st.save, screen == "pause" or screen == "results" or screen == "vote" or screen == "tagpause" or screen == "bot" or screen == "askreset"
	H.shade.BackgroundTransparency = if screen == "menu" or screen == "custom" then .75 elseif screen == "results" and st.result.show then .8 elseif split then .12 elseif screen == "vote" then .4 else .3
	mk("UIPadding", {PaddingLeft = UDim.new(0, 28 * s), PaddingRight = UDim.new(0, 20 * s), PaddingTop = UDim.new(0, 12 * s), PaddingBottom = UDim.new(0, 20 * s), Parent = page})
	list(COL, 6 * s, {HorizontalAlignment = if mid then MID else Enum.HorizontalAlignment.Left,
		VerticalAlignment = if screen == "menu" or mid then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top}).Parent = page
	local function backRow() footer({{"back", nil, "BACK", {w = 130, color = PK}}}) end
	local function head(t, sub)
		local a = label(1, t, 34, WHITE, 42)
		local b = if sub then label(2, sub, 15, RGB(200, 210, 230), 22) else nil
		if mid then a.TextXAlignment = CENTER if b then b.TextXAlignment = CENTER end end
	end
	local draw = TagUi.screens[screen] or Extras.screens[screen]
	if draw then
		draw({s = s, foot = footer, vote = Extras.vote, mk = mk, text = text, button = button, row = row, label = label, wide = Ui.wide, split = split, mid = function(o, list)
			local f = row(o, 42, 8)
			f:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = MID
			for i, q in list do button(f, q[1], q[2], q[3], nil, {w = 150, h = 40, order = i, color = q[4]}) end
		end}, page, st)
	elseif screen == "menu" then
		local won, c = 0, {0, 0, 0, 0}
		for _ in save.done do won += 1 end
		for n, t in save.best do
			local m = Ui.medal(st.index.levels[tonumber(n)].times, t)
			if m < 5 then c[m] += 1 end
		end
		label(1, "SKYBREAK", 56, WHITE, 60)
		label(2, "Run. Flip. Fall upwards.", 16, CY, 24)
		local next = math.min(100, save.unlocked)
		local lv = st.index.levels[next]
		button(page, "quick", nil, "PARKOUR TAG", "quick play: find a match", {order = 2, h = 52, on = true, color = RGB(190, 40, 110)})
		button(page, "continue", nil, "PLAY LEVELS", "continue with level " .. next .. ": " .. lv.name, {order = 3, h = 50, on = true, color = RGB(30, 140, 165)})
		button(page, "levels", nil, "LEVEL SELECT", won .. " of 100 finished", {order = 4, h = 46})
		local ch = st.shop.char
		local free = ch.level - LevelConfig.spent(ch.stats)
		button(page, "char", nil, "CHARACTER", "level " .. ch.level .. (if free > 0 then '   <font color="#ff5050">● ' .. free .. " to spend</font>" else ""), {order = 4, h = 46, color = RGB(77, 255, 154)})
		local pair = row(5, 48, 6)
		pair.Size = UDim2.fromOffset(300 * s, 48 * s)
		button(pair, "custom", nil, "RUNNER", #save.gems .. " shards", {w = 147, h = 46, order = 1})
		button(pair, "shop", nil, "SHOP", "💰 " .. st.shop.coins, {w = 147, h = 46, order = 2, color = ShopUi.GOLD})
		if Extras.SEASON then button(page, "season", nil, "SEASON " .. st.shop.season.id .. ": " .. Extras.SEASON.name, if Extras.running(st.shop) then "limited time" else "over", {order = 6, h = 44, color = RGB(255, 90, 200)}) end
		local two = row(7, 36, 6)
		two.Size = UDim2.fromOffset(300 * s, 36 * s)
		button(two, "settings", nil, "SETTINGS", nil, {w = 147, h = 34, order = 1, size = 14})
		button(two, "controls", nil, "CONTROLS", nil, {w = 147, h = 34, order = 2, size = 14})
		button(page, "resume", nil, "BACK TO THE LOBBY", nil, {order = 7, h = 34, color = PK})
		local t = {}
		for i, q in MED do t[i] = string.format('<font color="%s">● %d</font>', hex(q[2]), c[i]) end
		label(8, table.concat(t, "    "), 15)
		if st.shop.why then label(9, ShopUi.trouble(st.shop), 12, RGB(255, 170, 120), 34) end
	elseif screen == "pause" then
		head("PAUSED", st.n .. "  " .. st.name)
		for i, q in {{"resume", "RESUME"}, {"checkpoint", "RESTART AT CHECKPOINT"}, {"retry", "RESTART LEVEL"}, {"shop", "SHOP"}, {"settings", "SETTINGS"}, {"levels", "LEVEL SELECT"}, {"menu", "RETURN TO LOBBY"}} do
			button(page, q[1], nil, q[2], nil, {order = 2 + i, h = 38, color = if i == 7 then PK elseif i == 4 then ShopUi.GOLD else CY})
		end
	elseif screen == "levels" then
		head("LEVEL SELECT")
		button(row(2, 42, 0), "continue", nil, "CONTINUE", "level " .. math.min(100, save.unlocked) .. ": " .. st.index.levels[math.min(100, save.unlocked)].name, {w = UDim2.new(1, 0, 1, 0), on = true, color = RGB(30, 140, 165)})
		local tabs = row(3, 36, 5)
		for i = 1, 10 do button(tabs, "world", i, tostring(i), nil, {w = UDim2.new(.1, -5 * s, 1, 0), on = i == st.page, order = i}) end
		local W = st.index.worlds[st.page]
		label(4, W[1], 22)
		label(5, Ui.hint(st.page), 14, CY, if Ui.wide then 20 else 38)
		local n = if Ui.wide then 5 else 2
		local grid = row(6, 0, 6, UDim2.new(1 / n, -6 * s, 0, 66 * s))
		for i = 1, 10 do
			local l = st.index.levels[(st.page - 1) * 10 + i]
			local ok, t = save.settings.all or l.n <= save.unlocked, save.best[tostring(l.n)]
			local m = if t then Ui.medal(l.times, t) else 5
			local sub = (if t then Ui.clock(t) elseif save.done[tostring(l.n)] then "finished" elseif save.skipped[tostring(l.n)] then "skipped" elseif ok then "gold " .. Ui.clock(l.times[2]) else "locked") .. (if table.find(save.gems, l.n) then "  ◆" else "")
			button(grid, "level", l.n, l.n .. "  " .. l.name, sub, {order = i, off = not ok, size = 13, color = if i == 10 then PK else CY, tone = if m < 5 then hex(MED[m][2]) else nil}).TextWrapped = true
		end
		backRow(7)
	elseif screen == "settings" then
		head("SETTINGS")
		local set, pc, on = save.settings, function(v) return math.round(v * 100) .. "%" end, function(v) return if v then "ON" else "OFF" end
		local k = 2
		local function line(t)
			k += 1
			local f = row(k, 34, 6)
			text({Size = UDim2.new(.42, 0, 1, 0), TextSize = 14 * s, Text = t, TextWrapped = true, Parent = f})
			return f
		end
		local function step(id, t, fmt)
			local f = line(t)
			button(f, "dec", id, "−", nil, {w = 46, h = 32, order = 1})
			text({LayoutOrder = 2, Size = UDim2.fromOffset(70 * s, 32 * s), TextSize = 15 * s, Text = fmt(set[id]), TextXAlignment = CENTER, Parent = f})
			button(f, "inc", id, "+", nil, {w = 46, h = 32, order = 3})
		end
		local function flip(id, t, v) button(line(t), "tog", id, v, nil, {w = 174, h = 32, order = 1}) end
		step("mouse", "Look sensitivity", function(v) return string.format("%.1fx", v) end)
		step("shake", "Camera shake", pc)
		step("tilt", "Camera tilt", pc)
		step("fov", "Field of view", pc)
		step("sfx", "Effects volume", pc)
		step("music", "Music volume", pc)
		step("big", "Touch button size", pc)
		flip("assist", "Camera follows you (touch, controller)", on(set.assist))
		flip("invert", "Invert look up/down", on(set.invert))
		flip("ghost", "Ghost of best run", on(set.ghost))
		flip("quality", "Graphics and scenery", ({"LIGHT", "MEDIUM", "FULL"})[set.quality + 1])
		flip("effects", "Your own effects and dust", ({"LOW", "FULL"})[set.effects + 1])
		flip("stats", "Character stats in Levels 1 to 100", on(set.stats))
		flip("others", "Other runners' effects", ({"OFF", "REDUCED", "FULL"})[set.others + 1])
		flip("all", "Unlock every level", on(set.all))
		backRow(50)
	elseif screen == "custom" then
		head("RUNNER", "Hidden shards unlock colours: " .. #save.gems .. " of 100 found")
		button(page, "tog", "avatar", if save.settings.avatar then "RUNNING AS: YOUR AVATAR" else "RUNNING AS: NOVA", "tap to change", {order = 3, h = 46, on = true, color = RGB(30, 140, 165)})
		for i, q in {{"jacket", "NOVA'S JACKET", Poses.JACKETS, Poses.JACKET_NEED}, {"trail", "TRAIL", Poses.TRAILS, Poses.TRAIL_NEED}} do
			label(i * 2 + 2, q[2], 14)
			local grid = row(i * 2 + 3, 0, 6, UDim2.fromOffset(104 * s, 46 * s))
			for j, c in q[3] do
				local ok = #save.gems >= q[4][j]
				button(grid, q[1], j, if ok then c[1] else q[4][j] .. " shards", if save[q[1]] == j then "equipped" else nil, {order = j, off = not ok, size = 13, on = save[q[1]] == j,
					color = if c[2] then Build.color(c[2]) else PK})
			end
		end
		backRow(9)
	elseif screen == "controls" then
		head("CONTROLS")
		local T, P, L = Input.device == "touch", Input.device == "pad", Input.label
		local R = {{if T then "LEFT THUMB" elseif P then "LEFT STICK" else "W A S D", if T or P then "Move. Push all the way to sprint" else "Move"},
			{if T then "DRAG RIGHT SIDE" elseif P then "RIGHT STICK" else "MOUSE", "Look"}}
		if not T and not P then table.insert(R, {"SHIFT", "Sprint"}) end
		for _, q in {{"jump", "Jump, double jump, jump off walls and rails"}, {"slide", "Slide on the ground, slam in the air (level 61)"}, {"dash", "Air dash (level 31), through glowing walls (level 91)"},
			{"grapple", "Hold to grapple, let go to launch (level 41)"}, {"slow", "Slow time (level 81). In tag: lunge or juke"}, {"trick", if T then "Trick in the air. Each tap is a different one" else "Front flip, backflip, spin, corkscrew in the air"},
			{"restart", "Restart at checkpoint"}, {"pause", "Pause"}} do
			table.insert(R, {L(q[1]), q[2]})
		end
		for i, q in R do
			local f = row(i + 2, if Ui.wide then 24 else 34, 10)
			text({LayoutOrder = 1, Size = UDim2.new(.3, 0, 1, 0), TextSize = 14 * s, TextColor3 = CY, Text = q[1], Parent = f})
			text({LayoutOrder = 2, Size = UDim2.new(.68, 0, 1, 0), TextSize = 14 * s, Text = q[2], TextWrapped = true, Font = Enum.Font.GothamMedium, Parent = f})
		end
		label(40, "Vaults, wall runs, climbing and monkey bars grab on by themselves; " .. L("jump") .. " leaps on, " .. L("slide") .. " lets go. Finish a trick before you land.", 13, DIM, 40)
		backRow(41)
	elseif screen == "shop" then
		ShopUi.draw({s = s, mk = mk, text = text, button = button, row = row, label = label, foot = footer, tag = Extras.tab}, page, st.shop, Ui.wide and not split)
	elseif screen == "results" then
		local r = st.result
		head("LEVEL COMPLETE", st.n .. "  " .. st.name)
		local function mline(o, t, size, col) label(o, t, size, col).TextXAlignment = CENTER end
		if r.medal < 5 then mline(3, MED[r.medal][1], 24, MED[r.medal][2]) end
		mline(4, Ui.clock(r.time), 38)
		mline(5, if r.assist then "helped by the shop: finished, but no best time" elseif r.isNew then (if r.old then string.format("%.2f NEW BEST", r.time - r.old) else "NEW BEST") elseif r.old then "best " .. Ui.clock(r.old) else "", 15, if r.isNew then RGB(77, 255, 128) else DIM)
		local t = {}
		for i, q in MED do t[i] = string.format('<font color="%s">● %s</font>', hex(q[2]), Ui.clock(st.times[i])) end
		mline(6, table.concat(t, "   "), 14)
		-- the score, one part after another, then the coins. Ui.count fills these in
		local cells = row(7, 48, 4)
		cells:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = MID
		local sum = {cells = {}}
		for i, q in {{"time", "TIME"}, {"tricks", "TRICKS"}, {"combo", "COMBO x" .. r.combo}, {"falls", if r.deaths == 1 then "1 FALL" else r.deaths .. " FALLS"}, {"shard", if r.gem then "SHARD ◆" else "SHARD ◇"}} do
			sum.cells[i] = {text({LayoutOrder = i, Size = if Ui.wide then UDim2.fromOffset(104 * s, 46 * s) else UDim2.new(.2, -4 * s, 1, 0), BackgroundColor3 = INK, BackgroundTransparency = .35, TextSize = 17 * s, TextXAlignment = CENTER, Parent = cells}), q[1], q[2]}
		end
		sum.total, sum.coins, sum.why = label(8, "", 26, WHITE, 32), label(9, "", 24, ShopUi.GOLD, 30), label(9, "", 12, DIM, 18)
		for _, l in {sum.total, sum.coins, sum.why} do l.TextXAlignment = CENTER end
		Ui.sum = sum
		Ui.count(r, 0)
		if r.points and r.points.xp then mline(9, "+" .. r.points.xp .. " XP" .. (if r.points.ups > 0 then "    LEVEL UP!  +" .. r.points.ups .. (if r.points.ups == 1 then " POINT" else " POINTS") else ""), 15, if r.points.ups > 0 then RGB(255, 217, 63) else DIM) end
		for _, t in r.points and r.points.quests or {} do mline(9, "⭐ QUEST DONE: " .. t, 13, RGB(255, 217, 63)) end
		if r.unlock ~= "" then mline(9, r.unlock, 15, CY) end
		local f = row(10, 44, 6)
		f:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = MID
		for i, q in {{"next", "NEXT LEVEL"}, {"retry", "RETRY"}, {"levels", "LEVELS"}, {"menu", "LOBBY"}} do
			if i > 1 or st.n < 100 then button(f, q[1], nil, q[2], nil, {w = if Ui.wide then 140 else UDim2.new(.25, -6 * s, 1, 0), h = 42, order = i, size = 14, on = i == 1, color = if i == 4 then PK else RGB(30, 140, 165)}) end
		end
	end
	if st.stay then task.defer(function() page.CanvasPosition = keep end) else page.CanvasPosition = Vector2.zero end
	Ui.focus(had)
end
local LAST = 0
-- r: the result. r.points comes from the server a moment after the finish
function Ui.count(r, dt, tick)
	local q = Ui.sum
	if not q then return end
	local p, s = r.points, Ui.s
	r.u = (r.u or 0) + (if p then dt else 0)
	if r.show then
		r.show -= dt
		H.shade.BackgroundTransparency = .8 - .5 * math.clamp(1 - r.show / 1.2, 0, 1)
		if r.show <= 0 then r.show = nil end
	end
	local small, total = math.floor(10 * s), 0
	for i, c in q.cells do
		local full = if p then p[c[2]] else 0
		local now = math.floor(full * math.clamp((r.u - (i - 1) * .32) / .4, 0, 1))
		total += now
		c[1].Text = string.format('%d\n<font size="%d" color="%s">%s</font>', now, small, hex(DIM), c[3])
	end
	if r.refused then q.total.Text, q.why.Text = "", "This run could not be checked, so it earned no coins." return end
	if not p then q.total.Text = "SCORE ..." return end
	local ranked = r.u > 2
	local R = FxConfig.RANKS[p.rank]
	q.total.Text = "SCORE " .. total .. (if ranked then string.format('   <font color="%s">RANK %s</font>', hex(({RGB(255, 217, 63), RGB(77, 255, 154), CY, WHITE})[p.rank]), R.name) else "")
	local u = math.clamp((r.u - 2.2) / .9, 0, 1)
	q.coins.Text = if r.u > 2.2 then "💰 +" .. math.floor(p.coins * u) else ""
	if u >= 1 then
		local w = {if p.first then "first finish x" .. FxConfig.FIRST else "replay x" .. FxConfig.REPLAY, "rank x" .. R.bonus}
		if p.found then w[#w + 1] = "shard +" .. FxConfig.SHARD end
		if p.double > 1 then w[#w + 1] = "2x coins" end
		q.why.Text = table.concat(w, "    ")
	end
	if tick and r.u < 3.1 and r.u - LAST > .09 or r.u < LAST then LAST = r.u if tick then tick(r.u) end end
end
function Ui.focus(name)                         -- controllers need something selected
	if Input.device ~= "pad" or not menu.Enabled then GuiService.SelectedObject = nil return end
	local first, best
	local all = page:GetDescendants()
	table.move(foot:GetDescendants(), 1, #foot:GetDescendants(), #all + 1, all)
	for _, b in all do
		if b:IsA("TextButton") and b.Selectable then
			if b.Name == name then GuiService.SelectedObject = b return end
			if not first or b.AbsolutePosition.Y < first.AbsolutePosition.Y then first = b end
			if b.Name:find("^level:") and not best then best = b end
		end
	end
	GuiService.SelectedObject = best or first
end

-- ------------------------------------------------------------------ heads-up display
local movesKey
function Ui.corner()
	local t = Input.device == "touch"
	TagUi.corner(t)
	local y = 58 / hudScale.Scale + 42                 -- just under the pause button, whatever the scale
	-- on a phone the thumbs need the bottom corners
	H.card.Position = UDim2.new(.5, 0, 0, if t then y + 24 else 78)
	H.speed.Position = if t then UDim2.new(1, -20, 0, y) else UDim2.new(1, -20, 1, -34)
	H.gauge.Parent.Position = if t then UDim2.new(1, -20, 0, y + 9) else UDim2.new(1, -20, 1, -24)
	H.mom.Parent.Position = if t then UDim2.new(1, -20, 0, y + 15) else UDim2.new(1, -20, 1, -16)
end
function Ui.device()
	movesKey = nil
	H.cardKey = nil
	local t = Input.device == "touch"
	Ui.corner()
	H.flow.Parent.Size = UDim2.fromOffset(if t then 180 else 280, 7)
end
local function set(o, k, v) if o[k] ~= v then o[k] = v end end
function Ui.hud(g, dt)
	local p, lv = g.p, g.lv
	local level = g.mode == "level"
	for _, k in {"time", "pace", "lvl", "cp"} do set(H[k], "Visible", level) end
	set(H.flow.Parent, "Visible", level)
	set(H.fs, "Visible", level)
	set(H.moves, "Visible", Input.device ~= "touch" and g.mode ~= "tag")
	set(ShopUi.H.side, "Visible", level)
	set(ShopUi.H.home, "Visible", level and Input.device ~= "pad")
	set(ShopUi.H.chips, "Visible", level)
	TagUi.hud(g, dt)
	set(H.time, "Text", Ui.clock(p.time))
	local m = Ui.medal(lv.times, p.time)
	set(H.pace, "Text", if m < 5 then "● " .. Ui.clock(lv.times[m]) else "")
	if m < 5 then H.pace.TextColor3 = MED[m][2] end
	if level then
	set(H.lvl, "Text", lv.n .. "  " .. lv.name)
	set(H.cp, "Text", string.format("CHECKPOINT %d/%d%s", p.cp, #lv.cps - 1, if p.gem or table.find(g.save.gems, lv.n) then '  <font color="#ffd93f">◆</font>' else "  ◇"))
	end
	local pace = p:pace()
	set(H.speed, "Text", string.format('%d<font size="14"> KM/H</font>', math.round(pace * 3.6)))
	H.gauge.Size, H.gauge.BackgroundColor3 = UDim2.fromScale(math.min(1, pace / 22.5), 1), if p.flow_t > 0 then PK else CY
	H.mom.Size = UDim2.fromScale(p.mom, 1)
	H.flow.Size = UDim2.fromScale(if p.flow_t > 0 then math.min(1, p.flow_t / 7) else p.flow, 1)
	set(H.fs, "Text", if p.flow_t > 0 then "FLOW STATE" else "")
	if p.flow_t > 0 then H.fs.TextColor3 = g:hue() end
	set(H.combo, "Text", if p.combo > 0 then string.format('<font size="34">x%d</font>\nCOMBO %d', p.combo, p.score) else "")
	H.combo.TextTransparency = 1 - math.clamp(p.combo_t, 0, 1)
	local t = {}
	for i = math.max(1, #g.pops - 3), #g.pops do t[#t + 1] = string.format('<font color="%s">%s</font>', hex(g.pops[i][2]), g.pops[i][1]) end
	set(H.pop, "Text", table.concat(t, "\n"))
	if g.toastT > 0 then set(H.toast, "Text", g.toast) H.toast.TextColor3 = g.toastC end
	H.toast.TextTransparency = 1 - math.clamp(g.toastT * 2, 0, 1)
	-- moves and what is ready
	local n, k = lv.n, Input.keys()
	local ready = {jump = p.djump > 0, slide = true, dash = p.dashes > 0, grapple = g.target ~= nil or p.state == "swing", slow = p.slow_cd <= 0}
	if Input.device == "touch" then
		for a in {dash = 1, grapple = 1, slow = if level then 1 else nil} do k[a].TextTransparency = if ready[a] then 0 else .6 end
		set(k.slide, "Text", if n >= 61 and p.state == "air" then "SLAM" else "SLIDE")
	else
		local list = {{"jump", "JUMP", 1}, {"slide", if n < 61 then "SLIDE" else "SLIDE / SLAM", 1}, {"dash", "DASH", 31}, {"grapple", "GRAPPLE", 41}, {"slow", "SLOW", if n > 100 then 9999 else 81}}
		if movesKey ~= n then
			movesKey = n
			for _, c in H.moves:GetChildren() do if c:IsA("TextLabel") then c:Destroy() end end
			for i, q in list do
				if n >= q[3] then
					text({Name = q[1], LayoutOrder = i, Size = UDim2.fromOffset(if i == 2 and n >= 61 then 96 else 72, 42), BackgroundColor3 = INK, BackgroundTransparency = .35, TextXAlignment = CENTER, TextSize = 14,
						Text = Input.label(q[1]) .. '\n<font size="10">' .. q[2] .. "</font>", Parent = H.moves})
				end
			end
		end
		for a, on in ready do
			local c = H.moves:FindFirstChild(a)
			if c then c.TextTransparency = if on then 0 else .6 end
		end
	end
	if level then ShopUi.hud(g, Input.device) end
	-- title card
	local a = if level and p.deaths == 0 and p.cp == 0 then math.clamp((7 - p.time) * 1.2, 0, 1) else 0
	H.card.Visible = a > 0
	H.card.GroupTransparency = 1 - a
	if a > 0 and not H.cardKey then
		H.cardKey = true
		H.c1.Text, H.c2.Text = lv.name:upper(), lv.gimmick
		H.c3.Text = (if lv.chase then '<font color="#ff6a5a">DO NOT STOP</font>  ' else "") .. (if (n - 1) % 10 < 3 then Ui.hint(lv.world + 1) else "")
		H.c3.Visible = H.c3.Text ~= ""
	end
	-- where the grapple would catch
	local show = false
	if g.target and p.state ~= "swing" then
		local q = lv.anchors[g.target + 1]
		local v, on = workspace.CurrentCamera:WorldToViewportPoint(Build.pos(Vector3.new(q[1], q[2], q[3])))
		if on then
			show = true
			H.hook.Position = UDim2.fromOffset(v.X, v.Y)
			set(H.hook, "Text", if Input.device == "touch" then "" else Input.label("grapple"))
		end
	end
	set(H.hook, "Visible", show)
end
function Ui.card() H.cardKey = nil end

local lineT = 0
function Ui.screen(g, k, tone, dt)               -- flash, danger tint and speed lines
	H.flash.BackgroundColor3, H.flash.BackgroundTransparency = g.flashC, 1 - g.flash * .5
	local p = g.p
	local danger = if g.lv.chase and g.gap < 26 then .30 * (1 - math.max(0, g.gap) / 26) * (.7 + .3 * math.sin(g.t * 11)) else 0
	local slow = if p.slow_t > 0 then .22 * math.min(1, p.slow_t * 2) else 0
	if g.screen ~= "play" then danger, slow, k = 0, 0, 0 H.hook.Visible = false end
	H.tint.BackgroundColor3, H.tint.BackgroundTransparency = if danger > slow then RGB(255, 50, 20) else RGB(42, 140, 255), 1 - math.max(danger, slow)
	lineT -= dt
	if lineT > 0 then return end
	lineT = .04
	local v = workspace.CurrentCamera.ViewportSize
	local n = math.floor(#lines * math.clamp(k, 0, 1))
	for i, f in lines do
		f.Visible = i <= n
		if i <= n then
			local a, r = math.random() * math.pi * 2, .72 + math.random() * .3
			local len = v.X * (.08 + .12 * math.random())
			f.Size, f.Rotation = UDim2.fromOffset(len, 1 + math.random() * 2), math.deg(math.atan2(math.sin(a) * v.Y, math.cos(a) * v.X))
			f.Position = UDim2.fromScale(.5 + math.cos(a) * r * .6, .5 + math.sin(a) * r * .6)
			f.BackgroundColor3, f.BackgroundTransparency = tone, .45 + .4 * math.random()
		end
	end
end
return Ui
