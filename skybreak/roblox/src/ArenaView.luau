--!nocheck
-- Draws the lobby and the tag maps, moves what moves, and takes everything away again. It answers to the same calls as
-- a level's view, so the rest of the game does not need to know the difference.
local Lighting, RS = game:GetService("Lighting"), game:GetService("ReplicatedStorage")
local Build, Art, Sim, Arena, Parts = require(script.Parent.Build), require(script.Parent.Art), require(script.Parent.Sim), require(script.Parent.Arena), require(script.Parent.Parts)
local Runner, Avatar, Poses = require(script.Parent.Runner), require(script.Parent.Avatar), require(script.Parent.Poses)
local Trove = require(script.Parent.Lib.Trove)
local V, CF, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local N = Enum.Material.Neon
local Flair = require(script.Parent.Flair)
local AV = {}
AV.__index = AV

local function rel(b, dx, dy, dz) return {b.x + dx * b.c - dy * b.s, b.y + dx * b.s + dy * b.c, b.z + dz} end
local DARK = {["vault"] = true, ["bar"] = true}
-- one box of the map, in the kit's own look
local function draw(p, b, rich)
	local r = b.role
	if r == "pad" or r == "ceil" or r == "log" then
		local l = b.look or {"body", "top", "trim"}
		p:box({b.x, b.y, b.z}, {b.hx, b.hy, b.hz}, l[1], b.yaw, if l[2] ~= l[1] then l[2] else nil)
		if b.floor or b.roof or b.lava or r == "log" then return end
		-- a lit edge along the top, so every ledge can be read at a glance
		if b.hx > .7 and b.hy > .3 and l[3] ~= l[1] then
			for s = -1, 1, 2 do
				p:box(rel(b, 0, s * (b.hy + .01), b.hz - .07), {b.hx, .03, .05}, l[3], b.yaw)
				p:box(rel(b, s * (b.hx + .01), 0, b.hz - .07), {.03, b.hy, .05}, l[3], b.yaw)
			end
		end
		-- panels on the sides of tall blocks
		if rich > .5 and b.hz > .9 and b.hx > .7 and b.hy > .7 then
			for s = -1, 1, 2 do
				p:box(rel(b, 0, s * (b.hy + .015), -.1), {b.hx * .72, .02, b.hz * .6}, "dark", b.yaw)
				p:box(rel(b, s * (b.hx + .015), 0, -.1), {.02, b.hy * .72, b.hz * .6}, "dark", b.yaw)
			end
		end
	elseif r == "ramp" then
		p:box({b.x, b.y, b.z}, {b.hx, b.hy, b.hz}, if b.ice then "ice" else "body", b.yaw, nil, b.sl)
		for k = -2, 2 do local u = k * b.hx / 2.7 p:box(rel(b, u, 0, b.hz + .02 + b.sl * u), {.09, b.hy * .8, .02}, if b.ice then "trim" else "accent", b.yaw) end
		for s = -1, 1, 2 do p:box({b.x - s * b.s * b.hy, b.y + s * b.c * b.hy, b.z + .06}, {b.hx, .05, b.hz + .05}, "trim", b.yaw, nil, b.sl) end
	elseif r == "wall" and b.edge then
		return
	else Art.draw_static(p, b, "") end
end

