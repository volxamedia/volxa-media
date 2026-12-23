--!nocheck
-- Levels 1 to 70 happen in ordinary places in daylight: rooftops, a rail yard, a canyon, a factory, jungle ruins,
-- a theme park and a foundry. This holds their colours, materials, weather, ground, supports and scenery.
-- Same units as Parts: metres, Z up.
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
	concrete = {RGB(170, 168, 162), M.Concrete}, rust = {RGB(138, 82, 56), M.CorrodedMetal},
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
		w1 = {RGB(188, 108, 72), M.Sandstone}, w2 = {RGB(158, 84, 58), M.Rock}, w3 = {RGB(214, 150, 104), M.Sandstone}, w4 = {RGB(130, 70, 52), M.Rock}},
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

-- wall, bands of glass around every floor, and piers that cut the bands into windows
local function building(m, x, y, lo, hi, hx, hy, yaw, wall, trim, most)
	local h = hi - lo
	box(m, x, y, (lo + hi) / 2, hx, hy, h / 2, wall, yaw)
	local n = math.clamp(math.floor(h / 3.4), 1, most or 7)
	local f = h / n
	local cf = CF(x, y, 0) * rz(yaw)
	for i = 1, n do m:put("box", cf * CF(0, 0, lo + f * (i - .45)), V(2 * hx + .12, 2 * hy + .12, f * .52), "pane") end
	local function piers(half, along)
		local k = math.clamp(math.floor(half / 1.5), 1, 3)
		for i = 0, k do
			local u = (i / k * 2 - 1) * (half - .22)
			if along then m:put("box", cf * CF(u, 0, (lo + hi) / 2), V(.55, 2 * hy + .3, h), wall)
			else m:put("box", cf * CF(0, u, (lo + hi) / 2), V(2 * hx + .3, .55, h), wall) end
		end
	end
	piers(hx, true)
	piers(hy, false)
	m:put("box", cf * CF(0, 0, hi - .15), V(2 * hx + .7, 2 * hy + .7, .4), trim)
end
local function tree(m, x, y, z, s, r)
	post(m, x, y, z, z + 3.2 * s, .22 * s, "bark")
	ball(m, x, y, z + 4.4 * s, 4.2 * s, 4 * s, 3.4 * s, "leaf")
	ball(m, x + r:uniform(-1, 1) * s, y + r:uniform(-1, 1) * s, z + 5.6 * s, 3 * s, 3 * s, 2.6 * s, "leaf2")
end
local function car(m, x, y, z, yaw, paint)
	local cf = CF(x, y, z) * rz(yaw)
	m:put("box", cf * CF(0, 0, .7), V(4.3, 1.8, .7), paint)
	m:put("box", cf * CF(-.2, 0, 1.3), V(2.3, 1.6, .6), "pane")
	m:put("box", cf * CF(-.2, 0, 1.62), V(2, 1.55, .08), paint)
	for s = -1, 1, 2 do m:put("cyl", cf * CF(s * 1.35, 0, .36) * rz(pi / 2), V(1.86, .72, .72), "tyre") end
end
local function carriage(m, cf, paint)
	m:put("box", cf * CF(0, 0, 2.3), V(17, 2.9, 2.7), paint)
	m:put("box", cf * CF(0, 0, 2.75), V(15.6, 2.98, .95), "pane")
	for i = -2, 2 do m:put("box", cf * CF(i * 3.6, 0, 2.4), V(.9, 3.02, 2.1), "steel") end
	m:put("box", cf * CF(0, 0, 3.75), V(16.6, 2.4, .25), "steel")
	for s = -1, 1, 2 do m:put("box", cf * CF(s * 5.6, 0, .7), V(3, 2.2, .7), "dark") end
end
local function mesa(m, x, y, lo, hi, w, r)
	local z, n = lo, 4
	for i = 1, n do                                -- layers of rock, each a little smaller and turned
		local h = (hi - lo) * (if i == 1 then .34 else .22)
		local k = w * (1.25 - .17 * i) * r:uniform(.9, 1.08)
		box(m, x + r:uniform(-.6, .6), y + r:uniform(-.6, .6), z + h / 2, k, k * r:uniform(.72, .95), h / 2 + .1, ({"w4", "w1", "w2", "w3"})[i], r:uniform(-.35, .35))
		z += h
	end
