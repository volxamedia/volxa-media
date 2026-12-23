--!nocheck
-- Trail effects. Everything is made on the player's own device from Trails, Beams, ParticleEmitters and a few small
-- parts, follows behind the runner, and is kept shorter than the camera's distance so the way ahead stays clear.
-- Effects.new(key, parent, detail), then :update(dt, s) every frame and :event(name, s) when something happens.
-- s: pos, dir, up (studs), v (speed in studs/s), k (0 to 1), flow, state, wall (its normal) or nil, on, reach (longest tail), cam, body()
local V, CF, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local sin, cos, clamp, TAU = math.sin, math.cos, math.clamp, math.pi * 2
local M, P, NS = Enum.Material, Enum.PartType, NumberSequence.new
local function rnd(a, b) return a + (b - a) * math.random() end
local function near(r) return V(rnd(-r, r), rnd(-r, r), rnd(-r, r)) end
local TEX = "rbxasset://textures/particles/"
local SPARK, SMOKE, FIRE, GLOW, WAVE = TEX .. "sparkles_main.dds", TEX .. "smoke_main.dds", TEX .. "fire_main.dds", TEX .. "forcefield_glow_main.dds", TEX .. "explosion01_shockwave_main.dds"
local AWAY = CF(0, 60000, 0)
local Effects = {}
local Fx = {}
Fx.__index = Fx

-- ------------------------------------------------------------------ building blocks
local function part(f, shape, size, color, mat, tr)
	local p = Instance.new("Part")
	p.Shape, p.Size, p.Color, p.Material, p.Transparency = shape, size, color, mat or M.Neon, tr or 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = AWAY
	p.Parent = f.folder
	return p
