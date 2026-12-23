--!nocheck
-- The things a real place is full of: buildings with proper fronts and roofs, vehicles, trees, street furniture, people.
-- m is a Parts collector; metres, Z up. Slots are colours in Real.palette. r is the level's own random generator,
-- so a level always looks the same.
local Kit = {}
local V, CF = Vector3.new, CFrame.new
local cos, sin, pi, floor, clamp = math.cos, math.sin, math.pi, math.floor, math.clamp
local function rz(a) return CFrame.fromAxisAngle(V(0, 0, 1), a) end
local function rx(a) return CFrame.fromAxisAngle(V(1, 0, 0), a) end
local function ry(a) return CFrame.fromAxisAngle(V(0, 1, 0), a) end
local UP = ry(-pi / 2)
Kit.PAINT = {"red", "blue", "white", "green", "yellow", "navy", "silver", "dark"}
Kit.CLOTH = {"red", "blue", "white", "green", "yellow", "navy", "orange", "dark"}

function Kit.at(x, y, z, yaw) return CF(x, y, z) * rz(yaw or 0) end
-- full sizes, placed inside a frame
local function B(m, cf, x, y, z, sx, sy, sz, slot, yaw) m:put("box", cf * CF(x, y, z) * rz(yaw or 0), V(sx, sy, sz), slot) end
local function P(m, cf, x, y, z, h, r, slot) m:put("cyl", cf * CF(x, y, z + h / 2) * UP, V(h, 2 * r, 2 * r), slot) end      -- upright, z = foot
local function O(m, cf, x, y, z, sx, sy, sz, slot) m:put("ball", cf * CF(x, y, z), V(sx, sy, sz), slot) end
function Kit.rod(m, a, b, t, slot) m:tube({{a.X, a.Y, a.Z}, {b.X, b.Y, b.Z}}, t, slot, 6) end
local function R(m, cf, a, b, t, slot) Kit.rod(m, cf * a, cf * b, t, slot) end
Kit.B, Kit.P, Kit.O, Kit.R = B, P, O, R

-- ------------------------------------------------------------------ roofs
local ROOF = {}
function ROOF.hut(m, c, r, wall)
	B(m, c, 0, 0, 1.35, 3, 2.6, 2.7, wall) B(m, c, 0, 0, 2.78, 3.4, 3, .16, "coping") B(m, c, .3, -1.32, 1.05, 1, .08, 2.1, "door")
end
function ROOF.air(m, c, r)
	for i = 0, r:randint(0, 1) do
		B(m, c, i * 2.3, 0, .75, 1.9, 1.5, 1.2, "silver") P(m, c, i * 2.3, 0, 1.35, .1, .6, "dark") B(m, c, i * 2.3, -.77, .75, 1.5, .04, .8, "grille")
	end
end
function ROOF.duct(m, c, r)
	B(m, c, 0, 0, .7, 4.6, .6, .6, "silver") B(m, c, 2.3, .9, .7, .6, 2.4, .6, "silver") B(m, c, -2.1, 0, .25, .3, .5, .5, "dark")
end
function ROOF.vents(m, c, r)
	for i = -1, 1 do P(m, c, i * 1.1, i * .3, 0, .9, .16, "silver") O(m, c, i * 1.1, i * .3, 1, .6, .6, .5, "silver") end