-- a glowing sign, or a screen whose words change (key). face: it turns to the reader
local function board(self, s)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Locked = true, false, false, false, false, true
	part.Size = V(s.w, s.h, .08) * Build.K
	part.Color, part.Material = RGB(14, 16, 30), Enum.Material.SmoothPlastic
	local c, n = math.cos(s.yaw), math.sin(s.yaw)
	local at = Build.pos(V(s.x, s.y, s.z))
	part.CFrame = CFrame.lookAt(at, at + Build.dir(V(c, n, 0)))
	part.Transparency = if s.face then 1 else .08
	local g
	if s.face then
		g = Instance.new("BillboardGui")
		g.Size, g.MaxDistance, g.LightInfluence = UDim2.fromScale(s.w * Build.K, s.h * Build.K), 230, 0
	else
		g = Instance.new("SurfaceGui")
		g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, math.clamp(900 / (s.w * Build.K), 16, 50), 0
	end
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = UDim2.fromScale(1, 1), RGB(12, 14, 28), if s.face then .35 else .2, 0
	local e = Instance.new("UIStroke")
	e.Color, e.Thickness, e.Parent = s.color, if s.big then 10 else 4, f
	local t = Instance.new("TextLabel")
	t.Size, t.Position, t.BackgroundTransparency = UDim2.fromScale(.94, .88), UDim2.fromScale(.03, .06), 1
	t.Font, t.TextColor3, t.TextScaled, t.RichText, t.Text = Enum.Font.GothamBlack, s.color, true, true, s.text
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize, lim.Parent = if s.big then 220 else 90, t
	t.Parent, f.Parent, g.Parent, part.Parent = f, g, part, self.folder
	if s.key then self.boards[s.key] = t end
	if s.post then self.static:cyl({s.x, s.y, s.z / 2 - .2}, .07, s.z / 2 - .2, "dark", 6) end
end

function AV.build(m, o)                          -- o: rich 0..1, clock()
	Build.arena()
	local self = setmetatable({lv = m, movers = {}, boards = {}, trove = Trove.new(), statues = {}, clock = o.clock, small = o.small}, AV)
	local folder = Instance.new("Folder")
	folder.Name, self.folder = "Arena", folder
	self.trove:Add(folder)
	local p = Parts.new()
	self.static = p
	local art = setmetatable({lv = m, style = "neon", pal = Art.PALETTES.neon}, Art.LevelView)
	for _, b in m.boxes do
		if b.motion then
			local q = Parts.new()
			local at = Sim.Box.new(b.kind, 0, 0, 0, b.hx, b.hy, b.hz, 0, b.sl, b.role)
			at.look, at.lava, at.edge = b.look, b.lava, b.edge
			draw(q, at, o.rich)
			local g = Build.group(q.list, m.pal, folder, false)
			table.insert(self.movers, {b = b, g = g, rope = b.ropes and Build.group((function() local r = Parts.new() r:cyl({0, 0, -3.1}, .06, 3.1, "vine", 6) return r.list end)(), m.pal, folder)})
			if b.spinner then g.near = nil end
		else draw(p, b, o.rich) end
	end
	for _, r in m.rails do art:_rail(p, r) end
	for _, a in m.anchors do
		p:ring(a, .75, .13, "accent", 0, 16)
		p:ring(a, .75, .13, "trim", 1.571, 16)
		p:ball(a, .28, "trim")
	end
	-- the room itself: tiles, walls with lit ribs, or glass
	if not m.lobby then
		for x = -m.hx, m.hx, 4.5 do p:box({x, 0, .012}, {.03, m.hy, .012}, "dark") end
		for y = -m.hy, m.hy, 4.5 do p:box({0, y, .012}, {m.hx, .03, .012}, "dark") end
	end
	local open = m.open
	for s = -1, 1, 2 do
		local wall = if m.lobby then "glass" else "body"
		local h = if open and not m.lobby then 4 else m.hz
		p:box({s * (m.hx + .3), 0, h / 2}, {.3, m.hy + .6, h / 2}, wall)
		p:box({0, s * (m.hy + .3), h / 2}, {m.hx + .6, .3, h / 2}, wall)
		if not m.lobby then
			for _, z in {.2, h - .2} do
				p:box({s * m.hx, 0, z}, {.06, m.hy, .09}, "trim")
				p:box({0, s * m.hy, z}, {m.hx, .06, .09}, "trim")
			end
			for x = -m.hx, m.hx, 9 do p:box({x, s * m.hy, h / 2}, {.22, .14, h / 2}, "prop2") end
			for y = -m.hy, m.hy, 9 do p:box({s * m.hx, y, h / 2}, {.14, .22, h / 2}, "prop2") end
		end
	end
	for _, q in m.art.list do table.insert(p.list, q) end
	for _, s in m.signs do board(self, s) end
	self.lamp = Build.group(m.lamps, m.pal, folder)
	self.lamp:move(CF())
	for _, a in m.anims do table.insert(self.movers, {f = a.f, g = Build.group(a.list, m.pal, folder)}) end
	self.todo, self.next, self.count = p.list, 1, #p.list + #m.lamps
	if m.lobby then self:lobby(o) end
	self:grow(1500)
	self:light(m)
	Build.flush()
	folder.Parent = workspace
	return self
