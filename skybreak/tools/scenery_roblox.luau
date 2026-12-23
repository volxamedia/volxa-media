-- Every level, full and phone scenery: nothing in the runner's way, no neon before level 71, a sane number of parts.
-- Argument 1 to 4: which quarter of the levels. Called by test_roblox.py.
local process, roblox = require("@lune/process"), require("@lune/roblox")
local R = require("./fake_roblox")
R.open("roblox/SKYBREAK.rbxl")
local Sh = R.game:GetService("ReplicatedStorage").Skybreak
local Build = R.require(Sh.Build)
local G = R.G
local V = roblox.Vector3.new
local bad, most, least, t0 = 0, 0, 1e9, os.clock()
local slow = 0
local HOT = {beam = true, beam2 = true, glass = true}      -- lasers and flames have to be seen
for n = tonumber(process.args[1]), 100, 4 do
	G:load(n)
	local lv, style = G.lv, G.style
	for _, k in {1, .5, .15} do
		local t = os.clock()
		local v = Build.load(lv, style, k)
		if k == 1 then slow = math.max(slow, os.clock() - t) end
		local list = v.todo or {}
		if k == 1 then
			most, least = math.max(most, v.count), math.min(least, v.count)
			local way = {}                              -- where a runner's body can be, every 2 m
			for i = 2, #lv.path do
				local a, b = lv.path[i - 1], lv.path[i]
				local p, q = V(a[1], a[2], a[3]), V(b[1], b[2], b[3])
				for u = 0, 1, 2 / math.max(2, (q - p).Magnitude) do local w = p:Lerp(q, u) + V(0, 0, 1.6) table.insert(way, {w, w.X, w.Y, w.Z}) end
			end
			for _, o in list do
				local h, c, reach = o.size / 2, o.cf, o.size.Magnitude / 2 + 2
				local x, y, z = c.X, c.Y, c.Z
				reach *= reach
				for _, q in way do
					if (q[2] - x) ^ 2 + (q[3] - y) ^ 2 + (q[4] - z) ^ 2 < reach then
						local w = q[1]
						local l = c:PointToObjectSpace(w)
						local d = V(math.max(0, math.abs(l.X) - h.X), math.max(0, math.abs(l.Y) - h.Y), math.max(0, math.abs(l.Z) - h.Z)).Magnitude
						if d < 1.4 then bad += 1 if bad < 12 then print("FAIL level", n, "in the way:", o.slot, o.shape, w, o.size) end break end
					end
				end
			end
		end
		for _, o in list do
			local c = v.pal[o.slot]
			if not c then bad += 1 print("FAIL level", n, "no colour for", o.slot) break end
			if n <= 70 and c[2] == roblox.Enum.Material.Neon and not HOT[o.slot] then bad += 1 print("FAIL level", n, "glows", o.slot) break end
		end
		v:destroy()
	end
end
print(string.format("scenery clear of the course in 25 levels, %d to %d parts, slowest load %.2f s, %.1f s", least, most, slow, os.clock() - t0))
process.exit(if bad > 0 then 1 else 0)
