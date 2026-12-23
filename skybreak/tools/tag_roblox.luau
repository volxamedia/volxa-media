-- Parkour Tag and character levels in the real server scripts from SKYBREAK.rbxl.
-- lune run tools/tag_roblox.luau rules|lobbies|levels|saves. Called by test_roblox.py.
local process, roblox, serde = require("@lune/process"), require("@lune/roblox"), require("@lune/serde")
local R = require("./fake_roblox")
local W = R.world
local mode, bad, n = process.args[1], 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
local FILE = "roblox/SKYBREAK.rbxl"
R.open(FILE, {serverOnly = true})
local RS, SSS = R.game:GetService("ReplicatedStorage"), R.game:GetService("ServerScriptService")
local Sh, Rem = RS.Skybreak, RS.Remotes
local T, C, Lobby, Arena = R.require(Sh.TagConfig), R.require(Sh.LevelConfig), R.require(Sh.Lobby), R.require(Sh.Arena)
local Match, Leveling, Tag = R.require(SSS.TagMatch), R.require(SSS.Leveling), R.require(SSS.TagServer)
local function beat(k, dt) for _ = 1, k do W.clock += dt or .05 R.signal("RunService.Heartbeat"):Fire(dt or .05) end end
local function doc(id) return serde.decode("json", R.db["SkybreakProfiles1p" .. id])[1].Data end
local function as(p, f, ...) R.as = p local r = f(...) R.as = nil return r end
local function ask(p, ...) as(p, function(...) Rem.Tag:FireServer(...) end, ...) end
local function move(p, x, y, z, st) as(p, function() Rem.Move:FireServer(x, y, z, 0, 1, st or 1) end) end
local function shop(p, ...) return as(p, function(...) return Rem.Shop:InvokeServer(...) end, ...) end
local function heard(p, what, from) for i = #R.heard, 1, -1 do local q = R.heard[i] if q[2] == p and q[3] == what then return q end end return nil end