end
function ROOF.tank(m, c, r)
	for a = 0, 3 do P(m, c, (a % 2 * 2 - 1) * 1.1, (a // 2 * 2 - 1) * 1.1, 0, 2.5, .09, "steel") end
	B(m, c, 0, 0, 1.4, 2.4, .08, .08, "steel") B(m, c, 0, 0, 2.5, 3, 3, .14, "steel") P(m, c, 0, 0, 2.55, 3.1, 1.7, "wood")
	for z = 0, 1 do P(m, c, 0, 0, 3.2 + z * 1.6, .1, 1.74, "dark") end
	P(m, c, 0, 0, 5.65, .35, 1.4, "dark") P(m, c, 0, 0, 6, .35, .7, "dark")
end
function ROOF.sky(m, c, r)
	B(m, c, 0, 0, .3, 3.2, 2, .6, "coping")
	m:roof(c * CF(0, 0, .95), 1.5, .9, .35, "pane")
end
function ROOF.mast(m, c, r)
	P(m, c, 0, 0, 0, 5, .06, "steel")
	for i = 1, 3 do B(m, c, 0, 0, 2.6 + i * .7, 1.7 - i * .35, .05, .05, "steel") end
	O(m, c, 1.3, 0, 1, .35, 1.2, 1.2, "white") P(m, c, 1.4, 0, 0, .9, .05, "steel")
end
function ROOF.sun(m, c, r)
	for i = 0, 1 do m:put("box", c * CF(0, i * 1.7 - .8, .55) * rx(.45), V(4.2, 1.2, .07), "navy") B(m, c, 0, i * 1.7 - .5, .3, 4, .06, .5, "steel") end
end
function ROOF.garden(m, c, r)
	B(m, c, 0, 0, .06, 4.4, 3.4, .1, "wood") B(m, c, 0, 1.5, .4, 4.2, .6, .7, "coping") B(m, c, 0, 1.5, .95, 4, .7, .6, "hedge")
	B(m, c, -1, -.4, .5, 1.1, .9, .08, "wood") P(m, c, -1, -.4, 0, 2.3, .04, "white") m:cyl({(c * CF(-1, -.4, 2.35)).X, (c * CF(-1, -.4, 2.35)).Y, (c * CF(-1, -.4, 2.35)).Z}, 1.2, .2, "red", 12, .2)
end
local CLUTTER = {"air", "duct", "vents", "sky", "mast", "sun", "air", "garden", "air", "vents"}
-- low wall round the edge, then plant, tanks and huts on their own spots
function Kit.roof(m, cf, hx, hy, z, wall, r, lvl, old)
	B(m, cf, 0, 0, z + .03, 2 * hx - .2, 2 * hy - .2, .06, "roofing")
	for s = -1, 1, 2 do
		B(m, cf, 0, s * (hy - .12), z + .45, 2 * hx + .1, .34, .9, wall)
		B(m, cf, s * (hx - .12), 0, z + .45, .34, 2 * hy - .4, .9, wall)
	end
	if lvl < 2 then return end
	local spots = {{-.5, -.45}, {.5, .45}, {.5, -.45}, {-.5, .45}}
	local a = r:randint(1, 4)
	for i = 1, if lvl > 2 then 4 else 2 do
		local q = spots[(a + i) % 4 + 1]
		if hx < 3 or hy < 3 then q = {0, 0} if i > 1 then break end end
		local kind = if i == 1 then "hut" elseif i == 2 and old then "tank" else r:choice(CLUTTER)
		ROOF[kind](m, cf * CF(q[1] * hx, q[2] * hy, z + .05) * rz(if kind == "hut" then 0 else r:randint(0, 1) * pi / 2), r, wall)
	end
end

-- ------------------------------------------------------------------ building fronts
-- kind: brick, stone, office, glass. lvl 3: close to the runner, 2: across the street, 1: far away.
-- plain: a course platform sits on top, so no roof and nothing sticking out
function Kit.building(m, x, y, lo, hi, hx, hy, yaw, wall, kind, lvl, r, plain, upper)
	local h = hi - lo
	local cf = CF(x, y, 0) * rz(yaw or 0)
	local mid = (lo + hi) / 2
	local n = clamp(floor(h / 3.5), 1, ({4, 7, 11})[lvl])
	local f = h / n
	if kind == "glass" then
		B(m, cf, 0, 0, mid, 2 * hx, 2 * hy, h, "tower")
		for i = 1, n do B(m, cf, 0, 0, lo + f * i - .25, 2 * hx + .08, 2 * hy + .08, .5, "spandrel") end
		local k, q = clamp(floor(hx / 1.1), 2, ({2, 4, 6})[lvl]), clamp(floor(hy / 1.1), 2, ({2, 4, 6})[lvl])
		for i = 0, k do B(m, cf, (i / k * 2 - 1) * hx, 0, mid, .14, 2 * hy + .34, h, "silver") end
		for i = 0, q do B(m, cf, 0, (i / q * 2 - 1) * hy, mid, 2 * hx + .34, .14, h, "silver") end
		if lvl > 1 then B(m, cf, 0, 0, lo + 2.4, 2 * hx + 1.6, 2 * hy + 1.6, .3, "silver") end
	else
		local ribbon = kind == "office"
		B(m, cf, 0, 0, mid, 2 * hx, 2 * hy, h, wall)
		local tall = if ribbon then .5 else .56
		for i = 1, n do
			local z = lo + f * (i - .45)
			B(m, cf, 0, 0, z, 2 * hx + .1, 2 * hy + .1, f * tall, "pane")
			if lvl > 1 then
				B(m, cf, 0, 0, z - f * tall / 2 - .07, 2 * hx + .46, 2 * hy + .46, .16, "sill")          -- sill
				if lvl > 2 and not ribbon then B(m, cf, 0, 0, z + f * tall / 2 + .06, 2 * hx + .34, 2 * hy + .34, .2, "sill") end      -- lintel
			end
		end
		local gap = if ribbon then 3.4 else 2.2
		local kx, ky = clamp(floor(2 * hx / gap), 1, ({3, 5, 7})[lvl]), clamp(floor(2 * hy / gap), 1, ({3, 5, 7})[lvl])
		local wide = if ribbon then .3 else .42 * math.min(2 * hx / kx, 2 * hy / ky)
		for i = 0, kx do B(m, cf, (i / kx * 2 - 1) * (hx - wide / 2 + .02), 0, mid, wide, 2 * hy + .3, h, wall) end
		for i = 0, ky do B(m, cf, 0, (i / ky * 2 - 1) * (hy - wide / 2 + .02), mid, 2 * hx + .3, wide, h, wall) end
		if lvl > 1 then
			-- blinds drawn to different heights, seen through both fronts
			for _ = 1, lvl * 3 do
				local i, z = r:randint(1, n), 0
				local d = f * tall * r:uniform(.3, .85)
				z = lo + f * (i - .45) + f * tall / 2 - d / 2
				if r:random() < .5 then
					local w = 2 * hx / kx
					B(m, cf, -hx + w * (r:randint(1, kx) - .5), 0, z, w - wide, 2 * hy + .15, d, r:choice({"blind", "blind", "curtain"}))
				else
					local w = 2 * hy / ky
					B(m, cf, 0, -hy + w * (r:randint(1, ky) - .5), z, 2 * hx + .15, w - wide, d, r:choice({"blind", "blind", "curtain"}))
				end
			end
			if not upper then                             -- shop front at street level
			local g = math.min(3.6, f)
			B(m, cf, 0, 0, lo + .3, 2 * hx + .5, 2 * hy + .5, .6, "coping")
			B(m, cf, 0, 0, lo + g + .1, 2 * hx + .6, 2 * hy + .6, .5, r:choice({"sill", "navy", "green", "red"}))
			for s = -1, 1, 2 do
				B(m, cf, r:uniform(-.5, .5) * hx, s * (hy + .22), lo + 1.3, 1.5, .12, 2.6, "door")
				m:put("box", cf * CF(-.45 * hx, s * (hy + .85), lo + g - .4) * rx(-s * .4), V(hx * .8, 1.5, .08), r:choice({"red", "green", "navy", "yellow"}))
			end
			end
		end
		if lvl > 2 and not plain then
			local s, w = r:choice({-1, 1}), math.min(2.1, hx * .7)
			local first = math.max(1, n - 6)
			if kind == "brick" then                       -- fire escape
				local u = r:uniform(-.35, .35) * hx
				for i = first, n - 1 do
					local z = lo + f * i + .1
					B(m, cf, u, s * (hy + .75), z, 2 * w, 1.2, .08, "iron")
					B(m, cf, u, s * (hy + 1.32), z + .95, 2 * w, .05, .06, "iron")
					B(m, cf, u - w, s * (hy + 1.32), z + .5, .05, .05, .95, "iron") B(m, cf, u + w, s * (hy + 1.32), z + .5, .05, .05, .95, "iron")
					if i > first then
						local d = if i % 2 == 0 then 1 else -1
						R(m, cf, V(u - d * w * .8, s * (hy + .8), z - f), V(u + d * w * .8, s * (hy + .8), z), .09, "iron")
					end
				end
			elseif kind == "stone" then                   -- balconies
				for i = first, n - 1 do
					if i % 2 == n % 2 then
						for q = -1, 1, 2 do
							local z = lo + f * i
							B(m, cf, q * hx * .5, s * (hy + .6), z, w * 1.3, 1.1, .16, "sill")
							B(m, cf, q * hx * .5, s * (hy + 1.1), z + .55, w * 1.3, .05, .9, "iron")
						end
					end
				end
			end
			for _ = 1, 4 do                               -- window units and a drainpipe
				local i = r:randint(first, n)
				B(m, cf, -hx + 2 * hx / kx * (r:randint(1, kx) - .5), -s * (hy + .3), lo + f * (i - .45) - f * tall * .3, .8, .5, .5, "silver")
			end
			P(m, cf, hx * .97, -s * (hy + .28), lo, h, .09, "steel")
		end
	end
	if plain then return end
	if kind ~= "glass" then
		B(m, cf, 0, 0, hi - .25, 2 * hx + .7, 2 * hy + .7, .5, if kind == "brick" then "sill" else wall)
		if lvl > 1 then B(m, cf, 0, 0, hi + .02, 2 * hx + 1.1, 2 * hy + 1.1, .16, "coping") end
	end
	if lvl > 1 and h > 26 and hx > 6 and hy > 5 and r:random() < .4 then          -- upper floors stepped back
		local e = r:uniform(6, 12)
		B(m, cf, 0, 0, hi + .5, 2 * hx, 2 * hy, .9, if kind == "glass" then "silver" else wall)
		return Kit.building(m, x, y, hi, hi + e, hx * .66, hy * .66, yaw, wall, kind, math.min(lvl, 2), r, false, true)
	end
	Kit.roof(m, cf, hx, hy, hi, if kind == "glass" then "silver" else wall, r, lvl, kind == "brick")
end

-- hall: ribbed walls, high windows, loading doors, saw-tooth or gable roof with vents
function Kit.hall(m, x, y, z, hx, hy, h, yaw, wall, r, lvl, saw)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 0, 0, h / 2, 2 * hx, 2 * hy, h, wall)
	B(m, cf, 0, 0, .5, 2 * hx + .2, 2 * hy + .2, 1, "coping")
	B(m, cf, 0, 0, h * .78, 2 * hx + .1, 2 * hy + .1, math.min(1.6, h * .22), "pane")
	local k = clamp(floor(hx / 1.8), 2, lvl * 3)
	for i = 0, k do B(m, cf, (i / k * 2 - 1) * (hx - .1), 0, h / 2, .3, 2 * hy + .3, h, wall) end
	for i = 0, 2 do B(m, cf, 0, (i - 1) * (hy - .1), h / 2, 2 * hx + .3, .3, h, wall) end
	B(m, cf, 0, 0, h, 2 * hx + .6, 2 * hy + .6, .3, "steel")
	if saw then
		for i = 0, 2 do
			local u = (i - 1) * hx * .667
			m:put("wedge", cf * CF(u, 0, h + 1.2) * CFrame.fromMatrix(Vector3.zero, V(0, 1, 0), V(0, 0, 1), V(1, 0, 0)), V(2 * hy, 2.2, hx * .64), "slate")
			if lvl > 1 then B(m, cf, u + hx * .325, 0, h + 1.15, .06, 2 * hy - 1, 1.5, "pane") end
		end
	else
		m:roof(cf * CF(0, 0, h + hy * .22 + .1), hx + .4, hy + .4, hy * .22, "slate")
		if lvl > 1 then for i = -1, 1 do B(m, cf, i * hx * .55, 0, h + hy * .44 + .2, 1.4, 1.2, .9, "silver") end end
	end
	if lvl > 1 then
		for s = -1, 1, 2 do
			for i = -1, 1 do
				B(m, cf, i * hx * .55, s * (hy + .18), 1.9, 2.8, .1, 3.4, if i == 0 then "blue" else "shutter")
				B(m, cf, i * hx * .55, s * (hy + .9), 4, 3.4, 1.6, .12, "steel")
			end
			P(m, cf, s * (hx - .3), hy + .25, 0, h, .1, "steel")
		end
		B(m, cf, hx * .3, -hy - .9, .5, hx, 1.6, 1, "coping")
	end
end

-- cottage: gable roof, porch, chimney, shutters
function Kit.house(m, x, y, z, yaw, wall, roof, r, s)
	local cf = CF(x, y, z) * rz(yaw)
	s = s or 1
	local w, d, h = 7 * s, 6 * s, 3.4 * s * r:randint(1, 2)
	B(m, cf, 0, 0, h / 2, w, d, h, wall) B(m, cf, 0, 0, .25, w + .3, d + .3, .5, "coping")
	m:roof(cf * CF(0, 0, h + 1.3 * s), w / 2 + .5, d / 2 + .5, 1.3 * s, roof)
	B(m, cf, w * .3, d * .15, h + 2.3 * s, .8, .8, 2.4 * s, "chimney")
	for q = -1, 1, 2 do
		for f = 1.7 * s, h, 3.4 * s do
			for u = -1, 1, 2 do B(m, cf, u * w * .29, q * (d / 2 + .02), f, 1.3, .1, 1.4, "white") B(m, cf, u * w * .29, q * (d / 2 + .05), f, 1.1, .1, 1.2, "pane") end
			B(m, cf, q * (w / 2 + .03), 0, f, .1, 1.2, 1.3, "pane")
		end
	end
	B(m, cf, 0, -d / 2 - .05, 1.1, 1, .12, 2.2, "door") B(m, cf, 0, -d / 2 - .9, 2.6, 3, 1.8, .14, roof)
	for q = -1, 1, 2 do P(m, cf, q * 1.35, -d / 2 - 1.6, 0, 2.6, .08, "white") end
	B(m, cf, 0, -d / 2 - .9, .15, 3, 1.8, .3, "coping")
end

-- ------------------------------------------------------------------ vehicles
function Kit.car(m, x, y, z, yaw, paint, far)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 0, 0, .62, 4.3, 1.8, .55, paint) B(m, cf, -.25, 0, 1.13, 2.4, 1.6, .5, "pane") B(m, cf, -.3, 0, 1.42, 1.8, 1.55, .09, paint)
	for s = -1, 1, 2 do m:put("cyl", cf * CF(s * 1.35, 0, .36) * rz(pi / 2), V(1.86, .7, .7), "tyre") end
	if far then return end
	B(m, cf, 1.1, 0, .92, 1.6, 1.6, .1, paint)
	B(m, cf, 2.12, 0, .7, .1, 1.6, .18, "white") B(m, cf, -2.12, 0, .74, .1, 1.6, .16, "red") B(m, cf, 0, 0, .4, 4.5, 1.7, .16, "tyre")