end
local function att(p, x, y, z) local a = Instance.new("Attachment") a.Position, a.Parent = V(x, y, z), p return a end
local function seq(...)
	local c = {...}
	if #c == 1 then return ColorSequence.new(c[1]) end
	local k = {}
	for i, v in c do k[i] = ColorSequenceKeypoint.new((i - 1) / (#c - 1), v) end
	return ColorSequence.new(k)
end
-- a ribbon between two moving points. width: at the runner. len: share of the longest tail allowed
local function ribbon(f, a, b, color, width, tr, len, glow)
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Color, t.LightEmission, t.FaceCamera, t.MinLength = a, b, color, glow or 1, true, .08
	t.Transparency, t.WidthScale, t.Lifetime, t.Enabled = NS(tr or .3, 1), NS(width or 1, 0), .3, false
	t.Parent = f.root
	table.insert(f.ribbons, {t = t, w = width or 1, tr = tr or .3, len = len or 1})
	return t
end
-- rate: particles a second at full speed. life: seconds, cut short at speed so nothing reaches the camera
local function emitter(f, tex, color, rate, life, size0, size1, o)
	local e = Instance.new("ParticleEmitter")
	o = o or {}
	e.Texture, e.Color, e.Rate, e.Enabled, e.LightEmission = tex, color, 0, false, o.glow or 1
	e.Size, e.Transparency = NS(size0, size1), o.tr or NS(.15, 1)
	e.Speed, e.SpreadAngle, e.Acceleration = o.speed or NumberRange.new(.5, 2), o.spread or Vector2.new(180, 180), o.pull or Vector3.zero
	e.Rotation, e.RotSpeed, e.Lifetime = NumberRange.new(0, 360), o.spin or NumberRange.new(-90, 90), NumberRange.new(life * .5, life)
	if o.inward then e.Shape, e.ShapeInOut, e.ShapeStyle = Enum.ParticleEmitterShape.Sphere, Enum.ParticleEmitterShapeInOut.Inward, Enum.ParticleEmitterShapeStyle.Surface end
	e.Parent = o.at or f.root
	local q = {e = e, rate = rate, life = life, a = size0, b = size1, flow = o.flow, grind = o.grind}
	table.insert(f.emitters, q)
	return q
end
-- small loose parts that fly, fall, tumble or stand still, then shrink away. One pool per effect
local function bit(f, o)
	local b
	o.shape = o.shape or P.Block
	for _, q in f.bits do if q.left <= 0 and q.shape == o.shape then b = q break end end
	if not b then
		if #f.bits >= f.max then return end
		b = {p = part(f, o.shape, V(1, 1, 1), o.color), shape = o.shape, left = 0}
		table.insert(f.bits, b)
	end
	b.p.Material, b.p.Color, b.size, b.tr, b.cf = o.mat or M.Neon, o.color, o.size, o.tr or 0, CF(o.pos) * (o.turn or CF())
	b.vel, b.grav, b.spin, b.left, b.life, b.grow, b.sway, b.snap = o.vel or Vector3.zero, o.grav or 0, o.spin, o.life, o.life, o.grow, o.sway, o.snap
	b.p.Size, b.p.Transparency, b.p.CFrame = o.size, b.tr, b.cf
	return b
end
local function moveBits(f, dt, s)
	f.beat += dt
	local jump = f.beat > .07
	if jump then f.beat = 0 end
	for _, b in f.bits do
		if b.left > 0 then
			b.left -= dt
			local u = 1 - b.left / b.life
			if b.left <= 0 then
				b.p.Transparency, b.p.CFrame = 1, AWAY
			else
				b.vel -= V(0, b.grav * dt, 0)
				local c = b.cf + b.vel * dt
				if b.sway then c += V(sin(f.t * 5 + b.life * 40), 0, cos(f.t * 4 + b.life * 70)) * b.sway * dt end
				if b.spin then c *= CFrame.Angles(b.spin.X * dt, b.spin.Y * dt, b.spin.Z * dt) end
				b.cf = c
				if b.snap and jump then b.show = near(b.snap) end
				local size = if b.grow == "open" then V(b.size.X * sin(math.min(1, u * 1.6) * math.pi * .8 + .3), b.size.Y, b.size.Z)
					elseif b.grow == "up" then b.size * V(1, math.min(1, u * 9), 1) else b.size * (1 - u * u * .85)
				b.p.Size = size:Max(V(.05, .05, .05))
				b.p.CFrame = if b.show then c + b.show else c
				local close = s.cam and (c.Position - s.cam).Magnitude < 9
				b.p.Transparency = if close then 1 else b.tr + (1 - b.tr) * u * u
			end
		end
	end
end
-- a flat ring that opens up: two curved beams make a full circle
local function ring(f, pos, up, r, color, secs, width)
	local q
	for _, o in f.rings do if o.t >= 1 then q = o break end end
	if not q then
		if #f.rings >= (if f.detail < .4 then 1 else 3) then return end
		local p = part(f, P.Block, V(.1, .1, .1), f.c[1], M.Neon, 1)
		local a, b = att(p, 0, 0, 0), att(p, 0, 0, 0)
		q = {p = p, a = a, b = b, beams = {}, t = 1}
		for i = 1, 2 do
			local e = Instance.new("Beam")
			e.Attachment0, e.Attachment1, e.FaceCamera, e.LightEmission, e.Segments, e.Parent = a, b, true, 1, if f.detail < .7 then 12 else 20, p
			q.beams[i] = e
		end
		table.insert(f.rings, q)
	end
	q.r, q.secs, q.t, q.w = r, secs, 0, width or .5
	local x = if math.abs(up.Y) > .9 then V(1, 0, 0) else V(0, 1, 0):Cross(up).Unit
	q.p.CFrame = CFrame.fromMatrix(pos, x, up)
	for _, e in q.beams do e.Color, e.Enabled = color, true end
end
local function moveRings(f, dt)
	for _, q in f.rings do
		if q.t < 1 then
			q.t += dt / q.secs
			local u = math.min(1, q.t)
			local r = q.r * (.15 + .85 * (1 - (1 - u) ^ 3))
			q.a.CFrame, q.b.CFrame = CFrame.fromMatrix(V(-r, 0, 0), V(0, 0, 1), V(0, 1, 0)), CFrame.fromMatrix(V(r, 0, 0), V(0, 0, 1), V(0, 1, 0))
			for i, e in q.beams do
				local c = r * 4 / 3 * (if i == 1 then 1 else -1)
				e.CurveSize0, e.CurveSize1 = c, -c
				e.Width0, e.Width1, e.Transparency = q.w * (1 - u * .6), q.w * (1 - u * .6), NS(clamp(.1 + u * .9, 0, 1))
				if q.t >= 1 then e.Enabled = false end
			end
		end
	end
end
-- where the runner has been, so a tail can follow the exact path
local function history(f, pos)
	local h = f.path
	if #h == 0 or (h[1] - pos).Magnitude > .5 then
		if #h > 0 and (h[1] - pos).Magnitude > 14 then table.clear(h) end      -- respawned
		table.insert(h, 1, pos)
		if #h > 60 then h[#h] = nil end
	end
end
local function along(f, pos, d)                  -- the point d studs back, and the direction there
	local a = pos
	for _, b in f.path do
		local l = (b - a).Magnitude
		if l > 1e-3 then
			if d <= l then return a:Lerp(b, d / l), (a - b).Unit end
			d -= l
		end
		a = b
	end
	return a, nil
end
local function look(p, d, up) return if math.abs(d:Dot(up)) > .98 then CFrame.lookAt(p, p + d, V(0, 0, 1)) else CFrame.lookAt(p, p + d, up) end

-- ------------------------------------------------------------------ the effects, each with its own shapes and motion
-- c: its colours. mark: the shape left on walls. make: once. move: every frame. puff(f, s, n): its own burst
local LOOK = {}
local function scatter(shape, size, mat, o)       -- a burst made of the effect's own pieces
	return function(f, s, n)
		for i = 1, n do
			local a = i / n * TAU + rnd(-.3, .3)
			local out = V(cos(a), rnd(.1, .7), sin(a)) * rnd(9, 17)
			bit(f, {shape = shape, size = size * rnd(.6, 1.1), color = f.c[i % #f.c + 1], mat = mat, tr = o and o.tr, pos = s.pos - s.up * 1.5, vel = out + s.dir * s.v * .3, grav = o and o.grav or 26,
				spin = V(rnd(-8, 8), rnd(-8, 8), 0), life = rnd(.35, .6)})
		end
	end
end

LOOK.neon = {c = {RGB(60, 255, 240), RGB(255, 60, 190), RGB(120, 110, 255)}, mark = V(3.4, .14, .06), make = function(f)
	for i, h in {1.1, 0, -1.5} do
		local x = (i - 2) * .75
		ribbon(f, att(f.root, x, h, 0), att(f.root, x, h - .2, 0), seq(f.c[i], f.c[i]), 1, .05, 1)
	end
end, puff = scatter(P.Block, V(.12, .12, 1.6), M.Neon, {grav = 0})}

LOOK.smoke = {c = {RGB(205, 210, 218), RGB(120, 126, 138), RGB(240, 242, 246)}, mark = V(1.7, 1.7, .05), make = function(f)
	emitter(f, SMOKE, seq(f.c[1], f.c[2]), 34, 1, 1, 3.1, {glow = .1, tr = NS(.45, 1), pull = V(0, 5, 0), speed = NumberRange.new(1, 3)})
	emitter(f, SMOKE, seq(f.c[3]), 12, .7, .5, 1.6, {glow = .3, tr = NS(.35, 1), at = f.feet})
	emitter(f, SMOKE, seq(RGB(90, 96, 120)), 16, .8, 1.4, 3.4, {glow = .1, tr = NS(.5, 1), flow = true})
end, puff = function(f, s, n) f:emit(1, n * 2) end}

LOOK.bubbles = {c = {RGB(150, 225, 255), RGB(210, 180, 255), RGB(170, 255, 226)}, mark = V(1, 1, .08), every = .055, make = function(f)
	emitter(f, GLOW, seq(f.c[1]), 5, .5, .5, .1, {flow = true})
end, drop = function(f, s)
	local r = rnd(.35, 1.05)
	bit(f, {shape = P.Ball, size = V(r, r, r), color = f.c[math.random(3)], mat = M.Glass, tr = .45, pos = s.pos - s.dir * 1.2 + near(1) - s.up, vel = s.dir * s.v * .45 + V(0, rnd(2, 5), 0), sway = 4, life = rnd(.5, .95)})
end, puff = scatter(P.Ball, V(.8, .8, .8), M.Glass, {grav = -10, tr = .4})}

LOOK.sparkles = {c = {RGB(255, 236, 150), RGB(255, 255, 255), RGB(255, 180, 235)}, mark = V(.45, .45, .06), make = function(f)
	emitter(f, SPARK, seq(f.c[1], f.c[2], f.c[3]), 46, .9, .75, 0, {speed = NumberRange.new(.5, 3), pull = V(0, -3, 0)})
	ribbon(f, att(f.root, 0, .12, 0), att(f.root, 0, -.12, 0), seq(f.c[2], f.c[1]), 1, .55, .9)
	emitter(f, SPARK, seq(f.c[2]), 18, .7, 1.4, 0, {flow = true})
end, puff = function(f, s, n) f:emit(1, n * 3) end}

LOOK.fire = {c = {RGB(255, 214, 90), RGB(255, 110, 20), RGB(190, 24, 8)}, mark = V(2.2, .8, .05), make = function(f)
	emitter(f, FIRE, seq(f.c[1], f.c[2], f.c[3]), 48, .7, 2, .4, {pull = V(0, 16, 0), speed = NumberRange.new(1, 3)})
	emitter(f, FIRE, seq(f.c[1], f.c[2]), 26, .45, 1, .2, {at = f.feet, pull = V(0, 9, 0)})
	emitter(f, SPARK, seq(f.c[1], f.c[2]), 18, .9, .3, 0, {pull = V(0, 7, 0), speed = NumberRange.new(3, 8)})
	emitter(f, FIRE, seq(RGB(120, 190, 255), RGB(70, 90, 255)), 22, .5, 1.5, .3, {flow = true, pull = V(0, 14, 0)})
end, puff = function(f, s, n) f:emit(1, n * 2) f:emit(3, n * 2) end}

LOOK.ice = {c = {RGB(190, 240, 255), RGB(120, 205, 255), RGB(240, 252, 255)}, mark = V(1.1, 1.1, .1), every = .06, make = function(f)
	emitter(f, SMOKE, seq(f.c[3]), 14, .8, .8, 1.8, {at = f.feet, glow = .4, tr = NS(.7, 1)})
	emitter(f, SPARK, seq(f.c[3], f.c[2]), 16, .6, .35, 0, {flow = true, pull = V(0, -8, 0)})
end, drop = function(f, s)
	if s.state == "air" then
		bit(f, {size = V(.22, .5, .22), color = f.c[2], mat = M.Ice, tr = .1, pos = s.pos - s.dir + near(.8), vel = s.dir * s.v * .3, grav = 30, spin = V(5, 3, 6), life = .5})
	else                                          -- grows out of the floor and stays there
		local h = rnd(1, 2.3) * (if s.flow then 1.5 else 1)
		bit(f, {size = V(.4, h, .4), color = f.c[math.random(3)], mat = M.Ice, tr = .12, pos = s.pos - s.up * 2.8 - s.dir * 1.6 + s.side * rnd(-1.5, 1.5), turn = CFrame.Angles(rnd(-.5, .5), rnd(0, 3), rnd(-.5, .5)), grow = "up", life = rnd(.6, .85)})
	end
end, puff = scatter(P.Block, V(.3, .9, .3), M.Ice)}

local function bolt(f, n, color, width)           -- a chain of beams through jittering points
	local pts, beams = {}, {}
	for i = 0, n do pts[i] = att(f.free, 0, 0, 0) end
	for i = 1, n do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.Color, b.Width0, b.Width1, b.FaceCamera, b.LightEmission, b.Segments = pts[i - 1], pts[i], seq(color), width * (1 - (i - 1) / n), width * (1 - i / n), true, 1, 1
		b.Transparency, b.Parent = NS(.05 + .5 * i / n), f.free
		beams[i] = b
	end
	return {pts = pts, beams = beams, n = n}
end
local function moveBolt(f, z, s, wild, len)
	for i = 0, z.n do
		local p = along(f, s.pos, len * i / z.n)
		z.pts[i].Position = p + (if i == 0 then Vector3.zero else near(wild)) - s.up * .3
	end
	for _, b in z.beams do b.Enabled = s.on end
end
LOOK.lightning = {c = {RGB(190, 220, 255), RGB(110, 150, 255), RGB(235, 240, 255)}, mark = V(.12, 2.6, .06), make = function(f)
	local n = if f.detail < .7 then 4 else 7
	f.bolts = {bolt(f, n, f.c[1], .5), bolt(f, n, f.c[2], .3)}
	if f.detail >= .7 then f.bolts[3] = bolt(f, n, f.c[3], .22) end
	emitter(f, SPARK, seq(f.c[1], f.c[2]), 14, .3, .4, 0, {speed = NumberRange.new(5, 12)})
end, move = function(f, dt, s)
	f.crackle = (f.crackle or 0) - dt
	if f.crackle > 0 and s.on == f.wasOn then return end
	f.crackle, f.wasOn = .06, s.on
	for i, z in f.bolts do moveBolt(f, z, s, (if i == 1 then .8 else 1.4) * (if s.flow then 1.5 else 1), f.len * (if i == 1 then 1 else .7)) end
end, puff = scatter(P.Block, V(.1, .1, 2), M.Neon, {grav = 0})}

LOOK.petals = {c = {RGB(255, 182, 205), RGB(255, 214, 226), RGB(255, 142, 180)}, mark = V(.7, .45, .05), every = .05, make = function(f)
	ribbon(f, att(f.root, .5, -.6, 0), att(f.root, .5, -.75, 0), seq(f.c[2], f.c[1]), 1, .6, .7, .3)
end, drop = function(f, s)
	bit(f, {size = V(.6, .05, .38), color = f.c[math.random(3)], mat = M.SmoothPlastic, pos = s.pos - s.dir * 1.3 + near(1.1), vel = s.dir * s.v * .35 + V(0, rnd(1, 4), 0), grav = 6, sway = 7, spin = V(rnd(2, 7), rnd(-3, 3), rnd(2, 6)), life = rnd(.6, 1)})
end, puff = scatter(P.Block, V(.6, .05, .4), M.SmoothPlastic, {grav = 9})}

LOOK.galaxy = {c = {RGB(120, 90, 255), RGB(255, 110, 215), RGB(110, 220, 255)}, mark = V(1.5, 1.5, .05), make = function(f)
	f.arms = {}
	for i = 1, if f.detail < .4 then 1 else 2 do
		local a, b = att(f.root, 0, 0, 0), att(f.root, 0, 0, 0)
		f.arms[i] = {a, b}
		ribbon(f, a, b, seq(f.c[i], f.c[3]), 1, .15, 1)
	end
	emitter(f, SPARK, seq(f.c[3], RGB(255, 255, 255)), 34, .9, .4, 0, {speed = NumberRange.new(0, 1.2)})
	emitter(f, GLOW, seq(f.c[1], f.c[2]), 10, .7, 2, .6, {tr = NS(.7, 1)})
	f.worlds = {}
	for i = 1, if f.detail < .7 then 1 else 3 do f.worlds[i] = part(f, P.Ball, V(1, 1, 1) * (.75 - .15 * i), f.c[i], M.Neon) end
end, move = function(f, dt, s)
	for i, q in f.arms do
		local a, r = f.t * 9 + i * math.pi, 1.25 * (if s.flow then 1.4 else 1)
		q[1].Position, q[2].Position = V(cos(a) * r, sin(a) * r - .3, .4), V(cos(a) * r * .72, sin(a) * r * .72 - .3, .4)
	end
	for i, p in f.worlds do
		local a = f.t * (3.4 - i * .5) + i * 2.1
		p.CFrame = if s.on then CF(s.pos + s.side * cos(a) * (1.6 + i * .3) - s.dir * (1.8 + sin(a) * .9) - s.up * (.4 + .25 * i)) else AWAY
	end
end, puff = scatter(P.Ball, V(.5, .5, .5), M.Neon, {grav = 0})}

LOOK.glitch = {c = {RGB(255, 0, 128), RGB(0, 255, 225), RGB(170, 255, 0)}, mark = V(1.2, .4, .08), every = .035, make = function(f)
	for i, x in {-.55, .55} do ribbon(f, att(f.root, x, .7, 0), att(f.root, x, -1.1, 0), seq(f.c[i]), 1, .72, .45) end
end, drop = function(f, s)
	local r = ({.35, .55, .9})[math.random(3)]
	local at = s.pos - s.dir * rnd(.8, 2) + near(1.3)
	bit(f, {size = V(r, r, r), color = f.c[math.random(3)], mat = M.Neon, tr = .15, pos = V(math.round(at.X * 2) / 2, math.round(at.Y * 2) / 2, math.round(at.Z * 2) / 2), snap = .7, life = rnd(.3, .7)})
end, puff = scatter(P.Block, V(.7, .7, .7), M.Neon, {grav = 0})}

LOOK.rainbow = {c = {RGB(255, 72, 72), RGB(255, 160, 40), RGB(255, 232, 64), RGB(80, 230, 110), RGB(70, 160, 255), RGB(180, 96, 255)}, mark = V(2.4, .28, .06), make = function(f)
	f.bands = {}
	local n = if f.detail < .4 then 2 elseif f.detail < .7 then 3 else 6
	for i = 1, n do
		local a, b = att(f.root, 0, 0, 0), att(f.root, 0, 0, 0)
		local c = f.c[math.ceil(i * 6 / n)]
		f.bands[i] = {a, b, 2.1 / n}
		ribbon(f, a, b, seq(c), 1, .15, 1, .6)
	end
end, move = function(f, dt, s)
	for i, q in f.bands do
		local y, x = sin(f.t * 11 + i * .7) * (if s.flow then .8 else .45) - .4, i * q[3] - 1.05
		q[1].Position, q[2].Position = V(x - q[3], y, .5), V(x, y, .5)
	end
end, puff = scatter(P.Ball, V(.45, .45, .45), M.Neon)}

LOOK.clones = {c = {RGB(24, 20, 38), RGB(96, 60, 160), RGB(50, 36, 86)}, mark = V(1.3, 2.2, .04), make = function(f)
	f.men = {}
	for i = 1, if f.detail < .4 then 1 elseif f.detail < .7 then 2 else 4 do f.men[i] = {parts = {}, left = 0} end
	emitter(f, SMOKE, seq(f.c[1], f.c[2]), 14, .7, .7, 1.7, {glow = 0, tr = NS(.55, 1)})
	emitter(f, SMOKE, seq(f.c[2]), 12, .6, 1, 2, {glow = .5, tr = NS(.6, 1), flow = true})
end, move = function(f, dt, s)
	for _, m in f.men do
		if m.left > 0 then
			m.left -= dt
			for _, p in m.parts do
				if m.left <= 0 then p.CFrame = AWAY else p.Transparency = if s.cam and (p.CFrame.Position - s.cam).Magnitude < 9 then 1 else 1 - .72 * m.left / m.life end
			end
		end
	end
	f.gone = (f.gone or 0) + s.v * dt
	if s.on and f.gone > f.reach / (#f.men + .5) then f:clone(s) end
end, puff = function(f, s) f:clone(s) f:emit(1, 10) end}
function Fx:clone(s)
	self.gone = 0
	local m
	for _, q in self.men or {} do if not m or q.left < m.left then m = q end end
	if not m or not s.body then return end
	m.life = clamp(self.len / math.max(8, s.v), .15, .8)
	m.left = m.life
	for i, q in s.body() do
		if self.detail < .7 and i % 2 == 0 and i > 3 then continue end
		local p = m.parts[i]
		if not p then p = part(self, P.Block, V(1, 1, 1), if i % 3 == 0 then self.c[2] else self.c[1], M.SmoothPlastic) m.parts[i] = p end
		p.Size, p.CFrame, p.Transparency = q[2], q[1], .28
	end
end

LOOK.dragon = {c = {RGB(70, 255, 190), RGB(20, 170, 255), RGB(225, 255, 240)}, mark = V(1.9, .3, .1), make = function(f)
	local n = if f.detail < .4 then 6 elseif f.detail < .7 then 8 else 13
	f.scales = {}
	for i = 1, n do
		local r = 1.05 * (1 - i / (n + 2)) + .18
		f.scales[i] = {part(f, P.Ball, V(r, r, r), f.c[1]:Lerp(f.c[2], i / n), M.Neon, .3), if i % 2 == 0 and f.detail >= .7 then part(f, P.Block, V(.1, r * .9, r * .7), f.c[3], M.Neon, .25) else nil}
	end
	f.head = {{part(f, P.Block, V(1.05, .8, 1.35), f.c[1], M.Neon, .15), CF()}, {part(f, P.Block, V(.75, .28, .95), f.c[2], M.Neon, .15), CF(0, -.42, -.75) * CFrame.Angles(-.22, 0, 0)},
		{part(f, P.Block, V(.75, .3, .95), f.c[1], M.Neon, .15), CF(0, -.02, -.9)}}
	for x = -1, 1, 2 do
		table.insert(f.head, {part(f, P.Block, V(.14, .14, 1), f.c[3], M.Neon), CF(.34 * x, .5, .55) * CFrame.Angles(.55, -.25 * x, 0)})
		table.insert(f.head, {part(f, P.Ball, V(.26, .26, .26), RGB(255, 236, 90), M.Neon), CF(.4 * x, .2, -.5)})
	end
	emitter(f, GLOW, seq(f.c[1], f.c[2]), 16, .6, 1.2, .1, {tr = NS(.6, 1)})
	emitter(f, FIRE, seq(f.c[3], f.c[1]), 22, .5, 1.1, .2, {flow = true})
end, move = function(f, dt, s)
	local n, gap = #f.scales, f.len / (#f.scales + 4) * (if s.flow then 1.1 else 1)
	local function at(i)
		if f.fin then                                 -- the finish: climbs in circles around the runner
			local u = f.fin.t * 3.4 - i * .16
			local h = clamp(f.fin.t * 4 - i * .28, 0, 9)
			return s.pos + V(cos(u) * 4, h - 2, sin(u) * 4), V(-sin(u), .3, cos(u))
		end
		local p, d = along(f, s.pos, 2.2 + i * gap)
		local w = sin(f.t * 6 - i * .55)
		return p + s.side * w * .8 * math.min(1, i / 3 + .3) + s.up * (cos(f.t * 6 - i * .55) * .4 - .6), (d or s.dir) + s.side * cos(f.t * 6 - i * .55) * .35
	end
	if not s.on and not f.fin then
		for _, q in f.scales do q[1].CFrame = AWAY if q[2] then q[2].CFrame = AWAY end end
		for _, q in f.head do q[1].CFrame = AWAY end
		return
	end
	local p, d = at(0)
	local c = look(p, d.Unit, s.up)
	for _, q in f.head do q[1].CFrame = c * q[2] end
	for i, q in f.scales do
		local a, b = at(i)
		local o = look(a, b.Unit, s.up)
		q[1].CFrame = o
		if q[2] then q[2].CFrame = o * CF(0, q[1].Size.X * .6, 0) end
	end
end, puff = function(f, s, n) f:emit(1, n) f:emit(2, n) end}

LOOK.hole = {c = {RGB(255, 170, 70), RGB(150, 90, 255), RGB(255, 240, 210)}, mark = V(1.6, 1.6, .04), make = function(f)
	f.core = part(f, P.Ball, V(1.9, 1.9, 1.9), Color3.new(), M.SmoothPlastic)
	f.halo = part(f, P.Ball, V(2.3, 2.3, 2.3), f.c[2], M.ForceField, .2)
	f.disc = {}
	for i = 1, if f.detail < .7 then 1 else 2 do                       -- the glowing disc: circles of beams around the core
		local p = part(f, P.Block, V(.1, .1, .1), f.c[i], M.Neon, 1)
		local r = 1.5 + i * .45
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.CFrame, b.CFrame, a.Parent, b.Parent = CFrame.fromMatrix(V(-r, 0, 0), V(0, 0, 1), V(0, 1, 0)), CFrame.fromMatrix(V(r, 0, 0), V(0, 0, 1), V(0, 1, 0)), p, p
		for g = -1, 1, 2 do
			local e = Instance.new("Beam")
			e.Attachment0, e.Attachment1, e.Color, e.Width0, e.Width1, e.CurveSize0, e.CurveSize1, e.LightEmission, e.FaceCamera, e.Segments, e.Transparency, e.Parent =
				a, b, seq(f.c[1], f.c[3], f.c[2]), .55, .55, r * 4 / 3 * g, -r * 4 / 3 * g, 1, true, 14, NS(.1), p
		end
		f.disc[i] = p
	end
	f.suck = emitter(f, SPARK, seq(f.c[3], f.c[2]), 40, .5, .5, .05, {inward = true, at = f.core, speed = NumberRange.new(4, 7), spread = Vector2.new(0, 0)})
	ribbon(f, att(f.root, 0, .9, 0), att(f.root, 0, .7, 0), seq(f.c[1], f.c[2]), 1, .4, .8)
	ribbon(f, att(f.root, 0, -1.5, 0), att(f.root, 0, -1.7, 0), seq(f.c[2], f.c[1]), 1, .4, .8)
end, move = function(f, dt, s)
	local want = s.pos - s.dir * 4.2 - s.up * .8
	f.at = if f.at and (f.at - want).Magnitude < 9 then f.at:Lerp(want, 1 - math.exp(-11 * dt)) else want
	local k = (if s.flow then 1.3 else 1) * (1 + .05 * sin(f.t * 8))
	if f.fin then
		local u = f.fin.t                             -- the finish: swells, collapses, blows out
		f.at = s.pos + V(0, 6, 0)
		k = if u < 1.4 then 1 + u * 1.6 elseif u < 1.7 then math.max(.05, 3.2 - (u - 1.4) * 10.6) else 0
		if u >= 1.7 and not f.fin.blown then f.fin.blown = true f:shock(f.at, V(0, 1, 0), 16) f:shock(f.at, s.dir, 13) f:puff(s, 18) end
	elseif not s.on then
		k = 0
	end
	f.core.Size, f.halo.Size = V(1.9, 1.9, 1.9) * math.max(.05, k), V(2.4, 2.4, 2.4) * math.max(.05, k)
	local c = if k > 0 then CF(f.at) else AWAY
	f.core.CFrame, f.halo.CFrame = c, c
	for i, p in f.disc do p.CFrame = c * CFrame.Angles(.35 * (if i == 1 then 1 else -1.6), f.t * 5, .3 * sin(f.t + i)) end
end, puff = scatter(P.Ball, V(.4, .4, .4), M.Neon, {grav = -14})}

LOOK.phoenix = {c = {RGB(255, 226, 110), RGB(255, 122, 24), RGB(226, 38, 18)}, mark = V(2.4, .5, .06), make = function(f)
	f.wings = {}
	local n = if f.detail < .4 then 3 elseif f.detail < .7 then 4 else 6
	for g = -1, 1, 2 do
		for i = 1, n do
			local u = (i - 1) / (n - 1)
			table.insert(f.wings, {part(f, P.Block, V(.62 - .2 * u, 1.5 + 1.5 * sin(.5 + u * 2.2), .09), f.c[1]:Lerp(f.c[3], u), M.Neon, .3), g, u})
		end
	end
	for x = -1, 1 do ribbon(f, att(f.root, x * .35 - .1, -1.1, .3), att(f.root, x * .35 + .1, -1.1, .3), seq(f.c[1], f.c[2], f.c[3]), 1.4, .1, .7 + .3 * (1 - math.abs(x))) end
	emitter(f, FIRE, seq(f.c[1], f.c[2], f.c[3]), 26, .5, 1.2, .2, {pull = V(0, 8, 0)})
	emitter(f, SPARK, seq(f.c[1]), 20, .8, .4, 0, {flow = true, speed = NumberRange.new(3, 9)})
end, move = function(f, dt, s)
	local big, pos = if s.flow then 1.2 else 1, s.pos
	if f.fin then
		big = 1 + 1.1 * math.min(1, f.fin.t)          -- the finish: huge wings lift off in a column of fire
		pos += V(0, math.max(0, f.fin.t - .8) * 7, 0)
		f:emit(1, 2)
	end
	local on = s.on or f.fin
	local back = look(pos - s.dir * .75 + s.up * .45, s.dir, s.up)
	local beat = sin(f.t * (if s.state == "air" then 7 else 11)) * (if s.state == "air" then .35 else .22)
	for _, q in f.wings do
		local p, g, u = q[1], q[2], q[3]
		-- feathers hang down and out from the shoulders, so nothing rises over the runner's head
		local a = (.42 + u * 1.02 + beat * (.4 + u)) * g
		p.CFrame = if on then back * CFrame.Angles(0, -.4 * g, 0) * CFrame.Angles(0, 0, a) * CF((.35 + u * .5) * g * big, -p.Size.Y * .5 * big, u * .25) else AWAY
	end
end, puff = function(f, s, n) f:emit(1, n * 2) f:emit(2, n) end}

local function rift(f, pos, face, h, life, turn)
	local c = CFrame.lookAt(pos, pos + face) * CFrame.Angles(0, 0, turn)
	local a = bit(f, {size = V(.75, h, .06), color = f.c[math.random(2)], pos = pos, turn = c.Rotation * CF(), grow = "open", life = life, tr = .05})
	if a then bit(f, {size = V(.4, h * .86, .1), color = RGB(6, 2, 14), mat = M.SmoothPlastic, pos = pos, turn = c.Rotation, grow = "open", life = life}) end
end
LOOK.tear = {c = {RGB(255, 60, 220), RGB(90, 255, 250), RGB(140, 60, 255)}, mark = V(.35, 2.8, .06), every = .085, make = function(f)
	f.crack = bolt(f, if f.detail < .7 then 4 else 8, f.c[1], .28)
	emitter(f, SPARK, seq(f.c[2], f.c[1]), 18, .5, .35, 0, {speed = NumberRange.new(2, 6)})
	emitter(f, GLOW, seq(f.c[3]), 10, .5, 1.8, .3, {flow = true, tr = NS(.6, 1)})
end, drop = function(f, s)
	rift(f, s.pos - s.dir * 1.8 + s.side * rnd(-1.3, 1.3) - s.up * rnd(.2, 1.2), s.dir, rnd(1.8, 3.2) * (if s.flow then 1.3 else 1), rnd(.45, .7), rnd(-.7, .7))
end, move = function(f, dt, s)
	f.crackle = (f.crackle or 0) - dt
	if f.crackle <= 0 or s.on ~= f.wasOn then f.crackle, f.wasOn = .09, s.on moveBolt(f, f.crack, s, .7, f.len) end
	if f.fin and f.fin.t < 2 then                    -- the finish: the air around the runner splits open
		f.fin.n = (f.fin.n or 0) + dt
		if f.fin.n > .07 then
			f.fin.n = 0
			local a = f.fin.t * 5.3
			local o = V(cos(a), 0, sin(a))
			rift(f, s.pos + o * 4.5 + V(0, rnd(-1, 4), 0), o, rnd(3, 5), .8, rnd(-.5, .5))
		end
	end
end, puff = function(f, s, n)
	for i = 1, math.ceil(n / 3) do rift(f, s.pos - s.dir * 1.2 + near(1.6), s.dir, 2.4, .4, rnd(0, 3)) end
	f:emit(1, n)
end}

LOOK.royal = {c = {RGB(255, 210, 60), RGB(255, 246, 190), RGB(214, 150, 20)}, mark = V(.9, .9, .06), every = .11, make = function(f)
	for x = -1, 1, 2 do ribbon(f, att(f.root, x * .75, -.2, 0), att(f.root, x * .75, -.75, 0), seq(f.c[2], f.c[1], f.c[3]), 1, .1, 1, .7) end
	emitter(f, SPARK, seq(f.c[2]), 16, .7, .5, 0, {})
end, drop = function(f, s)
	bit(f, {shape = P.Cylinder, size = V(.1, .62, .62), color = f.c[1], mat = M.Metal, pos = s.pos - s.dir * 1.4 + near(.8), vel = s.dir * s.v * .4 + V(0, 6, 0), grav = 22, spin = V(0, 12, 3), life = .7})
end, puff = scatter(P.Cylinder, V(.1, .7, .7), M.Metal)}

-- from the season track
LOOK.tumble = {c = {RGB(255, 170, 70), RGB(255, 70, 170), RGB(255, 226, 150)}, mark = V(.7, .7, .06), every = .16, make = function(f)
	ribbon(f, att(f.root, 0, -.4, 0), att(f.root, 0, -1.3, 0), seq(f.c[1], f.c[2]), .7, .4, .7)
	emitter(f, SMOKE, seq(RGB(220, 180, 130)), 14, .6, .8, 1.8, {tr = NS(.7, 1), glow = .1})
end, drop = function(f, s)
	local r = rnd(.7, 1.2)
	for i = 1, 3 do bit(f, {size = V(.12, r * 1.5, r * 1.5), color = f.c[i], tr = .25, pos = s.pos - s.dir * 1.6 + s.side * rnd(-1.4, 1.4) - s.up * 1.7, turn = CFrame.Angles(0, i * 1.05, .3 * i), vel = s.dir * s.v * .45 + V(0, 9, 0), grav = 34, spin = V(-9, 0, 0), life = .75}) end
end, puff = scatter(P.Block, V(.12, .9, .9), M.Neon)}
LOOK.sunset = {c = {RGB(255, 190, 80), RGB(255, 90, 90), RGB(150, 60, 190)}, mark = V(1.4, .25, .06), make = function(f)
	local c = {RGB(255, 222, 120), RGB(255, 170, 70), RGB(255, 100, 80), RGB(230, 60, 130), RGB(120, 50, 180)}
	for i = 1, 5 do ribbon(f, att(f.root, 0, 1.5 - i * .5, 0), att(f.root, 0, 1.08 - i * .5, 0), seq(c[i]), 1, .1, 1 - i * .08) end
end, puff = scatter(P.Block, V(1.1, .16, .3), M.Neon)}
LOOK.rails = {c = {RGB(80, 235, 255), RGB(255, 70, 180), RGB(190, 120, 255)}, mark = V(.2, 1.6, .06), every = .07, make = function(f)
	for x = -1, 1, 2 do ribbon(f, att(f.root, x * 1.1, -2.2, 0), att(f.root, x * 1.1, -2.5, 0), seq(if x < 0 then f.c[1] else f.c[2]), 1, .05, 1) end
	emitter(f, SPARK, seq(f.c[1], f.c[2]), 16, .4, .4, 0, {at = f.feet})
end, drop = function(f, s)
	bit(f, {size = V(2.9, .12, .4), color = f.c[3], tr = .15, pos = s.pos - s.dir * 1.6 - s.up * 2.5, turn = look(Vector3.zero, s.dir, s.up).Rotation, life = .55})
end, puff = scatter(P.Block, V(.14, .14, 1.3), M.Neon)}
LOOK.dawn = {c = {RGB(255, 214, 110), RGB(255, 120, 90), RGB(255, 246, 214)}, mark = V(1, 1, .06), every = .1, make = function(f)
	ribbon(f, att(f.root, 0, .7, 0), att(f.root, 0, -.7, 0), seq(f.c[3], f.c[1], f.c[2]), 1, .2, 1)
	emitter(f, SPARK, seq(f.c[1]), 30, .8, .55, 0, {pull = V(0, 5, 0)})
	f.sun = part(f, P.Ball, V(1.8, 1.8, 1.8), f.c[1], M.Neon, .35)
end, drop = function(f, s)
	local a = rnd(0, 6.28)
	bit(f, {size = V(.14, 1.3, .14), color = f.c[math.random(3)], pos = s.pos - s.dir * 2.2 + (s.side * cos(a) + s.up * sin(a)) * 1.5, turn = look(Vector3.zero, s.dir, s.up).Rotation * CFrame.Angles(0, 0, a - 1.57), vel = (s.side * cos(a) + s.up * sin(a)) * 5, life = .5})
end, move = function(f, _, s)
	f.sun.CFrame = if s.on and s.v > 3 then CF(s.pos - s.dir * 2.6 + s.up * (.5 + .3 * sin(f.t * 2))) else AWAY
end, puff = scatter(P.Ball, V(.5, .5, .5), M.Neon)}
Effects.LOOK = LOOK

-- ------------------------------------------------------------------ the shared behaviour
function Effects.new(key, parent, detail)
	local L = LOOK[key]
	if not L then return nil end
	local f = setmetatable({key = key, L = L, c = L.c, detail = detail, ribbons = {}, emitters = {}, bits = {}, rings = {}, path = {}, marks = {}, markN = 0, t = 0, beat = 0, slow = 0, due = 0, wallT = 0,
		len = 5, reach = 13, max = math.floor(8 + 30 * detail)}, Fx)
	f.folder = Instance.new("Folder")
	f.folder.Name = "Effect"
	f.root, f.feet, f.free = part(f, P.Block, V(.2, .2, .2), f.c[1], M.Neon, 1), part(f, P.Block, V(.8, .1, .8), f.c[1], M.Neon, 1), part(f, P.Block, V(.1, .1, .1), f.c[1], M.Neon, 1)
	f.free.CFrame = CF()                           -- attachments on it can be placed in world space
	L.make(f)
	f.spark = emitter(f, SPARK, seq(table.unpack(f.c, 1, 3)), 70, .35, .45, 0, {at = f.feet, speed = NumberRange.new(9, 20), spread = Vector2.new(70, 70), pull = V(0, -45, 0), grind = true})
	f.folder.Parent = parent
	return f
end
function Fx:emit(i, n) local q = self.emitters[i] if q then q.e:Emit(math.max(1, math.floor(n * self.detail))) end end
function Fx:puff(s, n) self.L.puff(self, s, math.max(2, math.ceil(n * self.detail))) end
function Fx:shock(pos, up, r) ring(self, pos, up, r, seq(self.c[1], self.c[2]), .45, .8) end

function Fx:update(dt, s)
	self.t += dt
	s.side = if math.abs(s.dir:Dot(s.up)) > .98 then V(1, 0, 0) else s.dir:Cross(s.up).Unit
	self.reach = s.reach or 13
	history(self, s.pos)
	-- longer and brighter with speed; FLOW STATE is the strongest look
	local k = if s.flow then 1 else s.k
	self.len = (.35 + .65 * k) * self.reach
	self.root.CFrame, self.feet.CFrame = look(s.pos, s.dir, s.up), CF(s.pos - s.up * 2.6)
	self.slow -= dt
	if self.slow <= 0 or s.on ~= self.was then      -- ten times a second is plenty for these
		if self.was and not s.on then for _, q in self.ribbons do q.t:Clear() end end
		self.slow, self.was = .1, s.on
		local most, wide = self.len / math.max(6, s.v), if s.flow then 1.35 else .55 + .45 * k
		for _, q in self.ribbons do
			q.t.Enabled, q.t.Lifetime, q.t.WidthScale = s.on and s.v > 3, clamp(most * q.len, .06, 1.2), NS(q.w * wide, q.w * .1)
			q.t.Transparency, q.t.Brightness = NS(clamp(q.tr + .3 * (1 - k), 0, .95), 1), if s.flow then 2.2 else .8 + .8 * k
		end
		for _, q in self.emitters do
			local on = s.on and (not q.flow or s.flow) and (not q.grind or s.state == "rail")
			local life = math.min(q.life, self.reach / math.max(6, s.v))
			q.e.Enabled, q.e.Rate, q.e.Lifetime = on == true, q.rate * self.detail * (.3 + .7 * k) * (if s.flow then 1.4 else 1), NumberRange.new(life * .5, life)
			q.e.Size = NS(q.a * (.65 + .35 * k) * (if s.flow then 1.2 else 1), q.b * (.65 + .35 * k))
		end
	end
	if self.L.drop and s.on and s.v > 4 then
		self.due += dt * (.4 + .6 * k) * (if s.flow then 1.4 else 1) * (.35 + .65 * self.detail)
		local n = 0
		while self.due > self.L.every and n < 3 do self.due -= self.L.every n += 1 self.L.drop(self, s) end
		if n == 3 then self.due = 0 end
	end
	if s.state == "wall" and s.wall and s.on then    -- glowing marks on the wall
		self.wallT -= dt
		if self.wallT <= 0 then self.wallT = .09 / math.max(.35, self.detail) self:mark(s) end
	end
	for _, m in self.marks do
		if m.left > 0 then
			m.left -= dt
			m.p.Transparency = clamp(1 - m.left / 1.3, .1, 1)
			if m.left <= 0 then m.p.CFrame = AWAY end
		end
	end
	if self.fin then
		self.fin.t += dt
		if self.fin.t > 3 then self.fin = nil end
	end
	if self.L.move then self.L.move(self, dt, s) end
	moveBits(self, dt, s)
	moveRings(self, dt)
end
function Fx:mark(s)
	self.markN = self.markN % math.max(4, math.floor(14 * self.detail)) + 1
	local m = self.marks[self.markN]
	if not m then m = {p = part(self, P.Block, self.L.mark, self.c[1])} self.marks[self.markN] = m end
	m.left, m.p.Color, m.p.Size = 1.3, self.c[self.markN % #self.c + 1], self.L.mark
	local at = s.pos - s.wall * 1.12 - s.up * rnd(.6, 1.6)
	m.p.CFrame = look(at, s.wall, s.up) * CFrame.Angles(0, 0, rnd(-.25, .25))
end
function Fx:event(name, s, val)
	if name == "dash" then
		self:puff(s, 12)
		ring(self, s.pos - s.dir * 1, s.dir, 3.2, seq(self.c[2], self.c[1]), .3, .5)
	elseif name == "djump" then ring(self, s.pos - s.up * 2.4, s.up, 3.6, seq(self.c[1], self.c[3]), .35, .45)
	elseif name == "land" and (val or 0) > 3 then
		self:shock(s.pos - s.up * 2.5, s.up, 4 + math.min(6, val * .6))
		if val > 6 then self:puff(s, 8) end
	elseif name == "slamhit" then self:shock(s.pos - s.up * 2.5, s.up, 10) self:puff(s, 14)
	elseif name == "flow" then self:puff(s, 16)
	elseif name == "respawn" then table.clear(self.path) for _, q in self.ribbons do q.t:Clear() end
	end
end
Effects.LEGEND = {dragon = true, hole = true, phoenix = true, tear = true}
function Fx:finish(s)
	if not Effects.LEGEND[self.key] then return end
	self.fin = {t = 0}
	self:shock(s.pos - s.up * 2.5, s.up, 9)
	self:puff(s, 14)
end
function Fx:count() return #self.folder:GetDescendants() end
function Fx:destroy() self.folder:Destroy() end
return Effects