end
function AV:grow(n)
	local list = self.todo
	if not list then return end
	for i = self.next, math.min(#list, self.next + n - 1) do
		local q = list[i]
		if self.lv.pal[q.slot] then Build.part(q, self.lv.pal, self.folder, not self.small and math.max(q.size.X, q.size.Y, q.size.Z) > 1.5) end
	end
	self.next += n
	if self.next > #list then self.todo = nil end
end
function AV:light(m)
	Build.mood("neon")
	local l = m.light
	Lighting.ClockTime, Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient = l[1], l[2], l[3], l[3]
	local a = Lighting:FindFirstChildOfClass("Atmosphere")
	if a then a.Density, a.Color, a.Decay, a.Haze = l[5] * .6, l[4], l[4], 1 end
	local b = Lighting:FindFirstChildOfClass("BloomEffect")
	if b then b.Intensity, b.Threshold = .6, 1.6 end
	local c = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if c then c.TintColor, c.Contrast, c.Saturation = Color3.new(1, 1, 1), .06, .1 end
	-- a few soft lamps under the roof
	for i = -1, 1 do for j = -1, 1, 2 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, V(1, 1, 1)
		p.CFrame = CF(Build.pos(V(i * m.hx * .62, j * m.hy * .5, m.hz * .66)))
		local q = Instance.new("PointLight")
		q.Range, q.Brightness, q.Shadows, q.Color, q.Parent = 60, .7, false, m.pal.trim[1]:Lerp(Color3.new(1, 1, 1), .6), p
		p.Parent = self.folder
	end end
end

-- what only the lobby has: falling water, coins, statues
function AV:lobby(o)
	local m = self.lv
	for _, w in m.falls do
		local h = w.top - w.low
		local a = Parts.new()
		a:box({w.x, w.y, w.low + h / 2}, {w.w * .82, .16, h / 2}, "water")
		for _, q in a.list do Build.part(q, m.pal, self.folder) end
		for i = 0, 5 do                             -- streaks that slide down
			local g = Parts.new()
			g:box({0, 0, 0}, {.1 + i % 3 * .07, .2, 1.1}, "foam")
			table.insert(self.movers, {f = function(t) return CF(w.x - 2 + i * .8, w.y, w.top - (t * 7 + i * 3.7) % (h - 1) - .6) end, g = Build.group(g.list, m.pal, self.folder)})
		end
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, V(w.w * 2, .5, 1.5) * Build.K
		p.CFrame = CF(Build.pos(V(w.x, w.y, w.low + .3)))
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed = "rbxasset://textures/particles/smoke_main.dds", if self.small then 6 else 16, NumberRange.new(.8, 1.5), NumberRange.new(3, 7)
		e.SpreadAngle, e.Color, e.Transparency = Vector2.new(50, 50), ColorSequence.new(RGB(215, 240, 255)), NumberSequence.new(.75, 1)
		e.Size, e.LightEmission, e.Parent = NumberSequence.new(3, 7), .3, p
		p.Parent = self.folder
	end
	self.coins = {}
	local Lobby = require(script.Parent.Lobby)
	for i, c in Lobby.COINS do
		local q = Parts.new()
		q:cyl({0, 0, 0}, .42, .07, "gold", 18, nil, "y")
		q:ring({0, 0, 0}, .42, .05, "gem", 0, 14)
		self.coins[i] = {at = V(c[1], c[2], c[3] + 1), g = Build.group(q.list, m.pal, self.folder)}
	end
end
-- the three best on the podium, or whoever the caller hands over: models[i] is an avatar model or nil
function AV:statue(i, model, at, yaw, pose, wear)      -- wear: their outfit, and the dance of a winner
	local old = self.statues[i]
	if old then
		if old.src == model and not wear then return old end
		if old.flair then old.flair:destroy() end
		old.run:hide() old.run.model:Destroy()
		if old.a then old.a.model:Destroy() end
	end
	local run = Runner.new(self.folder, false)
	local s = {src = model, run = run, at = at, yaw = yaw, pose = pose or "cheer", wear = wear, flair = wear and Flair.new(self.folder, .6)}
	if model then
		local ok, a = pcall(function() return Avatar.new(model:Clone(), Poses.BONES, self.folder) end)
		if ok and a then s.a = a run:wear(a) end
	end
	self.statues[i] = s
	return s
end

local function shown(b, t) return not b.active or not rawget(b, "active") or b:active(t) end
function AV:update(world, p, pos, eye, t, dt)
	self:grow(260)
	local ht = world.ht
	local blink = math.sin(t * 16) > 0
	for _, o in self.movers do
		local b, g = o.b, o.g
		if o.f then g:move(o.f(ht))
		else
			local on, warn = shown(b, ht), b.warn and b.warn(ht)
			if not on and not warn then g:hide()
			else
				local q = b:pose(ht)
				if o.still and g.shown and o.on == on and not warn then continue end
				o.on = on
				-- about to change: it flickers as an outline of itself
				local s = if warn then (if blink then (if on then .97 else .5) else (if on then .9 else .2)) else 1
				g:move(CF(q[1], q[2], q[3]) * CFrame.Angles(0, 0, math.atan2(q[5], q[4])), s)
				if b.warn and not warn then o.still = true else o.still = nil end
				if o.rope then
					local top = V(b.ropes[1], b.ropes[2], b.ropes[3])
					local d = V(q[1], q[2], q[3]) - top
					local ax = V(0, 0, -1):Cross(d.Unit)
					o.rope:move(CF(top) * (if ax.Magnitude > 1e-4 then CFrame.fromAxisAngle(ax.Unit, math.asin(math.min(1, ax.Magnitude))) else CF()))
				end
			end
		end
	end
	if self.lamp and #self.lv.lamps > 0 then
		local s = Arena.phase(ht)
		self.lamp:paint(if s == "calm" then RGB(120, 104, 60) elseif s == "warn" then (if blink then RGB(255, 200, 40) else RGB(120, 70, 10)) else RGB(255, 70, 40))
	end
	if self.coins then
		for i, c in self.coins do
			if self.found and self.found[tostring(i)] then c.g:hide() else c.g:move(CF(c.at + V(0, 0, .12 * math.sin(t * 2 + i))) * CFrame.Angles(0, 0, t * 2 + i)) end
		end
	end
	for _, s in self.statues do                    -- the podium after a match: dancing winners need every frame
		if s.wear then
			local dance = s.emote or s.pose == "cheer" and s.wear.dance
			s.emoteT = (s.emoteT or 0) - dt
			if s.emoteT <= 0 then s.emote = nil end
			s.run:pose(if Flair.POSE[dance] then Flair.POSE[dance](t) elseif s.pose == "cheer" then Poses.POSES.cheer else Poses.idle_pose(t + s.at.X), Poses.scarf_pose(t, .1), math.max(dt, 1e-4), 14)
			s.run:place(CF(s.at) * CFrame.Angles(0, 0, s.yaw - math.pi / 2), 1, false, "touch")
			s.flair:follow(dt, s.run, {wear = s.wear, v = 0, on = true, flow = s.pose == "cheer"})
		end
	end
	self.sT = (self.sT or 0) - dt
	if self.sT <= 0 then
		self.sT = .1
		for i, s in self.statues do
			if s.wear then continue end
			s.run:pose(if s.pose == "cheer" then Poses.POSES.cheer else Poses.idle_pose(t + s.at.X), Poses.scarf_pose(t, .1), .1, 12)
			s.run:place(CF(s.at) * CFrame.Angles(0, 0, s.yaw - math.pi / 2), 1)
		end
	end
end
function AV:write(key, text) local b = self.boards[key] if b and b.Text ~= text then b.Text = text end end
function AV:reset() end
function AV:destroy()
	for _, s in self.statues do s.run:hide() if s.flair then s.flair:destroy() end end
	self.statues, self.movers = {}, {}
	self.trove:Destroy()
end
return AV
