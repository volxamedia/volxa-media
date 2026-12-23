--!nocheck
-- Turns a level into Roblox parts and moves the machines every frame.
local Lighting = game:GetService("Lighting")
local Sim, Art, Parts = require(script.Parent.Sim), require(script.Parent.Art), require(script.Parent.Parts)
local Real, Scenery = require(script.Parent.Real), require(script.Parent.Scenery)
local V, CF = Vector3.new, CFrame.new
local TAU = math.pi * 2
local Build = {}

-- metres, Z up  ->  studs, Y up. Far above the height where Roblox deletes things
local K = 3
Build.K = K
local TURN = CFrame.fromMatrix(Vector3.zero, V(1, 0, 0), V(0, 0, -1), V(0, 1, 0))
local origin = Vector3.zero
function Build.arena() origin = V(0, 0, 0) end   -- the lobby and the tag maps are built around zero
function Build.dir(v) return V(v.X, v.Z, -v.Y) end
function Build.pos(v) return V((v.X - origin.X) * K, (v.Z - origin.Z) * K + 1500, (origin.Y - v.Y) * K) end
function Build.cf(cf)
	return (TURN * cf).Rotation + Build.pos(cf.Position)
end

local function color(c, k)
	k = k or 1
	local f = function(v) return math.clamp(v * k, 0, 1) ^ (1 / 2.2) end
	return Color3.new(f(c[1]), f(c[2]), f(c[3]))
end
Build.color = color

local M = Enum.Material
local LOOK = {      -- worlds 8 to 10, lights on: wall material, time of day, brightness, shade, haze
	neon = {M.Concrete, 0, 2, Color3.fromRGB(122, 108, 165), .30},
	subway = {M.Brick, 0, 2, Color3.fromRGB(140, 130, 112), .38},
	crystal = {M.Slate, 17.3, 2.4, Color3.fromRGB(150, 115, 155), .32},
	storm = {M.DiamondPlate, 9, 1.6, Color3.fromRGB(125, 132, 140), .42},
	jungle = {M.Cobblestone, 10, 2.6, Color3.fromRGB(140, 145, 110), .32},
	coaster = {M.SmoothPlastic, 14, 2.8, Color3.fromRGB(150, 145, 150), .24},
	volcano = {M.Basalt, 18.2, 1.6, Color3.fromRGB(165, 105, 90), .40},
	mansion = {M.WoodPlanks, 0, 2, Color3.fromRGB(125, 122, 140), .34},
	clock = {M.Metal, 0, 2, Color3.fromRGB(130, 135, 140), .32},
	glitch = {M.SmoothPlastic, 0, 2, Color3.fromRGB(115, 130, 135), .26},
}

local function palette(style)
	if Real.WORLDS[style] then return Real.palette(style) end
	local p, body = Art.PALETTES[style], LOOK[style][1]
	local lava = style == "volcano"
	return Real.night(style, {
		body = {color(p.body, 1.3), body}, top = {color(p.top, 1.25), M.SmoothPlastic},
		trim = {color(p.trim), M.Neon}, accent = {color(p.accent), M.Neon},
		hazard = {color(p.hazard), if lava then M.CrackedLava else M.Neon}, short = {color(Art.SHORTCUT), M.Neon},
		dark = {color(p.body, .6), M.SmoothPlastic}, window = {color(p.body, .9), M.SmoothPlastic},
		prop = {color({p.body[1] * .8 + .02, p.body[2] * .8 + .02, p.body[3] * .8 + .02}), body}, prop2 = {color(p.top, .9), body},
		glass = {color(p.accent), M.Neon, .75}, phase = {Color3.fromRGB(190, 110, 255), M.Neon, .45},
		stripe = {color({(p.trim[1] + 1) / 2, (p.trim[2] + 1) / 2, (p.trim[3] + 1) / 2}), M.Neon},
		cp = {Color3.fromRGB(255, 150, 40), M.Neon}, gem = {Color3.fromRGB(255, 240, 140), M.Neon},
	})
end

