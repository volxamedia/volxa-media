-- Works out where a bot can go on each 1v1 tag map, and how. Every link is tried with the game's real movement, from
-- standing and from running, and only what works each time is kept.
-- lune run tools/botnav.luau MAP OUT   (all maps: python3 tools/build_botnav.py)
local process, fs = require("@lune/process"), require("@lune/fs")
local R = require("./fake_roblox")
R.open("roblox/SKYBREAK.rbxl", {serverOnly = true})
local Sh = R.game:GetService("ReplicatedStorage").Skybreak
local A, S = R.require(Sh.Arena), R.require(Sh.Sim)
local D = R.require(R.game:GetService("ServerScriptService").BotMoves)
local key, out = process.args[1], process.args[2]
local m = A.build(key, 2)
local w = S.World.new(m)
local rng = R.random(7)
-- places to stand: a coarse grid on the floor, a finer one on everything above it
local at = {}
for _, b in m.boxes do
	if (b.kind == "solid" or b.kind == "wall" or b.kind == "climb") and not b.motion and not b.roof and not b.edge and b.role ~= "vault" and math.min(b.hx, b.hy) > .34 then
		local step = if b.floor then 1.9 else 1.5
		local nx, ny = math.max(1, math.floor(2 * b.hx / step)), math.max(1, math.floor(2 * b.hy / step))
		for i = 1, nx do for j = 1, ny do
			local lx, ly = -b.hx + (i - .5) * 2 * b.hx / nx, -b.hy + (j - .5) * 2 * b.hy / ny
			local x, y, z = b.x + lx * b.c - ly * b.s, b.y + lx * b.s + ly * b.c, b.z + b.hz + lx * (b.sl or 0)
			if math.abs(x) < m.hx - .5 and math.abs(y) < m.hy - .5 and w:free(x, y, z + S.HALF + .06 + math.abs(b.sl or 0) * .4, S.HALF - .01, .42) then
				local bad = false                          -- not on a pad that throws or flips
				for _, o in m.boxes do if not o.lava and (o.kind == "bounce" or o.kind == "flip") and math.abs(o.z - z) < .6 and math.abs(o.x - x) < o.hx + .5 and math.abs(o.y - y) < o.hy + .5 then bad = true end end
				if not bad then at[#at + 1] = {x = x, y = y, z = z, out = {}} end
			end
		end end
	end
end
local inp = S.Inp.new()
local function try(a, b, kind, v, trial)
	w.ht = if trial == 3 then 6.5 else 1 + trial
	local p = S.Player.new(w)
	p.own = {pos = {a.x, a.y, a.z}, yaw = 0, g = 1, cp = 0}
	p:spawn()
	p.can.slow = false
	inp:clear()
	for _ = 1, 3 do p:step(inp) end
	if p.state ~= "ground" then return nil end
	local d = math.max(.1, math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2))
	if trial > 1 then                              -- arriving at speed, a little beside the spot
		local ox, oy = (rng() - .5) * .6, (rng() - .5) * .6
		if w:free(a.x + ox, a.y + oy, p.z, S.HALF - .05, .4) then p.x += ox p.y += oy end
		local t = math.atan2(b.y - a.y, b.x - a.x) + (if trial == 2 then 0 else (rng() - .5) * 2.4)
		p.vx, p.vy = math.cos(t) * 8, math.sin(t) * 8
	end
	local o, still = {t = 0}, 0
	while o.t < D.LIMIT[kind] do
		D.press(p, inp, kind, b, v, o)
		p:step(inp)
		if p.dead > 0 or p.g < 0 then return nil end
		if o.t > .1 and D.there(p, b) then return if v and not o.on then nil else o.t end
		still = if p:speed() < .6 and p.state == "ground" then still + 1 else 0
		if still > 24 then return nil end
		if kind == "w" and p.z - p.H < math.min(a.z, b.z) - .6 then return nil end
	end
	return nil
end
local function link(i, j, kind, f, dir)
	local v = f and D.via(m, kind, f, dir)
	local worst = 0
	for t = 1, 3 do
		local c = try(at[i], at[j], kind, v, t)
		if not c then return nil end
		worst = math.max(worst, c)
	end
	return worst
end
local count = {}
local function add(i, j, kind, c, f, dir)
	table.insert(at[i].out, {j, kind, c, f, dir})
	count[kind] = (count[kind] or 0) + 1
end
for i, a in at do
	for j, b in at do
		if i ~= j then
			local d, dz = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2), b.z - a.z
			local c = d < 3.4 and math.abs(dz) < 1.35 and link(i, j, "w")
			if c then add(i, j, "w", c)
			elseif d < 6.2 and dz < 4.2 and dz > -7 and (a.z > .1 or b.z > .1) and (dz < 1 or d < 5) then
				if d < 5.4 and dz < 2.1 then c = link(i, j, "j") if c then add(i, j, "j", c) end end
				if not c and dz > -1 then c = link(i, j, "d") if c then add(i, j, "d", c) end end
			end
		end
	end