end
function Kit.van(m, x, y, z, yaw, paint)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, -.7, 0, 1.45, 4.4, 2, 2.1, paint) B(m, cf, 2, 0, 1, 1.2, 1.9, 1.2, paint) B(m, cf, 1.75, 0, 1.85, .7, 1.8, .7, "pane")
	B(m, cf, -.7, 0, 1.5, 2.6, 2.04, .7, "white") B(m, cf, 2.62, 0, .7, .08, 1.7, .25, "white")
	for s = -1, 1, 2 do m:put("cyl", cf * CF(s * 1.7, 0, .42) * rz(pi / 2), V(2.06, .84, .84), "tyre") end
end
function Kit.truck(m, x, y, z, yaw, paint, load)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 4.6, 0, 1.7, 2, 2.3, 2.4, paint) B(m, cf, 5.35, 0, 2.2, .6, 2.1, .9, "pane") B(m, cf, 5.65, 0, .8, .1, 2.2, .4, "silver")
	B(m, cf, -.4, 0, .85, 8.4, 1.2, .3, "dark") B(m, cf, -.7, 0, 2.5, 7.8, 2.4, 2.8, load or "white") B(m, cf, -.7, 0, 2.5, 7.84, 2.44, .35, paint)
	for _, u in {4.5, 1.2, -2.6, -3.8} do m:put("cyl", cf * CF(u, 0, .5) * rz(pi / 2), V(2.3, 1, 1), "tyre") end