local SOLID = {body = true, top = true, dark = true, prop = true, prop2 = true, wood = true, concrete = true, steel = true, leaf = true, leaf2 = true, w1 = true, w2 = true, w3 = true, w4 = true}
function Build.part(q, pal, parent, shadow)
	local c, s = pal[q.slot], q.size
	local p
	if q.shape == "wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		if q.shape == "cyl" then
			p.Shape = Enum.PartType.Cylinder
		elseif q.shape == "ball" then
			if math.abs(s.X - s.Z) < .001 and math.abs(s.X - s.Y) < .001 then
				p.Shape = Enum.PartType.Ball
			else
				local m = Instance.new("SpecialMesh")
				m.MeshType = Enum.MeshType.Sphere
				m.Parent = p
			end
		end
	end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Locked = true, false, false, false, true
	p.CastShadow = shadow and (shadow == 2 or SOLID[q.slot]) and c[2] ~= M.Neon and (c[3] or 0) < .1 or false
	p.Color, p.Material, p.Transparency, p.Reflectance = c[1], c[2], c[3] or 0, c[4] or 0
	p.Size = s * K
	p.CFrame = Build.cf(q.cf)
	p.Parent = parent
	return p
end

-- a group of parts that moves as one
local Group = {}
Group.__index = Group
function Build.group(list, pal, parent, shadow)
	local g = setmetatable({parts = {}, off = {}, size = {}, s = 1, shown = true}, Group)
	for i, q in list do
		g.parts[i], g.off[i], g.size[i] = Build.part(q, pal, parent, shadow), q.cf, q.size * K
	end
	return g
end
local FAR = CF(0, 60000, 0)
local bulkP, bulkC = {}, {}
function Group:move(cf, s)
	s = s or 1
	if math.abs(s - self.s) > .03 or s == 1 and self.s ~= 1 then
		self.s = s
		for i, p in self.parts do p.Size = self.size[i] * s end
	end
	self.shown = true
	local n = #bulkP
	for i, p in self.parts do
		local o = self.off[i]
		bulkP[n + i], bulkC[n + i] = p, Build.cf(cf * (if s == 1 then o else o.Rotation + o.Position * s))
	end
end
function Group:hide()
	if not self.shown then return end
	self.shown = false
	local n = #bulkP
	for i, p in self.parts do bulkP[n + i], bulkC[n + i] = p, FAR end
end
function Group:paint(c)
	if self.c == c then return end
	self.c = c
	for _, p in self.parts do p.Color = c end