end
local function container(m, x, y, z, yaw, paint) box(m, x, y, z + 1.3, 3, 1.2, 1.3, paint, yaw) box(m, x, y, z + 1.3, 3.04, 1.24, .1, "dark", yaw) end
local PAINT = {"red", "blue", "white", "green", "yellow", "dark"}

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
		if big then building(m, b.x, b.y, ground, top, b.hx - .15, b.hy - .15, b.yaw, "w" .. (i % 4 + 1), "trim", 6)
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
local function rodTo(m, x, y, z, a, b, c, r) m:tube({{x, y, z}, {a, b, c}}, r, "white", 6) end
local Scene = {}
function Real.scenery(m, props, lv, style, k, ground)
	local lo, hi = V(1e9, 1e9, 0), V(-1e9, -1e9, 0)
	for _, p in lv.path do lo, hi = lo:Min(V(p[1], p[2], 0)), hi:Max(V(p[1], p[2], 0)) end
	lo -= V(260, 260, 0)
	hi += V(260, 260, 0)
	m:add({{lo.X, lo.Y, ground - 1}, {hi.X, hi.Y, ground}}, nil, Real.WORLDS[style].ground)
	Scene[style]({m = m, r = props.r, g = ground, lv = lv, lo = lo, hi = hi, k = k, spots = function(n, a, b, room) return props:spots(math.floor(n * k), a, b, room) end})
