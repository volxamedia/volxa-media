--!nocheck
-- Character levels as plain data: XP, points and resets. Only the server calls this, so every rule is checked here.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Skybreak")
local C = require(Shared.LevelConfig)
local L = {VERSION = 2}

function L.fresh() return {v = L.VERSION, level = 1, xp = 0, total = 0, stats = C.fresh(), resets = 0} end
function L.points(c) return c.level - C.spent(c.stats) end
-- returns how many levels were gained
function L.add(c, xp)
	if type(xp) ~= "number" or xp ~= xp or xp <= 0 then return 0 end
	xp = math.floor(xp)
	c.total += xp
	c.xp += xp
	local from = c.level
	while c.level < C.MAX and c.xp >= C.need(c.level) do
		c.xp -= C.need(c.level)
		c.level += 1
	end
	if c.level >= C.MAX then c.xp = 0 end
	return c.level - from
end
-- want: points to add, in the order of LevelConfig.STATS
function L.spend(c, want)
	local sum = 0
	for i, s in C.STATS do
		local n = want[i]
		if type(n) ~= "number" or n ~= n or n % 1 ~= 0 or n < 0 then return false, "That is not a valid upgrade" end
		if c.stats[s.key] + n > C.STAT_MAX then return false, s.name .. " cannot go above " .. C.STAT_MAX end
		sum += n
	end
	if #want ~= #C.STATS or sum == 0 then return false, "Pick an upgrade first" end
	if sum > L.points(c) then return false, "Not enough points" end
	for i, s in C.STATS do c.stats[s.key] += want[i] end
	return true
end
function L.reset(d)                               -- uses up one reset token
	local c = d.char
	if C.spent(c.stats) == 0 then return false, "There are no points to give back" end
	if d.resets < 1 then return false, "A reset is bought first" end
	d.resets -= 1
	c.resets += 1
	c.stats = C.fresh()
	return true
end
-- Brings any older save into this system. Earned XP is kept and every point comes back to be spent again.
-- done: the parkour levels already beaten, which pay their first-time XP to players from before levels existed
function L.convert(old, done)
	local c = L.fresh()
	if type(old) == "table" and old.v == L.VERSION and type(old.stats) == "table" then
		for k in c do if type(old[k]) == type(c[k]) and k ~= "stats" then c[k] = old[k] end end
		for k in c.stats do local n = old.stats[k] if type(n) == "number" and n % 1 == 0 then c.stats[k] = math.clamp(n, 0, C.STAT_MAX) end end
		c.level = math.clamp(c.level, 1, C.MAX)
		if L.points(c) < 0 then c.stats = C.fresh() end      -- never more points than levels
		return c
	end
	local xp = 0
	if type(old) == "table" then
		local lv = if type(old.level) == "number" then math.clamp(math.floor(old.level), 1, 100) else 1
		if type(old.total) == "number" then xp = old.total else
			for i = 1, lv - 1 do xp += C.need(i) end
			if type(old.xp) == "number" then xp += old.xp end
		end
	else
		for k in done or {} do local n = tonumber(k) if n then xp += C.parkour(n, true) end end
	end
	L.add(c, xp)
	return c
end

-- one day's limits: the first win, coins found in the lobby, and matches with each player
function L.today(d)
	local n = os.time() // 86400
	if type(d.day) ~= "table" or d.day.n ~= n then d.day = {n = n, won = false, coins = {}, seen = {}} end
	return d.day
end
-- r: {tags, survived, escapes, won, others = {user ids}, bot} -> the XP and coins of one finished match, and its parts
function L.match(d, r)
	local X, day, M = C.XP, L.today(d), C.COINS
	local seen = 1e9
	for _, id in r.others do seen = math.min(seen, day.seen[tostring(id)] or 0) end
	if #r.others == 0 then seen = 0 end
	local p = {match = X.match, tags = X.tag * r.tags, survive = X.survive * r.survived, escapes = X.escape * math.min(X.escapes, r.escapes), win = if r.won then X.win else 0}
	p.sum = p.match + p.tags + p.survive + p.escapes + p.win
	local pay = M.match + M.tag * r.tags + M.survive * r.survived + (if r.won then M.win else 0)
	if r.bot then                                -- practice: a quarter of everything, and nothing else changes
		p.again, p.bot, p.first, p.xp, p.coins = 1, true, false, math.floor(p.sum * C.BOT + .5), math.floor(pay * C.BOT + .5)
		return p
	end
	p.again = C.again(seen)
	p.coins = math.floor(pay * p.again + .5)
	p.first = r.won and not day.won
	p.xp = math.floor(p.sum * p.again * (if p.first then X.firstWin else 1) + .5)
	for _, id in r.others do day.seen[tostring(id)] = (day.seen[tostring(id)] or 0) + 1 end
	if r.won then day.won = true end
	return p
end
return L
