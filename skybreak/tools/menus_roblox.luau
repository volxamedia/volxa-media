-- Menus, keyboard, touch, gamepad and saving, in the real scripts from SKYBREAK.rbxl. Called by test_roblox.py.
local fs, process, roblox, serde = require("@lune/fs"), require("@lune/process"), require("@lune/roblox"), require("@lune/serde")
local R = require("./fake_roblox")
local W, Enum, V2, V3 = R.world, roblox.Enum, roblox.Vector2, roblox.Vector3
local bad, n = 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
local FILE = "roblox/SKYBREAK.rbxl"
local mode = process.args[1]
local function frames(k) for _ = 1, k do R.frame(1 / 60) end end
local function buttons()
	local o = {}
	for _, b in R.player.PlayerGui.SkybreakMenu:GetDescendants() do if b:IsA("TextButton") then o[b.Name] = b end end
	return o
end

if mode == "menus" then
	R.open(FILE)
	local G = R.G
	frames(5)
	local seen = 0
	for _, view in {V2.new(1280, 720), V2.new(390, 844), V2.new(844, 390)} do
		W.view = view
		R.signal("Camera:ViewportSize"):Fire()
		for _, d in {"keys", "touch", "pad"} do
			R.require(R.game.ReplicatedStorage.Skybreak.Input).use(d)
			for _, path in {{}, {"levels"}, {"settings"}, {"custom"}, {"controls"}, {"shop"}, {"shop", "tab:forever"}, {"shop", "tab:effects"}, {"shop", "tab:tag"}, {"season"}, {"season", "pass"}} do
				G:go("menu")
				for _, p in path do R.click(buttons()[p]) end
				local shown = G.screen
				local names = {}
				for name in buttons() do names[#names + 1] = name end
				for _, name in names do                    -- press everything on the page
					local b = buttons()[name]
					if b and b.Active and name ~= "continue" and name ~= "quick" and not name:find("^level:") then
						R.click(b)
						seen += 1
						frames(1)
						G:go("menu")
						for _, p in path do R.click(buttons()[p]) end
						check(G.screen == shown, "menu path", shown, name)
					end
				end
			end
		end
	end
	check(buttons()["level:2"] == nil, "menu open")
	G.page = 1
	G.save.settings.all = false
	G:go("levels")
	check(buttons()["level:1"].Active and not buttons()["level:2"].Active, "locked levels stay locked")
	R.click(buttons()["level:1"])
	check(G.screen == "play", "level starts")
	R.key("P", true) R.key("P", false)
	frames(2)
	check(G.screen == "pause", "pause key")
	local t = G.p.time
	frames(20)
	check(G.p.time == t, "clock stops while paused")
	R.key("P", true) R.key("P", false)
	check(G.screen == "play", "pause key resumes")
	W.menu = true
	R.signal("GuiService.MenuOpened"):Fire()
	check(G.screen == "pause", "Roblox menu pauses")
	W.menu = false
	print(n .. " menu checks, " .. seen .. " buttons pressed")
	-- the player's avatar runs; NOVA stands in when it is switched off
	local body
	for _, d in R.game.Workspace:GetDescendants() do if d.Name == "UpperTorso" then body = d end end
	check(body, "avatar arrived")
	local cam = R.game.Workspace:FindFirstChildOfClass("Camera")
	local function near()
		W.keep = true frames(2) W.keep = false
		return (body.CFrame.Position - cam.CFrame.Position).Magnitude < 60
	end
	G:play(1) frames(20)
	local Ui = R.require(R.game:GetService("ReplicatedStorage").Skybreak.Ui)
	if not G.save.settings.avatar then Ui.press("tog", "avatar") end      -- every button was pressed above
	check(near(), "avatar is on the course")
	W.keep = true
	Ui.press("tog", "avatar")
	check(G.save.settings.avatar == false and not near(), "avatar put away")
	Ui.press("tog", "avatar")
	check(near(), "avatar back")
elseif mode == "input" then
	R.noAvatar = true                               -- this part runs as if the avatar never came
	R.open(FILE)
	local G = R.G
	local I = R.require(R.game.ReplicatedStorage.Skybreak.Input)
	G.save.settings.all = true
	local function fresh(l) G:play(l) frames(20) end
	-- keyboard and mouse
	fresh(1)
	R.key("W", true) R.key("LeftShift", true)
	frames(60)
	check(G.p:speed() > 9, "sprint", G.p:speed())
	R.key("Space", true) frames(3) R.key("Space", false)
	check(G.p.state == "air", "jump")
	local y = G.yaw
	W.delta = V2.new(100, 0)
	frames(1)
	check(math.abs(G.yaw - (y - .24)) < .01, "mouse look right turns right", G.yaw - y)
	R.key("Three", true) frames(2)
	check(G.p.trick == 3, "trick key") R.key("Three", false)
	R.key("W", false) R.key("LeftShift", false)
	G.p.deaths = 0
	R.key("R", true) frames(1) R.key("R", false)
	check(G.p:speed() < .1, "restart key")
	-- gamepad
	fresh(1)
	local function stick(k, x, z) R.signal("UserInputService.InputChanged"):Fire({KeyCode = Enum.KeyCode[k], UserInputType = Enum.UserInputType.Gamepad1, Position = V3.new(x, z, 0)}, false) end
	stick("Thumbstick1", 0, 1)
	frames(60)
	check(I.device == "pad" and G.p:speed() > 9, "stick sprints", G.p:speed())
	R.key("ButtonA", true, "Gamepad1") frames(3) R.key("ButtonA", false, "Gamepad1")
	check(G.p.state == "air", "A jumps")
	y = G.yaw
	stick("Thumbstick2", 1, 0) frames(10) stick("Thumbstick2", 0, 0)
	check(G.yaw < y - .1, "right stick looks")
	R.key("ButtonSelect", true, "Gamepad1") R.key("ButtonSelect", false, "Gamepad1") frames(1)
	check(G.screen == "pause", "view button pauses")
	local sel = R.game.GuiService.FakeSelectedObject
	check(sel and sel.Name == "resume", "pause menu is selected", sel)
	R.key("ButtonB", true, "Gamepad1") R.key("ButtonB", false, "Gamepad1")
	check(G.screen == "play", "B resumes")
	stick("Thumbstick1", 0, 0)
	-- touch
	for _, view in {V2.new(844, 390), V2.new(390, 844), V2.new(1024, 768)} do
		W.view = view
		R.signal("Camera:ViewportSize"):Fire()
		fresh(91)
		local function touch(x, z)
			local t = {UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.World0, Position = V3.new(x, z, 0)}
			R.signal("UserInputService.InputBegan"):Fire(t, false)
			return t, function(a, b) t.Position = V3.new(a, b, 0) R.signal("UserInputService.InputChanged"):Fire(t, false) end, function() R.signal("UserInputService.InputEnded"):Fire(t, false) end
		end
		local _, move, lift = touch(view.X * .2, view.Y * .7)
		frames(1)
		move(view.X * .2, view.Y * .7 - 60)
		frames(50)
		check(I.device == "touch" and G.p:speed() > 9, "thumb stick sprints", G.p:speed())
		local K = I.keys()
		local boxes = {}
		for a, f in K do
			local p, s = f.FakeAbsolutePosition, f.FakeAbsoluteSize
			check(f.Visible and p.X >= 0 and p.Y >= 0 and p.X + s.X <= view.X and p.Y + s.Y <= view.Y, "button on screen", a, view, p)
			for b, q in boxes do check((q[1] - (p + s / 2)).Magnitude > (q[2] + s.X) / 2 * .97, "buttons overlap", a, b, view) end
			boxes[a] = {p + s / 2, s.X}
		end
		local function tap(a, k)
			local f = K[a]
			local c = f.FakeAbsolutePosition + f.FakeAbsoluteSize / 2
			local _, _, up = touch(c.X, c.Y)
			frames(k or 2)
			up()
		end
		tap("jump")
		frames(4)
		check(G.p.state == "air", "touch jump", G.p.state)
		tap("trick")
		check(G.p.trick > 0, "touch trick", G.p.state, G.p.trick, G.p.vu)
		lift()
		check(I.stick.Magnitude == 0, "stick lets go")
		tap("slow")
		check(G.p.slow_t > 0, "touch slow")
		y = G.yaw
		local _, drag, done = touch(view.X * .55, view.Y * .3)
		drag(view.X * .55 + 60, view.Y * .3)
		frames(1)
		done()
		check(G.yaw < y - .05, "drag looks")
		tap("pause")
		check(G.screen == "pause", "touch pause")
	end
	check(W.emitted > 0 and W.played.jump, "effects and sounds")
	print(n .. " input checks")
elseif mode == "save" then
	R.open(FILE)
	local G = R.G
	local remotes = R.game.ReplicatedStorage.Remotes
	local KEY = "SkybreakProfiles1p1"
	local function saved()                         -- the player leaves, and comes back
		R.signal("Players.PlayerRemoving"):Fire(R.player)
		local d = serde.decode("json", R.db.SkybreakProfiles1p1)[1].Data
		R.signal("Players.PlayerAdded"):Fire(R.player)
		return d
	end
	-- a run that starts, lasts as long as the clock says and is handed in
	local function finish(l, t, gem, style, ghost, wait)
		remotes.Run:FireServer("start", l)
		W.clock += wait or 60
		remotes.Finish:FireServer(l, t, gem, style, ghost, if type(style) == "number" and style > 0 then 3 else 0, 0)
	end
	W.clock += 60
	finish(1, 2, false, 0, nil)                    -- impossibly quick
	finish(5, 60, true, 0, nil)                    -- not unlocked
	finish(1, "x", true, 0, nil)
	finish(1, 0 / 0, true, 0, nil)
	do
		local d = saved()
		check(d.unlocked == 1 and next(d.best) == nil and next(d.done) == nil and #d.gems == 0 and d.coins == 0, "nonsense is not stored")
	end
	finish(1, 50, true, 120, '[[1,2,3,4,1]]')
	finish(2, 50, false, 0, nil, 0)                -- finished 0 s after the last one
	local d = saved()
	check(d.unlocked == 2 and d.best["1"] == 50 and d.gems[1] == 1 and #d.gems == 1 and d.best["2"] == nil, "a real finish is stored")
	W.clock += 60
	finish(1, 55, true, 60, nil)
	remotes.Set:FireServer("settings", {mouse = 2, shake = 99, junk = 5, invert = true})
	remotes.Set:FireServer("jacket", 8)
	d = saved()
	check(d.best["1"] == 50 and #d.gems == 1 and d.score["1"] == 120, "a slower run keeps the best")
	check(d.settings.mouse == 2 and d.settings.shake == 1 and d.settings.junk == nil and d.settings.invert == true, "settings are checked")
	check(d.jacket == 1, "locked colours stay locked")
	check(R.player.leaderstats.Level.Value == R.game:GetService("Players"):GetPlayers()[1]:GetAttribute("Char") and R.player.leaderstats.Shards.Value == 1, "leaderboard")
	W.clock += 5
	check(remotes.Ghost:InvokeServer(1) == '[[1,2,3,4,1]]', "ghost comes back")
	-- next visit, first with the store down: play goes on and the old save must survive
	R.signal("Players.PlayerRemoving"):Fire(R.player)
	local before = serde.encode("json", serde.decode("json", R.db[KEY])[1].Data)
	R.dbFail = true
	R.signal("Players.PlayerAdded"):Fire(R.player)
	local v = serde.decode("json", remotes.Load:InvokeServer())
	check(v.safe == false and v.shop.why == "loading", "player is told that the save is still loading", v.shop.why)
	W.clock += 100
	finish(1, 70, false, 0, nil)
	check(serde.decode("json", R.db[KEY])[1].Data.unlocked == 2 and #before == #serde.encode("json", serde.decode("json", R.db[KEY])[1].Data), "a failed load never overwrites the save")
	R.dbFail = false R.turn()
	local late
	for i = #R.heard, 1, -1 do if R.heard[i][3] == "reload" then late = serde.decode("json", R.heard[i][5]) break end end
	check(late and late.unlocked == 2 and G.safe and G.save.unlocked == 2 and G.save.settings.mouse == 2 and G.shop.why == nil, "it loads by itself as soon as it can, in the same visit")
	R.signal("Players.PlayerRemoving"):Fire(R.player)
	R.signal("Players.PlayerAdded"):Fire(R.player)
	local q = serde.decode("json", remotes.Load:InvokeServer())
	check(q.safe and q.d.unlocked == 2 and q.d.settings.mouse == 2, "save loads on the next visit")
	R.close()                                     -- the server shuts down
	check(serde.decode("json", R.db[KEY])[1].Data.unlocked == 2, "stored when the server closes")
	print(n .. " save checks")
end
process.exit(if bad > 0 then 1 else 0)
