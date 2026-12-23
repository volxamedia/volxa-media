--!nocheck
-- Keyboard and mouse, gamepad and touch, merged into one state. The last device used decides the labels.
local UIS, Run = game:GetService("UserInputService"), game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local K = Enum.KeyCode
local Input = {device = "keys", held = {}, edge = {}, stick = Vector2.zero, look = Vector2.zero, idle = 9, playing = false, big = 1}

local NAMES = {
	keys = {jump = "SPACE", slide = "C", dash = "Q", grapple = "E", slow = "F", trick = "1 2 3 4", quick = "T", char = "K", levels = "L", cont = "Y", season = "J", emote = "G", skip = "N", restart = "R", pause = "P"},
	pad = {jump = K.ButtonA, slide = K.ButtonB, dash = K.ButtonX, grapple = K.ButtonR2, slow = K.ButtonL1, skip = "D-PAD ↓", trick = "D-PAD", restart = K.ButtonR3, pause = K.ButtonSelect},
	touch = {jump = "JUMP", slide = "SLIDE", dash = "DASH", grapple = "HOOK", slow = "SLOW", trick = "TRICK", restart = "↺", pause = "II"},
}
local NICE = {ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonR2 = "RT", ButtonL1 = "LB", ButtonR3 = "RS CLICK", ButtonSelect = "VIEW",
	ButtonCross = "✕", ButtonCircle = "○", ButtonSquare = "□", ButtonTouchpad = "TOUCHPAD", ButtonShare = "SHARE"}
function Input.label(a)
	local n = NAMES[Input.device][a]
	if typeof(n) ~= "EnumItem" then return n end
	local ok, s = pcall(function() return UIS:GetStringForKeyCode(n) end)
	s = if ok and s ~= "" then s else n.Name
	return NICE[s] or s
end

local KEYS = {
	[K.Space] = "jump", [K.C] = "slide", [K.LeftControl] = "slide", [K.RightControl] = "slide", [K.Q] = "dash", [K.E] = "grapple", [K.F] = "slow",
	[K.R] = "restart", [K.P] = "pause", [K.N] = "skip", [K.B] = "boost", [K.M] = "shop", [K.V] = "flag", [K.T] = "quick", [K.K] = "char", [K.L] = "levels", [K.Y] = "cont", [K.J] = "season", [K.G] = "emote", [K.ButtonL3] = "shop", [K.One] = "trick1", [K.Two] = "trick2", [K.Three] = "trick3", [K.Four] = "trick4",
	[K.ButtonA] = "jump", [K.ButtonB] = "slide", [K.ButtonX] = "dash", [K.ButtonY] = "grapple", [K.ButtonR2] = "grapple", [K.ButtonL1] = "slow",
	[K.ButtonR1] = "dash", [K.ButtonL2] = "slide", [K.ButtonR3] = "restart", [K.ButtonSelect] = "pause",
	[K.DPadUp] = "trick1", [K.DPadDown] = "trick2", [K.DPadLeft] = "trick3", [K.DPadRight] = "trick4",
}
local down = {}                                 -- action -> how many keys hold it
local function press(a) down[a] = (down[a] or 0) + 1 Input.edge[a] = true Input.held[a] = true end
local function release(a) down[a] = math.max(0, (down[a] or 0) - 1) if down[a] == 0 then Input.held[a] = nil end end

function Input.use(d)
	if Input.device ~= d then
		Input.device = d
		if Input.changed then Input.changed() end
	end
end
function Input.clear()
	table.clear(Input.held)
	table.clear(Input.edge)
	table.clear(down)
	Input.stick, Input.look = Vector2.zero, Vector2.zero
	Input.dropTouches()
end

local lookPad = Vector2.zero
local function deadzone(v)
	local m = v.Magnitude
	return if m < .16 then Vector2.zero else v.Unit * math.min(1, (m - .16) / .8)
end

-- ------------------------------------------------------------------ touch controls
local layer, stickRing, stickDot, keys = nil, nil, nil, {}
local touches = {}
local trickN = 0
local LAYOUT = {      -- distance from the bottom right corner in button widths, colour
	jump = {.15, .15, Color3.fromRGB(89, 242, 255)}, slide = {1.35, 0, Color3.fromRGB(255, 207, 64)}, dash = {0, 1.4, Color3.fromRGB(255, 77, 154)},
	trick = {1.2, 1.15, Color3.new(1, 1, 1)}, grapple = {2.5, .35, Color3.fromRGB(77, 255, 160)}, slow = {2.35, 1.5, Color3.fromRGB(111, 141, 255)},
}
local function round(size, parent, color)
	local f = Instance.new("TextLabel")
	f.Size, f.BackgroundColor3, f.BackgroundTransparency = UDim2.fromOffset(size, size), Color3.fromRGB(10, 12, 24), .45
	f.TextColor3, f.Font, f.TextSize, f.Text = Color3.new(1, 1, 1), Enum.Font.GothamBold, 13, ""
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(1, 0), f
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.ApplyStrokeMode, s.Parent = color, 2, Enum.ApplyStrokeMode.Border, f
	f.Parent = parent
	return f
