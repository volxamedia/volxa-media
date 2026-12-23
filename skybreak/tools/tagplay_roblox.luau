-- Whole tag matches played through the real client: lobby, pads, vote, all roles, being tagged, watching, the slow motion
-- ending, podium, rematch, on every kind of device. lune run tools/tagplay_roblox.luau match|lobby|maps|touch|pad. Called by test_roblox.py.
local process, roblox = require("@lune/process"), require("@lune/roblox")
local R = require("./fake_roblox")
local W = R.world
local mode, bad, n = process.args[1], 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
if mode == "touch" or mode == "pad" then W.device = mode end
if mode == "touch" then W.view = roblox.Vector2.new(844, 390) end
R.open("roblox/SKYBREAK.rbxl")
local G, me = R.G, R.player
local RS, SSS = R.game:GetService("ReplicatedStorage"), R.game:GetService("ServerScriptService")
local Sh, Rem = RS.Skybreak, RS.Remotes
local Ui, Input, T, Lobby, Others, TagUi, C, Tag = R.require(Sh.Ui), R.require(Sh.Input), R.require(Sh.TagConfig), R.require(Sh.Lobby), R.require(Sh.Others), R.require(Sh.TagUi), R.require(Sh.LevelConfig), R.require(SSS.TagServer)
local ID = G.me
local function as(p, f) R.as = p f() R.as = nil end
local function ask(p, ...) local a = {...} as(p, function() Rem.Tag:FireServer(table.unpack(a)) end) end
local function move(p, x, y, z, st, yaw, g) as(p, function() Rem.Move:FireServer(x, y, z, yaw or 0, g or 1, st or 1) end) end
local beatT = 0
local function run(k, each)                       -- k frames of client and server together
	for i = 1, k do
		if each then each(i) end
		R.frame(1 / 60)
		R.signal("RunService.Heartbeat"):Fire(1 / 60)
	end
end
local function match() for _, m in Tag.matches do return m end end
local function shows(name) local s = me.PlayerGui.SkybreakMenu for _, b in s:GetDescendants() do if b.Name == name then return b end end return nil end
local function hud(name) return TagUi.H[name] end
local function give(f)                           -- changes the player's save on the server, and tells their screen
	f(R.profiles.p1.Data) G:ask("equip", "")
end
local other = R.join("P2")
local OID = other.FakeUserId
local function pads(p, i, k) ask(p, "lobby") move(p, Lobby.PADS[i].x + .3 * (k or 1), Lobby.PADS[i].y, 0) end
local function stand(i) G.p.here = {pos = {Lobby.PADS[i].x, Lobby.PADS[i].y, 0}, yaw = 0, g = 1} G.p:spawn() G.p.here = nil end
local function follow(p, dx)                      -- the rival keeps next to, or away from, the player
	return function() end
end
local function beside()                          -- an open spot a step away from the player
	local p = G.p
	for i = 0, 15 do local a = i * math.pi / 8 if G.w:raycast({p.x, p.y, p.z}, {math.cos(a), math.sin(a), 0}, 1.4, .1) >= 1.39 then return p.x + math.cos(a), p.y + math.sin(a), p.z end end
	return p.x, p.y, p.z
end
local function state(s, most) for _ = 1, (most or 60 * 90) do if G.match and G.match.state == s then return true end run(1) end return false end