end
-- keep big things outside the camera's way: spots() already leaves the course free
function Scene.neon(s)
	local m, r, g = s.m, s.r, s.g
	for _, q in s.spots(46, 20, 105, 3) do
		local w, d = r:uniform(5, 9), r:uniform(5, 9)
		local top = q[3] + r:uniform(-15, 24)
		building(m, q[1], q[2], g, top, w, d, 0, "w" .. r:randint(1, 4), "trim", 8)
		local u = r:random()
		if u < .35 then                                 -- water tower
			for a = 0, 3 do post(m, q[1] + (a % 2 * 2 - 1) * 1.2, q[2] + (a // 2 * 2 - 1) * 1.2, top, top + 2.6, .1, "steel") end
			post(m, q[1], q[2], top + 2.6, top + 6, 1.9, "wood")
			m:cyl({q[1], q[2], top + 6.6}, 2.1, .6, "dark", 12, .3)
		elseif u < .75 then                             -- air conditioning
			for a = -1, 1, 2 do
				box(m, q[1] + a * w * .4, q[2], top + .7, 1.3, 1, .7, "steel")
				post(m, q[1] + a * w * .4, q[2], top + 1.4, top + 1.6, .75, "dark")
			end
		else
			box(m, q[1], q[2], top + 1.4, 1.8, 2.2, 1.4, "concrete")
		end
	end
	for x = s.lo.X + 30, s.hi.X, 74 do                -- streets far below
		box(m, x, (s.lo.Y + s.hi.Y) / 2, g + .06, 8.5, math.min(330, (s.hi.Y - s.lo.Y) / 2), .1, "paving")
		box(m, x, (s.lo.Y + s.hi.Y) / 2, g + .1, 6, math.min(330, (s.hi.Y - s.lo.Y) / 2), .1, "asphalt")
		box(m, x, (s.lo.Y + s.hi.Y) / 2, g + .14, .12, math.min(330, (s.hi.Y - s.lo.Y) / 2), .1, "yellow")
		for _ = 1, 5 do
			local lane = r:choice({-1, 1})
			car(m, x + lane * 3, r:uniform(s.lo.Y + 200, s.hi.Y - 200), g + .2, pi / 2, r:choice(PAINT))
		end
	end
	for _, q in s.spots(22, 9, 60) do tree(m, q[1], q[2], g, r:uniform(1.2, 1.9), r) end
end
function Scene.subway(s)
	local m, r, g = s.m, s.r, s.g
	for y = -3, 3 do
		if y ~= 0 then
			local at = (s.lo.Y + s.hi.Y) / 2 + y * 17
			for t = -1, 1, 2 do box(m, (s.lo.X + s.hi.X) / 2, at + t * .75, g + .22, math.min(330, (s.hi.X - s.lo.X) / 2), .06, .1, "steel") end
			box(m, (s.lo.X + s.hi.X) / 2, at, g + .05, math.min(330, (s.hi.X - s.lo.X) / 2), 1.4, .08, "wood")
		end
	end
	for _, q in s.spots(16, 15, 80, 5) do             -- parked trains
		local paint = r:choice({"red", "blue", "white", "green"})
		for i = 0, r:randint(0, 2) do carriage(m, CF(q[1] + i * 17.6, q[2], g + .2), paint) end
	end
	for _, q in s.spots(20, 24, 100, 5) do            -- sheds with pitched roofs
		local w, d, h = r:uniform(8, 13), r:uniform(6, 9), r:uniform(5, 14)
		building(m, q[1], q[2], g, g + 2 * h, w, d, 0, "w" .. r:randint(1, 4), "concrete", 4)
		m:roof(CF(q[1], q[2], g + 2 * h + 1.8), w + .4, d + .4, 1.8, "dark")
	end
	for _, q in s.spots(24, 12, 70) do container(m, q[1], q[2], g, r:choice({0, pi / 2}), r:choice({"red", "blue", "green", "rust", "yellow"})) end
	for _, q in s.spots(22, 10, 60) do                -- masts that carry the wire
		post(m, q[1], q[2], g, g + 11, .16, "steel")
		box(m, q[1] + 1.8, q[2], g + 10.4, 1.8, .07, .07, "steel")
		box(m, q[1], q[2], g + 7, .25, .2, .5, "dark")
	end
	for _, q in s.spots(24, 26, 110) do tree(m, q[1], q[2], g, r:uniform(1.3, 2.2), r) end
end
function Scene.crystal(s)
	local m, r, g = s.m, s.r, s.g
	for _, q in s.spots(46, 19, 110, 5) do mesa(m, q[1], q[2], g, q[3] + r:uniform(-14, 26), r:uniform(6, 13), r) end
	for _ = 1, math.floor(18 * s.k) do                -- canyon walls on the horizon
		local a = r:uniform(0, 2 * pi)
		mesa(m, (s.lo.X + s.hi.X) / 2 + cos(a) * ((s.hi.X - s.lo.X) / 2 - 60), (s.lo.Y + s.hi.Y) / 2 + sin(a) * ((s.hi.Y - s.lo.Y) / 2 - 60), g, g + r:uniform(60, 110), r:uniform(26, 42), r)
	end
	box(m, (s.lo.X + s.hi.X) / 2, s.lo.Y + 210, g + .05, math.min(330, (s.hi.X - s.lo.X) / 2), 9, .08, "water")
	for _, q in s.spots(34, 8, 70) do
		if r:random() < .5 then                         -- cactus
			local h = r:uniform(3, 6)
			post(m, q[1], q[2], g, g + h, .35, "green")
			ball(m, q[1], q[2], g + h, .7, .7, .7, "green")
			box(m, q[1] + .7, q[2], g + h * .5, .7, .22, .22, "green")
			post(m, q[1] + 1.3, q[2], g + h * .5, g + h * .85, .24, "green")
		else
			local e = r:uniform(1, 3)
			box(m, q[1], q[2], g + e * .4, e, e * .8, e * .6, "w2", r:uniform(0, 3))
			box(m, q[1] + e, q[2] + e * .4, g + e * .25, e * .6, e * .5, e * .4, "w4", r:uniform(0, 3))
		end
	end
end
function Scene.storm(s)
	local m, r, g = s.m, s.r, s.g
	for _, q in s.spots(26, 22, 100, 6) do            -- halls with saw-tooth roofs
		local w, d, h = r:uniform(9, 15), r:uniform(7, 11), r:uniform(5, 13)
		building(m, q[1], q[2], g, g + 2 * h, w, d, 0, "w" .. r:randint(1, 4), "steel", 3)
		for i = -1, 1 do m:roof(CF(q[1] + i * w * .66, q[2], g + 2 * h + 1.1), w * .32, d, 1.1, "dark") end
	end
	for _, q in s.spots(12, 18, 90, 3) do             -- chimneys
		local h = q[3] + r:uniform(12, 34)
		m:cyl({q[1], q[2], (g + h) / 2}, 2.2, (h - g) / 2, "w2", 14, 1.5)
		for i = 1, 2 do post(m, q[1], q[2], h - i * 4, h - i * 4 + 1.4, 1.75, if i == 1 then "red" else "white") end
	end
	for _, q in s.spots(16, 16, 80, 3) do             -- tanks
		local e, h = r:uniform(3, 5), r:uniform(6, 13)
		post(m, q[1], q[2], g, g + h, e, "white")
		ball(m, q[1], q[2], g + h, 2 * e, 2 * e, e * .7, "steel")
		m:ring({q[1], q[2], g + h * .7}, e + .15, .08, "steel", 0, 14, true)
		box(m, q[1] + e + 3, q[2], g + h * .4, 3, .3, .3, "rust")
	end
	for _, q in s.spots(26, 10, 70) do
		container(m, q[1], q[2], g, 0, r:choice(PAINT))
		if r:random() < .5 then container(m, q[1] + .4, q[2], g + 2.6, 0, r:choice(PAINT)) end
	end
	for _, q in s.spots(5, 26, 70, 6) do              -- cranes
		local h = q[3] + 26
		box(m, q[1], q[2], (g + h) / 2, .7, .7, (h - g) / 2, "yellow")
		box(m, q[1] + 9, q[2], h, 17, .6, .6, "yellow")
		box(m, q[1] - 7, q[2], h - 1, 1.6, 1, 1, "concrete")
		box(m, q[1] + 18, q[2], h - 7, .06, .06, 6.5, "dark")
	end
	for _, q in s.spots(14, 9, 60) do car(m, q[1], q[2], g, r:uniform(0, 6), r:choice(PAINT)) end
end
function Scene.jungle(s)
	local m, r, g = s.m, s.r, s.g
	for _, q in s.spots(95, 11, 95) do                -- tall trees, crowns near the path
		local h, w = q[3] + r:uniform(-9, 9), r:uniform(.45, .85)
		h = math.max(h, g + 10)
		post(m, q[1], q[2], g, h, w, "bark")
		local e = r:uniform(6, 11)
		ball(m, q[1], q[2], h + 1, e * 1.3, e * 1.2, e * .62, "leaf")
		ball(m, q[1] + e * .36, q[2] + e * .2, h - 1.4, e * .8, e * .8, e * .42, "leaf2")
		ball(m, q[1] - e * .34, q[2] - e * .24, h + 2.6, e * .8, e * .8, e * .46, "leaf2")
	end
	for _, q in s.spots(9, 30, 90, 8) do              -- stepped temples
		local w = r:uniform(9, 14)
		for i = 0, 4 do box(m, q[1], q[2], g + 2.4 + i * 4.8, w * (1 - i * .17), w * (1 - i * .17), 2.4, if i % 2 == 0 then "w1" else "w3") end
		box(m, q[1], q[2], g + 26, w * .22, w * .22, 2, "w2")
		box(m, q[1] + w * .5, q[2], g + 12, w * .52, 1.6, .3, "w3")
	end
	for _, q in s.spots(24, 10, 60) do                -- broken columns
		local h = r:uniform(6, 20)
		post(m, q[1], q[2], g, g + h, .9, "w3")
		box(m, q[1], q[2], g + .5, 1.4, 1.4, .5, "w1")
		if r:random() < .5 then box(m, q[1], q[2], g + h + .4, 1.35, 1.35, .4, "w1") end
	end
	box(m, (s.lo.X + s.hi.X) / 2, s.lo.Y + 235, g + .05, math.min(330, (s.hi.X - s.lo.X) / 2), 11, .08, "water")
	for _, q in s.spots(40, 7, 60) do ball(m, q[1], q[2], g + .6, r:uniform(2, 5), r:uniform(2, 5), r:uniform(1.6, 3), r:choice({"leaf", "leaf2"})) end
end
function Scene.coaster(s)
	local m, r, g = s.m, s.r, s.g
	for i, q in s.spots(4, 42, 90, 12) do             -- big wheels
		local R, z = 17, g + 21
		m:ring({q[1], q[2], z}, R, .3, "white", i, 24)
		m:ring({q[1], q[2], z}, R * .86, .16, "white", i, 24)
		for a = 0, 5 do m:put("box", CF(q[1], q[2], z) * rz(i) * CFrame.fromAxisAngle(V(1, 0, 0), a * pi / 6), V(.16, 2 * R, .16), "steel") end
		for a = 0, 11 do
			local l = R * cos(a * pi / 6)
			box(m, q[1] - l * sin(i), q[2] + l * cos(i), z + R * sin(a * pi / 6) - 1.1, .9, .9, .9, PAINT[a % 5 + 1], i)
		end
		for t = -1, 1, 2 do rodTo(m, q[1] + 2 * cos(i) - t * 9 * sin(i), q[2] + 2 * sin(i) + t * 9 * cos(i), g, q[1] + cos(i), q[2] + sin(i), z, .4) end
	end
	for _, q in s.spots(26, 13, 80, 2) do             -- striped tents and stalls
		local e, h = r:uniform(3.5, 6.5), r:uniform(3, 4.5)
		post(m, q[1], q[2], g, g + h, e, "w4")
		m:cyl({q[1], q[2], g + h + 1.8}, e * 1.15, 1.8, r:choice({"red", "blue", "yellow", "green"}), 12, .3)
		post(m, q[1], q[2], g + h + 3.6, g + h + 6, .08, "steel")
		box(m, q[1] + .8, q[2], g + h + 5.6, .8, .04, .4, "red")
	end
	for _, q in s.spots(16, 22, 90, 3) do             -- park buildings
		local w, d, h = r:uniform(5, 9), r:uniform(5, 7), r:uniform(4, 9)
		building(m, q[1], q[2], g, g + 2 * h, w, d, 0, "w" .. r:randint(1, 4), "white", 4)
		m:roof(CF(q[1], q[2], g + 2 * h + 1.6), w + .5, d + .5, 1.6, r:choice({"red", "blue", "green"}))
	end
	for i, q in s.spots(3, 55, 95, 14) do             -- a wooden coaster in the distance
		local pts = {}
		for a = 0, 20 do pts[a + 1] = {q[1] + (a - 10) * 7 * cos(i * 2), q[2] + (a - 10) * 7 * sin(i * 2), g + 15 + 11 * sin(a * .9 + i)} end
		m:tube(pts, .4, "red", 6)
		for a = 1, 21, 2 do post(m, pts[a][1], pts[a][2], g, pts[a][3], .18, "white") end
	end
	for _, q in s.spots(60, 8, 90) do tree(m, q[1], q[2], g, r:uniform(1.1, 2.1), r) end
	box(m, (s.lo.X + s.hi.X) / 2, (s.lo.Y + s.hi.Y) / 2 - 14, g + .04, math.min(330, (s.hi.X - s.lo.X) / 2), 4, .06, "paving")
end
function Scene.volcano(s)
	local m, r, g = s.m, s.r, s.g
	for _, q in s.spots(18, 24, 95, 6) do             -- mill halls
		local w, d, h = r:uniform(9, 15), r:uniform(8, 11), r:uniform(8, 18)
		building(m, q[1], q[2], g, g + 2 * h, w, d, 0, "w" .. r:randint(1, 4), "steel", 4)
		m:roof(CF(q[1], q[2], g + 2 * h + 2), w + .3, d + .3, 2, "dark")
	end
	for _, q in s.spots(16, 18, 90, 3) do             -- stacks
		local h = q[3] + r:uniform(10, 40)
		m:cyl({q[1], q[2], (g + h) / 2}, 2.6, (h - g) / 2, r:choice({"w1", "w2", "w3"}), 14, 1.6)
		post(m, q[1], q[2], h - 1.2, h, 1.95, "dark")
	end
	for _, q in s.spots(12, 17, 80, 4) do             -- blast furnaces, open at the top
		local h = q[3] + r:uniform(-6, 10)
		post(m, q[1], q[2], g, h - 4, 3.6, "w3")
		m:cyl({q[1], q[2], h - 2}, 3.6, 2, "w2", 14, 2.4)
		for i = 1, 3 do m:ring({q[1], q[2], g + (h - 4 - g) * i / 4}, 3.8, .18, "steel", 0, 14, true) end
		post(m, q[1], q[2], h, h + .1, 2.1, "molten")
		rodTo(m, q[1] + 3, q[2], h - 3, q[1] + 10, q[2] + 2, g, .5)
	end
	for _ = 1, 3 do                                   -- channels of molten steel
		box(m, (s.lo.X + s.hi.X) / 2, r:uniform(s.lo.Y + 190, s.hi.Y - 190), g + .06, math.min(330, (s.hi.X - s.lo.X) / 2), 2.4, .1, "molten")
	end
	for _, q in s.spots(6, 24, 60, 5) do              -- ladle cranes
		local h = q[3] + 16
		for t = -1, 1, 2 do box(m, q[1], q[2] + t * 9, (g + h) / 2, .6, .6, (h - g) / 2, "yellow") end
		box(m, q[1], q[2], h, .8, 10, .8, "yellow")
		box(m, q[1], q[2], h - 5, .08, .08, 4.5, "dark")
		m:cyl({q[1], q[2], h - 11}, 1.6, 1.6, "w2", 12, 2)
	end
	for _, q in s.spots(22, 10, 70) do box(m, q[1], q[2], g + 1, r:uniform(1.5, 4), r:uniform(1.5, 3), r:uniform(.8, 2), r:choice({"rust", "steel", "w2"}), r:uniform(0, 3)) end
end
return Real
