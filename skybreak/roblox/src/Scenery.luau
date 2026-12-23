--!nocheck
-- What stands around the course in each world, filled in from the nearest things outwards until the part budget is spent.
local Kit = require(script.Parent.Kit)
local Scenery = {}
local V, CF = Vector3.new, CFrame.new
local cos, sin, pi, floor, clamp, max, min = math.cos, math.sin, math.pi, math.floor, math.clamp, math.max, math.min
local B, P, O, at = Kit.B, Kit.P, Kit.O, Kit.at
local PAINT = Kit.PAINT

local Site = {}
Site.__index = Site
function Site.new(m, r, lv, g, k)
	local s = setmetatable({m = m, r = r, lv = lv, g = g, k = k, taken = {}, cap = 700 + 5200 * k}, Site)
	local lo, hi = V(1e9, 1e9, 0), V(-1e9, -1e9, 0)
	for _, p in lv.path do lo, hi = lo:Min(V(p[1], p[2], 0)), hi:Max(V(p[1], p[2], 0)) end
	s.lo, s.hi, s.mid = lo, hi, (lo + hi) / 2
	local run = 0
	for i = 2, #lv.path do run += math.sqrt((lv.path[i][1] - lv.path[i - 1][1]) ^ 2 + (lv.path[i][2] - lv.path[i - 1][2]) ^ 2) end
	s.long = clamp(run / 300, 1, 2)                 -- long courses need more to fill them
	return s
end
function Site:base(x, y)                          -- distance to the nearest course block, seen from above
	local best = 1e9
	for _, o in self.lv.boxes do
		local dx, dy = x - o.x, y - o.y
		local a, b = max(0, math.abs(dx * o.c + dy * o.s) - o.hx), max(0, math.abs(dy * o.c - dx * o.s) - o.hy)
		local d = a * a + b * b
		if d < best then best = d end
	end
	return math.sqrt(best)