end
function Input.build(gui)
	layer = Instance.new("Frame")
	layer.Name, layer.Size, layer.BackgroundTransparency, layer.Visible = "Touch", UDim2.fromScale(1, 1), 1, false
	layer.Parent = gui
	for a, q in LAYOUT do
		keys[a] = round(70, layer, q[3])
		keys[a].Name, keys[a].Text = a, NAMES.touch[a]
	end
	for i, a in {"pause", "restart"} do
		local f = round(46, layer, Color3.fromRGB(120, 130, 150))
		f.Name, f.Text, f.TextSize = a, NAMES.touch[a], 18
		f.AnchorPoint, f.Position = Vector2.new(1, 0), UDim2.new(1, -8 - (i - 1) * 56, 0, 8)
		keys[a] = f
	end
	stickRing = round(120, layer, Color3.new(1, 1, 1))
	stickRing.AnchorPoint, stickRing.Visible, stickRing.BackgroundTransparency = Vector2.new(.5, .5), false, .8
	stickDot = round(52, stickRing, Color3.new(1, 1, 1))
	stickDot.AnchorPoint, stickDot.Position, stickDot.BackgroundTransparency, stickDot.BackgroundColor3 = Vector2.new(.5, .5), UDim2.fromScale(.5, .5), .3, Color3.new(1, 1, 1)
	Input.arrange(1)
end
function Input.arrange(n)                       -- n: level number, hides moves not learned yet
	local view = workspace.CurrentCamera.ViewportSize
	local s = math.clamp(math.min(view.X, view.Y) * .19, 54, 92) * Input.big
	for a, q in LAYOUT do
		local f = keys[a]
		f.Size, f.AnchorPoint = UDim2.fromOffset(s * .96, s * .96), Vector2.new(1, 1)
		f.Position, f.TextSize = UDim2.new(1, -14 - q[1] * s, 1, -14 - q[2] * s), math.floor(s * .2)
	end
	keys.dash.Visible, keys.grapple.Visible, keys.slow.Visible = n >= 31, n >= 41, n >= 81 and (n <= 100 or Input.act == true)      -- in tag the last one is the lunge or juke
	keys.slow.Text = NAMES.touch.slow
	keys.restart.Visible = not Input.act
end
function Input.keys() return keys end
function Input.show(on)
	if layer then layer.Visible = on and Input.device == "touch" end
end
function Input.dropTouches()
	table.clear(touches)
	if stickRing then stickRing.Visible = false end
	for _, f in keys do f.BackgroundTransparency = .45 end
end
local function hit(x, y)
	local best, gap = nil, 1.25                   -- a little forgiving around the edge
	for a, f in keys do
		if f.Visible then
			local r = f.AbsoluteSize.X / 2
			local c = f.AbsolutePosition + f.AbsoluteSize / 2
			local d = (Vector2.new(x, y) - c).Magnitude / r
			if d < gap then best, gap = a, d end
		end
	end
	return best
end

