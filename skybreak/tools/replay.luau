-- Replays recorded runs in the generated Luau movement code. Called by test_roblox.py.
local fs, luau, process, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/process"), require("@lune/serde")
local GEN = "roblox/gen/"
local S = luau.load(fs.readFile(GEN .. "Sim.luau"), {debugName = "Sim"})()
local runs = serde.decode("json", fs.readFile(process.args[1]))
local worlds, bad, worst, steps, t0 = {}, 0, 0, 0, os.clock()
local function level(n)
	local w = (n - 1) // 10 + 1
	worlds[w] = worlds[w] or serde.decode("json", luau.load(fs.readFile(GEN .. "World" .. w .. ".luau"))())
	local d = table.clone(worlds[w][(n - 1) % 10 + 1])
	local boxes, rails = {}, {}
	for i, b in d.boxes do boxes[i] = S.Box.new(table.unpack(b, 1, 15)) end
	for i, r in d.rails do rails[i] = S.Rail.new(r.pts, r.seg, r.hang) end
	d.boxes, d.rails = boxes, rails
	return d
end
local function fail(...) bad += 1 print("FAIL", ...) end
for _, r in runs do
	local L = level(r.n)
	local w = S.World.new(L)
	local p, i = S.Player.new(w), S.Inp.new()
	for _ = 1, 12 do p:step(i) end
	for _, row in r.rec do
		for j, k in r.keys do i[k] = row[j] end
		p:step(i)
		steps += 1
		if p.finished then break end
	end
	local d = math.sqrt((p.x - r["end"][1]) ^ 2 + (p.y - r["end"][2]) ^ 2 + (p.z - r["end"][3]) ^ 2)
	worst = math.max(worst, d)
	if not p.finished or p.cp ~= r.cp or p.deaths > 0 or d > .01 or math.abs(p.time - r.time) > 1e-6 then
		fail(r.n, "finished", p.finished, "cp", p.cp, r.cp, "deaths", p.deaths, p.why, "off by", d)
	end
	for c = 0, #L.cps - 1 do
		p.finished, p.cp, p.dead = false, c, 0
		p:die("fall")
		i:clear()
		local n = 0
		while p.dead > 0 do p:step(i) n += 1 end
		for _ = 1, 40 do p:step(i) end
		if n > 30 or p.dead > 0 or p.state ~= "ground" or math.abs(p.yaw - L.cps[c + 1].yaw) > 1e-9 then fail(r.n, "checkpoint", c, p.state) end
	end
end
print(string.format("%d levels, %d steps in Luau, largest difference %.1e m, %.1f s", #runs, steps, worst, os.clock() - t0))
process.exit(if bad > 0 then 1 else 0)
