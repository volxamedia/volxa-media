--!nocheck
-- Levels 1 to 70 happen in ordinary places in daylight: rooftops, a rail yard, a canyon, a factory, jungle ruins,
-- a theme park and a foundry. This holds their colours, materials, weather, ground, supports and scenery.
-- Same units as Parts: metres, Z up.
local Kit, Scenery, Art = require(script.Parent.Kit), require(script.Parent.Scenery), require(script.Parent.Art)
local Real = {}
local M = Enum.Material
local RGB, V, CF = Color3.fromRGB, Vector3.new, CFrame.new
local cos, sin, pi = math.cos, math.sin, math.pi
local function rz(a) return CFrame.fromAxisAngle(V(0, 0, 1), a) end

-- slot = {colour, material, transparency, reflectance}
local GLASS, STEEL = {RGB(70, 96, 118), M.Glass, 0, .22}, {RGB(120, 126, 132), M.Metal, 0, .08}
local COMMON = {
	short = {RGB(225, 105, 30), M.SmoothPlastic}, dark = {RGB(98, 102, 108), M.Metal}, window = GLASS, pane = GLASS, steel = STEEL,
	glass = {RGB(255, 250, 225), M.Neon, .9}, phase = {RGB(235, 150, 40), M.SmoothPlastic, .2}, stripe = {RGB(240, 240, 235), M.SmoothPlastic},
	beam = {RGB(255, 45, 30), M.Neon, .1}, beam2 = {RGB(255, 120, 60), M.Neon, .3}, hazard = {RGB(200, 45, 35), M.Metal},
	cp = {RGB(235, 130, 30), M.Fabric}, gem = {RGB(240, 200, 70), M.Foil, 0, .3},
	asphalt = {RGB(66, 68, 72), M.Asphalt}, paving = {RGB(158, 156, 150), M.Pavement}, white = {RGB(236, 236, 232), M.SmoothPlastic},
	yellow = {RGB(236, 190, 50), M.SmoothPlastic}, tyre = {RGB(28, 28, 30), M.Rubber}, bark = {RGB(98, 74, 52), M.Wood}, leaf = {RGB(74, 122, 52), M.Grass},
	leaf2 = {RGB(98, 142, 62), M.Grass}, wood = {RGB(150, 112, 74), M.WoodPlanks}, red = {RGB(178, 50, 44), M.SmoothPlastic}, blue = {RGB(48, 92, 156), M.SmoothPlastic},
	green = {RGB(52, 128, 84), M.SmoothPlastic}, grass = {RGB(96, 134, 66), M.Grass}, water = {RGB(62, 112, 128), M.Glass, .15, .25},
	concrete = {RGB(170, 168, 162), M.Concrete},
	tower = {RGB(88, 118, 142), M.Glass, 0, .32}, spandrel = {RGB(58, 76, 92), M.Metal, 0, .1}, silver = {RGB(188, 192, 196), M.Metal, 0, .12}, sill = {RGB(214, 206, 190), M.Limestone},
	coping = {RGB(150, 148, 142), M.Concrete}, roofing = {RGB(104, 102, 100), M.Asphalt}, blind = {RGB(228, 220, 200), M.Fabric}, curtain = {RGB(168, 142, 118), M.Fabric}, door = {RGB(84, 58, 42), M.Wood},
	shutter = {RGB(166, 170, 172), M.CorrodedMetal}, grille = {RGB(74, 78, 82), M.DiamondPlate}, iron = {RGB(44, 46, 50), M.Metal}, slate = {RGB(86, 90, 98), M.Slate}, chimney = {RGB(140, 78, 62), M.Brick},
	navy = {RGB(36, 48, 82), M.SmoothPlastic}, orange = {RGB(222, 118, 40), M.SmoothPlastic}, leaf3 = {RGB(58, 100, 46), M.Grass}, pine = {RGB(44, 82, 54), M.Grass}, hedge = {RGB(66, 110, 50), M.LeafyGrass},
	moss = {RGB(92, 116, 58), M.LeafyGrass}, grass2 = {RGB(112, 148, 74), M.LeafyGrass}, dirt = {RGB(128, 104, 78), M.Ground}, path = {RGB(186, 176, 158), M.Cobblestone}, straw = {RGB(192, 164, 96), M.Fabric},
	sage = {RGB(134, 142, 98), M.Grass}, cactus = {RGB(82, 124, 72), M.Grass}, sand2 = {RGB(224, 184, 136), M.Sand}, ballast = {RGB(112, 106, 100), M.Pebble}, rail = {RGB(150, 140, 132), M.Metal, 0, .15},
	rust2 = {RGB(120, 86, 66), M.CorrodedMetal}, skin = {RGB(236, 188, 150), M.SmoothPlastic}, skin2 = {RGB(166, 112, 78), M.SmoothPlastic}, skin3 = {RGB(98, 64, 46), M.SmoothPlastic}, trouser = {RGB(50, 58, 78), M.Fabric},
	smoke = {RGB(214, 214, 212), M.SmoothPlastic, .72}, fall = {RGB(150, 200, 214), M.Glass, .25, .1}, white2 = {RGB(236, 246, 250), M.SmoothPlastic, .45}, seam = {RGB(74, 74, 74), M.SmoothPlastic, .45}, stain = {RGB(60, 58, 56), M.SmoothPlastic, .75},
	w5 = {RGB(172, 112, 84), M.Brick}, w6 = {RGB(178, 170, 158), M.Limestone}, w7 = {RGB(154, 158, 160), M.Concrete}, rust = {RGB(138, 82, 56), M.CorrodedMetal},
}
-- light: time, brightness, ambient, outdoor ambient, haze density, haze colour, clouds, sun tint
Real.WORLDS = {
	neon = {title = "City Rooftops", light = {14.6, 3, RGB(96, 100, 110), RGB(134, 140, 150), .29, RGB(196, 214, 232), .52, RGB(255, 247, 235)}, ground = "asphalt", deep = 34,
		body = {RGB(176, 166, 152), M.Concrete}, top = {RGB(118, 116, 114), M.Concrete}, trim = {RGB(222, 216, 204), M.Limestone}, accent = {RGB(44, 116, 176), M.Metal},
		prop = {RGB(150, 146, 140), M.Concrete}, prop2 = {RGB(134, 140, 146), M.CorrodedMetal},
		w1 = {RGB(156, 88, 68), M.Brick}, w2 = {RGB(200, 188, 168), M.Limestone}, w3 = {RGB(126, 132, 140), M.Concrete}, w4 = {RGB(182, 148, 116), M.Brick}},
	subway = {title = "Rail Yard Rush", light = {9.2, 2.6, RGB(100, 102, 108), RGB(138, 142, 146), .34, RGB(206, 212, 214), .72, RGB(255, 243, 224)}, ground = "gravel", deep = 14,
		body = {RGB(150, 146, 138), M.Concrete}, top = {RGB(176, 172, 162), M.Pavement}, trim = {RGB(236, 192, 48), M.SmoothPlastic}, accent = {RGB(36, 104, 160), M.SmoothPlastic},
		prop = {RGB(140, 136, 130), M.Concrete}, prop2 = {RGB(174, 180, 186), M.DiamondPlate}, gravel = {RGB(128, 122, 114), M.Pebble},
		w1 = {RGB(148, 84, 66), M.Brick}, w2 = {RGB(52, 92, 122), M.CorrodedMetal}, w3 = {RGB(170, 70, 52), M.CorrodedMetal}, w4 = {RGB(188, 182, 170), M.Concrete}},
	crystal = {title = "Red Rock Canyon", light = {16.7, 3, RGB(112, 94, 84), RGB(152, 130, 116), .30, RGB(238, 204, 172), .30, RGB(255, 226, 190)}, ground = "sand", deep = 40,
		body = {RGB(178, 104, 70), M.Sandstone}, top = {RGB(206, 146, 100), M.Sandstone}, trim = {RGB(232, 196, 150), M.Limestone}, accent = {RGB(64, 128, 138), M.Fabric},
		prop = {RGB(168, 92, 62), M.Rock}, prop2 = {RGB(140, 104, 72), M.WoodPlanks}, sand = {RGB(212, 166, 116), M.Sand},
		w1 = {RGB(188, 108, 72), M.Sandstone}, w2 = {RGB(158, 84, 58), M.Rock}, w3 = {RGB(214, 150, 104), M.Sandstone}, w4 = {RGB(130, 70, 52), M.Rock}, w5 = {RGB(198, 126, 86), M.Sandstone}, sill = {RGB(222, 184, 142), M.Limestone}},
	storm = {title = "Factory District", light = {11.5, 2.2, RGB(98, 102, 108), RGB(132, 136, 142), .40, RGB(186, 194, 200), .88, RGB(240, 244, 250)}, ground = "concrete", deep = 20,
		body = {RGB(122, 128, 134), M.CorrodedMetal}, top = {RGB(142, 148, 152), M.DiamondPlate}, trim = {RGB(238, 180, 36), M.SmoothPlastic}, accent = {RGB(48, 104, 158), M.Metal},
		prop = {RGB(130, 134, 138), M.Metal}, prop2 = {RGB(158, 162, 164), M.DiamondPlate},
		w1 = {RGB(142, 152, 160), M.CorrodedMetal}, w2 = {RGB(150, 88, 68), M.Brick}, w3 = {RGB(94, 116, 132), M.CorrodedMetal}, w4 = {RGB(178, 176, 168), M.Concrete}},
	jungle = {title = "Jungle Ruins", light = {13, 3, RGB(92, 104, 86), RGB(128, 144, 118), .36, RGB(204, 220, 190), .45, RGB(255, 248, 220)}, ground = "grass", deep = 26,
		body = {RGB(136, 132, 112), M.Cobblestone}, top = {RGB(112, 136, 78), M.Grass}, trim = {RGB(178, 170, 142), M.Slate}, accent = {RGB(176, 128, 66), M.Wood},
		prop = {RGB(124, 120, 102), M.Cobblestone}, prop2 = {RGB(128, 98, 66), M.WoodPlanks},
		w1 = {RGB(144, 138, 116), M.Cobblestone}, w2 = {RGB(116, 114, 98), M.Slate}, w3 = {RGB(156, 148, 124), M.Limestone}, w4 = {RGB(104, 112, 84), M.Cobblestone}},
	coaster = {title = "Theme Park", light = {15.4, 3.1, RGB(102, 102, 108), RGB(142, 144, 150), .25, RGB(202, 222, 240), .40, RGB(255, 245, 226)}, ground = "grass", deep = 22,
		body = {RGB(188, 70, 62), M.WoodPlanks}, top = {RGB(192, 158, 116), M.WoodPlanks}, trim = {RGB(242, 236, 220), M.Wood}, accent = {RGB(48, 118, 178), M.Metal},
		prop = {RGB(232, 226, 212), M.Wood}, prop2 = {RGB(236, 232, 222), M.Metal},
		w1 = {RGB(196, 72, 62), M.WoodPlanks}, w2 = {RGB(62, 124, 168), M.WoodPlanks}, w3 = {RGB(238, 200, 92), M.WoodPlanks}, w4 = {RGB(240, 234, 220), M.WoodPlanks}},
	volcano = {title = "The Foundry", light = {17.1, 2.3, RGB(104, 92, 84), RGB(140, 124, 112), .42, RGB(204, 176, 152), .8, RGB(255, 226, 200)}, ground = "concrete", deep = 20,
		body = {RGB(108, 98, 92), M.CorrodedMetal}, top = {RGB(126, 122, 118), M.DiamondPlate}, trim = {RGB(232, 158, 40), M.SmoothPlastic}, accent = {RGB(186, 92, 40), M.CorrodedMetal},
		prop = {RGB(112, 94, 82), M.CorrodedMetal}, prop2 = {RGB(140, 132, 126), M.Metal}, hazard = {RGB(255, 120, 40), M.CrackedLava}, molten = {RGB(255, 130, 45), M.CrackedLava},
		w1 = {RGB(134, 80, 60), M.Brick}, w2 = {RGB(104, 104, 106), M.CorrodedMetal}, w3 = {RGB(146, 92, 62), M.CorrodedMetal}, w4 = {RGB(156, 148, 138), M.Concrete}},
}
-- levels 71 and up: the same things at night, windows and lamps on
local NIGHT = {
	mansion = {{255, 196, 112}, {96, 82, 124}, {72, 74, 104}, {104, 72, 84}}, clock = {{255, 206, 130}, {92, 82, 70}, {74, 80, 88}, {104, 78, 58}}, glitch = {{90, 255, 210}, {44, 54, 66}, {58, 48, 78}, {38, 62, 70}},
}
function Real.night(style, p)
	local q, n = {}, NIGHT[style]
	for k, c in COMMON do
		local h, s, v = c[1]:ToHSV()
		q[k] = {Color3.fromHSV(h, s, v * .55), c[2], c[3], c[4]}
	end
	for i, k in {"pane", "w1", "w2", "w3"} do q[k] = {RGB(table.unpack(n[i])), if i == 1 then M.Neon else M.Brick} end
	q.tower, q.white, q.face = {RGB(30, 38, 58), M.Glass, 0, .3}, {RGB(255, 238, 205), M.Neon}, {RGB(255, 236, 190), M.Neon}
	q.blind, q.curtain = {RGB(38, 36, 48), M.SmoothPlastic}, {RGB(150, 92, 60), M.Neon}
	q.brass, q.copper, q.rock, q.smoke = {RGB(186, 146, 74), M.Metal, 0, .15}, {RGB(158, 92, 62), M.Metal, 0, .15}, {RGB(62, 58, 72), M.Slate}, {RGB(150, 150, 165), M.SmoothPlastic, .8}
	for k, c in p do q[k] = c end                      -- the course keeps its own colours
	return q
