-- Plays recorded runs in the real client and server scripts from SKYBREAK.rbxl. Called by test_roblox.py.
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local R = require("./fake_roblox")
local W = R.world
R.open("roblox/SKYBREAK.rbxl")
local close = 0
local G, Ui = R.G, R.require(R.game:GetService("ReplicatedStorage").Skybreak.Ui)
local bad, most, frames, t0 = 0, 0, 0, os.clock()
local function check(ok, ...) if not ok then bad += 1 print("FAIL", ...) end end
G.save.settings.all = true
R.game:GetService("ReplicatedStorage").Remotes.Set:FireServer("settings", {all = true})
Ui.press("levels")
local runs = serde.decode("json", fs.readFile(process.args[1]))
for _, r in runs do
	G.safe = true
	G:play(r.n)
	check(G.screen == "play" and G.lv.n == r.n, r.n, "did not load")
	most = math.max(most, G.view.count + #G.view.folder:GetChildren() * 0)
	local i, idle = 0, 12
	G.auto = function(inp)
		inp:clear()
		if idle > 0 then idle -= 1 return end
		i += 1
		local row = r.rec[i]
		if row then for j, k in r.keys do inp[k] = row[j] end end
	end
	local cap = 0
	while G.screen == "play" and cap < 9000 do
		R.frame(1 / 15)
		cap += 1
		frames += 1
		if (G.eye - require("@lune/roblox").Vector3.new(G.p.x, G.p.y, G.p.z)).Magnitude < 1.7 then close += 1 end
	end
	check(G.screen == "results" and G.result, r.n, "never finished", G.screen, G.p.why)
	if G.result then
		check(math.abs(G.result.time - math.round(r.time * 100) / 100) < .011 and G.p.deaths == 0, r.n, "time", G.result.time, r.time)
		local p = G.result.points
		check(p and p.coins >= 2 * (20 + 2 * r.n) and p.first, r.n, "the server did not accept or pay an honest finish", G.result.refused)
	end
	for _ = 1, 3 do R.frame(1 / 15) end
	local cam = R.game.Workspace:FindFirstChildOfClass("Camera")
	for _, v in {cam.CFrame:GetComponents()} do check(v == v and math.abs(v) < 1e5, r.n, "camera") end
	G.auto = nil
end
print(string.format("%d levels played in the client: %d frames, up to %d parts, camera close %.1f%%, a roll every %.0f s, %.1f s", #runs, frames, most, close / frames * 100, frames / 15 / math.max(1, G.rolls or 0), os.clock() - t0))
process.exit(if bad > 0 then 1 else 0)