function Input.connect()
	GuiService.AutoSelectGuiEnabled = false
	if UIS.TouchEnabled and not UIS.MouseEnabled then Input.device = "touch" end
	if UIS.GamepadEnabled and not UIS.KeyboardEnabled and not UIS.TouchEnabled then Input.device = "pad" end
	UIS.InputBegan:Connect(function(i, busy)
		local t = i.UserInputType
		if t == Enum.UserInputType.Touch then
			Input.use("touch")
			if busy or not Input.playing then return end
			local p = i.Position
			local a = hit(p.X, p.Y)
			local q = {x = p.X, y = p.Y, a = a}
			if a then
				if a == "trick" then
					trickN = trickN % 4 + 1
					Input.edge["trick" .. trickN] = true
				else
					press(a)
				end
				keys[a].BackgroundTransparency = 0
			elseif p.X < workspace.CurrentCamera.ViewportSize.X * .45 then
				for _, o in touches do if o.stick then return end end
				q.stick, stickRing.Visible = true, true
				stickRing.Position = UDim2.fromOffset(p.X - layer.AbsolutePosition.X, p.Y - layer.AbsolutePosition.Y)
				stickDot.Position = UDim2.fromScale(.5, .5)
			end
			touches[i] = q
			return
		end
		if t.Name:find("Gamepad") then Input.use("pad") elseif t == Enum.UserInputType.Keyboard or t.Name:find("MouseButton") then Input.use("keys") end
		if UIS:GetFocusedTextBox() then return end
		if not Input.playing then
			if Input.menuKey then Input.menuKey(i.KeyCode) end
			return
		end
		if t == Enum.UserInputType.MouseButton2 then press("slide") return end
		if t == Enum.UserInputType.MouseButton1 and Input.act and not busy then press("slow") return end      -- tag: lunge or juke
		if busy and t == Enum.UserInputType.Keyboard and i.KeyCode ~= K.Space then return end
		local a = KEYS[i.KeyCode]
		if a then press(a) end
	end)
	UIS.InputChanged:Connect(function(i)
		if i.KeyCode == K.Thumbstick1 or i.KeyCode == K.Thumbstick2 then
			local v = deadzone(Vector2.new(i.Position.X, i.Position.Y))
			if v.Magnitude > 0 then Input.use("pad") end
			if i.KeyCode == K.Thumbstick2 then lookPad = v elseif Input.device == "pad" then Input.stick = v end
			return
		end
		local q = touches[i]
		if not q then return end
		local x, y = i.Position.X, i.Position.Y
		if q.stick then
			local R = 50
			local v = Vector2.new(x - q.x, y - q.y)
			if v.Magnitude > R * 1.5 then              -- the stick follows a thumb that wanders off
				local d = v.Unit * (v.Magnitude - R * 1.5)
				q.x += d.X
				q.y += d.Y
				stickRing.Position = UDim2.fromOffset(q.x - layer.AbsolutePosition.X, q.y - layer.AbsolutePosition.Y)
				v -= d
			end
			if v.Magnitude > R then v = v.Unit * R end
			Input.stick = Vector2.new(v.X, -v.Y) / R
			stickDot.Position = UDim2.new(.5, v.X, .5, v.Y)
		else
			local k = 900 / math.clamp(workspace.CurrentCamera.ViewportSize.X, 500, 1100) * 2.1
			Input.look += Vector2.new(x - q.x, y - q.y) * k
			if math.abs(x - q.x) > 1 then Input.idle = 0 end
			q.x, q.y = x, y
		end
	end)
	UIS.InputEnded:Connect(function(i)
		local q = touches[i]
		if q then
			touches[i] = nil
			if q.stick then Input.stick, stickRing.Visible = Vector2.zero, false end
			if q.a then
				if q.a ~= "trick" then release(q.a) end
				keys[q.a].BackgroundTransparency = .45
			end
			return
		end
		if i.KeyCode == K.Thumbstick1 then Input.stick = Vector2.zero elseif i.KeyCode == K.Thumbstick2 then lookPad = Vector2.zero end
		if i.UserInputType == Enum.UserInputType.MouseButton2 then release("slide") return end
		if i.UserInputType == Enum.UserInputType.MouseButton1 then release("slow") return end
		local a = KEYS[i.KeyCode]
		if a then release(a) end
	end)
	UIS.WindowFocusReleased:Connect(Input.clear)
	UIS.TextBoxFocused:Connect(Input.clear)
	UIS.GamepadDisconnected:Connect(function() if Input.device == "pad" and Input.playing and Input.lost then Input.lost() end end)
end

function Input.poll(dt)
	Input.idle += dt
	local lock = Input.playing and Input.device == "keys" and not GuiService.MenuIsOpen and not UIS:GetFocusedTextBox()
	UIS.MouseBehavior = if lock then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = Input.device ~= "touch" and not Input.playing
	if lock then
		local d = UIS:GetMouseDelta()
		if d.Magnitude > 0 then Input.look, Input.idle = Input.look + d, 0 end
	elseif Input.playing and lookPad.Magnitude > 0 then
		Input.idle = 0
		Input.look += Vector2.new(lookPad.X * math.abs(lookPad.X), -lookPad.Y * math.abs(lookPad.Y) * .7) * 1250 * dt
	end
end

-- camera-relative stick -> the same input record the other versions use
function Input.fill(i, yaw, g)
	local typing = UIS:GetFocusedTextBox() ~= nil
	local function d(a, b) return if not typing and (UIS:IsKeyDown(a) or UIS:IsKeyDown(b)) then 1 else 0 end
	local f, r = d(K.W, K.Up) - d(K.S, K.Down), d(K.D, K.Right) - d(K.A, K.Left)
	local run = not typing and (UIS:IsKeyDown(K.LeftShift) or UIS:IsKeyDown(K.RightShift))
	if f == 0 and r == 0 then
		r, f = Input.stick.X, Input.stick.Y
		run = Input.stick.Magnitude > .72
	end
	r *= g
	local c, s = math.cos(yaw), math.sin(yaw)
	local x, y = c * f + s * r, s * f - c * r
	local n = math.sqrt(x * x + y * y)
	local E, H = Input.edge, Input.held
	i.wx, i.wy = if n > .05 then x / n else 0, if n > .05 then y / n else 0
	i.sprint, i.jump, i.held, i.slide, i.slide_held = run, E.jump or false, H.jump or false, E.slide or false, H.slide or false
	i.dash, i.grap, i.slow, i.trick, i.ax, i.ay = E.dash or false, H.grapple or false, E.slow or false, 0, c, s
	for k = 1, 4 do if E["trick" .. k] then i.trick = k end end
	if n <= .05 and i.dash then i.wx, i.wy = c, s end
	table.clear(E)
end

local Haptic = game:GetService("HapticService")
local buzz = 0
function Input.rumble(a, ms)
	if Input.device ~= "pad" then return end
	buzz += 1
	local my = buzz
	pcall(function()
		Haptic:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, a)
		task.delay(ms / 1000, function() if buzz == my then Haptic:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0) end end)
	end)
end

return Input