end
function Real.palette(style)
	local p = table.clone(COMMON)
	for k, v in Real.WORLDS[style] do if type(v) == "table" and k ~= "light" then p[k] = v end end
	return p
end
-- beams and flames still have to be seen, so those few parts keep a glow
function Real.warn(list, role)
	if role == "laser" or role == "gate" or role == "jet" then
		for _, q in list do
			if q.slot == "hazard" then q.slot = "beam" elseif q.slot == "accent" then q.slot = "beam2" end
		end
	end
	return list
end

-- ------------------------------------------------------------------ building blocks
local function box(m, x, y, z, hx, hy, hz, slot, yaw) m:put("box", CF(x, y, z) * rz(yaw or 0), V(2 * hx, 2 * hy, 2 * hz), slot) end
local function post(m, x, y, lo, hi, r, slot) m:put("cyl", CF(x, y, (lo + hi) / 2) * CFrame.fromAxisAngle(V(0, 1, 0), -pi / 2), V(hi - lo, 2 * r, 2 * r), slot) end
local function ball(m, x, y, z, sx, sy, sz, slot) m:put("ball", CF(x, y, z), V(sx, sy, sz), slot) end

-- ------------------------------------------------------------------ what the course stands on
local function clear(lv, b, x, y, r, top)          -- nothing of the course below this spot
	for _, o in lv.boxes do
		if o ~= b and o.z - o.hz < top - .5 then
			local d = math.max(0, math.abs((x - o.x) * o.c + (y - o.y) * o.s) - o.hx) ^ 2 + math.max(0, math.abs((y - o.y) * o.c - (x - o.x) * o.s) - o.hy) ^ 2
			if d < r * r then return false end
		end
	end
	for i, p in lv.path do
		local q = lv.path[i + 1]
		if q and math.min(p[3], q[3]) < top - .5 then
			local dx, dy = q[1] - p[1], q[2] - p[2]
			local l = dx * dx + dy * dy
			local u = if l > 0 then math.clamp(((x - p[1]) * dx + (y - p[2]) * dy) / l, 0, 1) else 0
			if p[3] + (q[3] - p[3]) * u < top - .5 and (x - p[1] - dx * u) ^ 2 + (y - p[2] - dy * u) ^ 2 < (r + 1.5) ^ 2 then return false end
		end
	end
	return true