end
function Kit.bus(m, x, y, z, yaw, paint)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 0, 0, 1.7, 11, 2.5, 2.7, paint) B(m, cf, 0, 0, 2.05, 10.4, 2.56, 1, "pane") B(m, cf, 5.48, 0, 1.9, .1, 2.2, 1.4, "pane")
	for i = -2, 2 do B(m, cf, i * 2.1, 0, 2.05, .16, 2.6, 1.05, paint) end
	B(m, cf, -1, 0, 3.15, 4, 1.6, .25, "white")
	for _, u in {3.6, -3.4} do m:put("cyl", cf * CF(u, 0, .5) * rz(pi / 2), V(2.55, 1, 1), "tyre") end
end
function Kit.container(m, x, y, z, yaw, paint, lvl)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 0, 0, 1.3, 6, 2.4, 2.6, paint)
	for s = -1, 1, 2 do B(m, cf, s * 2.95, 0, 1.3, .14, 2.5, 2.7, "dark") end
	if lvl then
		for i = -2, 2 do B(m, cf, i * 1, 0, 1.3, .12, 2.48, 2.3, paint) end
		for s = -1, 1, 2 do B(m, cf, 3.04, s * .4, 1.3, .06, .06, 2.3, "silver") end
	end
end

-- ------------------------------------------------------------------ trees and plants
function Kit.tree(m, x, y, z, s, r)
	local cf = CF(x, y, z) * rz(r:uniform(0, 6))
	P(m, cf, 0, 0, 0, 3.4 * s, .2 * s, "bark")
	R(m, cf, V(0, 0, 2.3 * s), V(1.2 * s, 0, 3.7 * s), .1 * s, "bark") R(m, cf, V(0, 0, 2.6 * s), V(-.9 * s, .7 * s, 3.8 * s), .09 * s, "bark")
	O(m, cf, 0, 0, 4.7 * s, 3.6 * s, 3.5 * s, 3 * s, "leaf") O(m, cf, 1.3 * s, .2 * s, 4.1 * s, 2.7 * s, 2.6 * s, 2.1 * s, "leaf2")
	O(m, cf, -1.1 * s, .8 * s, 4.3 * s, 2.7 * s, 2.7 * s, 2.2 * s, "leaf") O(m, cf, -.2 * s, -1.1 * s, 4.2 * s, 2.7 * s, 2.5 * s, 2.1 * s, "leaf3")
	O(m, cf, .3 * s, .2 * s, 5.9 * s, 2.3 * s, 2.3 * s, 1.7 * s, "leaf2")
