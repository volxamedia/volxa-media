--!nocheck
-- Season Stars, quests and rewards as plain data. Only the server calls this; players can only ask to claim.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Skybreak")
local C, Items = require(Shared.SeasonConfig), require(Shared.TagShopConfig)
local S = {}
function S.fresh() return {id = C.ID, stars = 0, pass = false, got = {}, day = {n = 0, did = {}, seen = {}}, week = {n = 0, did = {}, seen = {}}} end
local function now() return os.time() end
function S.tier(s) return math.min(C.TIERS, s.stars // C.STARS) end

local function give(d, list)
	for _, r in list do
		if r.coins then d.coins += r.coins
		elseif r.fx then if not table.find(d.fx, r.fx) then table.insert(d.fx, r.fx) end
		elseif not d.own[r.item] then d.own[r.item] = true end
	end
end
-- key: "p12" the pass reward of tier 12, "f10" the free one of tier 10
function S.claim(d, key)
	local s = d.season
	local def = C.SEASONS[s.id]
	local row, n = key:match("^([pf])(%d+)$")
	n = tonumber(n)
	local list = def and n and (if row == "p" then def.PASS[n] and {def.PASS[n]} else def.FREE[n])
	if not list then return false, "There is no such reward" end
	if s.got[key] then return false, "You already have this" end
	if S.tier(s) < n then return false, "Reach tier " .. n .. " first" end
	if row == "p" and not s.pass then return false, "This one needs the season pass" end
	s.got[key] = true
	give(d, list)
	return true
end
function S.claimAll(d)
	local n = 0
	for i = 1, S.tier(d.season) do for _, row in {"f", "p"} do if S.claim(d, row .. i) then n += 1 end end end
	return n
end
-- keeps a save up to date: new quests at midnight and on Mondays (UTC), and everything earned once a season is over.
-- returns how many rewards were handed out
function S.refresh(d)
	local s, t, n = d.season, now(), 0
	if s.id ~= C.ID or not C.running(t) then n = S.claimAll(d) end
	if s.id ~= C.ID then
		d.passes[tostring(s.id)] = s.pass or nil
		s = S.fresh()
		s.pass = d.passes[tostring(C.ID)] == true
		d.season = s
	end
	for k, q in {day = t // 86400, week = (t // 86400 + 3) // 7} do
		if s[k].n ~= q then s[k] = {n = q, did = {}, seen = {}} end
	end
	return n
end
function S.pass(d, id)                           -- paid for
	if id ~= d.season.id then                      -- a season that is not on (any more): remembered, and paid out in full below if it was played
		if d.passes[tostring(id)] then d.coins += C.AGAIN return "refund" end
		d.passes[tostring(id)] = true
		return "season"
	end
	if d.season.pass then d.coins += C.AGAIN return "refund" end
	d.season.pass = true
	if not C.running(now()) then S.claimAll(d) end
	return "season"
end
-- did: "tag", "level"... returns the quests this finished
function S.did(d, did, n, what)
	if n < 1 or not C.running(now()) then return {} end
	S.refresh(d)
	local s, done = d.season, {}
	for _, k in {{"daily", "day", C.DAILY}, {"weekly", "week", C.WEEKLY}} do
		local b = s[k[2]]
		local new = true
		if what then                                 -- things that only count once, like a map
			local w = did .. what
			new = not b.seen[w]
			b.seen[w] = true
		end
		for _, q in C.quests(k[1], b.n) do
			local was = b.did[q.key] or 0
			if q.did == did and was < q.n and (new or not q.distinct) then
				b.did[q.key] = math.min(q.n, was + n)
				if b.did[q.key] >= q.n then s.stars += k[3] done[#done + 1] = q.text end
			end
		end
	end
	return done
end
function S.match(d, r)                            -- a finished match against real people
	local done = {}
	if not C.running(now()) then return done, 0 end
	local was = d.season.stars
	d.season.stars += C.MATCH + (if r.won then C.WIN else 0)
	for _, q in {{"match", 1}, {"tag", r.tags}, {"survive", r.survived}, {"escape", r.escapes}, {"win", if r.won then 1 else 0}, {"runwin", if r.won and r.survived > 0 then 1 else 0}, {"map", 1, r.map}} do
		for _, t in S.did(d, q[1], q[2], q[3]) do done[#done + 1] = t end
	end
	return done, d.season.stars - was
end
function S.view(d)
	local s = d.season
	return {id = s.id, stars = s.stars, pass = s.pass, got = table.clone(s.got), day = {n = s.day.n, did = table.clone(s.day.did)}, week = {n = s.week.n, did = table.clone(s.week.did)}, on = C.running(now()), ends = C.ends()}
end
return S