end
function Build.flush()
	if #bulkP > 0 then
		workspace:BulkMoveTo(bulkP, bulkC, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(bulkP)
		table.clear(bulkC)
	end
end

-- ------------------------------------------------------------------ sky and light
local fresh = function(class, parent)
	local o = parent:FindFirstChildOfClass(class) or Instance.new(class)
	o.Parent = parent
	return o
end
local function daylight(l)
	local time, bright, amb, out, haze, air, cover, sun = table.unpack(l)
	Lighting.ClockTime, Lighting.Brightness, Lighting.GeographicLatitude = time, bright, 28
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = amb, out, Color3.new()
	Lighting.GlobalShadows, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale, Lighting.ShadowSoftness = true, 1, 1, .15
	local a = fresh("Atmosphere", Lighting)
	a.Density, a.Offset, a.Haze, a.Glare, a.Color, a.Decay = haze, .2, 1.6, .15, air, Color3.fromRGB(120, 140, 170)
	local s = fresh("Sky", Lighting)
	s.StarCount, s.SunAngularSize, s.MoonAngularSize = 3000, 11, 11
	local b = fresh("BloomEffect", Lighting)
	b.Intensity, b.Size, b.Threshold = .25, 18, 2.2
	local c = fresh("ColorCorrectionEffect", Lighting)
	c.Contrast, c.Saturation, c.TintColor = .10, .08, sun
	local r = fresh("SunRaysEffect", Lighting)
	r.Enabled, r.Intensity, r.Spread = true, .06, .7
	return cover, air
end
local function clouds(cover, tone)
	local t = workspace:FindFirstChildOfClass("Terrain")
	if not t then return end
	local c = fresh("Clouds", t)
	c.Enabled, c.Cover, c.Density, c.Color = cover ~= nil, cover or 0, .6, tone or Color3.new(1, 1, 1)
end
function Build.real(style) return Real.WORLDS[style] ~= nil end
function Build.mood(style)
	if Real.WORLDS[style] then return clouds(daylight(Real.WORLDS[style].light)) end
	clouds(nil)
	fresh("SunRaysEffect", Lighting).Enabled = false
	local p, k = Art.PALETTES[style], LOOK[style]
	Lighting.ClockTime, Lighting.Brightness, Lighting.GeographicLatitude = k[2], k[3], 24
	Lighting.Ambient, Lighting.OutdoorAmbient = k[4], k[4]
	Lighting.GlobalShadows, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = true, .3, .5
	Lighting.ColorShift_Top = color(p.sun, .25)
	local a = fresh("Atmosphere", Lighting)
	a.Density, a.Offset, a.Haze, a.Glare = k[5], .1, 2.2, 0
	a.Color, a.Decay = color(p.fog, 1.25), color(p.sky[1])
	local s = fresh("Sky", Lighting)
	s.StarCount, s.SunAngularSize, s.MoonAngularSize = if p.stars == 1 then 5000 else 0, 0, 0
	local b = fresh("BloomEffect", Lighting)
	b.Intensity, b.Size, b.Threshold = .9, 32, 1.3
	local c = fresh("ColorCorrectionEffect", Lighting)
	c.Contrast, c.Saturation, c.TintColor = .08, .12, Color3.new(1, 1, 1):Lerp(color(p.sun), .25)
	return c
end

-- ------------------------------------------------------------------ the level
-- drop any piece of scenery that reaches into the space a runner moves through
local function clear(list, lv)
	local way, near = {}, {}
	for i = 2, #lv.path do
		local a, b = lv.path[i - 1], lv.path[i]
		local p, q = V(a[1], a[2], a[3] + 1.6), V(b[1], b[2], b[3] + 1.6)
		for u = 0, 1, 2 / math.max(2, (q - p).Magnitude) do
			local w = p:Lerp(q, u)
			table.insert(way, w)
			local cx, cy = w.X // 6, w.Y // 6
			for x = cx - 1, cx + 1 do for y = cy - 1, cy + 1 do near[x * 4096 + y] = true end end
		end
	end
	local out = {}
	for _, o in list do
		local c, h, ok = o.cf, o.size / 2, true
		local at, reach = c.Position, h.Magnitude + 1.8
		if reach > 6 or near[at.X // 6 * 4096 + at.Y // 6] then
			for _, w in way do
				if (w - at).Magnitude < reach then
					local l = c:PointToObjectSpace(w)
					if V(math.max(0, math.abs(l.X) - h.X), math.max(0, math.abs(l.Y) - h.Y), math.max(0, math.abs(l.Z) - h.Z)).Magnitude < 1.8 then ok = false break end
				end
			end
		end
		if ok then out[#out + 1] = o end
	end
	return out
end
local View = {}
View.__index = View
function Build.load(lv, style, detail)
	local v = setmetatable({lv = lv, style = style, movers = {}}, View)
	local first, last = lv.path[1], lv.path[#lv.path]
	origin = V((first[1] + last[1]) / 2, (first[2] + last[2]) / 2, 0)
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	local pal = palette(style)
	v.folder, v.pal = folder, pal

	local real = Build.real(style)
	local ground = 1e9
	for _, p in lv.path do ground = math.min(ground, p[3]) end
	ground -= if real then Real.WORLDS[style].deep else 0
	local m, gears = Parts.new(), {}
	local art = setmetatable({lv = lv, style = style, pal = Art.PALETTES[style]}, Art.LevelView)
	for i, b in lv.boxes do
		local from = #m.list
		if b.motion or b.collapse then
			local key = string.format("%.2f,%.2f", b.x, b.y)
			if b.role ~= "gear" or not gears[key] then          -- two crossed boxes make one gear
				if b.role == "gear" then gears[key] = true end
				table.insert(v.movers, {b = b, s = 1, g = Build.group((if real then Real.warn(Art.draw_mover(b, style).list, b.role) else Art.draw_mover(b, style).list), pal, folder, true)})
				art:_posts(m, b)
			end
		else
			Art.draw_static(m, b, if real then "" else style)
			if real then Real.warn({table.unpack(m.list, from + 1)}, b.role) end
		end
		if real then
			Real.support(m, lv, b, style, ground, i)
			if not b.motion and not b.collapse then Real.dress(m, b, style, i) end
		end
	end
	for _, r in lv.rails do art:_rail(m, r) end
	for _, a in lv.anchors do
		m:ring(a, .75, .13, "accent", 0, 16)
		m:ring(a, .75, .13, "accent", 1.571, 16)
		m:ball(a, .28, "trim")
		m:box({a[1], a[2], a[3] + 8}, {.05, .05, 7.2}, "dark")
	end
	for _, q in m.list do Build.part(q, pal, folder, true) end
	local props = Parts.new()
	local around = Art.Props.new(props, lv, style)
	if real then Real.scenery(props, around, lv, style, detail, ground) else around:build(detail) Scenery.build(props, around.r, lv, style, detail, 0) end
	-- the scenery appears nearest first over the next few frames, so a level still starts at once
	local list = clear(props.list, lv)
	for _, q in list do
		local d, e = q.cf.Position - V(first[1], first[2], first[3]), math.max(q.size.X, q.size.Y, q.size.Z)
		q.d, q.sh = d.Magnitude - e, real and e > 3 and 2
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	v.todo, v.next = list, 1
	v:grow(1200)
	v.count = #m.list + #list

	-- checkpoints, the finish portal and the hidden shard
	local W = lv.W + 1.5
	v.cps = {}
	for i, c in lv.cps do
		if i > 1 then
			local q = Parts.new()
			for s = -1, 1, 2 do
				q:box({0, s * (W / 2 + .1), 2}, {.14, .14, 2}, "cp")
				q:box({0, s * (W / 2 - .5), 4.25}, {.12, .75, .12}, "cp")
			end
			q:ring({0, 0, .06}, 1.5, .06, "cp", 0, 16, true)
			q:box({0, 0, 4.5}, {.12, W / 2 - 1, .12}, "cp")
			local g = Build.group(q.list, pal, folder)
			g.at = CF(c.pos[1], c.pos[2], c.pos[3]) * CFrame.Angles(0, 0, c.yaw)
			g:move(g.at)
			v.cps[i] = g
		end
	end
	local f = CF(lv.finish[1], lv.finish[2], lv.finish[3]) * CFrame.Angles(0, 0, lv.finish_yaw)
	local q = Parts.new()
	q:ring({0, 0, 3}, 2.9, .22, "accent", 0, 24)
	q:ring({0, 0, 3}, 2.4, .10, "trim", 0, 24)
	Build.group(q.list, pal, folder):move(f)
	q = Parts.new()
	for k = 0, 7 do
		local a = k * math.pi / 4
		q:box({0, 2.05 * math.cos(a), 2.05 * math.sin(a)}, {.05, .28, .28}, if k % 2 == 1 then "accent" else "trim")
	end
	v.portal, v.portalAt = Build.group(q.list, pal, folder), f * CF(0, 0, 3)
	q = Parts.new()
	q:ball({0, 0, 0}, .42, "gem", 6, 3, 1.35)
	q:box({0, 0, 0}, {.36, .36, .36}, "gem", .785)
	v.gem = Build.group(q.list, pal, folder)
	v:chaser()
	Build.flush()
	Build.mood(style)
	folder.Parent = workspace
	return v
end

function View:chaser()
	local ch = self.lv.chase
	if not ch then return end
	local m, k = Parts.new(), ch.kind
	local real = Build.real(self.style)
	if k == "lava" then
		local lo, hi = V(1e9, 1e9, 0), V(-1e9, -1e9, 0)
		for _, p in self.lv.path do lo, hi = lo:Min(V(p[1], p[2], 0)), hi:Max(V(p[1], p[2], 0)) end
		lo -= V(160, 160, 0)
		hi += V(160, 160, 0)
		m:add({{lo.X, lo.Y, 0}, {hi.X, hi.Y, 0}}, nil, "hazard")
	elseif k == "boulder" then                       -- centred, so it can roll
		m:ball({0, 0, 0}, 3.4, "prop")
		for i = 0, 6 do
			local a = i * .9
			m:box({2.9 * math.cos(a), 1.6 * math.sin(a * 2), 2.9 * math.sin(a)}, {.5, .5, .5}, "hazard", a)
		end
	elseif k == "train" or k == "coaster" then
		for i = 0, 3 do
			m:box({-3 - i * 6.6, 0, 2.2}, {3, 1.9, 1.7}, "prop2", 0, "dark")
			m:box({-3 - i * 6.6, 0, 2.7}, {2.8, 1.95, .5}, "window")
		end
		m:box({.15, 0, 2}, {.3, 1.7, 1.2}, "hazard")
		for s = -1, 1, 2 do m:ball({.4, s * 1.2, 1.4}, .45, "accent") end
	elseif k == "drone" then
		for i = 0, 4 do
			local a, y = math.abs(i - 2), (i - 2) * 2.4
			local z = 4 + a * .8
			m:ball({-a, y, z}, .7, "dark", 8, 5, .6)
			m:ball({.55 - a, y, z - .1}, .24, "hazard")
			m:cyl({-a + .4, y, z / 2 - .3}, 1.3, z / 2, "glass", 8, .12)
		end
	else                                              -- storm, quake, shadow, time, glitch: a rolling wall of debris
		local r = Art._Random.new(self.lv.n)
		local set = if real then {"prop", "w1", "w2", "body", "w4"} elseif k == "shadow" then {"dark", "dark", "dark", "phase"} else {"dark", "prop", "body", "hazard", "accent"}
		for _ = 1, 70 do
			local e = r:uniform(.3, 1.6)
			m:box({r:uniform(-9, 0), r:uniform(-11, 11), r:uniform(-7, 13)}, {e, e * r:uniform(.4, 1.6), e}, r:choice(set), r:uniform(0, 3))
		end
		if not real then m:put("box", CF(0, 0, 3), V(.05, 26, 22), "glass") end
	end
	self.chase = Build.group(m.list, self.pal, self.folder)
end

local DONE, TODO = Color3.fromRGB(80, 255, 170), Color3.fromRGB(255, 150, 40)
function View:grow(n)
	local list = self.todo
	if not list then return end
	for i = self.next, math.min(#list, self.next + n - 1) do Build.part(list[i], self.pal, self.folder, list[i].sh) end
	self.next += n
	if self.next > #list then self.todo = nil end
end
function View:update(world, p, pos, eye, t, dt)
	self:grow(240)
	local ht = world.ht
	for _, o in self.movers do
		local b, m = o.b, o.b.motion
		if math.abs(b.x - pos.X) < 130 and math.abs(b.y - pos.Y) < 130 then
			local on = world:solid_now(b)
			local want = if on then 1 else 0
			local x, y, z, yaw, tilt = b.x, b.y, b.z, b.yaw, 0
			if m then
				local k = m[1]
				if k == "blink" then
					if on and m[4] - (ht / m[2] + m[3]) % 1 < .14 then want = .86 + .1 * math.sin(t * 40) end
				elseif k ~= "pulse" then
					local q = b:pose(ht)
					x, y, z, yaw = q[1], q[2], q[3], math.atan2(q[5], q[4])
					if k == "pend" then tilt = m[5] * math.sin(TAU * (ht / m[3] + m[4])) end
				end
			end
			local hit = b.collapse and world.touched[b.i]
			if hit and on then x, z = b.x + .05 * math.sin(t * 60), b.z - .1 * (ht - hit) end
			if math.abs(want - o.s) > .004 then
				o.s += (want - o.s) * (1 - math.exp(-(if want < o.s then 48 else 26) * dt))
				if math.abs(want - o.s) < .02 then o.s = want end
			end
			local still = not m or m[1] == "blink" or m[1] == "pulse"
			if o.s < .02 then
				o.g:hide()
			elseif not still or hit or o.s ~= o.g.s or not o.g.shown or not o.set then
				o.set = not hit
				o.g:move(CF(x, y, z) * CFrame.Angles(0, 0, yaw) * CFrame.Angles(tilt, 0, 0), o.s)
			end
		end
	end
	for i, g in self.cps do
		g:paint(if i - 1 <= p.cp then DONE else TODO)
		-- step aside for the camera, or the crossbar would fill the whole screen
		local l = g.at:PointToObjectSpace(eye)
		if math.abs(l.X) < 1.3 and math.abs(l.Y) < 9 and math.abs(l.Z) < 9 then g:hide() elseif not g.shown then g:move(g.at) end
	end
	self.portal:move(self.portalAt * CFrame.Angles(t * 1.4, 0, 0))
	local gm = self.lv.gem
	if p.gem or not gm then self.gem:hide() else self.gem:move(CF(gm[1], gm[2], gm[3] + .15 * math.sin(t * 2.4)) * CFrame.Angles(0, 0, t * 2)) end

	local c, g = self.lv.chase, self.chase
	if not g then return end
	if c.kind == "lava" then
		g:move(CF(0, 0, world:lava_z()))
		return
	end
	local s = world:chase_s()
	local a, b = world:path_at(math.max(0, s))[1], world:path_at(math.max(0, s) + 4)[1]
	local yaw, back = math.atan2(b[2] - a[2], b[1] - a[1]), math.min(0, s)
	local at = CF(a[1] + back * math.cos(yaw), a[2] + back * math.sin(yaw), a[3])
	self.yaw = self.yaw or yaw
	self.yaw += ((yaw - self.yaw + math.pi) % TAU - math.pi) * (1 - math.exp(-7 * dt))
	if c.kind == "boulder" then
		g:move(at * CFrame.Angles(0, 0, yaw) * CF(-3.4, 0, 3.4) * CFrame.Angles(0, s / 3.4, 0))
	elseif c.kind == "train" or c.kind == "coaster" or c.kind == "drone" then
		g:move(at * CFrame.Angles(0, 0, self.yaw))
	else
		g:move(CF(0, 0, .5 * math.sin(t * 7)) * at * CFrame.Angles(0, 0, self.yaw) * CFrame.Angles(.1 * math.sin(t * 5), 0, 0))
	end
end

function View:reset()
	self.yaw = nil
end

function View:destroy()
	self.folder:Destroy()
end

return Build