if mode == "rules" then
	local rng = R.random(7)
	local dice = function(k) return math.floor(rng() * k) + 1 end
	local flat = {start = {pos = {0, 0, 0}, yaw = 0}, spawns = {}, inside = function() return true end, free = function() return true end}
	for i = 1, 5 do flat.spawns[i] = {pos = {20 + i * 3, 0, 0}, yaw = 0} end
	local function new(k, sight) local ids = {} for i = 1, k do ids[i] = i end return Match.new(1, ids, 0, dice, function() return sight or flat end) end
	local function go(m, t, to) while m.state ~= to and t < 5000 do t += .05 m:step(t) end return t end
	-- puts the tagger next to a runner and tags
	local function hit(m, id, t)
		local h = m.p[id].hist[#m.p[id].hist]
		m.p[m.tagger].hist = {{t, h[2], h[3], h[4]}}
		return m:tag(m.tagger, id, t, t)
	end
	for size = 2, 6 do
		local m = new(size)
		check(#m.options == 3 and m.options[1] ~= m.options[2] and m.options[2] ~= m.options[3] and m.options[1] ~= m.options[3], size, "three different maps")
		for i = 1, size do m:vote(i, 2) end
		check(not m:vote(1, 4) and not m:vote(99, 1), "votes are checked")
		m:step(.05)
		check(m.state == "load" and m.map == m.options[2], size, "the vote decides, and ends early when all have voted")
		local seen, t = {}, .05
		for r = 1, size do
			t = go(m, t, "head")
			local t1 = t
			check(m.round == r and not seen[m.tagger] and #m:runners() == size - 1, size, "round", r, "one tagger, a new one, everyone else runs")
			seen[m.tagger] = true
			check(not m:move(m.tagger, 1, 0, 1, t) and select(1, m:tag(m.tagger, m:runners()[1], t, t)) == false, "the tagger waits for the head start")
			t = go(m, t, "play")
			check(math.abs(t - t1 - T.HEAD) < .11, "3 s head start", t - t1)
			local t2 = t
			if r % 2 == 1 then
				t = go(m, t + .01, if r == size then "results" else "break")
				check(math.abs(t - t2 - T.SECONDS[size]) < .15, size, "round length", t - t2)
			else
				for _, id in m:runners() do t += 1 check(hit(m, id, t), "tag") check(not hit(m, id, t), "only once") end
				check(m.state == (if r == size then "finale" else "break"), "all tagged: the round is over", m.state)
				if r == size then check(m.final ~= nil, "the last tag of the match is shown in slow motion") end
			end
		end
		t = go(m, t, "results")
		check(#m.result.places == size and #m.result.winners >= 1 and m.result.mvp, size, "a result")
		for i = 2, size do check(Match.before(m:totals()[m.result.places[i - 1].id], m:totals()[m.result.places[i].id]) >= 0, "in order") end
		for i = 1, size do check(m:rematch(i), "rematch") end
		m:step(t + .05)
		check(m.state == "done" and #m:rematchers() == size, size, "all want a rematch: it starts at once")
	end
	-- ties, straight from made-up rounds
	local function made(rounds, gone)
		local m = new(3) m.round = 3 m.state = "play" m.rounds = rounds
		for _, i in gone or {} do m.p[i].gone = true end
		m:finish(100)
		return m.result
	end
	local function rd(tagger, tags, survive, void) return {tagger = tagger, tags = tags, survive = survive, void = void, runners = {}} end
	local r = made({rd(1, {{2, 3}, {3, 9}}, {[2] = 3, [3] = 9}), rd(2, {{1, 5}}, {[1] = 5, [3] = 35}), rd(3, {{1, 2}, {2, 8}}, {[1] = 2, [2] = 8})})
	check(r.places[1].id == 3 and r.places[2].id == 1 and r.places[3].id == 2, "2 tags each: the faster last tag wins")
	r = made({rd(1, {{2, 8}}, {[2] = 8, [3] = 35}), rd(2, {{1, 8}}, {[1] = 8, [3] = 35}), rd(3, {{2, 8}}, {[1] = 35, [2] = 8})})
	check(r.places[1].id == 3 and r.places[2].id == 1, "same tags, same time: longest survival wins")
	r = made({rd(1, {{2, 8}}, {[2] = 8, [3] = 35}), rd(2, {{3, 8}}, {[1] = 35, [3] = 8}), rd(3, {{1, 8}}, {[1] = 8, [2] = 35})})
	check(#r.winners == 3 and r.places[3].place == 1, "level on everything: the win is shared")
	-- leaving
	r = made({rd(1, {{2, 3}, {3, 4}}, {[2] = 3, [3] = 4}), rd(2, {{1, 5}}, {[1] = 5, [3] = 35}), rd(3, {}, {[1] = 35, [2] = 35})}, {3})
	check(r.places[1].id == 1 and r.places[1].tags == 1 and r.places[2].tags == 1 and #r.places == 2, "tags on someone who left count for nobody")
	do
		local m = new(4)
		for i = 1, 4 do m:vote(i, 1) end
		local t = go(m, 0, "play")
		local run = m:runners()
		hit(m, run[1], t + 1)
		m:leave(run[2], t + 2)
		check(m.p[m.tagger].tags == 1 and m.state == "play" and #m:runners() == 1, "a runner leaving is no tag, the round goes on")
		local was = m.tagger
		hit(m, run[3], t + 3)
		check(m.state == "break" and m.p[was].tags == 2, "the rest tagged: over")
		t = go(m, t + 3, "play")
		local tg = m.tagger
		check(tg ~= run[2], "the turn of someone who left is skipped")
		m:leave(tg, t + 1)
		check(m.rounds[2].void and m.state == "break", "the tagger leaves: the round counts for nobody")
		t = go(m, t + 1, "play")
		check(#m:here() == 2 and #m:runners() == 1, "two left, on we go")
		m:leave(m:runners()[1], t + 1)
		check(m.state == "results" and #m.result.winners == 1 and m.result.winners[1] == m:here()[1], "one left: they win")
	end
	do local m = new(2) m:leave(1, 1) check(m.state == "done" and m.cancelled, "left before it began: no match, no win") end
	do                                             -- the turns still to come are only of people who are here
		local m = new(5) for i = 1, 5 do m:vote(i, 1) end
		local t = go(m, 0, "play") m:leave(m.turns[1], t) m:leave(m.turns[2], t)
		local k = 0
		while m.state ~= "results" and t < 900 do local r0 = m.round t = go(m, t, "play") if m.round ~= r0 or k == 0 then k += 1 end while m.state == "play" or m.state == "finale" do t += .05 m:step(t) end end
		check(m.state == "results" and m.round == 3, "5 players, 2 leave: 3 rounds", m.round)
	end
	-- the tag check: distance, lag, lunges, jukes, walls, nonsense
	do
		local wall = false
		local s = table.clone(flat) s.free = function() return not wall end
		local m = new(2, s) m:vote(1, 1) m:vote(2, 1)
		local t = go(m, 0, "play")
		local a, b = m.tagger, m:runners()[1]
		local function put(id, ...) m.p[id].hist = {...} end
		local function try(d, seen) put(a, {t, 0, 0, 1}) put(b, {t - .3, d, 0, 1}, {t, d, 0, 1}) m.p[b].out = false m.state = "play" m.rounds[1].tags = {} return m:tag(a, b, seen or t, t) end
		check(try(1.6), "in reach") check(not try(3), "out of reach")
		check(m:lunge(a, t) and not m:lunge(a, t + 1) and not m:lunge(b, t), "a lunge has a cooldown and is for the tagger")
		check(try(3), "a lunge reaches further")
		m.p[a].lungeAt = nil m.p[b].out = false m.state = "play"
		check(m:juke(b, t) and not m:juke(b, t + 1) and not m:juke(a, t), "a juke has a cooldown and is for runners")
		check(not try(1.6), "a juke dodges a touch") m.p[b].jukeAt = nil
		wall = true check(select(2, try(1)) == "wall", "never through a wall") wall = false
		put(a, {t, 0, 0, 1}) put(b, {t - .3, 1, 0, 1}, {t, 9, 0, 1}) m.p[b].out = false m.state = "play"
		check(m:tag(a, b, t - .3, t), "lag is made up for: they were there a moment ago")
		put(b, {t - 3, 1, 0, 1}, {t - 2, 9, 0, 1}, {t, 9, 0, 1}) m.p[b].out = false m.state = "play"
		check(not m:tag(a, b, t - 3, t), "but not for long ago")
		for _, q in {0 / 0, "x", {}} do check(not m:tag(a, b, q, t), "nonsense times") end
		check(not m:tag(b, a, t, t) and not m:tag(a, a, t, t) and not m:tag(a, 77, t, t), "only the tagger, only runners")
		put(a, {t, 0, 0, 1})
		check(not m:move(a, 30, 0, 1, t + .05) and m:move(a, 1.4, 0, 1, t + .05), "no teleporting")
		-- a close escape and a missed lunge
		m.p[b].out = false m.state = "play" m.ends = t + 50 m.p[b].hist = {{t, 2, 0, 1}} m.p[a].hist = {{t, 0, 0, 1}} m:step(t)
		m.p[b].hist = {{t, 9, 0, 1}} m:step(t + .1)
		check(m.p[b].escapes == 1, "a close escape")
		m.p[a].lungeAt = nil m:lunge(a, t + 1) m:step(t + 1.1) check(not m.miss, "not yet") m:step(t + 2) check(m.miss == a, "a missed lunge is noticed")
	end
	-- real maps block real tags
	local k = 0
	for _, q in T.MAPS do
		local s = Tag.sight(q.key, 4)
		check(not s.inside(999, 0, 1) and s.inside(0, 0, 1), q.key, "bounds")
		for _, b in s.world.boxes do
			if (b.kind == "wall" or b.kind == "solid") and not b.motion and not b.edge and not b.floor and not b.roof and b.hz > 1.6 and b.z - b.hz < .1 and b.hx > 1.5 then
				local d = b.hy + .5
				local p, o = {b.x - b.s * d, b.y + b.c * d, 1}, {b.x + b.s * d, b.y - b.c * d, 1}
				check(not s.free(p, o, 1), q.key, "no tag through", b.role, b.x, b.y)
				k += 1
			end
		end
		check(s.free({s.start.pos[1], s.start.pos[2], .9}, {s.start.pos[1] + .9, s.start.pos[2], .9}, 1), q.key, "open lanes are open")
	end
	check(k > 40, "walls tried", k)
elseif mode == "lobbies" then
	-- 40 players on one server: every pad full at once, ten matches side by side
	local crowd = {R.player}
	for i = 2, 40 do crowd[i] = R.join("P" .. i) end
	for _, p in crowd do ask(p, "lobby") end
	local k = 1
	local where = {}
	for i, pad in Lobby.PADS do
		for j = 1, pad.size do where[crowd[k]] = {pad.x + .3 * j, pad.y, 0} k += 1 end
	end
	check(k == 41, "ten pads hold exactly 40", k)
	-- one short on a six: nothing starts, after 20 s they are asked
	local late = crowd[40]
	for p, w in where do if p ~= late then move(p, table.unpack(w)) end end
	beat(2)
	local v = Tag.padView()
	check(v[10].n == 5 and v[10].go == nil and v[1].go ~= nil, "a full pad counts down, one that is short waits")
	beat(98)
	check(Tag.count == 0, "5 s countdown")
	beat(8)
	check(Tag.count == 9, "nine matches began together", Tag.count)
	beat(290)
	check(not Tag.padView()[10].offer, "no offer before 20 s")
	beat(20)
	check(Tag.padView()[10].offer, "after 20 s: start with fewer?")
	ask(crowd[35], "start") ask(crowd[36], "start") beat(80)
	check(Tag.count == 9, "two of five is not enough")
	ask(crowd[37], "start") beat(70)
	check(Tag.count == 10, "most say yes: it starts", Tag.count)
	local small
	for _, m in Tag.matches do if m.id == 10 then small = m end end
	check(small and small.size == 5, "with the rules for 5")
	local on = 0
	for _ in Tag.matches do on += 1 end
	check(on == 10, "ten at once", on)
	-- the late one is free to join something else; quick play finds a pad
	ask(late, "lobby") ask(late, "quick") local q = heard(late, "goto") check(q and q[4] >= 1 and q[4] <= 10, "quick play")
	R.hearMax = 1e6
	-- play them all out: taggers chase straight at runners, some people leave
	local rng, byId = R.random(3), {}
	for _, p in crowd do byId[p.FakeUserId] = p end
	local tags, results, left, seenMaps = 0, 0, 0, {}
	local start = os.clock()
	local coins = shop(crowd[1], "equip", "").view.coins
	for i = 1, 20 * 460 do
		for _, m in Tag.matches do
			if m.map then seenMaps[m.map] = true end
			if m.state == "play" and i % 10 == 0 then
				local a = m.p[m.tagger]
				local run = m:runners()
				local b = run[1] and m.p[run[1]]
				if b then
					local h, o = a.hist[#a.hist], b.hist[#b.hist]
					local dx, dy = o[2] - h[2], o[3] - h[3]
					local d = math.sqrt(dx * dx + dy * dy)
					local s = math.min(d, 6)
					if d > .01 then move(byId[m.tagger], h[2] + dx / d * s, h[3] + dy / d * s, h[4] - .9) end
					if d < 1.6 then local c = a.tags ask(byId[m.tagger], "tag", run[1], Tag.now()) tags += a.tags - c end
				end
				if rng() < .003 and left < 5 then left += 1 local id = m:here()[1] R.signal("Players.PlayerRemoving"):Fire(byId[id]) byId[id].Parent = nil end
			end
		end
		beat(1)
		local any = false
		for _, m in Tag.matches do any = true if m.state == "results" and not m.counted then m.counted = true results += 1 end end
		if not any then break end
	end
	check(tags > 20, "tags landed", tags)
	check(results == 10 and next(Tag.matches) == nil, "all ten finished and were cleared away", results)
	check(left > 0, "some left on the way", left)
	local xp = 0
	for _, p in crowd do if p.Parent and p ~= late then local w = shop(p, "equip", "") xp += w.view.char.total check(w.view.char.total >= 50, "everyone who stayed was paid", p.Name, w.view.char.total) end end
	print("tags", tags, "left", left, "server seconds per game second", string.format("%.4f", (os.clock() - start) / 460))
	-- home again, and boosts are off limits during a match
	local a, b = crowd[1], crowd[2]
	for _, p in {a, b} do check(heard(p, "home") or not p.Parent, "sent home") end
	ask(late, "lobby")
	local mates = {}
	for _, p in crowd do if p.Parent and p ~= late and #mates < 1 then mates[1] = p end end
	ask(mates[1], "lobby")
	move(late, Lobby.PADS[1].x, Lobby.PADS[1].y, 0) move(mates[1], Lobby.PADS[1].x, Lobby.PADS[1].y + .5, 0)
	beat(110)
	check(next(Tag.matches) ~= nil, "a new match on the same pad")
	for _, act in {{"robux", "product:speed"}, {"upgrade", "1,0,0,0,0"}, {"reset", ""}, {"skip", ""}, {"shield", ""}, {"flag", ""}} do check(not shop(late, act[1], act[2]).ok, act[1], "is off during a match") end
	as(late, function() Rem.Run:FireServer("start", 1) end)
	check(next(Tag.matches) ~= nil and heard(late, "match"), "cannot slip into a level")
	-- watching from the balcony
	local third for _, p in crowd do if p.Parent and p ~= late and p ~= mates[1] then third = p break end end
	ask(third, "lobby") ask(third, "watch") check(heard(third, "nowatch"), "nothing to watch while they vote")
	beat(300) ask(third, "watch") check(heard(third, "match"), "a watcher gets the match")
	local _, m2 = next(Tag.matches)
	for _ = 1, 200 do if m2.state == "play" then break end beat(1) end      -- the tagger may not move before that
	R.heard = {} beat(3)
	for _, p in {late, mates[1]} do local h = m2.p[p.FakeUserId].hist h = h[#h] move(p, h[2] + .1, h[3], h[4] - .9) end
	beat(4)
	local got = false for _, q in R.heard do if q[1] == "Move" and q[2] == third then got = true end end
	check(got, "and sees the players move")
	ask(third, "quit") check(heard(third, "home"), "and can stop")
	-- both quit
	ask(late, "quit") beat(5) check(heard(late, "home"), "leaving a match") beat(600) check(next(Tag.matches) == nil, "the other wins, then home")
elseif mode == "levels" then
	for _, q in {{1, 100}, {10, 2510}, {25, 9060}, {49, 23240}} do check(C.need(q[1]) == q[2], "XP for level " .. q[1], C.need(q[1])) end
	for l = 2, 49 do check(C.need(l) > C.need(l - 1), "always more", l) end
	check(C.parkour(10, true) == 100 and C.parkour(10, false) == 20 and C.parkour(100, true) == 550, "parkour XP")
	local c = Leveling.fresh()
	check(c.level == 1 and Leveling.points(c) == 1, "level 1 with 1 point")
	check(Leveling.add(c, 99) == 0 and Leveling.add(c, 1) == 1 and c.level == 2 and c.xp == 0 and Leveling.points(c) == 2, "100 XP to level 2")
	check(Leveling.add(c, 5000) == 8 - 0 or c.level > 5, "several levels at once", c.level)
	do local sum, l, x = 0, 2, 5000 while x >= C.need(l) do x -= C.need(l) l += 1 end check(c.level == l and c.xp == x, "none lost on the way", c.level, l) end
	for _, x in {-5, 0 / 0, "9", 0} do local t = c.total Leveling.add(c, x) check(c.total == t, "nonsense XP") end
	local m = Leveling.fresh() Leveling.add(m, 1e7)
	check(m.level == 50 and m.xp == 0 and Leveling.points(m) == 50, "level 50 is the top: 50 points")
	check(Leveling.add(m, 1e6) == 0 and m.level == 50, "and stays the top")
	check(not Leveling.spend(m, {11, 0, 0, 0, 0}) and not Leveling.spend(m, {-1, 1, 0, 0, 0}) and not Leveling.spend(m, {.5, 0, 0, 0, 0}) and not Leveling.spend(m, {0, 0, 0, 0, 0}) and not Leveling.spend(m, {1, 1}) and not Leveling.spend(m, {0 / 0, 0, 0, 0, 0}), "bad upgrades are refused")
	check(Leveling.spend(m, {10, 10, 10, 10, 0}) and Leveling.points(m) == 10 and not Leveling.spend(m, {1, 0, 0, 0, 0}) and Leveling.spend(m, {0, 0, 0, 0, 10}) and Leveling.points(m) == 0, "50 points max out everything")
	local few = Leveling.fresh() check(not Leveling.spend(few, {1, 1, 0, 0, 0}) and C.spent(few.stats) == 0, "not without enough points, and nothing half done")
	-- what the stats do, and the cap in tag
	local e, t = C.effects(m.stats, "level"), C.effects(m.stats, "tag")
	check(math.abs(e.speed - 1.1) < 1e-9 and math.abs(e.stamina - 1.5) < 1e-9 and math.abs(e.agility - 1.2) < 1e-9 and math.abs(e.wall - 1.2) < 1e-9 and math.abs(e.jump ^ 2 - 1.1) < 1e-9, "stat amounts")
	for _, k in {"speed", "stamina", "agility", "wall", "jump"} do check(t[k] <= 1.1 + 1e-9 and t[k] > 1, "at most 10% in tag", k, t[k]) end
	for _, k in {"tictac", "doublewall", "barlaunch", "barswing", "wallflip"} do check(not e.skills[k] and t.skills[k], "moves that reach new places stay out of Levels 1 to 100", k) end
	for i = 0, 10 do local s = C.fresh() s.skills = i local k = C.effects(s, "free").skills for j, q in C.SKILLS do check(k[q.key] == (j <= i), "skill order", i, q.key) end end
	-- resets
	local d = {char = m, coins = 1500, resets = 0}
	check(not Leveling.reset(d) and Leveling.points(m) == 0 and d.coins == 1500, "no free reset, and none for coins")
	d.resets = 1
	local xp = m.total
	check(Leveling.reset(d) and d.resets == 0 and Leveling.points(m) == 50 and m.level == 50 and m.total == xp, "a bought reset gives every point back and keeps level and XP")
	d.resets = 1 check(not Leveling.reset(d) and d.resets == 1, "nothing to give back: the reset is kept")
	-- old saves
	local o = Leveling.convert({level = 60, xp = 40, points = 3, stats = {speed = 30}}, {})
	local sum = 40 for i = 1, 59 do sum += C.need(i) end
	check(o.total == sum and o.level == 50 and Leveling.points(o) == 50, "an old level above 50 keeps its XP and gets every point back")
	o = Leveling.convert({level = 4, total = 777, stats = {speed = 3}}, {}) check(o.total == 777 and C.spent(o.stats) == 0, "earned XP is kept")
	o = Leveling.convert(nil, {["1"] = true, ["2"] = true}) check(o.total == 115 and o.level == 2, "levels already beaten pay their XP")
	-- match XP
	local p = {char = Leveling.fresh(), coins = 0}
	local r = {tags = 2, survived = 1, escapes = 9, won = true, others = {5, 6}}
	local x = Leveling.match(p, r)
	check(x.sum == 50 + 80 + 60 + 50 + 200 and x.first and x.xp == 880, "a match, with the first win of the day doubled", x.xp)
	x = Leveling.match(p, r) check(not x.first and x.xp == 440, "only the first")
	Leveling.match(p, r) x = Leveling.match(p, r) check(x.xp == 220, "the same players again and again: less", x.xp)
	r.others = {5, 9} x = Leveling.match(p, r) check(x.xp == 440, "someone new: full again")
	W.clock += 86400 r.others = {5, 6} x = Leveling.match(p, r) check(x.first and x.xp == 880, "a new day")
	x = Leveling.match({char = Leveling.fresh(), coins = 0}, {tags = 1, survived = 0, escapes = 0, won = false, others = {1}}) check(x.xp == 90, "a first match is about one level", x.xp)
	check(Leveling.match({char = Leveling.fresh(), coins = 0}, {tags = 0, survived = 0, escapes = 0, won = false, others = {}}).xp == 50, "finishing")
	-- through the server: spend, save, come back
	local me = R.player
	local function finish(l, t) Rem.Run:FireServer("start", l) W.clock += 70 Rem.Finish:FireServer(l, 60, false, 0, nil, 0, 0) for i = #R.heard, 1, -1 do if R.heard[i][3] == "result" then return R.heard[i][5].points end end end
	local f = finish(1) check(f and f.xp == 55 and f.ups == 0, "level 1 pays 55 XP", f and f.xp)
	f = finish(1) check(f.xp == 11, "a replay 20%", f.xp)
	f = finish(2) check(f.xp == 60 and f.ups == 1 and me.leaderstats.Level.Value == 2, "and the character goes up", f.ups)
	check(not shop(me, "upgrade", "3,0,0,0,0").ok and not shop(me, "upgrade", "nonsense").ok and not shop(me, "upgrade", "1,0,0,0,0,0").ok, "the server refuses")
	local a = shop(me, "upgrade", "1,0,0,0,1") check(a.ok and a.view.char.stats.speed == 1 and a.view.char.stats.skills == 1, "and accepts")
	check(not shop(me, "upgrade", "1,0,0,0,0").ok, "all spent")
	local function again() R.signal("Players.PlayerRemoving"):Fire(me) R.signal("Players.PlayerAdded"):Fire(me) return serde.decode("json", Rem.Load:InvokeServer()) end
	local v = again() check(v.d.char.stats.speed == 1 and v.d.char.level == 2 and v.d.char.xp == 26 and v.shop.char.total == 126, "kept after rejoining", v.d.char.xp)
	check(not shop(me, "reset", "").ok and again().d.char.stats.speed == 1, "a reset has to be bought")
	R.signal("Players.PlayerRemoving"):Fire(me) do local q = serde.decode("json", R.db.SkybreakProfiles1p1) q[1].Data.resets = 1 R.db.SkybreakProfiles1p1 = serde.encode("json", q) end R.signal("Players.PlayerAdded"):Fire(me)
	check(shop(me, "reset", "").ok and again().d.char.stats.speed == 0 and not shop(me, "reset", "").ok, "a saved reset works once, and is kept")
	-- hidden coins
	ask(me, "lobby")
	local c1 = Lobby.COINS[1]
	check(not shop(me, "found", "1").ok, "a coin is picked up where it lies") move(me, c1[1], c1[2], c1[3])
	local had = shop(me, "equip", "").view.coins
	check(shop(me, "found", "1").ok and not shop(me, "found", "1").ok and shop(me, "equip", "").view.coins == had + Lobby.COIN_VALUE, "once a day") check(not shop(me, "found", "99").ok, "no such coin")
	W.clock += 86400 check(shop(me, "found", "1").ok, "back tomorrow")
	check(serde.decode("json", RS.SkybreakBoards.Value).levels ~= nil, "leaderboards")
elseif mode == "saves" then
	-- ProfileStore: the move from the first version, two servers, trouble
	local me = R.player
	local function leave() R.signal("Players.PlayerRemoving"):Fire(me) me.Parent = nil end
	local function come() me.Parent = R.game:GetService("Players") R.signal("Players.PlayerAdded"):Fire(me) return serde.decode("json", Rem.Load:InvokeServer()) end
	leave()
	local KEY = "SkybreakProfiles1p1"
	local old = {unlocked = 42, last = 41, coins = 1234, fx = {"fire", "smoke"}, fxOn = "fire", best = {["3"] = 31.5}, done = {["1"] = true, ["2"] = true, ["3"] = true}, gems = {1, 2, 9}, receipts = {A1 = "speed"}, shields = 2, boosts = {speed = 120}, settings = {mouse = 2, all = false}, jacket = 2, score = {["3"] = 88}}
	local text = serde.encode("json", {old})
	R.db[KEY], R.db.SkybreakSave1p1 = nil, text
	local v = come()
	check(v.safe and v.d.unlocked == 42 and v.d.coins == 1234 and #v.d.fx == 2 and v.d.fxOn == "fire" and v.d.best["3"] == 31.5 and #v.d.gems == 3 and v.d.shields == 2 and v.d.boosts.speed == 120 and v.d.settings.mouse == 2 and v.d.jacket == 2 and v.d.score["3"] == 88, "everything from the old save is here")
	check(doc(1).receipts.A1 == "speed" and v.d.char.total == 55 + 60 + 65, "receipts too, and XP for levels already beaten", v.d.char.total)
	check(R.db.SkybreakSave1p1 == text, "the old copy is untouched")
	leave() old.coins = 9 R.db.SkybreakSave1p1 = serde.encode("json", {old}) v = come()
	check(v.d.coins == 1234, "moved once, never again")
	-- the old store cannot be read: play without saving, and try again next time
	leave() R.db[KEY], R.db.SkybreakSave1p1 = nil, text
	R.oldFail = true v = come() check(not v.safe, "the old save could not be read: nothing is written over it")
	leave() R.oldFail = false R.turn() v = come() check(v.safe and v.d.coins == 1234, "and it is all there next time", v.d.coins)
	-- another server holds it
	leave()
	local function hold(t) local d = serde.decode("json", R.db[KEY]) d[1].MetaData.ActiveSession = {77, "elsewhere", "other"} d[1].MetaData.LastUpdate = t d[1].Data.coins = 777 R.db[KEY] = serde.encode("json", d) end
	hold(math.floor(1e6 + W.clock)) v = come()
	check(not v.safe or v.d.coins == 777, "held elsewhere: wait, or play unsaved", v.safe)
	leave()
	hold(1e6 + W.clock - 9000) v = come() check(v.safe and v.d.coins == 777, "a server that crashed long ago lets go")
	-- data stores down
	leave() local kept = R.db[KEY] R.dbFail = true v = come() check(not v.safe, "down: the player is told") leave() R.dbFail = false R.turn() check(serde.decode("json", R.db[KEY])[1].Data.coins == 777, "and nothing is lost")
	v = come() check(v.safe, "back up again")
	R.close() check(serde.decode("json", R.db[KEY])[1].MetaData.ActiveSession == nil, "closing the server lets go of every save")
end
print("tag " .. mode, n, "checks,", bad, "bad")
process.exit(if bad > 0 then 1 else 0)