end
function Site:gap(x, y)                           -- distance to the course and the way between its blocks; height there
	local best, z = 1e9, 0
	local path = self.lv.path
	for i = 1, #path - 1 do
		local p, q = path[i], path[i + 1]
		local dx, dy = q[1] - p[1], q[2] - p[2]
		local u = clamp(((x - p[1]) * dx + (y - p[2]) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
		local d = (x - p[1] - dx * u) ^ 2 + (y - p[2] - dy * u) ^ 2
		if d < best then best, z = d, p[3] + (q[3] - p[3]) * u end
	end
	return min(math.sqrt(best), self:base(x, y)), z
end
function Site:full(share) return #self.m.list > self.cap * (share or 1) end
function Site:lvl(gap)                            -- how much detail something that far away deserves
	local l = if gap < 34 then 3 elseif gap < 78 then 2 else 1
	if l == 3 and self:full(.5) then l = 2 end
	if l == 2 and self:full(.75) then l = 1 end
	return l
end
function Site:open(x, y, rad)
	for _, t in self.taken do if (t[1] - x) ^ 2 + (t[2] - y) ^ 2 < (t[3] + rad) ^ 2 then return false end end
	return true
end
-- n things of radius a..b whose edge is lo..hi metres off the course. low: stays far below, so only the supports matter
function Site:place(n, a, b, lo, hi, fn, low)
	local r, path = self.r, self.lv.path
	local done = 0
	n = math.ceil(n * self.k * self.long)
	for _ = 1, n * 7 do
		if done >= n or self:full() then return end
		local p, t, d, rad = r:choice(path), r:uniform(0, 2 * pi), r:uniform(lo, hi), r:uniform(a, b)
		local x, y = p[1] + (d + rad) * cos(t), p[2] + (d + rad) * sin(t)
		if self:open(x, y, rad) then
			local gap, z = self:gap(x, y)
			local free = if low then self:base(x, y) - rad >= 1.5 else gap - rad >= lo
			if free then
				table.insert(self.taken, {x, y, rad})
				done += 1
				fn(x, y, z, rad, self:lvl(max(0, gap - rad)))
			end
		end
	end
end
function Site:ring(n, near, far, fn)              -- things on the horizon
	local c, e = self.mid, (self.hi - self.lo) / 2
	for i = 1, math.ceil(n * (.4 + .6 * self.k)) do
		local a, d = i / math.ceil(n * (.4 + .6 * self.k)) * 2 * pi + self.r:uniform(-.08, .08), self.r:uniform(near, far)
		fn(c.X + cos(a) * (e.X + d), c.Y + sin(a) * (e.Y + d), a)
	end
end
function Site:patches(n, a, b, slots, off)        -- worn and overgrown ground, so it is never one flat colour
	local r = self.r
	for i = 1, math.ceil(n * self.k) do
		local x, y = r:uniform(self.lo.X - 110, self.hi.X + 110), r:uniform(self.lo.Y - 110, self.hi.Y + 110)
		self.m:put("cyl", CF(x, y, self.g + .02 + i * .0015 + (off or 0)) * CFrame.fromAxisAngle(V(0, 1, 0), -pi / 2), V(.04, r:uniform(a, b), r:uniform(a, b)), r:choice(slots))
	end
end
function Site:hills(slot, slot2, h1, h2)
	self:ring(22, 210, 330, function(x, y, a)
		local w = self.r:uniform(90, 150)
		O(self.m, at(x, y, self.g - 2, a), 0, 0, 0, w, w * 1.5, 2 * self.r:uniform(h1, h2), if self.r:random() < .5 then slot else slot2)
	end)
end
-- a long flat strip (road, river, track bed) across the whole map, along x or y
local function strip(s, along, at0, half, slot, z)
	local L = min(338, ((if along == "x" then s.hi.X - s.lo.X else s.hi.Y - s.lo.Y) / 2) + 230)
	if along == "x" then B(s.m, CF(s.mid.X, at0, s.g + z), 0, 0, 0, 2 * L, 2 * half, .08, slot) else B(s.m, CF(at0, s.mid.Y, s.g + z), 0, 0, 0, 2 * half, 2 * L, .08, slot) end
end
local WALLS = {brick = {"w1", "w4", "w5"}, stone = {"w2", "w6"}, office = {"w3", "w2", "w7"}, glass = {"w3"}}
local function kindOf(r)
	local u = r:random()
	local kind = if u < .38 then "brick" elseif u < .63 then "stone" elseif u < .84 then "office" else "glass"
	return kind, r:choice(WALLS[kind])
end
Scenery.kindOf = kindOf
local function people(s, n, lo, hi) s:place(n, .4, .4, lo, hi, function(x, y) Kit.person(s.m, x, y, s.g + .15, s.r:uniform(0, 6), s.r) end, true) end

-- ------------------------------------------------------------------ 1: city blocks, streets and squares
function Scenery.neon(s)
	local m, r, g = s.m, s.r, s.g
	local PX, PY, W = 78, 96, 7.5
	local ox, oy = s.mid.X + 21, s.mid.Y + 30
	local lots, streets = {}, {{}, {}}
	for i = floor((s.lo.X - 150 - ox) / PX), math.ceil((s.hi.X + 150 - ox) / PX) do
		streets[1][#streets[1] + 1] = ox + i * PX
		for j = floor((s.lo.Y - 150 - oy) / PY), math.ceil((s.hi.Y + 150 - oy) / PY) do
			if i == floor((s.lo.X - 150 - ox) / PX) then streets[2][#streets[2] + 1] = oy + j * PY end
			local cx, cy = ox + (i + .5) * PX, oy + (j + .5) * PY
			local d = s:gap(cx, cy)
			if d < 175 then
				B(m, CF(cx, cy, g), 0, 0, .1, PX - 2 * W, PY - 2 * W, .2, "paving")
				for a = -1, 1, 2 do
					for b = -1, 1 do
						local x, y = cx + a * (PX / 2 - W) / 2, cy + b * (PY - 2 * W) / 3
						local e, z = s:gap(x, y)
						lots[#lots + 1] = {e, x, y, z}
					end
				end
			end
		end
	end
	table.sort(lots, function(a, b) return a[1] < b[1] end)
	for n, q in lots do
		if s:full(.9) then break end
		local e, x, y, z = q[1], q[2], q[3], q[4]
		local hx, hy = r:uniform(9.5, 13.5), r:uniform(9.5, 12)
		local rad = max(hx, hy)
		local lvl = s:lvl(max(0, e - rad))
		if e > rad + 9 and (n % 9 ~= 0 or lvl == 1) then
			local kind, wall = kindOf(r)
			local up = if r:random() < .2 then r:uniform(18, 34) else r:uniform(-13, 15)
			if e < 34 then up = min(up, 12) end
			Kit.building(m, x, y, g, max(g + 9, z + up), hx, hy, 0, wall, kind, lvl, r)
			s.taken[#s.taken + 1] = {x, y, rad}
		elseif s:base(x, y) > rad + 2 and n % 3 == 0 then                   -- low block that the course passes over
			local kind, wall = kindOf(r)
			Kit.building(m, x, y, g, max(g + 7, z - r:uniform(13, 22)), hx, hy, 0, wall, kind, min(2, lvl), r)
		elseif s:base(x, y) > 9 then                                           -- a square with trees, or parked cars
			if n % 2 == 0 then
				B(m, CF(x, y, g + .22), 0, 0, 0, 21, 21, .06, "grass") B(m, CF(x, y, g + .25), 0, 0, 0, 21, 2.4, .06, "path") B(m, CF(x, y, g + .25), 0, 0, 0, 2.4, 21, .06, "path")
				P(m, CF(x, y, g), 0, 0, .2, .7, 3, "coping") P(m, CF(x, y, g), 0, 0, .5, .45, 2.6, "water") P(m, CF(x, y, g), 0, 0, .5, 2, .4, "coping")
				for i = 0, 3 do
					local a, b = i % 2 * 2 - 1, i // 2 * 2 - 1
					Kit.tree(m, x + a * 6.5, y + b * 6.5, g + .2, r:uniform(1.2, 1.7), r)
					if lvl > 1 then Kit.bench(m, x + a * 3.6, y + b * 1.9, g + .25, if b > 0 then 0 else pi) end
				end
			else
				B(m, CF(x, y, g + .22), 0, 0, 0, 22, 20, .06, "asphalt")
				for i = -3, 3 do
					B(m, CF(x, y, g + .27), i * 3, 0, 0, .12, 14, .04, "white")
					for t = -1, 1, 2 do if r:random() < .6 then Kit.car(m, x + i * 3 + 1.5, y + t * 5, g + .22, pi / 2, r:choice(PAINT), lvl < 3) end end
				end
			end
		end
	end
	for a, list in streets do
		for _, u in list do
			strip(s, if a == 1 then "y" else "x", u, .1, "yellow", .06)
			for t = -1, 1, 2 do strip(s, if a == 1 then "y" else "x", u + t * 5.2, .06, "white", .05) end
		end
	end
	-- crossings, signals, lamps, trees along the kerb and traffic, where the course is close enough to see them
	local n = 0
	for _, x in streets[1] do
		for _, y in streets[2] do
			if s:gap(x, y) < 75 and not s:full(.94) then
				for t = -1, 1, 2 do
					for i = -2, 2 do
						B(m, CF(x, y, g + .08), i * 2.2, t * 9.5, 0, 1.1, 2.6, .06, "white") B(m, CF(x, y, g + .08), t * 9.5, i * 2.2, 0, 2.6, 1.1, .06, "white")
					end
					Kit.signal(m, x + t * 7.9, y + t * 7.9, g, if t > 0 then pi else 0)
				end
			end
		end
	end
	for a, list in streets do
		for _, u in list do
			local lo, hi = if a == 1 then s.lo.Y else s.lo.X, if a == 1 then s.hi.Y else s.hi.X
			for w = lo - 60, hi + 60, 15 do
				n += 1
				local lane = if n % 2 == 0 then 1 else -1
				local v = w + r:uniform(-4, 4)
				local x, y = if a == 1 then u + lane * 2.7 else v, if a == 1 then v else u - lane * 2.7
				local e = s:base(x, y)
				local road = true
				for _, q in streets[3 - a] do if math.abs(q - v) < 10 then road = false end end
				if e > 7 and e < 95 and road and not s:full(.97) then
					local yaw = (if a == 1 then pi / 2 else 0) + (if lane > 0 then 0 else pi)
					local z, c = g + .05, n % 11
					if c == 0 then Kit.bus(m, x, y, z, yaw, r:choice({"red", "blue", "white"})) elseif c == 5 then Kit.van(m, x, y, z, yaw, r:choice({"white", "yellow", "navy"}))
					elseif c == 8 then Kit.truck(m, x, y, z, yaw, r:choice(PAINT)) elseif r:random() < .62 * s.k + .1 then Kit.car(m, x, y, z, yaw, if n % 5 == 0 then "yellow" else r:choice(PAINT), e > 45) end
					if n % 2 == 0 and e < 70 then
						local q = lane * 8.6
						if n % 4 == 0 then Kit.lamp(m, if a == 1 then u + q else v, if a == 1 then v else u + q, g + .2, (if a == 1 then 0 else pi / 2) + (if lane > 0 then pi else 0))
						else Kit.tree(m, if a == 1 then u + q else v, if a == 1 then v else u + q, g + .2, r:uniform(1, 1.4), r) end
					end
				end
			end
		end
	end
	people(s, 26, 6, 40)
	s:ring(40, 170, 300, function(x, y)                                       -- skyline
		local h, w = r:uniform(36, 95), r:uniform(9, 16)
		local wall = r:choice({"w2", "w3", "w7", "tower"})
		B(m, CF(x, y, g), 0, 0, h / 2, 2 * w, 2 * w, h, wall)
		for i = 1, 4 do B(m, CF(x, y, g), 0, 0, h * i / 4.5, 2 * w + .3, 2 * w + .3, h * .09, "pane") end
		if r:random() < .5 then B(m, CF(x, y, g), 0, 0, h + 5, w, w, 10, wall) P(m, CF(x, y, g), 0, 0, h + 10, 9, .3, "steel") end
	end)
end

-- ------------------------------------------------------------------ 2: a working rail yard
local function wagon(m, cf, kind, paint)
	B(m, cf, 0, 0, 1, 12, 2.4, .3, "dark")
	for s = -1, 1, 2 do B(m, cf, s * 4, 0, .55, 2.6, 2, .5, "tyre") end
	if kind == "tank" then
		m:put("cyl", cf * CF(0, 0, 2.5), V(11.4, 2.6, 2.6), paint) P(m, cf, 0, 0, 3.7, .5, .5, "dark") for s = -1, 1 do m:put("cyl", cf * CF(s * 3.6, 0, 2.5), V(.2, 2.7, 2.7), "steel") end
	elseif kind == "box" then
		B(m, cf, 0, 0, 2.6, 11.6, 2.6, 2.9, paint) B(m, cf, 0, 0, 2.5, 2.4, 2.72, 2.5, "rust") B(m, cf, 0, 0, 4.1, 11.8, 2.2, .2, "steel") for i = -2, 2 do B(m, cf, i * 2.7, 0, 2.6, .14, 2.72, 2.9, "dark") end
	elseif kind == "hopper" then
		B(m, cf, 0, 0, 2.4, 11.4, 2.6, 2.2, paint) B(m, cf, 0, 0, 3.5, 10.8, 2.1, .4, "tyre") for i = -3, 3 do B(m, cf, i * 1.8, 0, 2.4, .14, 2.74, 2.2, paint) end
	else
		for i = -1, 1, 2 do Kit.container(m, (cf * CF(i * 3, 0, 0)).X, (cf * CF(i * 3, 0, 0)).Y, cf.Z + 1.15, select(3, cf:ToOrientation()) * 0 + kind, paint, true) end
	end
end
function Scenery.subway(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(40, 14, 42, {"dirt", "grass", "concrete"})
	-- tracks run east to west, in pairs, with trains standing on them
	for i = -6, 6 do
		local y = s.mid.Y + i * 23 + 5
		if y > s.lo.Y - 80 and y < s.hi.Y + 80 then
			for t = 0, 1 do
				local q = y + t * 5
				strip(s, "x", q, 1.7, "ballast", .05)
				for a = -1, 1, 2 do strip(s, "x", q + a * .75, .06, "rail", .24) end
				if not s:full(.3) then for x = s.lo.X - 60, s.hi.X + 60, 4 do B(m, CF(x, q, g + .13), 0, 0, 0, .5, 2.6, .12, "bark") end end
				local x, kind = s.lo.X - 70 + r:uniform(0, 30), r:choice({"train", "freight", "freight"})
				local paint = r:choice({"red", "blue", "white", "green"})
				while x < s.hi.X + 80 and not s:full(.6) do
					local len = if kind == "train" then 18 else 13
					local ok = true
					for a = -1, 1 do if s:base(x + a * len / 2, q) < 3 then ok = false end end
					if not ok then x += 8 paint = r:choice({"red", "blue", "white", "green"}) kind = r:choice({"train", "freight"})
					elseif r:random() < .16 then x += r:uniform(20, 50)
					else
						local cf = CF(x, q, g + .25)
						if kind == "train" then
							B(m, cf, 0, 0, 2.3, 17, 2.8, 2.7, paint) B(m, cf, 0, 0, 2.75, 15.6, 2.88, .95, "pane") B(m, cf, 0, 0, 1.5, 17.04, 2.9, .3, "white") B(m, cf, 0, 0, 3.75, 16.4, 2.3, .25, "silver")
							for a = -2, 2 do B(m, cf, a * 3.6, 0, 2.3, 1.2, 2.92, 2.2, "silver") end
							for a = -1, 1, 2 do B(m, cf, a * 5.6, 0, .6, 3, 2.1, .7, "tyre") B(m, cf, a * 2.5, 0, 4.1, 2.4, 1.6, .5, "steel") end
						else wagon(m, cf, r:choice({"tank", "box", "hopper", 0}), r:choice({"rust", "red", "blue", "green", "silver", "w4"})) end
						x += len
					end
				end
			end
			-- masts and the wire over the pair
			for x = s.lo.X - 60, s.hi.X + 60, 26 do
				if s:base(x, y - 3) > 2.5 and s:base(x, y + 8) > 2.5 and not s:full(.7) then
					for _, a in {-3, 8} do P(m, CF(x, y + a, g), 0, 0, 0, 8, .15, "steel") end
					B(m, CF(x, y + 2.5, g), 0, 0, 7.9, .18, 11.2, .3, "steel") B(m, CF(x, y + 2.5, g), 0, 0, 7.2, .1, 11, .1, "steel")
				end
			end
			for t = 0, 1 do strip(s, "x", y + t * 5, .035, "dark", 6.2) end
		end
	end
	s:place(3, 15, 17, 8, 60, function(x, y, z, rad, lvl)                    -- station with a clock tower
		Kit.hall(m, x, y, g, 15, 6, 8, 0, "w1", r, max(2, lvl))
		local c = CF(x, y - 6, g)
		B(m, c, 0, 0, 7, 4, 4, 14, "w1") B(m, c, 0, 0, 14.1, 4.8, 4.8, .4, "sill") m:roof(CF(x, y - 6, g + 15.6), 2.4, 2.4, 1.4, "slate")
		m:put("cyl", c * CF(0, -2.05, 11.6) * CFrame.fromAxisAngle(V(0, 0, 1), pi / 2), V(.1, 2.8, 2.8), "white") B(m, c, 0, -2.13, 12.1, .14, .05, 1.1, "dark") B(m, c, .35, -2.13, 11.6, .8, .05, .14, "dark")
	end)
	s:place(20, 9, 13, 8, 85, function(x, y, z, rad, lvl) Kit.hall(m, x, y, g, rad * .9, rad * .6, r:uniform(6, 12), 0, r:choice({"w1", "w2", "w3", "w4"}), r, lvl, r:random() < .4) end)
	s:place(9, 8, 11, 12, 90, function(x, y, z, rad, lvl) local k, w = kindOf(r) Kit.building(m, x, y, g, g + r:uniform(14, 32), rad * .75, rad * .7, 0, r:choice({"w1", "w4"}), if k == "glass" then "brick" else k, lvl, r) end)
	s:place(26, 3.6, 4, 3, 55, function(x, y, z, rad, lvl)                  -- container stacks
		local a = r:choice({0, pi / 2})
		for i = 0, r:randint(0, 2) do Kit.container(m, x, y, g + i * 2.62, a, r:choice({"red", "blue", "green", "rust", "yellow", "white"}), lvl > 2) end
	end, true)
	s:place(14, 3, 3.2, 3, 50, function(x, y) B(m, CF(x, y, g), 0, 0, .5, 9, 2.6, 1, "concrete") for i = -1, 1, 2 do P(m, CF(x, y, g), i * 3.4, 0, 1, 3, .1, "steel") end B(m, CF(x, y, g), 0, 0, 4.1, 9.4, 3.4, .2, "blue") Kit.bench(m, x, y, g + 1, 0) Kit.person(m, x + 2, y - .5, g + 1, r:uniform(0, 6), r) end, true)
	s:place(16, .5, .5, 3, 50, function(x, y) P(m, CF(x, y, g), 0, 0, 0, 5.4, .1, "steel") B(m, CF(x, y, g), 0, 0, 5, .5, .35, 1.5, "dark") for i = -1, 1 do O(m, CF(x, y, g), -.25, 0, 5 + i * .42, .1, .28, .28, ({"green", "orange", "red"})[i + 2]) end end, true)
	s:place(12, 2.4, 3, 4, 60, function(x, y, z, rad) m:cyl({x, y, g + 1.2}, rad, 1.2, r:choice({"ballast", "dirt", "tyre"}), 12, .4) end, true)
	s:place(16, 2, 2.4, 3, 60, function(x, y) Kit.truck(m, x, y, g, r:uniform(0, 6), r:choice(PAINT)) end, true)
	s:place(22, .3, .3, 5, 60, function(x, y) Kit.lamp(m, x, y, g, r:uniform(0, 6)) end, true)
	s:place(34, 1.6, 2.2, 10, 100, function(x, y, z, rad) Kit.tree(m, x, y, g, rad * .8, r) end, true)
	s:place(40, 1, 1, 4, 60, function(x, y) Kit.bush(m, x, y, g, r:uniform(.8, 1.6), r) end, true)
	people(s, 16, 3, 30)
	s:ring(30, 150, 260, function(x, y, a)
		local h, w = r:uniform(16, 60), r:uniform(9, 15)
		B(m, CF(x, y, g), 0, 0, h / 2, 2 * w, 1.6 * w, h, r:choice({"w1", "w4", "w3"})) for i = 1, 3 do B(m, CF(x, y, g), 0, 0, h * i / 3.6, 2 * w + .2, 1.6 * w + .2, h * .1, "pane") end
	end)
end

-- ------------------------------------------------------------------ 3: canyon country
local function mesa(m, r, x, y, lo, hi, w, lvl)
	local n = ({4, 6, 8})[lvl]
	local z, h = lo, hi - lo
	local turn = r:uniform(0, 3)
	for i = 1, n do                                -- bands of harder and softer rock step in and out
		local e = h / n * r:uniform(.8, 1.2)
		if i == n then e = hi - z end
		local hard = i % 2 == 0
		local k = w * (1.2 - .5 * i / n) * (if hard then 1.06 else .94)
		B(m, at(x + r:uniform(-.5, .5), y + r:uniform(-.5, .5), z, turn + r:uniform(-.12, .12)), 0, 0, e / 2, 2 * k, 2 * k * .8, e + .1, ({"w4", "w1", "w5", "w3", "w2"})[i % 5 + 1])
		if lvl > 1 and i < n then                     -- buttresses and fallen blocks break the outline
			local a = turn + r:randint(0, 3) * pi / 2
			local c = at(x, y, z, a)
			B(m, c, k * .92, r:uniform(-.4, .4) * k, e * .35, k * .5, k * .5, e * .9, if hard then "w1" else "w5", r:uniform(-.3, .3))
		end
		z += e
	end
	if lvl > 1 then for _ = 1, 2 do Kit.bush(m, x + r:uniform(-.4, .4) * w, y + r:uniform(-.4, .4) * w, hi, r:uniform(.8, 1.4), r) end end
end
local function cactus(m, x, y, z, h, r)
	local c = at(x, y, z, r:uniform(0, 6))
	P(m, c, 0, 0, 0, h, .34, "cactus") O(m, c, 0, 0, h, .68, .68, .7, "cactus")
	for q = -1, 1, 2 do
		local e = h * r:uniform(.35, .55)
		B(m, c, q * .55, 0, e, .8, .4, .4, "cactus") P(m, c, q * .95, 0, e - .15, h * .32, .22, "cactus") O(m, c, q * .95, 0, e - .15 + h * .32, .44, .44, .44, "cactus")
	end
end
function Scenery.crystal(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(60, 16, 60, {"w5", "sand2", "dirt", "w3"})
	local ry = s.lo.Y - 40                                                    -- river with green banks
	strip(s, "x", ry, 12, "grass2", .06) strip(s, "x", ry, 8, "water", .1)
	s:place(40, 6, 13, 7, 55, function(x, y, z, rad, lvl) mesa(m, r, x, y, g, z + r:uniform(-14, 20), rad * .8, lvl) end)
	s:place(44, 9, 18, 45, 130, function(x, y, z, rad, lvl) mesa(m, r, x, y, g, z + r:uniform(-6, 34), rad * .8, lvl) end)
	s:place(16, 2.2, 3.5, 6, 60, function(x, y, z, rad)                       -- balanced towers of rock
		local h, q = z + r:uniform(-10, 6) - g, g
		for i = 1, 6 do
			local e = h / 6
			local w = rad * (1.15 - i * .1) * (if i % 2 == 0 then .78 else 1)
			P(m, CF(x + r:uniform(-.2, .2), y + r:uniform(-.2, .2), q), 0, 0, 0, e + .1, w, ({"w1", "w3", "w2"})[i % 3 + 1])
			q += e
		end
		O(m, CF(x, y, q), 0, 0, .8, rad * 2, rad * 1.8, rad * 1.2, "w4")
	end)
	s:place(4, 14, 16, 14, 80, function(x, y, z, rad)                       -- natural arches
		local c = at(x, y, g, r:uniform(0, 3))
		local h = z - g + r:uniform(-6, 10)
		for i = 0, 8 do
			local a = i / 8 * pi
			m:put("box", c * CF(12 * cos(a), 0, h * .35 + h * .6 * sin(a)) * CFrame.fromAxisAngle(V(0, 1, 0), -a), V(5.4, 5, 7 + h * .12), ({"w1", "w5", "w3"})[i % 3 + 1])
		end
		for q = -1, 1, 2 do B(m, c, q * 12.5, 0, h * .2, 8, 8, h * .4, "w2") end
	end)
	s:place(5, 9, 10, 5, 45, function(x, y, z, rad)                         -- frontier homesteads
		local a = r:uniform(0, 6)
		Kit.house(m, x, y, g, a, "wood", "slate", r, 1)
		local c = at(x, y, g, a)
		local w = c * CF(7, 4, 0)                                             -- wind pump
		for i = 0, 3 do Kit.rod(m, w * V(i % 2 * 2 - 1, i // 2 * 2 - 1, 0), w * V(0, 0, 9), .08, "steel") end
		for i = 0, 5 do m:put("box", w * CF(.4, 0, 9) * CFrame.fromAxisAngle(V(1, 0, 0), i * pi / 6), V(.05, 3, .35), "silver") end
		Kit.fence(m, (c * V(-9, -7, 0)), (c * V(9, -7, 0)), g, "wood", 2.4) Kit.fence(m, (c * V(-9, -7, 0)), (c * V(-9, 7, 0)), g, "wood", 2.4)
		P(m, c, -6, 5, 0, 1.1, 1, "wood") Kit.person(m, (c * V(0, -5, 0)).X, (c * V(0, -5, 0)).Y, g, a, r)
	end, true)
	s:place(4, 5, 6, 5, 40, function(x, y)                                    -- mine: timber frame, rails, cart
		local c = at(x, y, g, r:uniform(0, 6))
		B(m, c, 0, 4, 2.5, 9, 5, 6, "w2") B(m, c, 0, 1.45, 1.6, 2.6, .2, 3.2, "tyre")
		for q = -1, 1, 2 do B(m, c, q * 1.5, 1.2, 1.7, .4, .5, 3.4, "wood") B(m, c, q * .5, -2.5, .1, .1, 8, .12, "rail") end
		B(m, c, 0, 1.2, 3.5, 3.8, .5, .45, "wood") for i = 0, 5 do B(m, c, 0, .8 - i * 1.3, .05, 1.8, .3, .1, "wood") end
		B(m, c, 0, -3, .9, 1.3, 2, .9, "rust") B(m, c, 0, -3, 1.35, 1.1, 1.8, .3, "w4")
	end, true)
	s:place(110, .6, .8, 3, 60, function(x, y) cactus(m, x, y, g, r:uniform(3, 6.5), r) end, true)
	s:place(100, 1.5, 3.4, 3, 70, function(x, y, z, rad) Kit.rocks(m, x, y, g, rad, r, {"w2", "w1", "w4"}) end, true)
	s:place(80, 1, 1, 3, 60, function(x, y) O(m, CF(x, y, g), 0, 0, .3, r:uniform(1, 2.2), r:uniform(1, 2.2), r:uniform(.8, 1.4), r:choice({"sage", "straw", "leaf3"})) end, true)
	s:place(20, .5, .5, 4, 50, function(x, y)                                 -- dead trees
		local c = at(x, y, g, r:uniform(0, 6))
		Kit.rod(m, c * V(0, 0, 0), c * V(.3, 0, 3.4), .2, "bark") Kit.rod(m, c * V(.2, 0, 2), c * V(1.6, .3, 4), .11, "bark") Kit.rod(m, c * V(.3, 0, 3), c * V(-1.2, .6, 4.8), .1, "bark") Kit.rod(m, c * V(1.1, .2, 3.2), c * V(1.3, -.8, 4.6), .06, "bark")
	end, true)
	for x = s.lo.X - 80, s.hi.X + 80, 17 do for t = -1, 1, 2 do if r:random() < .7 and s:base(x, ry + t * 10) > 4 then Kit.tree(m, x + r:uniform(-5, 5), ry + t * 10, g, r:uniform(.9, 1.5), r) end end end
	s:ring(24, 170, 290, function(x, y) mesa(m, r, x, y, g, g + r:uniform(50, 105), r:uniform(26, 44), 1) end)
end

-- ------------------------------------------------------------------ 4: factories and docks
local function tank(m, x, y, z, e, h, r, lvl)
	local c = at(x, y, z, r:uniform(0, 6))
	P(m, c, 0, 0, 0, h, e, "white") O(m, c, 0, 0, h, 2 * e, 2 * e, e * .6, "silver") P(m, c, 0, 0, h * .72, .5, e + .04, r:choice({"red", "blue", "yellow"})) P(m, c, 0, 0, 0, .4, e + .5, "concrete")
	if lvl > 1 then
		m:ring({x, y, z + h + .7}, e * .96, .05, "yellow", 0, 14, true) m:ring({x, y, z + h * .5}, e + .06, .08, "steel", 0, 14, true)
		for q = -1, 1, 2 do B(m, c, e + .25, q * .25, h / 2, .06, .06, h, "steel") end
		for i = 1, 8 do B(m, c, e + .25, 0, h * i / 9, .06, .5, .06, "steel") end
	end
end
local function piperack(s, slots)
	local m, r, g = s.m, s.r, s.g
	s:place(9, 13, 15, 4, 60, function(x, y)
		local c = at(x, y, g, r:choice({0, pi / 2}))
		for i = -2, 2 do for q = -1, 1, 2 do B(m, c, i * 6, q * 1.7, 2.8, .3, .3, 5.6, "steel") end B(m, c, i * 6, 0, 4, .3, 3.7, .25, "steel") B(m, c, i * 6, 0, 5.5, .3, 3.7, .25, "steel") end
		for i = 0, 5 do m:put("cyl", c * CF(0, -1.3 + i % 3 * 1.2, if i < 3 then 4.4 else 5.95), V(28, .5 + i % 3 * .16, .5 + i % 3 * .16), slots[i % #slots + 1]) end
		for q = -1, 1, 2 do P(m, c, q * 13.8, -1.3, 0, 4.4, .25, slots[1]) end
	end, true)
end
function Scenery.storm(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(36, 12, 40, {"asphalt", "rust2", "paving", "grass"})
	for i = -3, 3 do if math.abs(i) % 2 == 1 then local x = s.mid.X + i * 62 strip(s, "y", x, 5, "asphalt", .08) strip(s, "y", x, .1, "yellow", .11) for t = -1, 1, 2 do strip(s, "y", x + t * 4.6, .07, "white", .11) end end end
	s:place(24, 10, 16, 8, 70, function(x, y, z, rad, lvl) Kit.hall(m, x, y, g, rad * .85, rad * .62, max(7, z - g + r:uniform(-12, 4)), 0, r:choice({"w1", "w2", "w3", "w4"}), r, lvl, r:random() < .6) end)
	s:place(8, 8, 10, 9, 70, function(x, y, z, rad, lvl) Kit.building(m, x, y, g, max(g + 8, z + r:uniform(-10, 6)), rad * .8, rad * .65, 0, r:choice({"w2", "w4"}), r:choice({"brick", "office"}), lvl, r) end)
	s:place(12, 3, 4, 9, 80, function(x, y, z, rad, lvl)                     -- chimneys with ladders, rings and smoke
		local h = z + r:uniform(12, 32) - g
		m:cyl({x, y, g + h / 2}, 2.3, h / 2, r:choice({"w2", "concrete"}), 14, 1.5) B(m, CF(x, y, g), 0, 0, 1.5, 6, 6, 3, "w2")
		for i = 0, 2 do P(m, CF(x, y, g), 0, 0, h - 1.6 - i * 3.2, 1.6, 1.62 + i * .1, if i % 2 == 0 then "red" else "white") end
		if lvl > 1 then m:ring({x, y, g + h * .66}, 2.7, .08, "steel", 0, 14, true) B(m, CF(x, y, g), 2.2, 0, h / 2, .1, .6, h * .96, "steel") end
		Kit.smoke(m, x, y, g + h, 1.1)
	end)
	s:place(5, 9, 11, 14, 90, function(x, y, z, rad)                         -- cooling towers
		local h = z - g + r:uniform(6, 16)
		for i = 0, 7 do local u = (i + .5) / 8 P(m, CF(x, y, g), 0, 0, h * i / 8, h / 8 + .05, rad * (.62 + 1.1 * (u - .68) ^ 2 * .8), "concrete") end
		P(m, CF(x, y, g), 0, 0, h, .1, rad * .6, "tyre") Kit.smoke(m, x, y, g + h, 2.4)
	end)
	s:place(24, 3, 5, 5, 60, function(x, y, z, rad, lvl) tank(m, x, y, g, rad * .85, r:uniform(6, 14), r, lvl) end, true)
	piperack(s, {"silver", "rust", "yellow", "blue", "white"})
	s:place(7, 5, 6, 9, 60, function(x, y, z)                                 -- cranes with a lattice boom
		local h = z + r:uniform(14, 26) - g
		local c = at(x, y, g, r:uniform(0, 6))
		for i = 0, 3 do B(m, c, (i % 2 - .5) * 1.4, (i // 2 - .5) * 1.4, h / 2, .16, .16, h, "yellow") end
		for i = 1, 9 do B(m, c, 0, 0, h * i / 10, 1.5, 1.5, .12, "yellow") Kit.rod(m, c * V(-.7, .7, h * (i - 1) / 10), c * V(.7, .7, h * i / 10), .06, "yellow") end
		for q = -1, 1, 2 do B(m, c, 9, q * .5, h, 34, .16, .16, "yellow") end B(m, c, 9, 0, h + 1.2, 32, .16, .16, "yellow")
		for i = 0, 9 do Kit.rod(m, c * V(-6 + i * 3, 0, h), c * V(-4.5 + i * 3, 0, h + 1.2), .06, "yellow") end
		B(m, c, -6.5, 0, h - 1, 2.4, 1.6, 1.8, "concrete") B(m, c, 1.2, 1.2, h - .6, 1.4, 1.2, 1.6, "white") B(m, c, 1.92, 1.2, h - .4, .06, 1, .8, "pane")
		B(m, c, 18, 0, h - 6, .06, .06, 12, "dark") B(m, c, 18, 0, h - 12.5, 2.6, .5, .5, "rust")
	end)
	s:place(4, 5, 5, 20, 90, function(x, y, z) Kit.pylon(m, x, y, g, z - g + r:uniform(6, 14), r:uniform(0, 3)) end)
	s:place(40, 3.4, 3.6, 3, 60, function(x, y, z, rad, lvl)
		local a = r:choice({0, 0, pi / 2})
		for i = 0, r:randint(0, 3) do Kit.container(m, x, y, g + i * 2.62, a, r:choice(PAINT), lvl > 2) end
	end, true)
	s:place(20, 4.5, 4.5, 3, 60, function(x, y) Kit.truck(m, x, y, g, r:uniform(0, 6), r:choice(PAINT), r:choice({"white", "silver", "blue"})) end, true)
	s:place(24, 1.8, 2, 3, 50, function(x, y)                                 -- pallets, drums, forklifts
		local c = at(x, y, g, r:uniform(0, 6))
		if r:random() < .5 then for i = 0, 3 do P(m, c, i % 2 * .9, i // 2 * .9, 0, 1.2, .4, r:choice({"blue", "red", "yellow"})) end B(m, c, -1.4, 0, .1, 1.3, 1.3, .2, "wood") B(m, c, -1.4, 0, .75, 1.1, 1.1, 1.1, "wood")
		else B(m, c, 0, 0, .75, 2, 1.2, .9, "orange") B(m, c, -.3, 0, 2.1, 1.3, 1.1, .08, "dark") for i = 0, 3 do B(m, c, i % 2 * 1.2 - .9, (i // 2 - .5) * 1, 1.6, .07, .07, 1, "dark") B(m, c, i % 2 * 1.4 - .7, (i // 2 - .5) * 1.1, .3, .6, .25, .6, "tyre") end B(m, c, 1.1, 0, 1.4, .12, .9, 2.8, "steel") B(m, c, 1.7, 0, .2, 1.1, .8, .08, "steel") end
	end, true)
	s:place(14, 8, 8, 3, 60, function(x, y) local a = r:choice({0, pi / 2}) Kit.fence(m, V(x - 8 * cos(a), y - 8 * sin(a), 0), V(x + 8 * cos(a), y + 8 * sin(a), 0), g, "steel", 2, 2.2) end, true)
	s:place(24, .3, .3, 4, 60, function(x, y) Kit.lamp(m, x, y, g, r:uniform(0, 6)) end, true)
	s:place(24, 1.8, 2.2, 12, 100, function(x, y) Kit.tree(m, x, y, g, r:uniform(1.1, 1.7), r) end, true)
	people(s, 18, 3, 35)
	s:ring(28, 160, 280, function(x, y, a)
		local h, w = r:uniform(12, 34), r:uniform(14, 24)
		B(m, CF(x, y, g), 0, 0, h / 2, 2 * w, 1.4 * w, h, r:choice({"w1", "w3", "w4"})) m:roof(CF(x, y, g + h + 2), w, w * .7, 2, "slate")
		if r:random() < .5 then P(m, CF(x, y, g), w * .6, w, 0, h * 2.2, 2, "w2") P(m, CF(x, y, g), w * .6, w, h * 2, h * .2, 2.1, "white") end
	end)
end

-- ------------------------------------------------------------------ 5: ruins in the rainforest
local function giant(m, r, x, y, lo, top, e, lvl)
	local c = at(x, y, lo, r:uniform(0, 6))
	local h, w = top - lo, r:uniform(.5, .95)
	m:cyl({x, y, lo + h / 2}, w * 1.25, h / 2, "bark", 12, w * .7)
	if lvl > 1 then
		for i = 0, 3 do m:put("wedge", c * CFrame.fromAxisAngle(V(0, 0, 1), i * pi / 2) * CF(w + .9, 0, 1.6) * CFrame.fromMatrix(Vector3.zero, V(0, 1, 0), V(0, 0, 1), V(1, 0, 0)) * CFrame.Angles(0, pi, 0), V(.3, 3.2, 2.4), "bark") end
		for i = 0, 2 do local a = i * 2.1 Kit.rod(m, c * V(0, 0, h * .8), c * V(e * .4 * cos(a), e * .4 * sin(a), h + .6), .2, "bark") end
		for i = 1, 3 do local a = r:uniform(0, 6) local l = r:uniform(4, 10) B(m, c, e * .42 * cos(a), e * .42 * sin(a), h - l / 2, .1, .1, l, "leaf3") end
	end
	for i = 0, if lvl > 1 then 5 else 2 do
		local a, d = i * 1.257, if i == 0 then 0 else e * .42
		O(m, c, d * cos(a), d * sin(a), h + (if i == 0 then 1.6 else r:uniform(-1.2, 1)), e * r:uniform(.85, 1.15), e * r:uniform(.8, 1.1), e * r:uniform(.5, .68), ({"leaf", "leaf2", "leaf3"})[i % 3 + 1])
	end
end
function Scenery.jungle(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(70, 10, 46, {"moss", "dirt", "leaf3", "grass2"})
	local ry = s.lo.Y - 30
	strip(s, "x", ry, 13, "dirt", .05) strip(s, "x", ry, 10, "water", .1)
	s:place(6, 13, 17, 12, 80, function(x, y, z, rad, lvl)                   -- stepped temples with a stair and a shrine
		local c = at(x, y, g, r:randint(0, 3) * pi / 2)
		local n, top = 6, max(16, z - g + r:uniform(-10, 4))
		local e = top / n
		for i = 0, n - 1 do
			local w = rad * .92 * (1 - i * .13)
			B(m, c, 0, 0, e * (i + .5), 2 * w, 2 * w, e, ({"w1", "w3", "w2"})[i % 3 + 1]) B(m, c, 0, 0, e * (i + 1) - .15, 2 * w + .5, 2 * w + .5, .4, "sill")
			if lvl > 1 then for q = -1, 1, 2 do Kit.bush(m, (c * V(q * w * .9, w * .9, 0)).X, (c * V(q * w * .9, w * .9, 0)).Y, g + e * (i + 1), r:uniform(.6, 1.2), r) B(m, c, q * w * .5, -w - .04, e * (i + .5), w * .3, .12, e * .6, "w4") end end
		end
		for i = 0, 11 do B(m, c, 0, -rad * (.98 - i * .058), top * (i + .5) / 12, 4, rad * .12, top / 12 + .05, "sill") end
		for q = -1, 1, 2 do B(m, c, q * 2.3, -rad * .66, top * .5, .5, 1, top * .3, "w2") end
		local w = rad * .28
		for i = 0, 3 do B(m, c, (i % 2 * 2 - 1) * w, (i // 2 * 2 - 1) * w, top + 2, 1, 1, 4, "w3") end
		B(m, c, 0, 0, top + 4.4, 2 * w + 2, 2 * w + 2, .9, "w1") B(m, c, 0, 0, top + 5.4, w + 1, w + 1, 1.2, "w2")
	end)
	s:place(70, 2.6, 4, 5, 46, function(x, y, z, rad, lvl) giant(m, r, x, y, g, max(g + 12, z + r:uniform(-9, 8)), rad * 2.3, lvl) end)
	s:place(110, 3, 5, 36, 115, function(x, y, z, rad) giant(m, r, x, y, g, z + r:uniform(-4, 14), rad * 2.6, 1) end)
	s:place(4, 7, 8, 14, 70, function(x, y, z, rad)                          -- cliffs with a waterfall
		local h = z - g + r:uniform(-4, 12)
		local c = at(x, y, g, r:uniform(0, 6))
		for i = -2, 2 do B(m, c, i * 3.4, 2 + math.abs(i), h * (.5 - math.abs(i) * .04), 4, 7, h * (1 - math.abs(i) * .08), ({"w2", "w4", "w1"})[(i + 2) % 3 + 1], i * .08) end
		B(m, c, 0, -1.62, h / 2, 3, .3, h, "fall") B(m, c, .4, -1.8, h / 2, 1, .2, h, "white2") P(m, c, 0, -4, 0, .25, 5.5, "water") O(m, c, 0, -2.4, .4, 5, 3, 1.6, "white2")
		for i = -2, 2, 2 do Kit.bush(m, (c * V(i * 3, 1, 0)).X, (c * V(i * 3, 1, 0)).Y, g + h * .96, 1.6, r) end
	end)
	s:place(9, 5, 6, 4, 45, function(x, y)                                    -- broken colonnades
		local c = at(x, y, g, r:uniform(0, 3))
		B(m, c, 0, 0, .3, 12, 5, .6, "w2")
		for i = 0, 7 do
			local q, t = (i % 4 - 1.5) * 3.3, (i // 4 * 2 - 1) * 1.9
			local h = if r:random() < .5 then 5 else r:uniform(1.4, 4)
			B(m, c, q, t, .8, 1.2, 1.2, .5, "w1") P(m, c, q, t, 1, h, .42, "w3") if h == 5 then B(m, c, q, t, 6.1, 1.2, 1.2, .4, "w1") end
		end
		B(m, c, -1.6, -1.9, 6.6, 4.4, 1.1, .7, "w3") m:put("cyl", c * CF(3, .2, .95) * CFrame.fromAxisAngle(V(0, 0, 1), .5), V(4, .8, .8), "w3")
		Kit.fern(m, (c * V(5, 1, 0)).X, (c * V(5, 1, 0)).Y, g + .5, 1.4, r)
	end, true)
	s:place(8, 2.4, 3, 4, 40, function(x, y)                                  -- giant stone faces
		local c = at(x, y, g, r:uniform(0, 6))
		B(m, c, 0, 0, 2.4, 3, 2.8, 4.8, "w2") B(m, c, 0, -1.5, 3.6, 3.1, .4, .5, "w1") B(m, c, 0, -1.6, 2.7, .7, .7, 1.4, "w2") B(m, c, 0, -1.45, 1.3, 1.7, .3, .4, "w4")
		for q = -1, 1, 2 do B(m, c, q * .85, -1.43, 3, .7, .1, .45, "tyre") B(m, c, q * 1.6, 0, 2.7, .4, 1, 1.9, "w1") end B(m, c, 0, 0, 5, 3.5, 3.2, .6, "w3") Kit.bush(m, x, y, g + 5.2, 1.1, r)
	end, true)
	s:place(5, 4, 5, 6, 45, function(x, y)                                    -- explorers' camp: huts on stilts, fire, people
		local c = at(x, y, g, r:uniform(0, 6))
		for i = 0, 3 do P(m, c, (i % 2 * 2 - 1) * 1.8, (i // 2 * 2 - 1) * 1.6, 0, 4, .12, "bark") end
		B(m, c, 0, 0, 1.6, 4.4, 4, .2, "wood") B(m, c, 0, .6, 2.7, 3.6, 2.4, 2, "wood") B(m, c, 0, -.64, 2.5, .9, .1, 1.7, "door") m:roof(c * CF(0, 0, 4.7), 2.8, 2.6, 1, "straw")
		for i = 0, 3 do B(m, c, 0, -2.2 - i * .3, 1.4 - i * .4, 1, .3, .1, "wood") end
		for i = 0, 5 do O(m, c, 4 + cos(i) * .7, -2 + sin(i) * .7, .15, .4, .4, .35, "w2") end
		Kit.person(m, (c * V(3.4, -3.4, 0)).X, (c * V(3.4, -3.4, 0)).Y, g, r:uniform(0, 6), r)
	end, true)
	s:place(44, 1.6, 2, 4, 55, function(x, y) Kit.palm(m, x, y, g, r:uniform(6, 13), r) end, true)
	s:place(80, 1, 1.4, 2, 50, function(x, y) Kit.fern(m, x, y, g, r:uniform(1, 2.2), r) end, true)
	s:place(60, 1.2, 1.8, 2, 60, function(x, y, z, rad) Kit.bush(m, x, y, g, rad, r) end, true)
	s:place(26, 1, 2, 3, 50, function(x, y, z, rad) Kit.rocks(m, x, y, g, rad, r, {"w2", "moss", "w4"}) end, true)
	s:place(12, 3, 3, 3, 50, function(x, y) local c = at(x, y, g, r:uniform(0, 6)) m:put("cyl", c * CF(0, 0, .6), V(7, 1.2, 1.2), "bark") m:put("cyl", c * CF(0, 0, .75), V(5, 1.1, 1.1), "moss") Kit.rod(m, c * V(1, 0, 1), c * V(1.8, .6, 2.6), .16, "bark") end, true)
	s:hills("leaf", "leaf3", 24, 60)
end

-- ------------------------------------------------------------------ 6: a day at the fair
local function wheel(m, x, y, g, R, a)
	local c = at(x, y, g + R + 4, a)
	m:ring({x, y, g + R + 4}, R, .28, "white", a, 24) m:ring({x, y, g + R + 4}, R * .84, .14, "white", a, 24)
	for i = 0, 5 do m:put("box", c * CFrame.fromAxisAngle(V(1, 0, 0), i * pi / 6), V(.18, 2 * R, .18), "white") end
	for i = 0, 11 do
		local l, z = R * cos(i * pi / 6), R * sin(i * pi / 6) - 1.3
		B(m, c, 0, l, z, 1.7, 1.7, 1, PAINT[i % 6 + 1]) B(m, c, 0, l, z + 1.35, 1.9, 1.9, .16, PAINT[i % 6 + 1]) B(m, c, 0, l, z + .85, .1, .1, 1, "white")
	end
	m:put("cyl", c, V(3, 2, 2), "red")
	for q = -1, 1, 2 do for t = -1, 1, 2 do Kit.rod(m, c * V(q * 2, t * R * .5, -R - 4), c * V(q * 1.4, 0, 0), .35, "steel") end end
	B(m, c, 0, 0, -R - 3.6, 7, 10, .8, "wood")
end
local function stall(m, x, y, g, yaw, r, tone)
	local c = at(x, y, g, yaw)
	B(m, c, 0, 0, .55, 3.4, 2.2, 1.1, "white") B(m, c, 0, 0, 1.15, 3.6, 2.5, .1, "wood") B(m, c, 0, 1, 1.8, 3.4, .1, 1.4, tone)
	for q = -1, 1, 2 do B(m, c, q * 1.65, -1.1, 1.9, .08, .08, 1.6, "white") end
	for i = -3, 3 do m:put("box", c * CF(i * .56, -.2, 2.95) * CFrame.fromAxisAngle(V(1, 0, 0), .25), V(.56, 3.2, .08), if i % 2 == 0 then "white" else tone) end
	for i = -1, 1 do B(m, c, i, -.3, 1.4, .5, .5, .4, r:choice({"red", "yellow", "orange", "green"})) end
	B(m, c, 0, -1.1, 3.6, 2.4, .1, .7, tone)
end
function Scenery.coaster(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(40, 14, 40, {"grass2", "moss"})
	for i = -3, 3 do local x = s.mid.X + i * 66 + 20 strip(s, "y", x, 3, "path", .08) end
	s:place(4, 18, 19, 7, 70, function(x, y) wheel(m, x, y, g, r:uniform(14, 17), r:uniform(0, 3)) end)
	s:place(3, 20, 22, 7, 70, function(x, y, z, rad)                         -- wooden coaster: track, ties, trestles, train
		local a0 = r:uniform(0, 6)
		local pts, top = {}, max(14, z - g + 4)
		for i = 0, 23 do
			local a = i / 24 * 2 * pi
			pts[i + 1] = {x + (rad - 3) * cos(a + a0), y + (rad - 3) * .7 * sin(a + a0), g + 3 + (top - 3) * (.5 + .5 * sin(a * 2 + 1)) * (.65 + .35 * sin(a))}
		end
		m:tube(pts, .22, "red", 6, true)
		local inner = {}
		for i, p in pts do inner[i] = {x + (p[1] - x) * .94, y + (p[2] - y) * .94, p[3]} Kit.rod(m, V(p[1], p[2], p[3]), V(inner[i][1], inner[i][2], p[3]), .09, "white") P(m, CF(p[1], p[2], g), 0, 0, 0, p[3] - g, .14, "white") P(m, CF(inner[i][1], inner[i][2], g), 0, 0, 0, p[3] - g, .14, "white")
			local q = pts[i % 24 + 1] if min(p[3], q[3]) > g + 6 then Kit.rod(m, V(p[1], p[2], g + 1), V(q[1], q[2], min(p[3], q[3]) - 1), .07, "white") end end
		m:tube(inner, .22, "red", 6, true)
		for i = 4, 6 do local p, q = pts[i], pts[i + 1] B(m, CF(p[1], p[2], p[3]) * CFrame.fromAxisAngle(V(0, 0, 1), math.atan2(q[2] - p[2], q[1] - p[1])), 0, 0, .8, 3, 1.5, .9, "blue") end
	end)
	s:place(3, 7, 8, 9, 50, function(x, y, z, rad)                           -- carousel
		local c = CF(x, y, g)
		P(m, c, 0, 0, 0, .7, rad * .8, "white") P(m, c, 0, 0, .7, 5, 1, "yellow") P(m, c, 0, 0, 5.4, .7, rad * .85, "red") m:cyl({x, y, g + 7.3}, rad * .85, 1.2, "white", 16, .5) O(m, c, 0, 0, 8.8, .9, .9, .9, "yellow")
		for i = 0, 9 do local a = i * pi / 5 local h = c * CFrame.fromAxisAngle(V(0, 0, 1), a) P(m, h, rad * .62, 0, .7, 4.7, .06, "yellow") B(m, h, rad * .62, 0, 1.9 + i % 2 * .5, .4, 1.3, .6, r:choice({"white", "blind", "bark"})) B(m, h, rad * .62, .6, 2.4 + i % 2 * .5, .3, .35, .7, "white") B(m, h, rad * .84, 0, 5.2, .1, 1.6, .7, if i % 2 == 0 then "yellow" else "blue") end
	end)
	s:place(2, 4, 4, 12, 60, function(x, y, z)                                -- drop tower
		local c, h = CF(x, y, g), z - g + r:uniform(10, 24)
		B(m, c, 0, 0, h / 2, 1.6, 1.6, h, "white") for i = 1, 8 do B(m, c, 0, 0, h * i / 9, 1.7, 1.7, .5, if i % 2 == 0 then "red" else "blue") end
		for i = 0, 3 do B(m, c * CFrame.fromAxisAngle(V(0, 0, 1), i * pi / 2), 1.6, 0, h * .7, 1.1, 3, 1.1, "yellow") end B(m, c, 0, 0, h + .6, 3, 3, 1.2, "red") P(m, c, 0, 0, 0, .8, 4, "concrete")
	end)
	s:place(3, 6, 7, 8, 50, function(x, y)                                    -- swinging ship
		local c = at(x, y, g, r:uniform(0, 3))
		for q = -1, 1, 2 do for t = -1, 1, 2 do Kit.rod(m, c * V(t * 5, q * 2.4, 0), c * V(0, q * 2, 10), .25, "blue") end end Kit.rod(m, c * V(0, -2.3, 10), c * V(0, 2.3, 10), .3, "blue")
		for i = -3, 3 do m:put("box", c * CF(i * 1.5, 0, 2.4 + i * i * .14) * CFrame.fromAxisAngle(V(0, 1, 0), -i * .18), V(1.7, 2.4, 1.3), if i % 2 == 0 then "wood" else "bark") end Kit.rod(m, c * V(-3, 0, 3.5), c * V(0, 0, 10), .1, "steel") Kit.rod(m, c * V(3, 0, 3.5), c * V(0, 0, 10), .1, "steel")
	end)
	s:place(1, 16, 17, 16, 80, function(x, y, z)                              -- the castle
		local c = CF(x, y, g)
		B(m, c, 0, 0, 5, 16, 12, 10, "w4") B(m, c, 0, -6.1, 2.5, 3.4, .3, 5, "door")
		for i = -4, 4 do for q = -1, 1, 2 do B(m, c, i * 2, q * 6, 10.5, 1, .6, 1.1, "w4") end end
		for i = 0, 4 do local q, t, h = if i == 4 then 0 else (i % 2 * 2 - 1) * 8, if i == 4 then 0 else (i // 2 * 2 - 1) * 6, if i == 4 then 24 else 15 P(m, c, q, t, 0, h, 2.2, "w4") P(m, c, q, t, h, .7, 2.6, "white") m:cyl({x + q, y + t, g + h + 3.6}, 2.7, 2.9, if i % 2 == 0 then "blue" else "red", 12, .2) P(m, c, q, t, h + 6.4, 2, .06, "steel") B(m, c, q + .7, t, h + 8, 1.3, .05, .7, "yellow") for e = 1, 3 do B(m, c, q, t, h * e / 4, 4.5, .7, 1.2, "pane") end end
	end)
	s:place(45, 1.8, 2.6, 3, 70, function(x, y, z, rad) Kit.tree(m, x, y, g, rad * .8, r) end, true)
	for i = -4, 4 do                                                           -- paved avenues with lamps, hedges and visitors
		local y = s.mid.Y + i * 48
		if y > s.lo.Y - 70 and y < s.hi.Y + 70 then
			strip(s, "x", y, 4, "path", .09) for t = -1, 1, 2 do strip(s, "x", y + t * 4.1, .15, "sill", .12) end
			for x = s.lo.X - 50, s.hi.X + 50, 17 do
				if s:base(x, y) > 6 and s:open(x, y, 6) and not s:full(.62) then
					Kit.lamp(m, x, y + 4.8, g, -pi / 2)
					B(m, CF(x, y, g), 6, -5.2, .5, 7, .9, 1, "hedge") Kit.bench(m, x + 6, y + 5.1, g, 0)
					if r:random() < .6 then Kit.person(m, x + r:uniform(-5, 5), y + r:uniform(-3, 3), g + .1, r:choice({0, pi}), r) end
				end
			end
		end
	end
	s:place(12, 6, 8, 6, 70, function(x, y, z, rad, lvl) Kit.building(m, x, y, g, g + r:uniform(7, 13), rad * .75, rad * .6, 0, r:choice({"w1", "w2", "w3", "w4"}), "stone", lvl, r) end, true)
	s:place(14, 4, 6, 4, 60, function(x, y, z, rad)                          -- big tops
		local tone, h = r:choice({"red", "blue", "yellow", "green"}), rad * .7
		for i = 0, 5 do m:put("box", at(x, y, g + h / 2, i * pi / 6), V(rad * 1.86, rad * .5, h), if i % 2 == 0 then "white" else tone) end
		m:cyl({x, y, g + h + rad * .3}, rad * 1.06, rad * .32, tone, 14, .3) P(m, CF(x, y, g), 0, 0, h + rad * .5, 2.4, .07, "steel") B(m, CF(x, y, g), .7, 0, h + rad * .5 + 2, 1.3, .05, .7, "yellow")
	end, true)
	s:place(26, 2.2, 2.4, 3, 50, function(x, y) stall(m, x, y, g, r:uniform(0, 6), r, r:choice({"red", "blue", "green", "orange"})) Kit.person(m, x + 1.8, y - 1.8, g, 1.5, r) end, true)
	s:place(16, 1.2, 1.2, 4, 50, function(x, y) for i = 0, 5 do local a = i * 1.05 local q = V(x + .6 * cos(a), y + .6 * sin(a), g + 4.2 + i % 3 * .7) O(m, CF(q), 0, 0, 0, .75, .75, .9, PAINT[i % 5 + 1]) Kit.rod(m, V(x, y, g + 1.2), q, .015, "white") end P(m, CF(x, y, g), 0, 0, 0, 1.2, .3, "yellow") end, true)
	s:place(4, 4, 5, 4, 45, function(x, y, z, rad) local c = CF(x, y, g) P(m, c, 0, 0, 0, .8, rad * .8, "sill") P(m, c, 0, 0, .3, .55, rad * .72, "water") P(m, c, 0, 0, .8, 1.6, .5, "sill") P(m, c, 0, 0, 2.3, .3, 1.5, "sill") P(m, c, 0, 0, 2.6, 1.8, .14, "white2") end, true)
	s:place(80, 1.6, 2.4, 3, 90, function(x, y, z, rad) if r:random() < .3 then Kit.pine(m, x, y, g, rad * .8, r) else Kit.tree(m, x, y, g, rad * .8, r) end end, true)
	s:place(40, 1, 1, 3, 60, function(x, y) Kit.bush(m, x, y, g, r:uniform(.8, 1.5), r) for i = 0, 3 do O(m, CF(x, y, g), cos(i * 1.6) * 1.4, sin(i * 1.6) * 1.4, .3, .5, .5, .5, r:choice({"red", "yellow", "white", "orange"})) end end, true)
	people(s, 30, 3, 40)
	s:hills("leaf", "grass", 12, 34)
end

-- ------------------------------------------------------------------ 7: steelworks
function Scenery.volcano(s)
	local m, r, g = s.m, s.r, s.g
	s:patches(44, 12, 40, {"tyre", "rust2", "dirt", "asphalt"})
	for i = -3, 3 do                                                           -- channels of molten steel between kerbs
		if i % 2 ~= 0 then
			local y = s.mid.Y + i * 44
			strip(s, "x", y, 2.8, "concrete", .3) strip(s, "x", y, 1.5, "molten", .36)
		else local y = s.mid.Y + i * 44 strip(s, "x", y, 1.7, "ballast", .05) for a = -1, 1, 2 do strip(s, "x", y + a * .75, .06, "rail", .22) end end
	end
	s:place(18, 11, 16, 9, 80, function(x, y, z, rad, lvl) Kit.hall(m, x, y, g, rad * .85, rad * .65, clamp(z - g + r:uniform(-10, 8), 8, 46), 0, r:choice({"w1", "w2", "w3", "w4"}), r, lvl, r:random() < .5) end)
	s:place(12, 6, 7, 9, 70, function(x, y, z, rad, lvl)                     -- blast furnaces: shell, platforms, downcomer, skip hoist
		local h = clamp(z - g + r:uniform(-4, 10), 18, 75)
		local c = at(x, y, g, r:uniform(0, 6))
		P(m, c, 0, 0, 0, h * .3, 4.4, "w2") m:cyl({x, y, g + h * .42}, 4.4, h * .12, "w3", 14, 3.4) m:cyl({x, y, g + h * .68}, 3.4, h * .14, "w2", 14, 2.4) P(m, c, 0, 0, h * .82, h * .1, 1.7, "w3")
		for i = 1, 4 do P(m, c, 0, 0, h * .2 * i, .16, 5.1 - i * .45, "steel") m:ring({x, y, g + h * .2 * i + 1.1}, 5 - i * .45, .05, "yellow", 0, 14, true) end
		for i = 0, 3 do local a = i * pi / 2 + .5 B(m, c, 4.6 * cos(a), 4.6 * sin(a), h * .42, .35, .35, h * .84, "steel") end
		m:ring({x, y, g + h * .16}, 5.2, .4, "rust", 0, 14, true)
		Kit.rod(m, c * V(0, 0, h * .9), c * V(5, 0, h * .98), .55, "w3") Kit.rod(m, c * V(5, 0, h * .98), c * V(11, 0, h * .25), .55, "w3") P(m, c, 11, 0, 0, h * .3, 1.8, "w2")
		if lvl > 1 then for q = -1, 1, 2 do Kit.rod(m, c * V(-13, q * .7, 0), c * V(-1.5, q * .7, h * .88), .16, "steel") end for i = 1, 6 do local u = i / 7 B(m, c, -13 + 11.5 * u, 0, h * .88 * u, .2, 1.5, .2, "steel") end B(m, c, -13 + 11.5 * .55, 0, h * .88 * .55 + .8, 1.8, 1.2, 1.2, "rust") B(m, c, 0, -4.6, 1.4, 2.4, .6, 2, "molten") end
		P(m, c, 0, 0, h * .92, .1, 1.4, "molten") Kit.smoke(m, x, y, g + h * .94, .9)
	end)
	s:place(14, 2.8, 3.4, 9, 80, function(x, y, z, rad)                      -- stacks
		local h = clamp(z + r:uniform(8, 30) - g, 20, 95)
		m:cyl({x, y, g + h / 2}, 2.6, h / 2, r:choice({"w1", "w4", "w2"}), 14, 1.5) B(m, CF(x, y, g), 0, 0, 2, 7, 7, 4, "w1") for i = 1, 3 do P(m, CF(x, y, g), 0, 0, h * i / 3.2, .25, 2.75 - i * .3, "steel") end P(m, CF(x, y, g), 0, 0, h - 1.4, 1.4, 1.75, "tyre") Kit.smoke(m, x, y, g + h, 1.3)
	end)
	s:place(7, 9, 10, 8, 55, function(x, y, z)                                -- gantry cranes carrying ladles
		local h = clamp(z - g + r:uniform(4, 14), 14, 50)
		local c = at(x, y, g, r:uniform(0, 3))
		for q = -1, 1, 2 do for t = -1, 1, 2 do B(m, c, t * 2, q * 8, h / 2, .5, .5, h, "yellow") end for i = 1, 4 do Kit.rod(m, c * V(-2, q * 8, h * (i - 1) / 4), c * V(2, q * 8, h * i / 4), .1, "yellow") B(m, c, 0, q * 8, h * i / 4, 4, .25, .25, "yellow") end B(m, c, q * 1.4, 0, h, .6, 17, 1, "yellow") end
		B(m, c, 0, 2, h + 1, 3.4, 2.6, 1.2, "dark") for q = -1, 1, 2 do B(m, c, q * 1.6, 2, h - 4, .08, .08, 8, "steel") end B(m, c, 0, 2, h - 8, 4, .5, .6, "yellow") local p = c * V(0, 2, h - 10.6) m:cyl({p.X, p.Y, p.Z}, 1.5, 1.6, "w2", 12, 2) P(m, c, 0, 2, h - 9.1, .15, 1.75, "molten")
	end)
	piperack(s, {"rust", "silver", "w3", "yellow"})
	s:place(16, 3, 4, 4, 60, function(x, y, z, rad, lvl) tank(m, x, y, g, rad * .8, r:uniform(6, 12), r, lvl) end, true)
	s:place(6, 9, 9, 4, 60, function(x, y)                                    -- conveyor up to a hopper
		local c = at(x, y, g, r:uniform(0, 6))
		for q = -1, 1, 2 do Kit.rod(m, c * V(-9, q * .8, 1), c * V(7, q * .8, 9), .16, "steel") end m:put("box", c * CF(-1, 0, 5.1) * CFrame.fromAxisAngle(V(0, 1, 0), -math.atan2(8, 16)), V(17.6, 1.3, .16), "tyre")
		for i = 0, 3 do local u = i / 3 for q = -1, 1, 2 do B(m, c, -6 + 12 * u, q * .8, (2.4 + 6 * u) / 2, .2, .2, 2.4 + 6 * u, "steel") end end B(m, c, 8.4, 0, 6.2, 3.4, 3.4, 3.4, "rust") for i = 0, 3 do B(m, c, 8.4 + (i % 2 * 2 - 1) * 1.4, (i // 2 * 2 - 1) * 1.4, 2.4, .25, .25, 4.8, "steel") end m:cyl({(c * V(-9, 0, 0)).X, (c * V(-9, 0, 0)).Y, g + 1}, 3, 1, "tyre", 12, .4)
	end, true)
	s:place(24, 1.6, 3, 3, 55, function(x, y, z, rad)                        -- ingots, coils, scrap
		local c, u = at(x, y, g, r:uniform(0, 3)), r:random()
		if u < .4 then for i = 0, 5 do B(m, c, i % 3 * 1.1 - 1.1, 0, .35 + i // 3 * .65, .8, 3, .5, "steel") end elseif u < .7 then for i = -1, 1 do m:put("cyl", c * CF(0, i * 1.9, .9) * CFrame.fromAxisAngle(V(0, 0, 1), 0), V(1.6, 1.8, 1.8), "silver") m:put("cyl", c * CF(0, i * 1.9, .9), V(1.64, .7, .7), "tyre") end
		else m:cyl({x, y, g + .9}, rad, .9, r:choice({"tyre", "rust2"}), 12, .4) end
	end, true)
	s:place(20, 6.5, 6.5, 3, 55, function(x, y) wagon(m, CF(x, y, g), r:choice({"tank", "hopper", "hopper"}), r:choice({"rust", "w2", "yellow"})) end, true)
	s:place(12, 4.5, 4.5, 3, 55, function(x, y) Kit.truck(m, x, y, g, r:uniform(0, 6), r:choice(PAINT), "rust") end, true)
	s:place(20, .3, .3, 4, 55, function(x, y) Kit.lamp(m, x, y, g, r:uniform(0, 6)) end, true)
	s:place(10, 8, 8, 3, 60, function(x, y) Kit.fence(m, V(x - 8, y, 0), V(x + 8, y, 0), g, "steel", 2, 2) end, true)
	people(s, 16, 3, 35)
	s:ring(26, 160, 280, function(x, y, a)
		local h, w = r:uniform(16, 44), r:uniform(13, 24)
		B(m, CF(x, y, g), 0, 0, h / 2, 2 * w, 1.4 * w, h, r:choice({"w1", "w2", "w3"})) m:roof(CF(x, y, g + h + 2), w, w * .7, 2, "slate") if r:random() < .7 then m:cyl({x + w, y, g + h}, 3, h, "w2", 12, 1.8) Kit.smoke(m, x + w, y, g + 2 * h, 2.4) end
	end)
end

-- ------------------------------------------------------------------ 8 to 10: after dark, everything lit and adrift
local function island(m, r, x, y, z, w, top)       -- a torn-off piece of ground
	P(m, CF(x, y, z), 0, 0, -.8, .8, w, top) m:cyl({x, y, z - .8 - w * .45}, w * .95, w * .45, "rock", 12, w * .15)
	for _ = 1, 3 do local a, e = r:uniform(0, 6), r:uniform(.3, .55) * w P(m, CF(x + cos(a) * w * .5, y + sin(a) * w * .5, z), 0, 0, -.8 - e * 1.7, e * 1.6, e * .6, "rock") end
end
function Scenery.mansion(s)
	local m, r = s.m, s.r
	s:place(26, 9, 11, 8, 75, function(x, y, z, rad, lvl)                    -- lamplit houses on their own islands
		local q = z + r:uniform(-12, 9)
		island(m, r, x, y, q, rad, "grass")
		local a = r:uniform(0, 6)
		Kit.house(m, x, y, q, a, r:choice({"w1", "w2", "w3"}), r:choice({"slate", "navy"}), r, 1.15)
		local c = at(x, y, q, a)
		B(m, c, 0, -6.6, .03, 1.4, 4.4, .06, "path") Kit.fence(m, c * V(-6, -7, 0), c * V(-1.2, -7, 0), q, "iron", 1.2) Kit.fence(m, c * V(1.2, -7, 0), c * V(6, -7, 0), q, "iron", 1.2)
		Kit.lamp(m, (c * V(1.8, -6, 0)).X, (c * V(1.8, -6, 0)).Y, q, a) Kit.tree(m, (c * V(-6, 3.6, 0)).X, (c * V(-6, 3.6, 0)).Y, q, .9, r) if lvl > 1 then Kit.bush(m, (c * V(5.4, -4, 0)).X, (c * V(5.4, -4, 0)).Y, q, 1, r) end
	end)
	s:place(9, 10, 13, 14, 85, function(x, y, z, rad, lvl)                   -- old town mansions, wings lit up
		local q, k = z + r:uniform(-18, 4), r:choice({"w1", "w2", "w3"})
		island(m, r, x, y, q, rad * 1.15, "path")
		Kit.building(m, x, y, q, q + r:uniform(14, 24), rad * .62, rad * .5, 0, k, "stone", lvl, r)
		for t = -1, 1, 2 do P(m, CF(x, y, q), t * rad * .64, rad * .4, 0, 17, 2.2, k) m:cyl({x + t * rad * .64, y + rad * .4, q + 20}, 2.7, 3, "slate", 12, .15) for i = 1, 4 do P(m, CF(x, y, q), t * rad * .64, rad * .4, i * 3.8, 1.1, 2.24, if i % 2 == 0 then "pane" else "blind") end end
	end)
	s:place(30, 2.5, 3, 5, 45, function(x, y, z)                              -- drifting gardens, furniture and lanterns
		local q = z + r:uniform(-7, 9)
		local u = r:random()
		if u < .45 then island(m, r, x, y, q, 2.6, "grass") Kit.tree(m, x, y, q, .8, r) Kit.lamp(m, x + 1.4, y, q, 0)
		elseif u < .75 then local c = at(x, y, q, r:uniform(0, 6)) B(m, c, 0, 0, .9, 2.6, 1.3, .12, "wood") for i = 0, 3 do B(m, c, (i % 2 * 2 - 1) * 1.1, (i // 2 * 2 - 1) * .5, .45, .1, .1, .9, "wood") end for t = -1, 1, 2 do B(m, c, t * 1.9, 0, .5, .6, .6, .1, "wood") B(m, c, t * 2.2, 0, .9, .08, .6, .9, "wood") B(m, c, t * 1.9, 0, .25, .5, .5, .5, "wood") P(m, c, t * .6, 0, .95, .35, .05, "white") O(m, c, t * .6, 0, 1.38, .12, .12, .2, "trim") end
		else local c = at(x, y, q, r:uniform(0, 6)) B(m, c, 0, 0, 1.6, 2.4, .5, 3.2, "wood") for i = 0, 3 do B(m, c, 0, -.05, .4 + i * .8, 2.2, .5, .6, "tyre") for t = -3, 3 do B(m, c, t * .3, -.2, .38 + i * .8, .2, .3, .45, r:choice({"red", "navy", "green", "trim"})) end end end
	end)
	s:place(24, .5, .5, 6, 50, function(x, y, z) local q = z + r:uniform(6, 16) m:put("box", CF(x, y, q), V(.6, .6, .8), "trim") B(m, CF(x, y, q), 0, 0, .48, .8, .8, .12, "iron") B(m, CF(x, y, q), 0, 0, -.48, .8, .8, .12, "iron") B(m, CF(x, y, q), 0, 0, 2.5, .04, .04, 4, "iron") end)
end
function Scenery.clock(s)
	local m, r = s.m, s.r
	s:place(16, 6, 7, 9, 75, function(x, y, z, rad, lvl)                     -- clock towers, faces alight
		local h, q = r:uniform(22, 40), z - r:uniform(20, 30)
		local wall = r:choice({"w1", "w2", "w3"})
		island(m, r, x, y, q, rad, "path")
		Kit.building(m, x, y, q, q + h, 3.4, 3.4, 0, wall, "stone", min(2, lvl), r, true)
		local c = CF(x, y, q + h)
		B(m, c, 0, 0, .3, 8.2, 8.2, .6, "sill") B(m, c, 0, 0, 3.6, 7, 7, 6.4, wall) B(m, c, 0, 0, 6.9, 8, 8, .5, "sill") m:roof(CF(x, y, q + h + 9.4), 3.9, 3.9, 2.4, "slate") P(m, c, 0, 0, 11, 4, .1, "trim")
		for i = 0, 3 do
			local f = c * CFrame.fromAxisAngle(V(0, 0, 1), i * pi / 2) * CF(3.55, 0, 3.7)
			m:put("cyl", f, V(.12, 5.4, 5.4), "face") B(m, f, .12, 0, .9, .06, .24, 1.9, "tyre") B(m, f, .12, .65, 0, .06, 1.5, .24, "tyre")
			if lvl > 1 then for t = 0, 11 do B(m, f, .1, 2.3 * cos(t * pi / 6), 2.3 * sin(t * pi / 6), .06, .26, .26, "tyre") end end
		end
	end)
	s:place(16, 5, 7, 8, 60, function(x, y, z, rad)                          -- meshing gear trains on frames
		local q, a = z + r:uniform(-14, 12), r:uniform(0, 3)
		local c = at(x, y, q, a)
		m:gear({x, y, q}, rad * .55, .5, "brass", "copper", 16, a, true)
		local p = c * V(0, rad * .86, rad * .28) m:gear({p.X, p.Y, p.Z}, rad * .34, .5, "copper", "brass", 12, a, true)
		p = c * V(0, -rad * .72, rad * .34) m:gear({p.X, p.Y, p.Z}, rad * .24, .5, "brass", "steel", 10, a, true)
		for t = -1, 1, 2 do Kit.rod(m, c * V(-1.2, t * rad * .8, -rad), c * V(-1.2, 0, rad * .6), .18, "steel") end B(m, c, -1.2, 0, -rad, .4, rad * 1.8, .4, "steel") O(m, c, .7, 0, 0, .6, 1.2, 1.2, "trim")
	end)
	s:place(12, 5, 6, 8, 60, function(x, y, z)                                -- boilers, gauges and brass pipes
		local c = at(x, y, z + r:uniform(-14, 4), r:uniform(0, 3))
		m:put("cyl", c, V(9, 4, 4), "copper") for i = -2, 2 do m:put("cyl", c * CF(i * 2, 0, 0), V(.3, 4.2, 4.2), "brass") end for t = -1, 1, 2 do O(m, c, t * 4.5, 0, 0, 2, 4, 4, "copper") B(m, c, t * 3, 0, -2.4, .8, 4.4, 1, "steel") end
		P(m, c, 2, 0, 1.8, 7, .5, "brass") m:put("cyl", c * CF(0, -2.1, .4) * CFrame.fromAxisAngle(V(0, 0, 1), pi / 2), V(.2, 1.6, 1.6), "face") Kit.rod(m, c * V(-3, 0, 2), c * V(-3, 0, 5), .3, "brass") Kit.rod(m, c * V(-3, 0, 5), c * V(-9, 0, 5), .3, "brass") Kit.smoke(m, (c * V(2, 0, 8.8)).X, (c * V(2, 0, 8.8)).Y, c.Z + 8.8, .6)
	end)
	s:place(20, 2, 2, 6, 50, function(x, y, z) local q = z + r:uniform(4, 14) B(m, CF(x, y, q), 0, 0, 0, .14, .14, 12, "brass") O(m, CF(x, y, q), 0, 0, -6.4, 2.2, .7, 2.2, "brass") O(m, CF(x, y, q), 0, -.2, -6.4, 1.2, .5, 1.2, "trim") end)
	s:place(12, 8, 8, 7, 55, function(x, y, z) local c = at(x, y, z + r:uniform(-12, 6), r:uniform(0, 3)) B(m, c, 0, 0, 0, 16, 2, .16, "steel") for t = -1, 1, 2 do for h = 1, 2 do B(m, c, 0, t * .95, h * .55, 16, .06, .06, "brass") end for i = -3, 3 do B(m, c, i * 2.6, t * .95, .6, .08, .08, 1.2, "brass") end end for i = -1, 1 do B(m, c, i * 6, 0, 7, .06, .06, 14, "steel") O(m, c, i * 6, 0, -.4, .4, .4, .4, "trim") end end)
end
function Scenery.glitch(s)
	local m, r = s.m, s.r
	s:place(24, 8, 11, 8, 80, function(x, y, z, rad, lvl)                    -- pieces of the earlier city, breaking up
		local q, h = z + r:uniform(-26, 0), r:uniform(14, 34)
		local kind, wall = kindOf(r)
		local hx, hy = rad * .6, rad * .55
		Kit.building(m, x, y, q, q + h, hx, hy, 0, r:choice({"w1", "w2", "w3"}), kind, lvl, r)
		for i = 1, 3 do B(m, CF(x, y, q), 0, 0, h * r:uniform(.1, .95), 2 * hx + .9, 2 * hy + .9, .16, r:choice({"trim", "accent"})) end      -- scan lines
		for _ = 1, 8 do local e = r:uniform(.5, 2) B(m, CF(x, y, q), r:uniform(-1, 1) * hx, r:uniform(-1, 1) * hy, -r:uniform(1, 9), e, e, e, r:choice({"rock", "w1", "w2", "trim"})) end
	end)
	s:place(16, 5, 6, 7, 55, function(x, y, z)                                -- floating screens
		local c = at(x, y, z + r:uniform(0, 13), r:uniform(0, 6))
		B(m, c, 0, 0, 0, .3, 8.4, 4.8, "iron") for i = 0, 7 do B(m, c, .18, -3.6 + r:uniform(0, 1.4), 1.9 - i * .52, .06, r:uniform(1, 5), .2, r:choice({"trim", "accent", "stripe"})) end
		for t = -1, 1, 2 do B(m, c, 0, t * 4.25, 0, .4, .14, 5, "trim") end
	end)
	s:place(10, 4, 5, 8, 60, function(x, y, z)                                -- server racks
		local c = at(x, y, z + r:uniform(-10, 6), r:uniform(0, 3))
		for i = -1, 1 do B(m, c, 0, i * 2.6, 0, 2.4, 2.2, 8, "iron") for h = 0, 6 do B(m, c, 1.22, i * 2.6, -3.3 + h * 1.1, .06, 1.8, .8, "tyre") B(m, c, 1.27, i * 2.6 + r:uniform(-.6, .6), -3.3 + h * 1.1, .05, .5, .14, r:choice({"trim", "accent"})) end end B(m, c, 0, 0, -4.2, 3, 8.4, .4, "steel")
	end)
	s:place(26, 1.5, 1.5, 5, 50, function(x, y, z)                            -- cars, trees and lamps torn from their street
		local q, u = z + r:uniform(-10, 12), r:random()
		if u < .4 then B(m, CF(x, y, q), 0, 0, -.3, 6, 3.4, .6, "asphalt") Kit.car(m, x, y, q, 0, r:choice({"red", "blue", "white", "yellow"})) elseif u < .7 then island(m, r, x, y, q, 2, "grass") Kit.tree(m, x, y, q, .8, r) else B(m, CF(x, y, q), 0, 0, -.2, 2, 2, .4, "path") Kit.lamp(m, x, y, q, r:uniform(0, 6)) end
	end)
	s:place(14, 1, 1, 8, 60, function(x, y, z) for i = 0, 9 do B(m, CF(x, y, z - 12 + i * 3.2), 0, 0, 0, .3 + i % 3 * .25, .3 + i % 3 * .25, r:uniform(.6, 2.4), if i % 2 == 0 then "trim" else "accent") end end)      -- streams of data
end

function Scenery.build(m, r, lv, style, k, ground)
	local s = Site.new(m, r, lv, ground, k)
	Scenery[style](s)
	return s
end
return Scenery