end
local HOLD = {solid = true, start = true, finish = true, cp = true, corner = true, cliff = true, pad = true, belt = true, climb = true, wall = true, cutpad = true, disc = true, hub = false, train = true}
function Real.support(m, lv, b, style, ground, i)
	if not HOLD[b.role] or b.hx < .8 or b.hy < .3 then return end
	local top = b.z - b.hz
	local wide = math.min(b.hx, b.hy)
	if b.sl ~= 0 or top - ground < 2 then return end
	local big = b.hx > 2.2 and b.hy > 1.4
	if not clear(lv, b, b.x, b.y, math.max(b.hx, b.hy) * .92, top) then
		if b.role == "wall" or not clear(lv, b, b.x, b.y, .6, top) then return end
		post(m, b.x, b.y, ground, top, .35, "steel")          -- only room for a mast
		return
	end
	if style == "neon" then
		if big then 
			local kinds, walls = {"brick", "stone", "office", "brick"}, {"w1", "w2", "w3", "w4"}
			Kit.building(m, b.x, b.y, ground, top, b.hx - .15, b.hy - .15, b.yaw, walls[i % 4 + 1], kinds[i % 4 + 1], if b.hx > 4 then 2 else 1, Art._Random.new(i), true)
		
		else for s = -1, 1, 2 do post(m, b.x + s * b.hx * .6 * b.c, b.y + s * b.hx * .6 * b.s, ground, top, .22, "steel") end end
	elseif style == "subway" then
		for s = -1, 1, 2 do
			if s > 0 or b.hx > 2 then post(m, b.x + s * b.hx * .55 * b.c, b.y + s * b.hx * .55 * b.s, ground, top - .5, math.min(.6, wide * .5), "concrete") end
		end
		box(m, b.x, b.y, top - .3, b.hx * .8, b.hy * .55, .3, "concrete", b.yaw)
	elseif style == "crystal" then
		local h, z = top - ground, top
		for k = 1, 3 do
			local e = h * ({.2, .32, .48})[k]
			local g = .86 + .16 * k
			box(m, b.x, b.y, z - e / 2, b.hx * g, math.max(b.hy, .8) * g, e / 2 + .05, ({"w3", "w1", "w2"})[k], b.yaw + (k - 1) * .09 * (if i % 2 == 0 then 1 else -1))
			z -= e
		end
	elseif style == "jungle" then
		box(m, b.x, b.y, (top + ground) / 2, b.hx * .72, math.max(b.hy * .72, .4), (top - ground) / 2, "w" .. (i % 4 + 1), b.yaw)
		box(m, b.x, b.y, top - .45, b.hx * .9, math.max(b.hy * .9, .4), .45, "w2", b.yaw)
		if big then
			box(m, b.x, b.y, ground + 1, b.hx * .95, b.hy * .95, 1, "w4", b.yaw)
			for k = 1, 3 do                            -- hanging vines
				local u = (k - 2) * b.hx * .55
				box(m, b.x + u * b.c - b.hy * 1.02 * b.s, b.y + u * b.s + b.hy * 1.02 * b.c, b.z - 1.2 - k * .4, .14, .04, 1 + k * .4, "leaf", b.yaw)
			end
		end
	else                                              -- four legs and cross-braces: scaffolds, gantries, coaster timber
		local leg = if style == "coaster" then "prop" else "steel"
		local r = if style == "coaster" then .16 else .2
		local px, py = b.hx * .82, b.hy * .8
		for s = -1, 1, 2 do
			for t = -1, 1, 2 do
				if big or t > 0 then
					local f, l = s * px, if big then t * py else 0
					post(m, b.x + f * b.c - l * b.s, b.y + f * b.s + l * b.c, ground, top, r, leg)
				end
			end
		end
		local n = math.clamp(math.floor((top - ground) / 6), 1, 5)
		for k = 1, n do
			local z = ground + (top - ground) * k / (n + 1)
			if big then
				for t = -1, 1, 2 do box(m, b.x - t * py * b.s, b.y + t * py * b.c, z, px, .08, .12, leg, b.yaw) end
			else
				box(m, b.x, b.y, z, px, .08, .12, leg, b.yaw)
			end
		end
	end
