--!nocheck
-- How the tag cosmetics and season rewards look and sound. Drawn on each player's own device, only for show: nothing here
-- touches movement, reach or how well someone can be seen. Everything is in studs with Y up.
local Http = game:GetService("HttpService")
local P = script.Parent
local C, Audio, Build = require(P.TagShopConfig), require(P.Audio), require(P.Build)
local V, CF, RGB, ANG = Vector3.new, CFrame.new, Color3.fromRGB, CFrame.Angles
local sin, cos, clamp, TAU, M, T = math.sin, math.cos, math.clamp, math.pi * 2, Enum.Material, Enum.PartType
local NS, NR, CS = NumberSequence.new, NumberRange.new, ColorSequence.new
local AWAY = CF(0, 60000, 0)
local TEX = "rbxasset://textures/particles/"
local SPARK, SMOKE, FIRE, GLOW = TEX .. "sparkles_main.dds", TEX .. "smoke_main.dds", TEX .. "fire_main.dds", TEX .. "forcefield_glow_main.dds"
local function rnd(a, b) return a + (b - a) * math.random() end
local PINK, CYAN, GOLD, ICE, DARK, WHITE = RGB(255, 60, 170), RGB(70, 235, 255), RGB(255, 205, 70), RGB(170, 230, 255), RGB(24, 22, 34), Color3.new(1, 1, 1)
local Flair = {detail = 1}

function Flair.wear(plr)                         -- what a player has on
	local s = plr and plr:GetAttribute("Wear") or ""
	if s == "" then return {} end
	Flair.read = Flair.read or {}
	local t = Flair.read[s]
	if not t then
		local ok, v = pcall(function() return Http:JSONDecode(s) end)
		t = if ok and type(v) == "table" then v else {}
		Flair.read[s] = t
	end
	return t
end
local function make(shape, size, color, mat, tr, parent)
	local p = Instance.new("Part")
	p.Shape, p.Size, p.Color, p.Material, p.Transparency = shape, size, color, mat or M.Neon, tr or 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.CFrame, p.Parent = true, false, false, false, false, AWAY, parent
	return p
end

-- ------------------------------------------------------------------ loose pieces that fly, fall, grow or wait, from one shared pool
local bits, MAX = {}, 110
local folder
local function bit(at, o)                        -- at: CFrame. o: {size, color, mat, tr, shape, vel, grav, spin, life, wait, grow, pull}
	if not folder or not folder.Parent then folder = Instance.new("Folder") folder.Name, folder.Parent = "Flair", workspace table.clear(bits) end
	local shape, b = o.shape or T.Block, nil
	for _, q in bits do if q.left <= 0 and q.shape == shape then b = q break end end
	if not b then
		if #bits >= MAX * Flair.detail then return end
		b = {p = make(shape, V(1, 1, 1), WHITE, nil, 0, folder), shape = shape, left = 0}
		table.insert(bits, b)
	end
	b.p.Material, b.p.Color, b.p.Transparency, b.p.CFrame = o.mat or M.Neon, o.color, 1, AWAY
	b.cf, b.size, b.tr, b.vel, b.grav, b.spin, b.life, b.left, b.wait, b.grow, b.pull = at, o.size, o.tr or 0, o.vel or Vector3.zero, o.grav or 0, o.spin, o.life, o.life, o.wait or 0, o.grow, o.pull
end
local function each(n) return math.max(1, math.floor(n * (.35 + .65 * Flair.detail))) end
function Flair.update(dt)
	for _, b in bits do
		if b.left > 0 then
			if b.wait > 0 then b.wait -= dt continue end
			b.left -= dt
			if b.left <= 0 then b.p.CFrame = AWAY continue end
			local u = 1 - b.left / b.life
			b.vel -= V(0, b.grav * dt, 0)
			if b.pull then b.cf += (b.pull - b.cf.Position) * math.min(1, dt * (2 + u * 14)) end
			b.cf += b.vel * dt
			if b.spin then b.cf *= ANG(b.spin.X * dt, b.spin.Y * dt, b.spin.Z * dt) end
			local s = if b.grow == "in" then math.min(1, u * 8) elseif b.grow == "out" then u ^ .5 else 1 - u * u * .8
			b.p.Size = if b.grow == "ring" then V(b.size.X, math.max(.05, b.size.Y * u ^ .5), math.max(.05, b.size.Z * u ^ .5)) else (b.size * s):Max(V(.05, .05, .05))
			b.p.Transparency = b.tr + (1 - b.tr) * u ^ 3
			b.p.CFrame = b.cf
		end
	end