end
function Kit.pine(m, x, y, z, s, r)
	local cf = CF(x, y, z)
	P(m, cf, 0, 0, 0, 2 * s, .2 * s, "bark")
	for i = 0, 3 do m:cyl({x, y, z + (1.9 + i * 1.35) * s}, (1.9 - i * .42) * s, .8 * s, if i % 2 == 0 then "pine" else "leaf", 10, (1 - i * .3) * s) end
end
function Kit.palm(m, x, y, z, h, r)
	local cf = CF(x, y, z) * rz(r:uniform(0, 6))
	R(m, cf, V(0, 0, 0), V(h * .06, 0, h * .5), .24, "bark") R(m, cf, V(h * .06, 0, h * .5), V(h * .18, 0, h), .19, "bark")
	for i = 0, 6 do
		local a = i * pi * 2 / 7
		m:put("box", cf * CF(h * .18, 0, h) * rz(a) * ry(.45) * CF(1.7, 0, 0), V(3.6, .75, .1), if i % 2 == 0 then "leaf" else "leaf2")
	end
	O(m, cf, h * .18, 0, h - .2, .8, .8, .7, "bark")
end
function Kit.bush(m, x, y, z, s, r)
	local cf = CF(x, y, z)
	O(m, cf, 0, 0, .4 * s, 1.9 * s, 1.7 * s, 1.4 * s, "leaf") O(m, cf, .8 * s, .3 * s, .3 * s, 1.3 * s, 1.3 * s, s, "leaf2") O(m, cf, -.6 * s, .5 * s, .3 * s, 1.2 * s, 1.1 * s, .9 * s, "leaf3")
