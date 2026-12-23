--!nocheck
-- Turns a finished run into points, a rank and coins. The server's answer is the one that counts.
local C = require(script.Parent.EffectsConfig)
local Score = {MAX = {time = 4000, tricks = 2500, combo = 1500, falls = 1500, shard = 500}}

-- The most tricks and points anyone could do in t seconds (the quickest trick takes 0.45 s, the best is worth 150)
function Score.possible(t, style, combo, deaths)
	local n = math.floor(t / .45) + 1
	return combo <= n and style <= 150 * (n + .125 * n * (n - 1)) and (combo > 0) == (style > 0) and deaths <= t / .3
end
-- times: the level's diamond, gold, silver and bronze time
function Score.points(times, t, style, combo, deaths, shard)
	local M, at = Score.MAX, {{0, 4000}, {times[1], 4000}, {times[2], 3400}, {times[3], 2700}, {times[4], 1900}, {times[4] * 2.5, 300}}
	local time = 300
	for i = 2, #at do
		local a, b = at[i - 1], at[i]
		if t <= b[1] then time = a[2] + (b[2] - a[2]) * (t - a[1]) / math.max(.01, b[1] - a[1]) break end
	end
	local p = {time = math.round(time), tricks = math.min(M.tricks, math.floor(style * 1.25)), combo = math.min(M.combo, combo * 150),
		falls = math.max(0, M.falls - 250 * deaths), shard = if shard then M.shard else 0}
	p.total = p.time + p.tricks + p.combo + p.falls + p.shard
	for i, r in C.RANKS do if p.total >= r.score then p.rank = i break end end
	return p
end
-- first: never finished before. found: the hidden shard was picked up for the first time
function Score.coins(n, rank, first, found, double)
	local base = (C.BASE + C.PER_LEVEL * n) * C.RANKS[rank].bonus * (if first then C.FIRST else C.REPLAY)
	return math.floor((math.floor(base) + (if found then C.SHARD else 0)) * double)
end
return Score