end
-- slides under the gates and through the crawl ways, a bit further than one grid step
for _, b in m.boxes do
	if b.kind == "solid" and not b.motion and not b.roof and math.abs(b.z - b.hz - 1.15) < .02 then
		for i, a in at do for j, c in at do
			local d = math.sqrt((a.x - c.x) ^ 2 + (a.y - c.y) ^ 2)
			if a.z < .1 and c.z < .1 and d > 4 and d < 9.5 and math.abs((a.x + c.x) / 2 - b.x) < 1.6 and math.abs((a.y + c.y) / 2 - b.y) < 1.6 then
				local n = 0
				for _, l in a.out do if l[2] == "s" then n += 1 end end
				if n < 3 then local t = link(i, j, "s") if t then add(i, j, "s", t) end end
			end
		end end
	end
end
-- things to climb, swing, grind, run along or bounce off: from the nearest few places to the nearest few on the other side
local function near(x, y, z0, z1, r, most)
	local o = {}
	for i, p in at do local d = (p.x - x) ^ 2 + (p.y - y) ^ 2 if p.z >= z0 and p.z <= z1 and d < r * r then o[#o + 1] = {d, i} end end
	table.sort(o, function(a, b) return a[1] < b[1] end)
	local q = {}
	for i = 1, math.min(most, #o) do q[i] = o[i][2] end
	return q
end
local function join(kind, f, dir, from, to, most)
	for _, i in from do
		local n = 0
		for _, j in to do
			if n < (most or 2) and i ~= j then local c = link(i, j, kind, f, dir) if c then add(i, j, kind, c, f, dir) n += 1 end end
		end
	end
end
for i, b in m.boxes do
	if b.role == "climb" and not b.motion then
		local v = D.via(m, "c", i, 1)
		join("c", i, 1, near(v.x, v.y, b.z - b.hz - .5, b.z - b.hz + 1.5, 3.4, 5), near(b.x + b.c * 1.2, b.y + b.s * 1.2, b.z + b.hz - .4, b.z + b.hz + .4, 2.6, 4))
	elseif b.kind == "bounce" and not b.lava and not b.motion then
		join("b", i, 1, near(b.x, b.y, b.z - .8, b.z + .5, 4, 6), near(b.x, b.y, b.z + 1, b.z + b.power + .5, 7, 14), 3)
	elseif b.role == "wall" and not b.edge and not b.motion and b.hx > 2.4 then
		for _, dir in {1, -1, 2, -2} do
			local v = D.via(m, "r", i, dir)
			local lo = b.z - b.hz
			join("r", i, dir, near(v.x - v.dx * 1.6, v.y - v.dy * 1.6, lo - .5, lo + 1.5, 3, 4), near(v.x + v.dx * (v.len + 1.6), v.y + v.dy * (v.len + 1.6), lo - .5, lo + 4, 3.6, 7))
		end
	end
end
for i, r in m.rails do
	for _, dir in {1, -1} do
		local kind = if r.hang then "h" else "g"
		if kind == "h" or dir == 1 then
			local v = D.via(m, kind, i, dir)
			join(kind, i, dir, near(v.x, v.y, v.z - 5.4, v.z + .6, 4, 7), near(v.ex, v.ey, 0, v.z, 5.5, 10))
		end
	end
end
-- keep the largest part where every place leads to every other
local function flood(back)
	local best
	for _, p in at do p.back = {} end
	for i, p in at do for _, l in p.out do table.insert(at[l[1]].back, {i}) end end
	local from, d
	for i, p in at do local q = p.x ^ 2 + p.y ^ 2 + p.z * 50 if #p.out > 2 and (not d or q < d) then from, d = i, q end end
	local seen, q, h = {[from] = true}, {from}, 1
	while q[h] do for _, l in (if back then at[q[h]].back else at[q[h]].out) do if not seen[l[1]] then seen[l[1]] = true q[#q + 1] = l[1] end end h += 1 end
	return seen
end
local there, back = flood(false), flood(true)
local id, n = {}, 0
for i in at do if there[i] and back[i] then n += 1 id[i] = n end end
local P = D.pack
local t, links, tall = {P(n)}, 0, 0
for i, p in at do if id[i] then t[#t + 1] = P(math.round((p.x + 40) * 50)) .. P(math.round((p.y + 40) * 50)) .. P(math.round(p.z * 100)) if p.z > 2 then tall += 1 end end end
for i, p in at do
	if id[i] then
		local o = {}
		for _, l in p.out do if id[l[1]] then o[#o + 1] = l[2] .. P(id[l[1]]) .. P(math.min(63, math.ceil(l[3] * 10))):sub(2) .. (if l[4] then P(l[4]) .. P(l[5] + 2):sub(2) else "") end end
		links += #o
		t[#t + 1] = P(#o) .. table.concat(o)
	end
end
local s = {}
for k, c in count do s[#s + 1] = k .. " " .. c end
table.sort(s)
print(string.format("%-8s %d of %d places (%d up high), %d links: %s", key, n, #at, tall, links, table.concat(s, ", ")))
fs.writeFile(out, table.concat(t))
process.exit(if n > #at * .85 then 0 else 1)