end
function Kit.fern(m, x, y, z, s, r)
	for i = 0, 4 do m:put("box", CF(x, y, z + .1) * rz(i * 1.2566 + x) * ry(-.55) * CF(.9 * s, 0, 0), V(1.8 * s, .45 * s, .06), if i % 2 == 0 then "leaf2" else "leaf3") end
end
function Kit.rocks(m, x, y, z, s, r, slots)
	for i = 1, 3 do
		local e = s * r:uniform(.5, 1.1)
		m:put(if i == 2 then "ball" else "box", CF(x + r:uniform(-1, 1) * s, y + r:uniform(-1, 1) * s, z + e * .3) * rz(r:uniform(0, 3)) * rx(r:uniform(-.3, .3)) * ry(r:uniform(-.3, .3)), V(1.6 * e, 1.2 * e, e), slots[i % #slots + 1])
	end
end

-- ------------------------------------------------------------------ street furniture and people
function Kit.lamp(m, x, y, z, yaw)
	local cf = CF(x, y, z) * rz(yaw)
	P(m, cf, 0, 0, 0, 7, .09, "iron") P(m, cf, 0, 0, 0, .8, .18, "iron") B(m, cf, 1, 0, 7, 2.1, .1, .1, "iron") B(m, cf, 1.8, 0, 6.93, .8, .3, .12, "white")
end
function Kit.signal(m, x, y, z, yaw)
	local cf = CF(x, y, z) * rz(yaw)
	P(m, cf, 0, 0, 0, 5.6, .1, "iron") B(m, cf, 1.7, 0, 5.5, 3.5, .1, .1, "iron") B(m, cf, 3.2, 0, 5.1, .4, .3, 1.1, "yellow")
	O(m, cf, 3.2, -.16, 5.45, .24, .1, .24, "red") O(m, cf, 3.2, -.16, 5.1, .24, .1, .24, "orange") O(m, cf, 3.2, -.16, 4.75, .24, .1, .24, "green")
end
function Kit.bench(m, x, y, z, yaw)
	local cf = CF(x, y, z) * rz(yaw)
	B(m, cf, 0, 0, .48, 1.8, .5, .08, "wood") B(m, cf, 0, .27, .82, 1.8, .07, .4, "wood") for s = -1, 1, 2 do B(m, cf, s * .7, 0, .24, .08, .45, .48, "iron") end
end
function Kit.bin(m, x, y, z) local cf = CF(x, y, z) P(m, cf, 0, 0, 0, .95, .3, "green") P(m, cf, 0, 0, .95, .1, .33, "dark") end
function Kit.person(m, x, y, z, yaw, r)
	local cf = CF(x, y, z) * rz(yaw)
	local shirt, skin = r:choice(Kit.CLOTH), r:choice({"skin", "skin2", "skin3"})
	for s = -1, 1, 2 do
		local a = s * .35
		m:put("box", cf * CF(0, s * .12, .84) * ry(a) * CF(0, 0, -.42), V(.19, .19, .86), "trouser")
		m:put("box", cf * CF(0, s * .31, 1.4) * ry(-a) * CF(0, 0, -.3), V(.14, .14, .62), shirt)
	end
	B(m, cf, 0, 0, 1.14, .27, .46, .62, shirt) O(m, cf, 0, 0, 1.64, .3, .28, .34, skin) O(m, cf, -.04, 0, 1.73, .32, .31, .24, r:choice({"bark", "dark", "blind"}))
end
function Kit.fence(m, a, b, z, slot, step, h)                    -- a, b: ends
	local d = b - a
	local n = math.max(1, floor(d.Magnitude / (step or 3)))
	local yaw = math.atan2(d.Y, d.X)
	local cf = CF((a.X + b.X) / 2, (a.Y + b.Y) / 2, z) * rz(yaw)
	h = h or 1.2
	for i = 1, 2 do B(m, cf, 0, 0, h * i / 2 - .06, d.Magnitude, .06, .1, slot) end
	for i = 0, n do B(m, cf, (i / n - .5) * d.Magnitude, 0, h / 2, .1, .1, h, slot) end
end
function Kit.pole(m, x, y, z, yaw)                               -- telegraph pole
	local cf = CF(x, y, z) * rz(yaw)
	P(m, cf, 0, 0, 0, 9, .14, "bark") B(m, cf, 0, 0, 8.3, .14, 2.6, .16, "bark") B(m, cf, 0, 0, 7.5, .14, 1.9, .16, "bark")
	for s = -1, 1, 2 do P(m, cf, 0, s * 1.15, 8.38, .25, .07, "white") P(m, cf, 0, s * .75, 7.58, .25, .07, "white") end
end
function Kit.smoke(m, x, y, z, s) for i = 0, 3 do O(m, CF(x, y, z), i * i * .9 * s, i * .5 * s, (1.2 + i * 2) * s, (2 + i * 1.1) * s, (2 + i) * s, (1.7 + i * .7) * s, "smoke") end end
function Kit.pylon(m, x, y, z, h, yaw)
	local cf = CF(x, y, z) * rz(yaw)
	for a = 0, 3 do
		local s, t = a % 2 * 2 - 1, a // 2 * 2 - 1
		R(m, cf, V(s * 2, t * 2, 0), V(s * .4, t * .4, h), .12, "steel")
	end
	for i = 1, 4 do local e = 2 - 1.6 * i / 5 for s = -1, 1, 2 do R(m, cf, V(-e, s * e, h * i / 5), V(e, s * e, h * (i + .8) / 5), .06, "steel") end end
	for i = 0, 2 do B(m, cf, 0, 0, h - i * 2.6, .3, 9 - i, .25, "steel") for s = -1, 1, 2 do B(m, cf, 0, s * (4.3 - i / 2), h - i * 2.6 - .5, .12, .12, .8, "white") end end
end
return Kit
