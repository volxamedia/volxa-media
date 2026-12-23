--!nocheck
-- Character levels: every XP value and stat amount in one place. Only the server adds XP or changes stats.
local C = {}
C.MAX = 50                                       -- highest character level
C.STAT_MAX = 10                                  -- most points in one stat
C.TAG_CAP = .10                                  -- the most any stat can be worth in Parkour Tag

function C.need(level)                           -- XP from this level to the next
	return math.floor((100 * level ^ 1.4) / 10 + .5) * 10
end

C.XP = {
	match = 50, tag = 40, survive = 60, escape = 10, escapes = 5,      -- escapes: how many count per match
	win = 200,
	firstWin = 2,                                -- the whole match counts double on the first tag win of the day
}
C.COINS = {match = 20, tag = 10, survive = 15, win = 50}      -- coins from a tag match
C.BOT = .25                                      -- the share of XP and coins a match against a bot pays
function C.parkour(n, first) return if first then 50 + 5 * n else math.floor((50 + 5 * n) * .2 + .5) end
-- matches already played today with the same people -> how much of the XP counts
C.REPEAT = {{3, 1}, {6, .5}, {1e9, .1}}
function C.again(seen) for _, q in C.REPEAT do if seen < q[1] then return q[2] end end return 0 end

C.STATS = {
	{key = "speed", name = "SPEED", icon = "⚡", color = Color3.fromRGB(255, 207, 64), per = .01, text = "Faster top speed", unit = "top speed"},
	{key = "stamina", name = "STAMINA", icon = "🔋", color = Color3.fromRGB(77, 255, 154), per = .05, text = "Longer sprints and more dashes, lunges and jukes in tag", unit = "stamina"},
	{key = "agility", name = "AGILITY", icon = "🌀", color = Color3.fromRGB(89, 242, 255), per = .02, text = "Faster turns, vaults and climbs", unit = "turns, vaults, climbs"},
	{key = "movement", name = "MOVEMENT", icon = "🦘", color = Color3.fromRGB(190, 120, 255), per = .02, jump = .01, text = "Longer wall runs and higher jumps", unit = "wall run"},
	{key = "skills", name = "SKILLS", icon = "⭐", color = Color3.fromRGB(255, 90, 170), per = 0, text = "Each point unlocks a new move", unit = ""},
}
C.STAT = {}
for _, s in C.STATS do C.STAT[s.key] = s end
C.SKILLS = {
	{key = "roll", name = "Roll landing", text = "Roll out of big drops and keep a burst of speed"},
	{key = "kong", name = "Kong vault", text = "Dive over tall blocks and come out faster"},
	{key = "tictac", name = "Tic-tac", text = "Kick off any plain wall in the air"},
	{key = "barswing", name = "Bar swing", text = "Fly off monkey bars faster"},
	{key = "wallflip", name = "Wall flip", text = "Flip off a wall run with more push"},
	{key = "longslide", name = "Long slide", text = "Slides carry 40% longer"},
	{key = "corkscrew", name = "Corkscrew", text = "A twisting double jump with extra drive"},
	{key = "doublewall", name = "Double wall jump", text = "Run the same wall twice in a row"},
	{key = "barlaunch", name = "Bar launch", text = "Launch higher off monkey bars"},
	{key = "finisher", name = "Signature finisher", text = "Your own flourish on tags and finish lines"},
}

function C.fresh() return {speed = 0, stamina = 0, agility = 0, movement = 0, skills = 0} end
function C.spent(stats) local n = 0 for _, s in C.STATS do n += stats[s.key] or 0 end return n end

-- What the stats do to the runner. place: "level" (1 to 100), "free" (the lobby) or "tag"
function C.effects(stats, place)
	local function worth(key, per)
		local v = (stats[key] or 0) * per
		local most = C.STAT_MAX * per
		return if place == "tag" and most > C.TAG_CAP then v * C.TAG_CAP / most else v
	end
	local know, n = {}, stats.skills or 0
	for i, s in C.SKILLS do know[s.key] = i <= n end
	-- moves that reach new places stay out of Levels 1 to 100, so no checkpoint can be skipped with them
	if place == "level" then know.tictac, know.doublewall, know.barlaunch, know.barswing, know.wallflip = false, false, false, false, false end
	return {speed = 1 + worth("speed", C.STAT.speed.per), stamina = 1 + worth("stamina", C.STAT.stamina.per), agility = 1 + worth("agility", C.STAT.agility.per),
		wall = 1 + worth("movement", C.STAT.movement.per), jump = math.sqrt(1 + worth("movement", C.STAT.movement.jump)), skills = know}
end
return C
