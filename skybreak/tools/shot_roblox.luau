-- Writes what the client is showing (parts, camera, interface) as JSON, to be drawn by shot_roblox.js for a rough look.
-- lune run tools/shot_roblox.luau <runs.json> <out.json> <width> <height> <device> <level:seconds or level:screen> ...
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local roblox = require("@lune/roblox")
local R = require("./fake_roblox")
local a = process.args
local runs = serde.decode("json", fs.readFile(a[1]))
R.world.view = roblox.Vector2.new(tonumber(a[3]), tonumber(a[4]))
if a[5] ~= "keys" then R.world.device = a[5] end
R.ids = true
R.open("roblox/SKYBREAK.rbxl")
R.game:GetService("ReplicatedStorage").Remotes.Set:FireServer("settings", {all = true})
local G = R.G
G.save.settings.all = true
for n = 1, 34 do if n % 3 > 0 then G.save.best[tostring(n)] = 20 + n G.save.gems[#G.save.gems + 1] = n end end
local function c3(c) return {c.R, c.G, c.B} end
local function ud(u) return {u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset} end
local PROPS = {"Text", "TextSize", "TextTransparency", "BackgroundTransparency", "Visible", "Rotation", "TextWrapped", "GroupTransparency", "Transparency", "Thickness", "Scale", "Enabled"}
local function gui(o)
	local q = {c = o.ClassName, n = o.Name, k = {}}
	for _, p in PROPS do pcall(function() q[p] = o[p] end) end
	for _, p in {"Size", "Position", "CellSize", "CellPadding"} do pcall(function() q[p] = ud(o[p]) end) end
	for _, p in {"TextColor3", "BackgroundColor3", "Color"} do pcall(function() q[p] = c3(o[p]) end) end
	for _, p in {"TextXAlignment", "TextYAlignment", "FillDirection", "HorizontalAlignment", "VerticalAlignment", "AutomaticSize", "ScreenInsets"} do pcall(function() q[p] = o[p].Name end) end
	for _, p in {"PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom", "Padding", "CornerRadius"} do pcall(function() q[p] = o[p].Offset q[p .. "S"] = o[p].Scale end) end
	pcall(function() q.AnchorPoint = {o.AnchorPoint.X, o.AnchorPoint.Y} end)
	pcall(function() q.LayoutOrder = o.LayoutOrder end)
	pcall(function() q.DisplayOrder = o.DisplayOrder end)
	for i, k in o:GetChildren() do q.k[i] = gui(k) end
	return q
end
-- trails, beams and particles exist only in the engine: a rough copy of them, as thin boxes and balls
local V, CF = roblox.Vector3.new, roblox.CFrame.new
local tails, dust = {}, {}
local function at(a)                             -- here a Position set on its own does not reach the CFrame
	local ok, p = pcall(function() return a.Position end)
	return a.Parent.CFrame * (if ok and a.CFrame.Position.Magnitude == 0 then CF(p) else a.CFrame)
end
local function key(s, u) for i = 2, #s do if u <= s[i].Time then local a, b = s[i - 1], s[i] return a.Value, b.Value, (u - a.Time) / math.max(1e-6, b.Time - a.Time) end end return s[#s].Value, s[#s].Value, 0 end
local function num(s, u) local a, b, k = key(s.Keypoints, u) return a + (b - a) * k end
local function colour(s, u) local a, b, k = key(s.Keypoints, u) return a:Lerp(b, k) end
local function air(dt)
	for _, o in R.game.Workspace.Stage:GetDescendants() do
		if o:IsA("Trail") and o.Enabled then
			local t = tails[o] or {}
			tails[o] = t
			table.insert(t, 1, {at(o.Attachment0).Position, at(o.Attachment1).Position, 0})
			for i = #t, 1, -1 do t[i][3] += dt if t[i][3] > o.Lifetime then table.remove(t, i) end end
		elseif o:IsA("ParticleEmitter") and o.Enabled then
			for _ = 1, math.floor(o.Rate * dt + math.random()) do
				local r = function() return math.random() * 2 - 1 end
				table.insert(dust, {o, o.Parent.CFrame.Position + V(r(), r(), r()) * .4, V(r(), r(), r()).Unit * (o.Speed.Min + (o.Speed.Max - o.Speed.Min) * math.random()), 0, o.Lifetime.Min + (o.Lifetime.Max - o.Lifetime.Min) * math.random()})
			end
		end
	end
	for i = #dust, 1, -1 do
		local d = dust[i]
		if not pcall(function() assert(d[1].Parent) end) then table.remove(dust, i) continue end
		d[4] += dt
		d[3] += d[1].Acceleration * dt
		d[2] += d[3] * dt
		if d[4] > d[5] then table.remove(dust, i) end
	end
end
local function strip(parts, a, b, w, c, tr)
	if (a - b).Magnitude < .02 or tr > .97 or w < .02 then return end
	local f = roblox.CFrame.lookAt((a + b) / 2, b)
	table.insert(parts, {"box", {f:GetComponents()}, {w, .04, (a - b).Magnitude}, c3(c), "Neon", tr})
	table.insert(parts, {"box", {f:GetComponents()}, {.04, w, (a - b).Magnitude}, c3(c), "Neon", tr})
end
local function airParts(parts)
	for o, t in tails do
		if pcall(function() assert(o.Parent) end) then
			for i = 2, #t do
				local u = t[i][3] / o.Lifetime
				local a, b = t[i - 1], t[i]
				strip(parts, (a[1] + a[2]) / 2, (b[1] + b[2]) / 2, (b[1] - b[2]).Magnitude * num(o.WidthScale, u), colour(o.Color, u), num(o.Transparency, u))
			end
		end
	end
	for _, d in dust do
		if not pcall(function() assert(d[1].Parent) end) then continue end
		local u, o = d[4] / d[5], d[1]
		local z = num(o.Size, u) * .55
		table.insert(parts, {"ball", {CF(d[2]):GetComponents()}, {z, z, z}, c3(colour(o.Color, u)), "Neon", math.min(1, .25 + .75 * num(o.Transparency, u))})
	end
	for _, o in R.game.Workspace.Stage:GetDescendants() do
		if o:IsA("Beam") and o.Enabled and o.Attachment0 then
			local a, b = at(o.Attachment0), at(o.Attachment1)
			local p = {a.Position, a.Position + a.RightVector * o.CurveSize0, b.Position - b.RightVector * o.CurveSize1, b.Position}
			local last = p[1]
			for i = 1, o.Segments do
				local u = i / o.Segments
				local q = p[1] * (1 - u) ^ 3 + p[2] * 3 * u * (1 - u) ^ 2 + p[3] * 3 * u * u * (1 - u) + p[4] * u ^ 3
				strip(parts, last, q, o.Width0 + (o.Width1 - o.Width0) * u, colour(o.Color, u), num(o.Transparency, u))
				last = q
			end
		end
	end
end
local ShopUi = R.require(R.game:GetService("ReplicatedStorage").Skybreak.ShopUi)
local shots, crowd = {}, nil
for i = 6, #a do
	local n, what = a[i]:match("^(%d+):(.+)$")
	n = tonumber(n)
	local r
	-- 0:<screen>, 0:at_x_y_z_yaw, 0:pad, or 0:tag_<map>_<players>_<vote|run|chase|watch|podium>: the lobby and Parkour Tag
	if n == 0 then
		local RS, SSS = R.game:GetService("ReplicatedStorage"), R.game:GetService("ServerScriptService")
		local Tag, Lobby = R.require(SSS.TagServer), R.require(RS.Skybreak.Lobby)
		crowd = crowd or {}
		for i = #crowd + 1, 5 do crowd[i] = R.join("P" .. i + 1) end
		local function ask(p, ...) R.as = p RS.Remotes.Tag:FireServer(...) R.as = nil end
		local function move(p, x, y, z, yaw, st) R.as = p RS.Remotes.Move:FireServer(x, y, z, yaw, 1, st) R.as = nil end
		local function run(k, f) for i = 1, k do if f then f(i) end R.frame(1 / 60) R.signal("RunService.Heartbeat"):Fire(1 / 60) end end
		R.world.keep = true
		if G.match then ask(R.player, "quit") run(3) end
		if G.mode ~= "lobby" then G:home() end
		G.shop.char = {v = 2, level = 14, xp = 1900, total = 9000, resets = 1, stats = {speed = 4, stamina = 2, agility = 3, movement = 1, skills = 2}}
		G.shop.coins = 2140
		local q = what:split("_")
		if q[1] == "tag" then
			local k, size = tonumber(q[2]), tonumber(q[3])
			local list = {R.player}
			for i = 1, size - 1 do list[i + 1] = crowd[i] ask(crowd[i], "lobby") end
			local m = Tag.begin(list)
			m.options[2] = k m.dirty = true
			run(3)
			for i, p in list do if q[4] ~= "vote" or i > 1 and i < 4 then ask(p, "vote", if i == 3 then 1 else 2) end end
			run(5)
			if q[4] ~= "vote" then
				if q[4] ~= "chase" then m.turns[1], m.turns[2] = crowd[1].FakeUserId, G.me else m.turns[1] = G.me end
				while m.state ~= "play" do run(1) end
				local t = 0
				local function near(i) return function() end end
				run(60 * (tonumber(q[5]) or 2), function(i)
					G.auto = function(inp) inp:clear() inp.wx, inp.wy, inp.held = math.cos(G.yaw), math.sin(G.yaw), true end
					for j = 1, size - 1 do                          -- the others run in front, so they can be seen
						local a = G.yaw + (j - size / 2) * .28
						local d = 4 + j * 1.1
						d = math.min(d, G.w:raycast({G.p.x, G.p.y, G.p.z}, {math.cos(a), math.sin(a), 0}, d, .3))
						local x, y = G.p.x + math.cos(a) * d, G.p.y + math.sin(a) * d
						if i % 4 == 0 then m.p[crowd[j].FakeUserId].hist = {{G.now(), x, y, .9}} move(crowd[j], x, y, 0, G.yaw + .4 * (j - 2), 1) end
					end
				end)
				if q[4] == "watch" then
					m.p[m.tagger].hist = {{G.now(), G.p.x + .8, G.p.y, G.p.z}} m.p[G.me].hist = {{G.now(), G.p.x, G.p.y, G.p.z}}
					ask(crowd[1], "tag", G.me, Tag.now())
					run(90, function(i) for j = 1, size - 1 do local h = m.p[crowd[j].FakeUserId].hist h = h[#h] if i % 4 == 0 then move(crowd[j], h[2] + .1, h[3], h[4] - .9, 0, 1) end end end)
				elseif q[4] == "podium" then
					m.p[G.me].tags, m.rounds[1].tags = 2, {}
					m.rounds[2] = {tagger = G.me, tags = {{crowd[1].FakeUserId, 6.2}, {crowd[2].FakeUserId, 14.8}}, survive = {}, runners = {}}
					m.turns = {} m:close(G.now()) run(200)
				end
			end
		elseif q[1] == "at" then
			G.p.here = {pos = {tonumber(q[2]), tonumber(q[3]), tonumber(q[4])}, yaw = tonumber(q[5]), g = 1}
			G.p:spawn() G.p.here = nil G:look0()
			if q[6] then G.pitch = tonumber(q[6]) end
			run(50)
		elseif q[1] == "pad" then
			for i = 1, 3 do ask(crowd[i], "lobby") move(crowd[i], Lobby.PADS[6].x + i * .8 - 1.5, Lobby.PADS[6].y + .8, 0, 2, 1) end
			run(5) G:press("quick") run(60)
		elseif q[1] == "season" or q[1] == "pass" or q[1] == "tagshop" then      -- 0:season_p20, 0:pass_p50, 0:tagshop_effect_freeze_90 (frames)
			local d = R.profiles.p1.Data
			d.coins, d.season.stars, d.season.pass = 2140, 1240, q[1] == "season" and q[2] ~= "f10"
			G:ask("equip", "")
			local Ex = R.require(RS.Skybreak.Extras)
			G.back = "play"
			if q[1] == "tagshop" then ShopUi.tab, Ex.kind, Ex.pick = "tag", q[2], q[3] G:go("shop") else Ex.reward = q[2] G:go(q[1]) end
			run(tonumber(q[4] or q[3]) or 60, function() air(1 / 60) end)
		elseif q[1] == "alone" then                      -- a bot is offered on a 1v1 pad
			G.p.here = {pos = {Lobby.PADS[1].x, Lobby.PADS[1].y, 0}, yaw = 1.57, g = 1} G.p:spawn() G.p.here = nil run(60 * 17)
		elseif q[1] == "bot" and q[2] then               -- 0:bot_<map>_<seconds>: against a bot
			for i = 1, 5 do crowd[i].Parent = nil end
			local m = Tag.begin({R.player}, "medium") m.options[2] = tonumber(q[2]) m.dirty = true m.turns[1] = m.robot run(3) ask(R.player, "vote", 2)
			while m.state ~= "play" do run(1) end
			for _ = 1, 60 * tonumber(q[3]) do local o = m.bot.pose if o then G.yaw = math.atan2(o[3] - G.p.y, o[2] - G.p.x) end run(1) if m.state ~= "play" then break end end
		else G:go(what) run(40) end
		n = nil
	end
	for _, q in runs do if q.n == n then r = q end end
	if n then
		R.world.keep = true
		G:load(n)
		R.world.keep = false
		G:play(n)
	end
	if n then
	local want, held = what:match("^~(%a+)"), 0          -- ~slide, ~roll, ~bars: the first time that move is in full swing
	local k, idle, secs = 0, 12, if want then 60 else tonumber(what)
	G.auto = function(inp)
		inp:clear()
		if idle > 0 then idle -= 1 return end
		k += 1
		local row = r and r.rec[k]
		if row then for j, key in r.keys do inp[key] = row[j] end end
	end
	for f = 1, math.floor((secs or .1) * 60) do
		-- the bot does not look around, so turn the camera to where it runs
		if G.p:speed() > 3 then G.yaw += ((math.atan2(G.p.vy, G.p.vx) - G.yaw + math.pi) % (2 * math.pi) - math.pi) * .06 end
		R.frame(1 / 60)
		if want then
			local on = if want == "slide" then G.p.sliding elseif want == "roll" then G.style1 and G.style1.roll else G.p.state == want
			held = if on then held + 1 else 0
			if held == 14 then break end
		end
	end
	local tab, fx, runFx, runSecs = what:match("^shop%-(%w+)$"), what:match("^fx%-(%w+)$"), what:match("^run%-(%w+)%-([%d%.]+)$")
	if runFx then                                  -- run-<effect>-<seconds>: in play with an effect on
		G.shop.fxOn = runFx
		if runSecs then R.world.keep = true end
		for _ = 1, math.floor(tonumber(runSecs) * 60) do
			if G.p:speed() > 3 then G.yaw += ((math.atan2(G.p.vy, G.p.vx) - G.yaw + math.pi) % (2 * math.pi) - math.pi) * .06 end
			R.frame(1 / 60) air(1 / 60)
		end
	elseif tab or fx then
		G.back = "menu"
		G.shop.coins = 2140
		ShopUi.tab = tab or "effects" ShopUi.pick = fx or ShopUi.pick
		table.clear(tails) table.clear(dust)
		R.world.keep = true
		if fx then G.show = nil end
		G:go("shop")
		for _ = 1, if fx then 345 else 5 do R.frame(1 / 60) air(1 / 60) end
	elseif what == "finish" then                    -- the results screen, part way or all the way through its count
		R.world.clock += 90
		G.shop.fxOn = "dragon"
		G.p.time, G.p.score, G.p.best_combo, G.p.finished = G.lv.times[2], 900, 6, true
		G.p:ev("finish")
		R.world.keep = true
		for _ = 1, 330 do R.frame(1 / 60) air(1 / 60) end
	elseif not secs then G:go(what) for _ = 1, 30 do R.frame(1 / 60) end end
	end
	R.world.keep = true
	air(1 / 60)
	for _, g in G.view.cps or {} do g.shown = false end
	for _, o in G.view.movers do o.set, o.still = false, nil o.g.shown = false end
	R.frame(1 / 60)
	R.world.keep = false
	local cam = R.game.Workspace:FindFirstChildOfClass("Camera")
	local shot = {name = a[i], w = R.world.view.X, h = R.world.view.Y, cam = {cam.CFrame:GetComponents()}, fov = cam.FieldOfView, parts = {}, gui = {}, state = G.p.state}
	local L = R.game.Lighting
	shot.amb, shot.fog, shot.sky, shot.clock, shot.bright = c3(L.Ambient), c3(L:FindFirstChildOfClass("Atmosphere").Color), c3(L:FindFirstChildOfClass("Atmosphere").Decay), L.ClockTime, L.Brightness
	shot.dens, shot.tint = L:FindFirstChildOfClass("Atmosphere").Density, c3(L:FindFirstChildOfClass("ColorCorrectionEffect").TintColor)
	for _, f in {G.view.folder, R.game.Workspace.Stage, R.game.Workspace:FindFirstChild("Flair")} do
		-- signs: drawn by the renderer as flat boards with their words
		for _, p in f:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < .98 then
				local shape = if p.ClassName == "MeshPart" then "box" elseif p.ClassName == "WedgePart" then "wedge" elseif p:FindFirstChildOfClass("SpecialMesh") then "ball" else ({Ball = "ball", Cylinder = "cyl", Block = "box"})[p.Shape.Name]
				local g = p:FindFirstChildOfClass("SurfaceGui") or p:FindFirstChildOfClass("BillboardGui")
				local l = g and g:FindFirstChildOfClass("Frame") and g:FindFirstChildOfClass("Frame"):FindFirstChildOfClass("TextLabel")
				if l then shot.signs = shot.signs or {} table.insert(shot.signs, {{p.CFrame:GetComponents()}, {p.Size.X, p.Size.Y}, l.Text, c3(l.TextColor3)}) end
				table.insert(shot.parts, {shape, {p.CFrame:GetComponents()}, {p.Size.X, p.Size.Y, p.Size.Z}, c3(p.Color), p.Material.Name, p.Transparency})
			end
		end
	end
	airParts(shot.parts)
	for _, s in R.player.PlayerGui:GetChildren() do if s.Enabled then table.insert(shot.gui, gui(s)) end end
	table.insert(shots, shot)
	G.auto = nil
end
fs.writeFile(a[2], serde.encode("json", shots))