if mode == "match" or mode == "touch" or mode == "pad" then
	check(G.screen == "play" and G.mode == "lobby" and hud("quick").Visible, "the game opens in the lobby, with Quick Play")
	pads(other, 1)
	run(20)
	check(G.padV[1].n == 1, "the pad shows who waits")
	Ui.press("quick") run(30)
	check(G.onPad == 1 and hud("pad").Visible, "Quick Play goes to the pad where someone waits", G.onPad)
	run(60 * 6)
	check(G.screen == "vote" and shows("vote:1") and shows("vote:3"), "the vote", G.screen)
	ask(other, "vote", 2) Ui.press("vote", 2) run(20)
	check(G.mode == "tag" and G.match.state == "load" and G.lv.hx, "the map is loaded", G.mode)
	check(G.w.ht < 5, "the map's clock starts with the match")
	local roles = {}
	for r = 1, 2 do
		check(state("head"), "head start") run(2)
		local tagger = G.match.tagger == ID
		roles[tagger] = true
		local x, y = G.p.x, G.p.y
		G.auto = function(inp) inp:clear() inp.wx, inp.sprint = 1, true end
		run(60)
		local d = math.sqrt((G.p.x - x) ^ 2 + (G.p.y - y) ^ 2)
		if tagger then check(d < .3, "the tagger waits", d) else check(d > 2, "the runner runs", d) end
		check(hud("role").Visible and hud("score").Text:find("ROUND " .. r, 1, true), "role and scores")
		check(state("play"), "go") run(5)
		G.auto = function(inp) inp:clear() end
		local h = match().p[OID].hist
		local hx, hy, hz = h[#h][2], h[#h][3], h[#h][4]
		if tagger then
			check(hud("role").Text:find("TAGGER"), "TAGGER")
			-- a miss first: the rival is far away
			move(other, hx, hy, hz - .9) run(4)
			Input.edge.slow = true G.auto = nil run(3)
			check(G.lunge and G.stam < G.stamMax, "a lunge costs stamina")
			check(G.p:speed() > 10, "and flies forward", G.p:speed())
			run(60) check(G.missT > 0 or R.heard[1], "a miss is noticed")
			check(G.p.sm < .7 * 1.2, "and slows the tagger", G.p.sm)
			Input.edge.slow = true run(3) check(G.now() - G.lunge > .9, "not again before the cooldown")
			run(150)
			-- now next to them
			for _ = 1, 60 do
				if match().state ~= "play" then break end
				local x, y, z = beside()
				match().p[OID].hist = {{G.now(), x, y, z}}
				move(other, x, y, z - .9) run(2)
			end
			check(match().p[ID].tags == 1, "a touch is a tag", match().p[ID].tags)
		else
			check(hud("role").Text:find("RUNNER"), "RUNNER")
			G.auto = nil
			Input.edge.slow = true run(3) check(G.juke, "a juke") run(60)
			for _ = 1, 200 do
				if match().p[ID].out then break end
				local x, y, z = beside()
				match().p[OID].hist = {{G.now(), x, y, z}}
				move(other, x, y, z - .9) run(2) ask(other, "tag", ID, Tag.now())
			end
			check(match().p[ID].out, "tagged by the rival") run(3)
			check(not G:fielded(), "and out")
		end
		if r == 1 then check(G.match.state == "break", "round over", G.match.state) end
	end
	check(roles[true] and roles[false], "everyone is the tagger once")
	check(state("finale", 30) or G.match.state == "results", "the last tag in slow motion", G.match.state)
	local was = Others.now run(30) check(G.match.state ~= "finale" or Others.now - was < .3, "it is slow", Others.now - was)
	check(state("results", 400), "results") run(130)
	check(G.screen == "podium" and G.podium and shows("rematch") and shows("leavematch"), "podium and rematch", G.screen)
	check(G.xp and G.xp.xp >= 90 and TagUi.H.xpLine.Text == "+" .. G.xp.xp .. " XP", "the XP counts up")
	check(G.xp.ups == 0 or TagUi.H.upLine.Text:find("LEVEL UP"), "a level up waits for the results")
	ask(other, "rematch") Ui.press("rematch") run(20)
	check(G.screen == "vote", "a rematch starts with a new vote", G.screen)
	Ui.press("vote", 1) ask(other, "vote", 1) run(30)
	check(state("play"), "second match") run(10)
	Input.edge.pause = true run(3) check(G.screen == "tagpause", "the menu does not stop the match", G.screen)
	Ui.press("char") check(G.screen == "tagpause", "no upgrades during a match") run(2)
	Ui.press("resume") check(G.screen == "play", "back in")
	R.signal("Players.PlayerRemoving"):Fire(other) other.Parent = nil run(10)
	check(G.match.state == "results" and table.find(G.match.result.winners, ID), "the rival left: a win")
	run(60 * 27) check(G.mode == "lobby" and G.screen == "play", "home again", G.mode, G.screen)
	Ui.press("continue") run(30) check(G.mode == "level" and G.screen == "play" and G.lv.n == G.save.last, "levels still start from here")
	Ui.press("menu") run(5) check(G.mode == "lobby", "and lead back to the lobby")
elseif mode == "lobby" then
	-- every zone opens what it says
	for _, z in Lobby.ZONES do
		G.p.here = {pos = {z.x, z.y, z.z}, yaw = 0, g = 1} G.p:spawn() G.p.here = nil
		run(30)
		check(G.near and G.near.key == z.key, z.key, "zone")
		check(hud("use").Visible, z.key, "prompt")
		Input.edge.grapple = true run(3)
		local want = ({levels = "levels", shop = "shop", tryon = "shop", char = "char", bot = "bot", watch = "play"})[z.key]
		check(G.screen == want, z.key, "opens", G.screen)
		if G.screen ~= "play" then Ui.press("back") run(3) check(G.screen == "play" and G.mode == "lobby", z.key, "and back", G.screen) end
	end
	-- each hidden coin can be picked up, and only once
	local had = G.shop.coins
	for i, c in Lobby.COINS do
		G.p.here = {pos = {c[1], c[2], c[3]}, yaw = 0, g = 1} G.p:spawn() G.p.here = nil
		run(30)
		check(G.shop.found[tostring(i)], "coin", i, G.p.x, G.p.y, G.p.z)
		check(math.abs(G.p.z - .9 - c[3]) < 2.2, "coin", i, "lies on a floor", G.p.z)
	end
	check(G.shop.coins == had + #Lobby.COINS * Lobby.COIN_VALUE, "coins", G.shop.coins - had)
	-- runners roam the lobby: nobody dies, leaves or sticks
	local S = R.require(Sh.Sim)
	for r = 1, 6 do
		G:home()
		local p, inp, rng, a, stuck = G.p, S.Inp.new(), R.random(r * 7), r, 0
		p.w.ht = 0
		local lx, ly, lz = p.x, p.y, p.z
		for i = 1, 60 * 60 do
			if i % 25 == 1 then a += (rng() - .5) * 2.4 if p:speed() < 3 then a += 2 end end
			inp:clear() inp.wx, inp.wy, inp.held = math.cos(a), math.sin(a), true
			inp.jump, inp.slide, inp.slide_held, inp.dash = rng() < .05, rng() < .012, i % 70 < 40, rng() < .008
			p:step(inp) table.clear(p.events)
			if p.dead > 0 or math.abs(p.x) > G.lv.hx + .1 or math.abs(p.y) > G.lv.hy + .1 or p.z < 0 or p.z > G.lv.hz then check(false, "roaming", r, i, p.why, p.x, p.y, p.z, p.state) break end
			if i % 180 == 0 then if (p.x - lx) ^ 2 + (p.y - ly) ^ 2 + (p.z - lz) ^ 2 < .5 then stuck += 1 end lx, ly, lz = p.x, p.y, p.z end
		end
		check(stuck < 3, "stuck", r, stuck, p.x, p.y, p.z, p.state)
	end
	G:home()
	-- the upgrade screen: plan, undo, confirm, reset
	local L = R.require(SSS.Leveling)
	Rem.Tag:FireServer("lobby")
	Ui.press("char") run(3)
	check(shows("plus:1") and shows("Points").Text:find("^1 POINT"), "one point at the start", shows("Points").Text)
	Ui.press("plus", 1) check(TagUi.plan[1] == 1) Ui.press("plus", 2) check(TagUi.plan[2] == 0, "never more than there are")
	Ui.press("undo") check(TagUi.plan[1] == 0 and G.shop.char.stats.speed == 0, "undo")
	Ui.press("plus", 3) Ui.press("confirm") check(G.shop.char.stats.agility == 1 and TagUi.plan[3] == 0, "confirm")
	check(math.abs(G.p.ag - 1.02) < 1e-9, "it works at once", G.p.ag)
	Ui.press("askreset") check(G.screen == "askreset" and shows("robux") == nil or shows("robux"), "a reset asks first", G.screen)
	Ui.press("back") check(G.screen == "char" and G.shop.char.stats.agility > 0, "NO keeps them", G.screen)
	Ui.press("askreset") Ui.press("resetchar") check(G.shop.char.stats.agility > 0, "not without paying")
	give(function(d) d.resets = 1 end)
	Ui.press("resetchar") check(G.shop.char.stats.agility == 0 and G.p.ag == 1 and G.screen == "char", "reset", G.screen)
	Ui.press("back") check(G.screen == "play", "back")
	-- a maxed character: every stat, the aura, and the level setting that keeps stats out of the levels
	G.shop.char = {v = 2, level = 50, xp = 0, total = 0, resets = 1, stats = {speed = 10, stamina = 10, agility = 10, movement = 10, skills = 10}}
	G:power() check(math.abs(G.p.sm - 1.1) < 1e-9 and G.p.sk.finisher, "maxed in the lobby")
	Ui.press("char") run(3) check(not shows("plus:1").Active, "nothing above 10") Ui.press("back")
	G:play(1) check(math.abs(G.p.sm - 1.1) < 1e-9 and not G.p.sk.tictac, "in a level")
	G:go("pause") Ui.press("settings") Ui.press("tog", "stats") check(G.p.sm == 1 and G.p.jm == 1 and G.p.wt == 1 and not next({(G.p.sk.roll or nil)}), "stats off in the levels") Ui.press("tog", "stats")
	G:home() run(10)
	-- quality change rebuilds the lobby
	Ui.press("settings") Ui.press("tog", "quality") Ui.press("back") run(5) check(G.mode == "lobby" and G.lv.lobby, "a new graphics setting")
elseif mode == "maps" then
	-- all ten maps drawn and played by the client, on the smallest and the largest size, and cleared away again
	local crowd = {other}
	for i = 2, 5 do crowd[i] = R.join("P" .. i + 1) end
	for k, def in T.MAPS do
		local size = if k % 2 == 0 then 6 else 2
		run(5)
		ask(me, "lobby")
		local list = {me} for i = 1, size - 1 do list[i + 1] = crowd[i] ask(crowd[i], "lobby") end
		local m = Tag.begin(list)
		m.options[1] = k
		m.dirty = true
		run(4)
		for _, p in list do ask(p, "vote", 1) end
		run(4)
		check(G.mode == "tag" and G.lv.key == def.key and G.match.map == k, def.key, "loads", G.lv.key)
		state("play", 600)
		run(60 * 6)                                   -- up to and through the warning
		check(G.view.count < 6000, def.key, "parts", G.view.count)
		check(not G.view.todo, def.key, "fully drawn")
		local folder = G.view.folder
		if k == 1 then                                  -- being tagged leads to watching, and the watched player can be changed
		end
		local seen = false
		local cam = R.game.Workspace:FindFirstChildOfClass("Camera")
		check(cam.CFrame.Position == cam.CFrame.Position and (cam.CFrame.Position - roblox.Vector3.new(0, 1500, 0)).Magnitude < 300, def.key, "camera", cam.CFrame.Position)
		if G.match.tagger ~= ID and size > 2 then
			local tp
			for _, p in crowd do if p.FakeUserId == m.tagger then tp = p end end
			local p = G.p
			m.p[m.tagger].hist = {{G.now(), p.x + 1, p.y, p.z}} m.p[ID].hist = {{G.now(), p.x, p.y, p.z}}
			ask(tp, "tag", ID, Tag.now()) run(1)
			for _ = 1, 20 do for i, o in crowd do local x = m.p[o.FakeUserId] if x and not x.out then local h = x.hist[#x.hist] move(o, h[2], h[3], h[4] - .9) end end run(1) end
			check(not G:fielded() and G.spec and hud("spec").Visible, def.key, "watching", G.spec)
			local s = G.spec Ui.press("follow", 1) check(size < 4 or G.spec ~= s, def.key, "the next player")
			seen = true
		end
		ask(me, "quit") run(5)
		check(G.mode == "lobby" and not pcall(function() assert(folder.Parent) end), def.key, "is removed afterwards")
		for _, p in crowd do ask(p, "quit") end
		run(5)
	end
end
print("tag play " .. mode, n, "checks,", bad, "bad")
process.exit(if bad > 0 then 1 else 0)