end
local FLAT = ANG(0, 0, TAU / 4)                   -- a cylinder lying down as a disc
local function burst(at, n, color, size, speed, o)
	o = o or {}
	for i = 1, each(n) do
		local a, up = rnd(0, TAU), rnd(o.low or -.2, 1)
		bit(CF(at) * ANG(rnd(0, 6), rnd(0, 6), 0), {size = size * rnd(.6, 1.2), color = if type(color) == "table" then color[i % #color + 1] else color, mat = o.mat, vel = V(cos(a), up * (o.up or 1), sin(a)) * speed * rnd(.4, 1), grav = o.grav or 30, spin = V(rnd(-9, 9), rnd(-9, 9), 0), life = rnd(.5, 1) * (o.life or 1), shape = o.shape, tr = o.tr, wait = o.wait})
	end
end
local function disc(at, r, color, life, wait) bit(CF(at) * FLAT, {shape = T.Cylinder, size = V(.12, r * 2, r * 2), color = color, tr = .45, life = life or .5, grow = "ring", wait = wait}) end
local function column(at, h, w, color, life, wait) bit(CF(at + V(0, h / 2, 0)) * FLAT, {shape = T.Cylinder, size = V(h, w, w), color = color, tr = .5, life = life, wait = wait}) end
local function hoop(at, r, n, color, life, wait, size, pull)      -- a ring of small blocks
	for i = 1, each(n) do
		local a = i / each(n) * TAU
		bit(CF(at + V(cos(a) * r, 0, sin(a) * r)) * ANG(0, -a, 0), {size = size or V(.2, .2, r * TAU / n), color = color, life = life, wait = wait, pull = pull})
	end
end

-- ------------------------------------------------------------------ what happens to whoever is tagged. at: the middle of the body
local FX = {}
Flair.FX = FX
function FX.freeze(at)
	bit(CF(at) * ANG(0, .4, 0), {size = V(4, 6, 4), color = ICE, mat = M.Glass, tr = .35, life = .75, grow = "in"})
	for i = 0, 5 do bit(CF(at + V(cos(i) * 2.4, -2.4, sin(i) * 2.4)) * ANG(sin(i) * .5, i, cos(i) * .5), {size = V(.7, 3.2, .7), color = WHITE, mat = M.Ice, life = .8, grow = "in"}) end
	burst(at, 24, {ICE, WHITE}, V(.7, .9, .3), 17, {mat = M.Ice, wait = .6, life = .9})
end
function FX.confetti(at)
	burst(at, 44, {PINK, CYAN, GOLD, RGB(90, 255, 150), RGB(170, 110, 255)}, V(.45, .06, .3), 22, {grav = 24, up = 1.7, mat = M.SmoothPlastic, life = 1.7})
	disc(at - V(0, 2.4, 0), 6, WHITE, .4)
end
function FX.bolt(at)
	local top, a = at + V(0, 34, 0), at + V(0, 34, 0)
	for i = 1, 8 do
		local b = top:Lerp(at, i / 8) + (if i < 8 then V(rnd(-2, 2), 0, rnd(-2, 2)) else Vector3.zero)
		bit(CFrame.lookAt((a + b) / 2, b), {size = V(.5, .5, (a - b).Magnitude + .3), color = if i % 2 == 0 then WHITE else RGB(130, 190, 255), life = .32})
		a = b
	end
	burst(at, 22, {RGB(160, 210, 255), GOLD}, V(.16, .16, 1), 26, {life = .6})
	disc(at - V(0, 2.6, 0), 8, RGB(130, 190, 255), .4)
end
function FX.pixel(at)
	for i = 1, each(40) do
		local o = V(rnd(-1.2, 1.2), rnd(-2.6, 2.6), rnd(-.9, .9))
		bit(CF(at + o), {size = V(.6, .6, .6), color = ({PINK, CYAN, GOLD, RGB(120, 255, 120)})[i % 4 + 1], vel = o * 4 + V(0, 5, 0), grav = 6, life = rnd(.6, 1.3)})
	end
end
function FX.void(at)
	bit(CF(at), {shape = T.Ball, size = V(4.6, 4.6, 4.6), color = Color3.new(), mat = M.SmoothPlastic, life = 1.1, grow = "in"})
	for k = 0, 2 do hoop(at + V(0, k * .5 - .5, 0), 6 - k, 14, if k == 1 then RGB(255, 170, 80) else RGB(150, 70, 255), .9, k * .08, V(.2, .2, 1.4), at) end
	disc(at, 7, RGB(150, 70, 255), .5, .8)
end
function FX.lasso(at)
	for k = 0, 2 do hoop(at + V(0, 4 - k * 2.2, 0), 4.2, 16, if k == 1 then CYAN else PINK, .55, k * .1, V(.22, .22, 1.7), at + V(0, 1 - k, 0)) end
	column(at - V(0, 2.6, 0), 26, .35, PINK, .5, .1)
	burst(at, 18, {PINK, CYAN}, V(.18, .18, 1), 18, {wait = .45, life = .6})
end
function FX.stampede(at)
	for i = 1, each(26) do
		local x, z = rnd(-3, 3), rnd(-9, -6)
		bit(CF(at + V(x, rnd(-2.4, 0), z)), {shape = T.Ball, size = V(1, 1, 1) * rnd(1.2, 2.4), color = ({RGB(232, 180, 120), PINK, RGB(255, 140, 90)})[i % 3 + 1], mat = if i % 3 == 0 then M.Sand else M.Neon, tr = .45, vel = V(0, rnd(0, 4), rnd(18, 28)), life = rnd(.5, .9), wait = rnd(0, .25)})
	end
end
function FX.highnoon(at)
	bit(CF(at - V(0, 1, 0)), {shape = T.Ball, size = V(7, 7, 7), color = RGB(255, 170, 40), tr = .55, vel = V(0, 7, 0), life = 1.2, grow = "in"})
	for i = 0, 11 do local a = i / 12 * TAU bit(CF(at + V(0, 3, 0)) * ANG(0, 0, a) * CF(0, 6, 0), {size = V(.4, 3, .4), color = GOLD, vel = V(-sin(a), cos(a) + .6, 0) * 7, life = .9, wait = .15}) end
	disc(at - V(0, 2.6, 0), 9, GOLD, .6)
end

-- ------------------------------------------------------------------ arriving in a match. at: the feet
local ENTER = {}
Flair.ENTER = ENTER
function ENTER.beam(at) column(at, 40, 4.4, CYAN, .8) column(at, 40, 2, WHITE, .6) for i = 0, 3 do hoop(at + V(0, i * 1.6, 0), 2.6, 12, CYAN, .6, i * .1) end end
function ENTER.smokebomb(at) for i = 1, each(20) do local a = i * 2.4 bit(CF(at + V(cos(a) * 1.4, rnd(0, 3), sin(a) * 1.4)), {shape = T.Ball, size = V(1, 1, 1) * rnd(2, 3.4), color = if i % 3 == 0 then RGB(120, 110, 150) else RGB(70, 70, 86), mat = M.SmoothPlastic, tr = .4, vel = V(cos(a), .6, sin(a)) * 5, life = rnd(.5, 1)}) end end
function ENTER.portal(at)
	for i = 1, each(22) do local a = i / each(22) * TAU bit(CF(at + V(cos(a) * 3, 3 + sin(a) * 3.4, 1.6)) * ANG(0, 0, a), {size = V(.4, 1, .4), color = if i % 2 == 0 then RGB(170, 80, 255) else CYAN, life = 1, spin = V(0, 0, 4)}) end
	bit(CF(at + V(0, 3, 1.7)) * ANG(0, TAU / 4, 0), {shape = T.Cylinder, size = V(.1, 6, 6), color = RGB(60, 20, 110), tr = .35, life = .9, grow = "in"})
end
function ENTER.saloon(at)
	for s = -1, 1, 2 do bit(CF(at + V(s * 1.5, 3, -2)) * ANG(0, s * .9, 0), {size = V(2.8, 4, .25), color = RGB(130, 78, 44), mat = M.WoodPlanks, vel = V(s * 3, 0, 0), spin = V(0, s * 2, 0), life = 1}) end
	for s = -1, 1, 2 do bit(CF(at + V(s * 3.2, 3.4, -2)), {size = V(.3, 6.8, .3), color = PINK, life = 1}) end
	bit(CF(at + V(0, 6.9, -2)), {size = V(6.8, .4, .4), color = GOLD, life = 1})
end
function ENTER.railway(at)
	for s = -1, 1, 2 do for k = -1, 1, 2 do bit(CF(at + V(k * 1.1, .15, s * 16)), {size = V(.25, .2, 14), color = if k > 0 then PINK else CYAN, vel = V(0, 0, -s * 22), life = .9}) end end
	for i = -4, 4 do bit(CF(at + V(0, .1, i * 2)), {size = V(3.4, .15, .5), color = RGB(170, 90, 255), life = .8, wait = math.abs(i) * .05}) end
end
function ENTER.meteor(at)
	for i = 0, 5 do bit(CF(at + V(26 + i * 2.6, 40 + i * 4, 0)), {shape = T.Ball, size = V(1, 1, 1) * (3.6 - i * .5), color = if i == 0 then RGB(255, 240, 200) else RGB(255, 130 - i * 12, 50), tr = i * .1, vel = V(-26, -40, 0) / .45, life = .5}) end
	disc(at + V(0, .2, 0), 12, RGB(255, 120, 40), .6, .42)
	burst(at + V(0, .5, 0), 28, {RGB(90, 70, 66), RGB(255, 130, 50)}, V(.9, .8, .8), 26, {mat = M.Basalt, low = .3, wait = .42, life = 1.1, up = 1.4})
	column(at, 12, 3, RGB(255, 150, 60), .5, .42)
end

-- ------------------------------------------------------------------ things that stay on: auras and lunge trails, one emitter or ribbon each
local EMIT = {
	pulse = {GLOW, {RGB(255, 40, 60)}, 5, 1.1, 2.4, 3.6, tr = .72, still = true}, storm = {SMOKE, {RGB(90, 96, 120), RGB(130, 150, 255)}, 9, 1.2, 1.4, 2.2, tr = .6}, inferno = {FIRE, {GOLD, RGB(255, 70, 20)}, 16, .6, 1.4, .2, up = 7, tr = .3, feet = true},
	brand = {SPARK, {RGB(255, 90, 30), RGB(255, 200, 60)}, 14, .9, .5, 0, up = 5}, fangs = {SPARK, {PINK, RGB(255, 170, 230)}, 14, .7, .7, 0, orbit = 2},
	mist = {SMOKE, {RGB(150, 215, 255)}, 9, 1.2, 1.2, 2.2, tr = .75, feet = true}, swarm = {SPARK, {RGB(150, 255, 90)}, 12, 1, .4, .2, orbit = 1.8}, starlight = {SPARK, {WHITE, RGB(190, 210, 255)}, 9, 1.4, .6, 0, slow = true},
	desertfly = {SPARK, {RGB(255, 190, 90)}, 10, 1.3, .45, .1, orbit = 2.1}, dustdevil = {SMOKE, {RGB(222, 186, 134)}, 14, .7, .7, 1.7, tr = .6, feet = true, orbit = 1.2}, halo = {SPARK, {GOLD, WHITE}, 14, .9, .4, 0, up = -4, head = true},
	campfire = {FIRE, {RGB(255, 170, 60), RGB(255, 90, 40)}, 8, 1.1, .5, 0, up = 4, feet = true},
	ember = {FIRE, {GOLD, RGB(255, 80, 20)}, 70, .4, 1.4, .1}, slash = {GLOW, {WHITE, ICE}, 30, .25, 1.6, .2, line = {WHITE, ICE}}, volt = {SPARK, {RGB(120, 180, 255), WHITE}, 60, .3, .6, 0, line = {RGB(90, 150, 255), CYAN}}, shade = {SMOKE, {RGB(110, 50, 190), DARK}, 50, .5, 2, 2.8, tr = .4},
	spurs = {SPARK, {GOLD, RGB(255, 150, 40)}, 90, .4, .5, 0, up = 6, feet = true}, neonherd = {SPARK, {PINK, CYAN}, 20, .3, .4, 0, line = {PINK, CYAN}}, wind = {SMOKE, {RGB(230, 200, 150), WHITE}, 60, .5, 1, 2.4, tr = .55}, comet = {FIRE, {WHITE, RGB(90, 160, 255)}, 70, .4, 1.8, .1, line = {WHITE, RGB(60, 120, 255)}},
}
Flair.EMIT = EMIT
local function gradient(c) if #c == 1 then return CS(c[1]) end local k = {} for i, x in c do k[i] = ColorSequenceKeypoint.new((i - 1) / (#c - 1), x) end return CS(k) end

-- ------------------------------------------------------------------ outfits: pieces on the head and the upper body. {on, shape, size, offset, colour, material, flow}
local B, CYL, BALL = T.Block, T.Cylinder, T.Ball
local LIE = ANG(0, 0, TAU / 4)
local function hat(c, band, wide)       -- high and wide enough to sit on top of most hair
	return {{"head", CYL, V(.14, wide + .5, wide + .5), CF(0, .74, 0) * LIE, c, M.Fabric}, {"head", CYL, V(.05, wide + .6, wide + .6), CF(0, .74, 0) * LIE, band, M.Neon, true}, {"head", CYL, V(.8, 1.7, 1.7), CF(0, 1.2, 0) * LIE, c, M.Fabric}, {"head", CYL, V(.2, 1.78, 1.78), CF(0, .92, 0) * LIE, band, M.Neon, true}}
end
local function join(...) local o = {} for _, l in {...} do for _, q in l do o[#o + 1] = q end end return o end
local function coat(c, trim)                     -- a long tail that swings, in three strips
	local o = {{"body", B, V(1.7, .22, .95), CF(0, .82, 0), c, M.Fabric}}
	for i = -1, 1 do o[#o + 1] = {"tail", B, V(.62, 2.5, .1), CF(i * .62, 0, 0), c, M.Fabric, nil, i} o[#o + 1] = {"tail", B, V(.62, .1, .12), CF(i * .62, -1.22, 0), trim, M.Neon, true, i} end
	return o
end
local WEAR = {
	outlaw = join(hat(DARK, PINK, 2.5), {{"head", B, V(1.24, .5, .3), CF(0, -.28, -.52), PINK, M.Neon, true}, {"head", B, V(1.26, .12, .32), CF(0, -.06, -.53), CYAN, M.Neon, true}, {"body", B, V(.5, .5, .06), CF(-.45, .35, -.56), CYAN, M.Neon, true}}),
	duster = join(hat(RGB(214, 178, 122), RGB(255, 140, 60), 2.8), coat(RGB(176, 140, 92), RGB(255, 140, 60)), {{"head", B, V(1.2, .34, .24), CF(0, .14, -.56), RGB(60, 48, 40), M.Metal}, {"head", CYL, V(.1, .34, .34), CF(-.28, .14, -.7) * ANG(0, TAU / 4, 0), CYAN, M.Neon}, {"head", CYL, V(.1, .34, .34), CF(.28, .14, -.7) * ANG(0, TAU / 4, 0), CYAN, M.Neon}}),
	sheriff = join({{"head", CYL, V(.14, 3, 3), CF(0, .74, 0) * LIE, RGB(214, 222, 236), M.Metal}, {"head", CYL, V(.8, 1.7, 1.7), CF(0, 1.2, 0) * LIE, RGB(214, 222, 236), M.Metal}, {"head", CYL, V(.2, 1.78, 1.78), CF(0, .92, 0) * LIE, GOLD, M.Neon, true}},
		{{"body", B, V(.5, .5, .08), CF(-.45, .4, -.58), GOLD, M.Neon, true}, {"body", B, V(.5, .5, .08), CF(-.45, .4, -.58) * ANG(0, 0, TAU / 8), GOLD, M.Neon, true}, {"body", B, V(2.1, .28, 1.12), CF(0, .84, 0), RGB(190, 200, 216), M.Metal}, {"body", B, V(2, .2, 1.1), CF(0, -.72, 0), RGB(190, 200, 216), M.Metal}}),
	bandit = join(hat(RGB(18, 16, 28), RGB(150, 70, 255), 2.3), coat(RGB(22, 20, 34), RGB(150, 70, 255)), {{"head", B, V(1.24, .62, .3), CF(0, -.24, -.52), RGB(22, 20, 34), M.Fabric}, {"head", B, V(1.1, .08, .06), CF(0, .2, -.64), RGB(190, 120, 255), M.Neon, true}}),
	king = join(coat(RGB(120, 16, 50), GOLD), {{"head", CYL, V(.4, 1.9, 1.9), CF(0, .84, 0) * LIE, GOLD, M.Metal}, {"head", BALL, V(.34, .34, .34), CF(0, .86, -.96), PINK, M.Neon, true}, {"body", B, V(2.3, .4, 1.3), CF(0, .9, 0), RGB(245, 240, 232), M.Fabric}}, (function()
		local o = {}
		for i = 0, 6 do local a = i / 7 * TAU o[#o + 1] = {"crown", B, V(.2, .62, .12), CF(cos(a) * .86, 1.35, sin(a) * .86) * ANG(0, -a + TAU / 4, 0), if i % 2 == 0 then GOLD else PINK, M.Neon, true, i} end
		return o
	end)()),
}
Flair.OUTFITS = WEAR

-- ------------------------------------------------------------------ pets and the hoverboard. {shape, size, offset, colour, material, part of the body that moves}
local STEEL, PLATE = RGB(92, 102, 126), RGB(58, 64, 84)
local PET = {
	wolf = {{B, V(1.1, 1.1, 2.6), CF(0, 1.75, 0), STEEL, M.Metal}, {B, V(.2, .12, 2.4), CF(0, 2.36, 0), CYAN, M.Neon}, {B, V(1, .95, 1), CF(0, 2.5, -1.7), STEEL, M.Metal}, {B, V(.52, .45, .8), CF(0, 2.3, -2.5), PLATE, M.Metal},
		{B, V(.2, .16, .06), CF(-.28, 2.68, -2.22), CYAN, M.Neon}, {B, V(.2, .16, .06), CF(.28, 2.68, -2.22), CYAN, M.Neon}, {B, V(.24, .6, .2), CF(-.34, 3.2, -1.5) * ANG(0, 0, .15), PLATE, M.Metal}, {B, V(.24, .6, .2), CF(.34, 3.2, -1.5) * ANG(0, 0, -.15), PLATE, M.Metal},
		{B, V(.28, 1.3, .32), CF(-.36, 1.3, -.95), PLATE, M.Metal, "leg", 0}, {B, V(.28, 1.3, .32), CF(.36, 1.3, -.95), PLATE, M.Metal, "leg", 1}, {B, V(.28, 1.3, .32), CF(-.36, 1.3, .95), PLATE, M.Metal, "leg", 1}, {B, V(.28, 1.3, .32), CF(.36, 1.3, .95), PLATE, M.Metal, "leg", 0},
		{B, V(.24, .24, 1.3), CF(0, 2.1, 1.3), CYAN, M.Neon, "tail"}},
	dillo = {{BALL, V(1.7, 1.5, 2.1), CF(0, 1, 0), RGB(150, 128, 104), M.Metal, "roll"}, {B, V(1.76, .14, .16), CF(0, 1.2, -.5), GOLD, M.Neon, "roll"}, {B, V(1.76, .14, .16), CF(0, 1.3, 0), GOLD, M.Neon, "roll"}, {B, V(1.76, .14, .16), CF(0, 1.2, .5), GOLD, M.Neon, "roll"},
		{B, V(.6, .55, .8), CF(0, .8, -1.25), RGB(120, 100, 84), M.Metal, "tuck"}, {B, V(.12, .12, .06), CF(-.18, .95, -1.66), CYAN, M.Neon, "tuck"}, {B, V(.12, .12, .06), CF(.18, .95, -1.66), CYAN, M.Neon, "tuck"}, {B, V(.2, .2, 1), CF(0, .6, 1.3), RGB(120, 100, 84), M.Metal, "tuck"}},
	hawk = {{B, V(.7, .6, 1.7), CF(0, 0, 0), RGB(52, 44, 78), M.SmoothPlastic}, {B, V(.5, .5, .5), CF(0, .3, -1), RGB(70, 58, 104), M.SmoothPlastic}, {B, V(.16, .16, .36), CF(0, .22, -1.38), GOLD, M.Neon}, {B, V(.6, .08, .8), CF(0, 0, 1.1), PINK, M.Neon},
		{B, V(1.9, .1, .9), CF(-1.2, .1, 0), PINK, M.Neon, "wing", -1}, {B, V(1.9, .1, .9), CF(1.2, .1, 0), PINK, M.Neon, "wing", 1}},
	board = {{B, V(1.5, .24, 4.4), CF(0, 0, 0), DARK, M.Metal}, {B, V(1.6, .1, 4.5), CF(0, -.1, 0), PINK, M.Neon}, {B, V(1.3, .22, .7), CF(0, .16, -2.4) * ANG(.35, 0, 0), DARK, M.Metal}, {CYL, V(.14, .9, .9), CF(0, -.24, -1.3) * LIE, CYAN, M.Neon}, {CYL, V(.14, .9, .9), CF(0, -.24, 1.3) * LIE, CYAN, M.Neon}},
}
Flair.PET = PET
Flair.RIDE_UP = .3                               -- metres the rider stands higher, for the eye only

-- ------------------------------------------------------------------ one player's extras
local Body = {}
Body.__index = Body
function Flair.new(parent, detail)
	local f = setmetatable({folder = Instance.new("Folder"), on = {}, t = 0, detail = detail or 1, k = 0}, Body)
	f.folder.Name = "Flair"
	f.folder.Parent = parent
	f.root, f.feet = make(B, V(1.6, 1.6, 1.6), WHITE, M.Neon, 1, f.folder), make(B, V(2.4, .2, 2.4), WHITE, M.Neon, 1, f.folder)
	return f
end
function Body:swap(slot, key)                    -- clears whatever this slot shows when the key changes. true: build it now
	local o = self.on[slot]
	if o and o.key == key then return false end
	if o then for _, p in o.list do p:Destroy() end self.on[slot] = nil end
	if not key then return false end
	self.on[slot] = {key = key, list = {}, parts = {}}
	return true
end
function Body:emitter(slot, key, live)
	local L = key and EMIT[key]
	if self:swap(slot, L and key) then
		local o, home = self.on[slot], if L.feet then self.feet else self.root
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Color, e.Lifetime, e.Size, e.Transparency = L[1], gradient(L[2]), NR(L[4] * .6, L[4]), NS(L[5], L[6]), NS(L.tr or .25, 1)
		e.LightEmission, e.Rotation, e.RotSpeed = if L[1] == SMOKE then .2 else 1, NR(0, 360), NR(-60, 60)
		e.Speed, e.SpreadAngle, e.Acceleration = if L.still then NR(0, 0) elseif L.slow then NR(.3, .8) else NR(1, 2.6), Vector2.new(180, 180), V(0, L.up or 0, 0)
		e.Rate, e.LockedToPart, e.Enabled, e.Parent = L[3] * (.4 + .6 * self.detail), L.still or L.orbit ~= nil, false, home
		o.e, o.L = e, L
		table.insert(o.list, e)
		if L.line then
			for i = -1, 1, 2 do
				local a, b, t = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
				a.Position, b.Position, a.Parent, b.Parent = V(i * .7, .5, 0), V(i * .7, -.5, 0), self.root, self.root
				t.Attachment0, t.Attachment1, t.Color, t.LightEmission, t.Lifetime, t.FaceCamera = a, b, CS(L.line[if i < 0 then 1 else 2]), 1, .28, true
				t.Transparency, t.WidthScale, t.Enabled, t.Parent = NS(.2, 1), NS(1, 0), false, self.root
				o.t = o.t or {}
				table.insert(o.t, t)
				for _, x in {a, b, t} do table.insert(o.list, x) end
			end
		end
	end
	local o = self.on[slot]
	if o and o.live ~= live then o.live, o.e.Enabled = live, live for _, t in o.t or {} do t.Enabled = live end end
end
function Body:build(slot, list, key, ofs)        -- parts of an outfit, pet or board
	if self:swap(slot, list and key) then
		local o = self.on[slot]
		for i, q in list do
			local w = if ofs then q[2] else q[1]
			o.parts[i] = make(w, if ofs then q[3] else q[2], if ofs then q[5] else q[4], if ofs then q[6] else q[5], 0, self.folder)
			table.insert(o.list, o.parts[i])
		end
	end
	return self.on[slot]
end
-- s: {base = feet, facing -Z, head, body = CFrames, wear, role = "tagger"/"runner"/nil, lunge, lobby, v = studs a second, flow, on, ride}
function Body:update(dt, s)
	self.t += dt
	local t, w = self.t, s.wear
	self.root.CFrame, self.feet.CFrame = if s.on then s.base * CF(0, 3, 0) else AWAY, if s.on then s.base * CF(0, .3, 0) else AWAY
	local aura = if s.role == "tagger" then w.tagaura elseif s.role == "runner" then w.runaura elseif s.lobby then w.runaura or w.tagaura else nil
	self:emitter("aura", aura, s.on == true)
	local o = self.on.aura
	if o and s.on then
		if o.L.orbit then self.root.CFrame *= ANG(0, t * 5, 0) * CF(o.L.orbit, .8 * sin(t * 3), 0) if o.L.feet then self.feet.CFrame *= ANG(0, t * 7, 0) * CF(o.L.orbit, 0, 0) end
		elseif o.L.head and s.head then self.root.CFrame = s.head * CF(0, 1.6, 0) end
	end
	self:emitter("lunge", w.lunge, s.on and s.lunge == true)
	-- outfit
	local list = WEAR[w.outfit]
	local fit = self:build("outfit", list, w.outfit, true)
	if fit then
		self.k += ((if s.flow then 1 else 0) - self.k) * (1 - math.exp(-5 * dt))
		local wave = math.min(1, s.v / 30)
		for i, q in list do
			local p, c = fit.parts[i], AWAY
			if s.on and s.head then
				if q[1] == "head" then c = s.head * q[4]
				elseif q[1] == "crown" then c = s.head * CF(0, .12 * sin(t * 4 + q[8]) * (1 + self.k * 2), 0) * ANG(0, t * (.4 + 3 * self.k), 0) * q[4]      -- the crown turns, faster in FLOW STATE
				elseif q[1] == "body" then c = s.body * q[4]
				else c = s.body * CF(q[4].X, -.1, .62) * ANG(-(.12 + .9 * wave) + .12 * sin(t * (4 + 8 * wave) + q[8]), 0, .05 * q[8]) * CF(0, q[4].Y - 1.25, 0) end
			end
			p.CFrame = c
			if q[7] then                              -- the glowing parts change colour with FLOW STATE
				local key = math.floor(self.k * 10) + (if self.k > .05 then math.floor(t * 8) % 60 * 100 else 0)
				if fit[i] ~= key then fit[i] = key p.Color = q[5]:Lerp(Color3.fromHSV((t * .5 + i * .07) % 1, .75, 1), self.k) end
			end
		end
	end
	-- the lobby only: a pet that follows, a board to ride
	local ride = PET[w.ride] and s.lobby and s.ride and w.ride
	local b = self:build("ride", ride and PET[ride], ride)
	if b then for i, q in PET[ride] do b.parts[i].CFrame = if s.on then s.base * CF(0, .55 + .08 * sin(t * 5), 0) * ANG(0, .35, 0) * q[3] else AWAY end end
	local pet = s.lobby and PET[w.pet] and w.pet
	local z = self:build("pet", pet and PET[pet], pet)
	if z then
		local fly = pet == "hawk"
		local want = (s.base * (if fly then CF(2.4 + .6 * sin(t), 6.4 + .5 * sin(t * 1.7), 1.4) else CF(3.4, 0, 2.6))).Position
		if not self.at or (self.at - want).Magnitude > 40 then self.at = want end
		local step = (want - self.at) * (1 - math.exp(-4.5 * dt))
		local v = step.Magnitude / math.max(dt, 1e-3)
		self.at += step
		local flat = V(step.X, 0, step.Z)
		local dir = if flat.Magnitude > .01 then flat.Unit else s.base.LookVector * V(1, 0, 1)
		if dir.Magnitude < .1 then dir = V(0, 0, -1) end
		self.dir = if self.dir then self.dir:Lerp(dir.Unit, 1 - math.exp(-8 * dt)) else dir.Unit
		self.step = (self.step or 0) + math.min(30, v) * dt * .9
		if self.dir.Magnitude < .05 then self.dir = V(0, 0, -1) end
		local c = CFrame.lookAt(self.at, self.at + self.dir)
		local fast = clamp((v - 6) / 10, 0, 1)
		for i, q in PET[pet] do
			local k, a = q[6], CF()
			if k == "leg" then a = CF(0, .5, 0) * ANG(sin(self.step + q[7] * math.pi) * .75 * math.min(1, v / 6), 0, 0) * CF(0, -.5, 0)
			elseif k == "tail" then a = ANG(.4, .5 * sin(t * 7), 0)
			elseif k == "wing" then a = CF(-q[7] * .95, 0, 0) * ANG(0, 0, q[7] * .65 * sin(t * (6 + 5 * fast))) * CF(q[7] * .95, 0, 0) end
			local at = c * q[3] * a
			if k == "roll" and fast > .1 then at = c * CF(0, 1, 0) * ANG(-self.step * 1.2, 0, 0) * CF(0, -1, 0) * q[3] elseif k == "tuck" and fast > .4 then at = AWAY end      -- the armadillo curls up to roll
			z.parts[i].CFrame = if s.on then at else AWAY
		end
	end
end
function Body:fade(a)
	if self.a == a then return end
	self.a = a
	for _, p in self.folder:GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier = a end end
end
-- everything for a runner that has just been placed. o: {wear, role, lunge, lobby, v, flow, on, ride}
function Body:follow(dt, run, o)
	if o.on then
		o.base, o.head, o.body = run:base(), run:frames()
		if o.ride then o.base *= CF(0, -Flair.RIDE_UP * Build.K, 0) end
	else o.base = CF(0, 60000, 0) end
	self:update(dt, o)
end
function Body:destroy() self.folder:Destroy() end

-- ------------------------------------------------------------------ dances and emotes: poses in degrees per bone, like the rest of the game's
local function base(o) local p = {root = {0, 0, 0}, spine = {-2, 0, 0}, chest = {0, 0, 0}, head = {0, 0, 0}, ["arm.R"] = {4, -9, 0}, ["arm.L"] = {4, 9, 0}, ["fore.R"] = {16, 0, 0}, ["fore.L"] = {16, 0, 0},
	["thigh.R"] = {6, -4, 0}, ["thigh.L"] = {6, 4, 0}, ["shin.R"] = {-12, 0, 0}, ["shin.L"] = {-12, 0, 0}, ["foot.R"] = {6, 0, 0}, ["foot.L"] = {6, 0, 0}, _z = -.012} for k, v in o do p[k] = v end return p end
local function snap(t, n) return math.floor(t * n) % 2 == 0 end
local POSE = {}
function POSE.robot(t) local a, b = snap(t, 1.6), snap(t + .3, .8) return base({chest = {0, 0, if b then 22 else -22}, head = {0, 0, if a then -24 else 24}, ["arm.R"] = {if a then 90 else 0, -12, 0}, ["fore.R"] = {90, 0, 0}, ["arm.L"] = {if a then 0 else 90, 12, 0}, ["fore.L"] = {90, 0, 0}}) end
function POSE.wavey(t) local function w(k) return 32 * sin(t * 5 - k) end return base({root = {0, 0, 6 * sin(t * 2.5)}, ["arm.R"] = {0, -90 + w(0), 0}, ["fore.R"] = {0, w(1), 0}, chest = {0, w(2) * .3, 0}, ["arm.L"] = {0, 90 + w(4), 0}, ["fore.L"] = {0, w(3), 0}}) end
function POSE.spinner(t) return base({root = {0, 0, (t * 420) % 360 - 180}, ["arm.R"] = {40, -50, 0}, ["arm.L"] = {40, 50, 0}, ["fore.R"] = {70, 0, 0}, ["fore.L"] = {70, 0, 0}, ["thigh.L"] = {70, 10, 0}, ["shin.L"] = {-100, 0, 0}}) end
function POSE.breaker(t) return base({root = {-84, 0, (t * 330) % 360 - 180}, ["thigh.R"] = {60 + 30 * sin(t * 6), -36, 0}, ["thigh.L"] = {60 - 30 * sin(t * 6), 36, 0}, ["shin.R"] = {-20, 0, 0}, ["shin.L"] = {-20, 0, 0}, ["arm.R"] = {-20, -70, 0}, ["arm.L"] = {-20, 70, 0}, _z = -.72}) end
function POSE.hello(t) return base({["arm.R"] = {20, -150, 0}, ["fore.R"] = {0, 26 * sin(t * 9), 0}, head = {0, -8, 0}}) end
function POSE.clap(t) local a = 16 * math.abs(sin(t * 9)) return base({["arm.R"] = {62, a, 0}, ["arm.L"] = {62, -a, 0}, ["fore.R"] = {52, 0, 0}, ["fore.L"] = {52, 0, 0}, chest = {4, 0, 0}}) end
function POSE.salute(t) return base({["arm.R"] = {80, -62, 0}, ["fore.R"] = {128, 0, 0}, ["arm.L"] = {0, 4, 0}, ["fore.L"] = {2, 0, 0}, spine = {4, 0, 0}}) end
function POSE.laugh(t) local a = 7 * sin(t * 16) return base({spine = {-16 + a, 0, 0}, chest = {-14 + a, 0, 0}, head = {22 - a, 0, 0}, ["arm.R"] = {30, 14, 0}, ["arm.L"] = {30, -14, 0}, ["fore.R"] = {92, 0, 0}, ["fore.L"] = {92, 0, 0}, _z = -.05}) end
function POSE.bootscoot(t) local a = sin(t * 6) return base({root = {0, 0, 14 * sin(t * 3)}, ["thigh.R"] = {math.max(0, a) * 48, -4, 0}, ["shin.R"] = {-14, 0, 0}, ["foot.R"] = {30 * math.max(0, a), 0, 0}, ["thigh.L"] = {math.max(0, -a) * 48, 4, 0}, ["shin.L"] = {-14, 0, 0}, ["foot.L"] = {30 * math.max(0, -a), 0, 0}, ["arm.R"] = {24, -30, 0}, ["arm.L"] = {24, 30, 0}, ["fore.R"] = {96, 0, 0}, ["fore.L"] = {96, 0, 0}, _z = -.03 - .04 * math.abs(a)}) end
function POSE.roper(t) local a = t * 8 return base({["arm.R"] = {150 + 16 * sin(a), -22 + 16 * cos(a), 0}, ["fore.R"] = {24 + 12 * cos(a), 0, 0}, chest = {4, 0, 10 * sin(a)}, ["arm.L"] = {16, 34, 0}, ["fore.L"] = {92, 0, 0}, root = {0, 0, 8 * sin(t * 2)}}) end
function POSE.moonlit(t) local a = sin(t * 3.2) return base({root = {0, 10 * a, 16 * a}, spine = {-6, -8 * a, 0}, ["thigh.R"] = {20 + 24 * a, -4, 0}, ["shin.R"] = {-30 - 20 * a, 0, 0}, ["thigh.L"] = {20 - 24 * a, 4, 0}, ["shin.L"] = {-30 + 20 * a, 0, 0}, ["arm.R"] = {-26 * a, -16, 0}, ["arm.L"] = {26 * a, 16, 0}, ["fore.R"] = {40, 0, 0}, ["fore.L"] = {40, 0, 0}, _z = -.06}) end
function POSE.strut(t) local a = sin(t * 4) return base({chest = {14, 0, 12 * a}, head = {8, 0, -10 * a}, ["arm.R"] = {-20, -44, 0}, ["fore.R"] = {98, 0, 0}, ["arm.L"] = {-20, 44, 0}, ["fore.L"] = {98, 0, 0}, ["thigh.R"] = {18 * a, -6, 0}, ["thigh.L"] = {-18 * a, 6, 0}}) end
function POSE.hattip(t) local a = clamp(sin(t * 2.4) * 2, 0, 1) return base({["arm.R"] = {60 + 46 * a, -40, 0}, ["fore.R"] = {128, 0, 0}, head = {-16 * a, 0, 0}, chest = {-8 * a, 0, 0}, ["arm.L"] = {-10, 26, 0}, ["fore.L"] = {80, 0, 0}}) end
function POSE.twirl(t) return POSE.roper(t * 1.25) end
function POSE.howdy(t) local a = 14 * sin(t * 8) return base({["arm.R"] = {10, -138 + a, 0}, ["arm.L"] = {10, 138 - a, 0}, ["fore.R"] = {30, 0, 0}, ["fore.L"] = {30, 0, 0}, chest = {8, 0, 0}, _z = -.02 + .02 * sin(t * 16)}) end
function POSE.slowclap(t) local a = 26 * math.abs(sin(t * 3)) return base({["arm.R"] = {52, a, 0}, ["arm.L"] = {52, -a, 0}, ["fore.R"] = {60, 0, 0}, ["fore.L"] = {60, 0, 0}, head = {-6, 10, 0}}) end
function POSE.crownbow(t) local a = clamp(sin(t * 2) * 1.6, 0, 1) return base({root = {-14 * a, 0, 0}, spine = {-34 * a, 0, 0}, chest = {-22 * a, 0, 0}, head = {-14 * a, 0, 0}, ["arm.R"] = {40, -10 + 50 * a, 0}, ["fore.R"] = {90 * a, 0, 0}, ["arm.L"] = {-20, 60 * a + 10, 0}, ["thigh.L"] = {-22 * a, 0, 0}, _z = -.08 * a}) end
Flair.POSE = POSE
Flair.EMOTE_T = 3.5

-- ------------------------------------------------------------------ name cards and tag sounds
local CARD = {grid = {RGB(20, 150, 180), RGB(120, 40, 190)}, goldleaf = {RGB(176, 122, 30), RGB(236, 190, 90), RGB(150, 98, 20)}, deepsea = {RGB(20, 110, 190), RGB(8, 24, 70)}, lavaflow = {RGB(40, 16, 14), RGB(230, 90, 20), RGB(40, 16, 14)}, wanted = {RGB(150, 116, 74), RGB(196, 160, 108)},
	canyon = {RGB(220, 70, 130), RGB(80, 40, 150)}, sunrise = {RGB(240, 120, 60), RGB(230, 80, 130)}, nighttrain = {RGB(24, 30, 48), RGB(190, 150, 60), RGB(24, 30, 48)}, goldrush = {RGB(120, 84, 20), RGB(255, 206, 70), RGB(120, 84, 20)}}
Flair.CARD = CARD
function Flair.card(o, key)                      -- colours a frame or label. The words on it stay white and readable
	local c = CARD[key]
	if not c then return end
	local g = Instance.new("UIGradient")
	g.Color = gradient(c)
	o.BackgroundColor3, o.BackgroundTransparency = WHITE, .15
	if o:IsA("TextLabel") then                   -- a gradient would colour the text as well
		o.BackgroundColor3 = c[1]
		g:Destroy()
	else g.Parent = o end
end
local SOUND = {boing = {{"bounce", 0, 1.4}, {"bounce", .12, 1.9}}, bonk = {{"bonk", 0, 1.5}}, levelup = {{"checkpoint", 0, 1}, {"checkpoint", .1, 1.26}, {"checkpoint", .2, 1.5}}, bassdrop = {{"slow", 0, 1.2}, {"slow", .18, .7}}, whip = {{"crack", 0, 1.6}, {"release", 0, 1.8}},
	bell = {{"gem", 0, .7}, {"gem", .22, .7}}, zap = {{"dash", 0, 2}, {"gem", .05, 1.6}}, coyote = {{"flow", 0, 1.8}, {"flow", .2, 1.3}, {"flow", .45, .9}}, drum = {{"slamhit", 0, .9}, {"slamhit", .18, .9}, {"slamhit", .4, .6}}}
Flair.SOUND = SOUND
function Flair.sound(key, vol)
	local s = SOUND[key]
	if not s then return false end
	for _, q in s do if q[2] == 0 then Audio.play(q[1], vol or 1, q[3]) else task.delay(q[2], Audio.play, q[1], vol or 1, q[3]) end end
	return true
end
function Flair.tag(wear, at)                     -- the tagger's effect and sound at the one who was caught. at: studs
	if FX[wear.effect] then FX[wear.effect](at) end
	return Flair.sound(wear.sound) , FX[wear.effect] ~= nil
end
function Flair.enter(key, at) if ENTER[key] then ENTER[key](at) return true end return false end
function Flair.title(wear) local i = C.BY[wear.title] return if i then i.name else nil end
return Flair
