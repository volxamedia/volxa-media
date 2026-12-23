-- Every tag map in every size: built, walked by the real movement, and checked for dead ends and hiding places.
-- lune run tools/tagmaps_roblox.luau 1|2|3|4. Called by test_roblox.py.
local process = require("@lune/process")
local R = require("./fake_roblox")
R.open("roblox/SKYBREAK.rbxl", {serverOnly = true})
local Sh = R.game:GetService("ReplicatedStorage").Skybreak
local A, S, T = R.require(Sh.Arena), R.require(Sh.Sim), R.require(Sh.TagConfig)
local bad, n = 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
local part, show = tonumber(process.args[1]) or 1, process.args[2]

-- standing places: a grid over every top, kept where a body fits
local STEP = 1.1
local function places(m, w)
	local out = {}
	for _, b in m.boxes do
		if (b.kind == "solid" or b.kind == "wall" or b.kind == "climb") and not b.motion and not b.roof and not b.edge and b.role ~= "ramp" then
			local nx, ny = math.max(1, math.floor(2 * b.hx / STEP)), math.max(1, math.floor(2 * b.hy / STEP))
			for i = 1, nx do for j = 1, ny do
				local lx, ly = -b.hx + (i - .5) * 2 * b.hx / nx, -b.hy + (j - .5) * 2 * b.hy / ny
				local x, y, z = b.x + lx * b.c - ly * b.s, b.y + lx * b.s + ly * b.c, b.z + b.hz
				if math.abs(x) < m.hx - .5 and math.abs(y) < m.hy - .5 and w:free(x, y, z + S.HALF + .03, S.HALF - .01, .3) then out[#out + 1] = {x = x, y = y, z = z, b = b} end
			end end
		end
	end
	return out
end
-- a run, a jump and a double jump, a climb or a launch, by the real numbers with a margin
local function reach(m, w, a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local d = math.sqrt(dx * dx + dy * dy)
	if dz > 4.6 or d > 6.5 then return false end
	if dz > .4 and d > (if dz > 3 then 3.2 else 5) then return false end
	-- nothing between: over the top on the way up, at body height on the way down
	local up = math.max(a.z, b.z) + .95 + (if dz > .4 then .1 else 0)
	local function clear(z)
		if not w:free(a.x, a.y, z, S.HALF - .05, .25) and dz > .4 then return false end
		return d < .01 or w:raycast({a.x, a.y, z}, {dx / d, dy / d, 0}, d, .2) >= d - .01
	end
	return clear(up) or clear(up + .7) or dz <= .4 and clear(a.z + 1.9)
end

for k, def in T.MAPS do
	if (k - 1) % 4 + 1 ~= part then continue end
	for size = 2, 6 do
		local m = A.build(def.key, size)
		local w = S.World.new(m)
		local tag = def.key .. size
		check(#m.shortcuts >= 2, tag, "two shortcuts")
		local have = {}
		for _, b in m.boxes do have[b.role] = (have[b.role] or 0) + 1 end
		check(have.wall and have.vault and have.bar and have.climb and have.bounce and have.ramp and have.phase, tag, "wall runs, vaults, slide gaps and the rest")
		local hang, grind = 0, 0
		for _, r in m.rails do if r.hang then hang += 1 else grind += 1 end end
		check(hang > 0 and grind > 0, tag, "swing bars and rails")
		-- the event comes with a warning
		check(A.phase(5) == "calm" and A.phase(12) == "warn" and A.phase(15) == "on" and #m.lamps > 0, tag, "warned event")
		local moving = 0
		for _, b in m.boxes do if b.motion then moving += 1 end end
		check(moving > 0 or def.key == "gravity" or def.key == "ice", tag, "something moves")
		-- three heights, everything reachable, two ways out of everywhere
		local at = places(m, w)
		local out, into = {}, {}
		for i in at do out[i], into[i] = {}, {} end
		local hash = {}
		for i, p in at do local g = p.x // 7 * 1000 + p.y // 7 hash[g] = hash[g] or {} table.insert(hash[g], i) end
		for i, a in at do
			for gx = a.x // 7 - 1, a.x // 7 + 1 do for gy = a.y // 7 - 1, a.y // 7 + 1 do
				for _, j in hash[gx * 1000 + gy] or {} do
					if i ~= j and reach(m, w, a, at[j]) then table.insert(out[i], j) table.insert(into[j], i) end
				end
			end end
		end
		local function link(i, x, y, z, d) for j, p in at do if math.abs(p.z - z) < .3 and (p.x - x) ^ 2 + (p.y - y) ^ 2 < d * d then table.insert(out[i], j) table.insert(into[j], i) end end end
		for i, a in at do
			for _, b in m.boxes do
				if (b.x - a.x) ^ 2 + (b.y - a.y) ^ 2 < 49 then
					if b.role == "climb" and a.z < b.z then                  -- hand over hand to the top
						local fx, fy = b.x - b.c * .9, b.y - b.s * .9
						if (fx - a.x) ^ 2 + (fy - a.y) ^ 2 < 4 and a.z > b.z - b.hz - 2 then link(i, b.x + b.c * 1.2, b.y + b.s * 1.2, b.z + b.hz, 1.6) end
					elseif b.kind == "bounce" and not b.lava and math.abs(a.z - b.z) < 1 and (b.x - a.x) ^ 2 + (b.y - a.y) ^ 2 < 9 then
						for j, p in at do if p.z > a.z and p.z < a.z + b.power + .9 and (p.x - b.x) ^ 2 + (p.y - b.y) ^ 2 < 25 then table.insert(out[i], j) table.insert(into[j], i) end end
					elseif b.role == "ramp" then
						local ex, ey = b.x + b.c * (b.hx + .8), b.y + b.s * (b.hx + .8)
						local sx, sy = b.x - b.c * (b.hx + .6), b.y - b.s * (b.hx + .6)
						if (sx - a.x) ^ 2 + (sy - a.y) ^ 2 < 4 and a.z < .5 then link(i, ex, ey, b.z + b.hx * b.sl + .15, 1.5) end
					end
				end
			end
		end
		local function flood(from, edges)
			local seen, q, h = {[from] = true}, {from}, 1
			while q[h] do for _, j in edges[q[h]] do if not seen[j] then seen[j] = true q[#q + 1] = j end end h += 1 end
			return seen
		end
		local from, best
		for i, p in at do local d = (p.x - m.start.pos[1]) ^ 2 + (p.y - m.start.pos[2]) ^ 2 + p.z ^ 2 if not best or d < best then best, from = d, i end end
		local there, back = flood(from, out), flood(from, into)
		local hi, high = {}, 0
		for i, p in at do
			hi[if p.z < .5 then 0 elseif p.z < 4 then 1 else 2] = true
			local many = {}
			for _, j in out[i] do many[math.floor(math.deg(math.atan2(at[j].y - p.y, at[j].x - p.x)) / 90 + 4) % 4] = true end
			local ways = 0
			for _ in many do ways += 1 end
			local why = if not there[i] then "cannot be reached" elseif not back[i] then "no way back" elseif ways < 2 then "a dead end" else nil
			if why then high += 1 if high < 4 or show then print(tag, why, string.format("%.1f %.1f %.1f %s", p.x, p.y, p.z, p.b.role)) end end
		end
		check(hi[0] and hi[1] and hi[2], tag, "three heights")
		check(high == 0, tag, high .. " of " .. #at .. " places are bad")
		-- real runners: they never leave the room, never get stuck and never die, events and all
		for r = 1, 3 do
			local p = S.Player.new(S.World.new(m))
			p.w.ht = 0
			local rng, inp, a, still, far = R.random(k * 100 + size * 10 + r), S.Inp.new(), 0, 0, 0
			local x0, y0, z0, stuck = p.x, p.y, p.z, 0
			for i = 1, 60 * 45 do
				if i % 25 == 1 then a += (rng() - .5) * 2.4 if p:speed() < 3 then a += 2 end end
				inp:clear()
				inp.wx, inp.wy = math.cos(a), math.sin(a)
				inp.jump = rng() < .05 inp.held = true
				inp.slide = rng() < .012 inp.slide_held = i % 70 < 40
				inp.dash = rng() < .008
				p:step(inp)
				if p.dead > 0 then check(false, tag, "died", p.why, p.x, p.y, p.z) break end
				if i % 180 == 0 then
					if (p.x - x0) ^ 2 + (p.y - y0) ^ 2 + (p.z - z0) ^ 2 < .5 then stuck += 1 far = {p.x, p.y, p.z, p.state} end
					x0, y0, z0 = p.x, p.y, p.z
				end
				if math.abs(p.x) > m.hx + .1 or math.abs(p.y) > m.hy + .1 or p.z < 0 or p.z > m.hz then check(false, tag, "left the room", i, p.x, p.y, p.z, p.state) break end
				table.clear(p.events)
			end
			check(stuck < 3, tag, "stuck", stuck, if type(far) == "table" then table.concat({string.format("%.1f %.1f %.1f", far[1], far[2], far[3]), far[4]}, " ") else "")
		end
	end
end
print("tag maps part " .. part, n, "checks,", bad, "bad")
process.exit(if bad > 0 then 1 else 0)
