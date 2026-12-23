-- The practice bot on every map: whole matches against a stand-in person, checked for fair play, for getting stuck and
-- for using all the moves. lune run tools/bot_roblox.luau 1|2|3|4. Called by test_roblox.py.
local process = require("@lune/process")
local R = require("./fake_roblox")
R.open("roblox/SKYBREAK.rbxl", {serverOnly = true})
local Sh, SSS = R.game:GetService("ReplicatedStorage").Skybreak, R.game:GetService("ServerScriptService")
local S, T, Match, Bot, Tag = R.require(Sh.Sim), R.require(Sh.TagConfig), R.require(SSS.TagMatch), R.require(SSS.Bot), R.require(SSS.TagServer)
local part, show = tonumber(process.args[1]) or 1, process.args[2]
local bad, n = 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
local moves, total, all = {}, {}, {}
math.randomseed(part * 7 + 3)
local function play(k, level, seed, rival)
	local rng = R.random(seed)
	local now = 1000
	local BOT, ME = -7, 7
	local m = Match.new(1, {ME, BOT}, now, function(q) return math.floor(rng() * q) + 1 end, Tag.sight, BOT)
	m.options = {k, k, k}
	local a, b = Bot.new(m, BOT, level), Bot.new(m, ME, rival or "medium")      -- the second one plays the person
	local name = T.MAPS[k].key .. " " .. level
	local quiet, jump, out, wall = 0, 0, 0, 0
	local last
	m:vote(ME, 1)
	while m.state ~= "results" and m.state ~= "done" and now < 1200 do
		now += .05
		m:step(now)
		for _, q in {a, b} do q:step(.05, now) end
		m.miss, m.escaped = nil, nil
		if m.state == "play" and a.pose and a.p then
			local p = a.p
			check(p:speed() <= S.MAX_SPEED + .1, name, "faster than anyone can be", p:speed())
			if not m.arena.inside(p.x, p.y, p.z) then out += 1 end
			-- rising lava washes round whoever stands still, and that is no wall
			local wet = false
			for _, b in a.lv.boxes do if b.lava and b:pose(a.w.ht)[3] + b.hz > p.z - p.H then wet = true end end
			if not wet and p.state ~= "climb" and p.state ~= "scale" and not a.w:free(p.x, p.y, p.z, p.H - .3, .12) then wall += 1 if show then print("in a wall", p.x, p.y, p.z, p.state, now) end end
			if a.still > 3.2 then quiet += 1 if show and quiet == 1 then print(name, "stuck", p.x, p.y, p.z, p.state, p.g, a.at and a.at[2], m.tagger == BOT) end end
		end
		if (m.p[BOT].bad or 0) > 3 then jump += 1 if show then local h = m.p[BOT].hist h = h[#h] print("JUMPED", m.state, m.tagger == BOT, h[1], h[2], h[3], h[4], a.p.x, a.p.y, a.p.z, a.p.state, now) end end
	end
	check(m.state == "results" and #m.rounds == 2, name, "a whole match", m.state)
	check(out == 0, name, "outside the room", out)
	check(wall < 4, name, "inside a wall", wall)
	check(jump < 3, name, "moved further than it could", jump)
	check(quiet < 6, name, "got stuck", quiet)
	local r = {tag = m.p[BOT].tags, live = m.p[BOT].survived}
	for _, x in {a} do for e, c in x.stats.moves do moves[e] = (moves[e] or 0) + c end for e, c in x.stats.kinds do total[e] = (total[e] or 0) + c end end
	return r, a, m
end
local wins = {easy = 0, hard = 0}
local games = 0
for k = 1, #T.MAPS do
	if (k - 1) % 4 + 1 ~= part then continue end
	local line = {}
	for _, level in {"easy", "medium", "hard"} do
		local tag, live, stuck, worst = 0, 0, 0, 0
		for i = 1, 6 do
			local r, a = play(k, level, k * 31 + i)
			tag += r.tag live += r.live stuck += a.stats.stuck worst = math.max(worst, a.stats.worst)
		end
		if wins[level] then wins[level] += tag + live end
		line[#line + 1] = string.format("%s tags %d/6 lives %d/6 shaken loose %d longest still %.1f", level, tag, live, stuck, worst)
	end
	games += 1
	print(string.format("%-8s", T.MAPS[k].key), table.concat(line, " | "))
end
check(wins.hard > wins.easy, "hard is harder than easy", wins.hard, wins.easy)
local o = {}
for k, c in moves do o[#o + 1] = k .. " " .. c end
table.sort(o)
print("moves:", table.concat(o, ", "))
for _, q in {"jump", "vault", "slide", "wallrun", "scale"} do check((moves[q] or 0) > 0, "never used", q) end
print("bot part " .. part, n, "checks,", bad, "bad")
process.exit(if bad > 0 then 1 else 0)