end

-- ------------------------------------------------------------------ the place around it
function Real.scenery(m, props, lv, style, k, ground)
	local lo, hi = V(1e9, 1e9, 0), V(-1e9, -1e9, 0)
	for _, p in lv.path do lo, hi = lo:Min(V(p[1], p[2], 0)), hi:Max(V(p[1], p[2], 0)) end
	lo -= V(720, 720, 0)
	hi += V(720, 720, 0)
	m:add({{lo.X, lo.Y, ground - 1}, {hi.X, hi.Y, ground}}, nil, Real.WORLDS[style].ground)
	Scenery.build(m, props.r, lv, style, k, ground)
end

-- seams, hatches, stains and planks on the course itself. All of it lies flat, so nothing can look like an obstacle
local FLAT = {solid = true, start = true, finish = true, cp = true, corner = true, cutpad = true}
function Real.dress(m, b, style, i)
	if b.sl ~= 0 then return end
	local r = Art._Random.new(i * 31 + math.floor(b.x))
	local top = b.z + b.hz
	local cf = CF(b.x, b.y, 0) * rz(b.yaw)
	local function flat(x, y, sx, sy, slot, n, yaw) m:put("box", cf * CF(x, y, top + .004 + n * .004) * rz(yaw or 0), V(sx, sy, .02), slot) end
	local L, W = 2 * b.hx, 2 * b.hy
	if FLAT[b.role] and L > 2.5 and W > 1.6 then
		if style == "neon" then
			for k = 1, math.min(5, math.floor(L / 4)) do flat(L * (k / (math.min(5, math.floor(L / 4)) + 1) - .5), 0, .06, W - .1, "seam", 1) end
			if L > 6 then flat(r:uniform(-.3, .3) * L, r:choice({-1, 1}) * W * .28, 1.3, 1, "steel", 2) flat(r:uniform(-.3, .3) * L, r:uniform(-.25, .25) * W, r:uniform(1, 2.4), r:uniform(.8, 1.4), "stain", 0, r:uniform(0, 3)) end
		elseif style == "subway" then
			for k = 1, math.min(6, math.floor(L / 3)) do flat(L * (k / (math.min(6, math.floor(L / 3)) + 1) - .5), 0, .05, W - .1, "seam", 1) end
			for t = -1, 1, 2 do flat(0, t * (W / 2 - .45), L - .2, .3, "yellow", 2) end
		elseif style == "crystal" or style == "jungle" then
			for k = 1, math.min(6, math.floor(L / 2.5)) do flat(r:uniform(-.42, .42) * L, r:uniform(-.3, .3) * W, r:uniform(.7, 2), r:uniform(.5, 1.3), r:choice(if style == "jungle" then {"moss", "w3", "w2"} else {"w3", "w5", "w1"}), k % 4, r:uniform(0, 3)) end
		elseif style == "coaster" then
			for k = 1, math.min(9, math.floor(L / 1.6)) do flat(L * (k / (math.min(9, math.floor(L / 1.6)) + 1) - .5), 0, .05, W - .06, "seam", 1) end
		else
			for k = 1, math.min(4, math.floor(L / 4)) do local x = L * (k / (math.min(4, math.floor(L / 4)) + 1) - .5) flat(x, 0, .07, W - .1, "seam", 1) end
			for t = -1, 1, 2 do for q = 0, math.min(5, math.floor(W / 1)) do if q % 2 == 0 and W / 2 - .5 - q > -W / 2 + .3 then flat(t * (L / 2 - .3), W / 2 - .5 - q, .45, .6, "tyre", 2) end end end
			if L > 6 then flat(r:uniform(-.3, .3) * L, r:uniform(-.2, .2) * W, 1.6, 1.2, "grille", 2) end
		end
	elseif b.role == "bar" and b.hz > .8 then                                   -- what hangs over a slide: a sign, a grille, timber
		local look = ({neon = {"white", r:choice({"red", "blue", "navy"}), "yellow"}, subway = {"navy", "white", "yellow"}, crystal = {"wood", "bark", "straw"}, storm = {"silver", "grille", "yellow"},
			jungle = {"w3", "w2", "moss"}, coaster = {"white", r:choice({"red", "blue", "green"}), "yellow"}, volcano = {"rust", "w2", "yellow"}})[style]
		local h, d = 2 * b.hz, 2 * b.hx
		local c = cf * CF(0, 0, b.z)
		local function face(y, z, w, e, slot, n) m:put("box", c * CF(0, y, z), V(d + .03 + n * .02, w, e), slot) end
		if style == "neon" or style == "coaster" or style == "subway" then
			face(0, .15, W * .94, h * .78, look[1], 0) face(0, h * .2, W * .86, h * .3, look[2], 1) face(-W * .2, -h * .12, W * .4, h * .1, look[2], 1) face(W * .24, -h * .1, W * .26, h * .2, look[3], 1)
			face(0, h * .2, W * .6, h * .09, look[1], 2)
		else
			for k = 0, 4 do face(0, (k - 1.8) * h * .19, W * .94, h * .16, if k % 2 == 0 then look[1] else look[2], 0) end
			for t = -1, 1, 2 do face(t * W * .42, .1, .22, h * .86, look[3], 1) end
		end
	elseif (b.role == "wall" or b.role == "corner") and b.hz > 1.5 then          -- wall runs: panels, posters and stains, flush
		local thin = b.hy < b.hx
		local l, t = if thin then b.hx else b.hy, if thin then b.hy else b.hx
		local f = cf * CF(0, 0, b.z) * (if thin then CF() else rz(pi / 2))
		local n = math.clamp(math.floor(l / 2), 1, 5)
		for k = 1, n do m:put("box", f * CF(l * (2 * k / (n + 1) - 1), 0, 0), V(.08, 2 * t + .03, 2 * b.hz - .3), "seam") end
		m:put("box", f * CF(0, 0, -b.hz * .55), V(2 * l - .1, 2 * t + .03, .07), "seam")
		if style ~= "crystal" and style ~= "jungle" then
			for k = 1, math.min(2, n) do
				local u, w, h = r:uniform(-.7, .7) * l, 1.5, 2.1
				m:put("box", f * CF(u, 0, b.hz * .2), V(w, 2 * t + .05, math.min(h, b.hz)), r:choice({"white", "red", "blue", "yellow"}))
				m:put("box", f * CF(u, 0, b.hz * .2 + .1), V(w * .8, 2 * t + .06, math.min(h, b.hz) * .5), r:choice({"navy", "orange", "green", "blind"}))
			end
		else
			for k = 1, n do m:put("box", f * CF(r:uniform(-.8, .8) * l, 0, r:uniform(-.6, .6) * b.hz), V(r:uniform(.8, 2.2), 2 * t + .04, r:uniform(.6, 1.6)), if style == "jungle" then "moss" else r:choice({"w3", "w5"})) end
		end
	end
end
return Real
