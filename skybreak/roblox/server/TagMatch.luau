--!nocheck
-- One match of Parkour Tag as plain rules: vote, rounds, tags, leaving, scores. It knows nothing about Roblox, so
-- every case can be tested on its own. now: seconds on the shared server clock.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Skybreak")
local T = require(Shared.TagConfig)
local M = {}
M.__index = M

-- ids: user ids. rng(n): 1..n. sight(map key, players): {free(a, b, t) -> bool, start, spawns, inside(p) -> bool}
function M.new(id, ids, now, rng, sight, bot)      -- bot: the id among them that is not a person
	local m = setmetatable({id = id, order = {}, p = {}, size = #ids, rng = rng, sight = sight, state = "vote", ends = now + T.VOTE, round = 0, rounds = {}, votes = {}, again = {}, options = {}, dirty = true, began = now, robot = bot}, M)
	local bag = table.clone(ids)
	while #bag > 0 do table.insert(m.order, table.remove(bag, rng(#bag))) end
	m.turns = table.clone(m.order)
	for _, i in ids do m.p[i] = {id = i, hist = {}, out = false, tags = 0, survived = 0, escapes = 0} end
	local maps = {}
	for i in T.MAPS do maps[i] = i end
	for i = 1, 3 do m.options[i] = table.remove(maps, rng(#maps)) end
	return m
end
function M:here() local o = {} for _, id in self.order do if self.p[id] and not self.p[id].gone then o[#o + 1] = id end end return o end
function M:people() local o = {} for _, id in self:here() do if id ~= self.robot then o[#o + 1] = id end end return o end
function M:runners() local o = {} for _, id in self:here() do if id ~= self.tagger and not self.p[id].out then o[#o + 1] = id end end return o end
local function set(m, s, ends) m.state, m.ends, m.dirty = s, ends, true end

function M:vote(id, k)
	if self.state ~= "vote" or not self.p[id] or self.p[id].gone or not self.options[k] then return false end
	self.votes[id], self.dirty = k, true
	return true
end
function M:choice(id, map)                       -- Pick the Map: the first one counts, once a match
	if self.state ~= "vote" or not self.p[id] or self.p[id].gone or self.pick and not self.p[self.pick.id].gone or not T.MAPS[map] then return false end
	self.pick, self.dirty = {id = id, map = map}, true
	return true
end
function M:choose(now)
	local n, most, best = {0, 0, 0}, 0, {}
	for id, k in self.votes do if not self.p[id].gone then n[k] += 1 end end
	for k = 1, 3 do if n[k] > most then most, best = n[k], {k} elseif n[k] == most then best[#best + 1] = k end end
	self.map = self.options[best[self.rng(#best)]]
	local pick = self.pick                         -- someone paid to choose
	if pick and not self.p[pick.id].gone then self.map, self.picked = pick.map, pick.id end
	self.arena = self.sight(T.MAPS[self.map].key, self.size)
	set(self, "load", now + T.LOAD)
	self.t0 = now
end
function M:next(now)
	local id
	repeat id = table.remove(self.turns, 1) until not id or not self.p[id].gone
	if not id then return self:finish(now) end
	self.round += 1
	self.tagger = id
	self.rounds[self.round] = {tagger = id, tags = {}, survive = {}, runners = {}}
	self.play = now + T.HEAD
	local k = 0
	for _, i in self:here() do
		local p, s = self.p[i], self.arena.start
		p.out, p.close, p.lungeAt, p.jukeAt, p.missed = false, nil, nil, nil, nil
		if i ~= id then
			k += 1
			s = self.arena.spawns[(k + self.round - 2) % #self.arena.spawns + 1]
			table.insert(self.rounds[self.round].runners, i)
		end
		p.spawn = s
		p.hist = {{now, s.pos[1], s.pos[2], s.pos[3] + .9}}
	end
	set(self, "head", self.play)
end

-- where someone was at time t, between the two nearest known positions
local function at(hist, t)
	local n = #hist
	if n == 0 then return nil end
	if t >= hist[n][1] then return hist[n][2], hist[n][3], hist[n][4] end
	for i = n - 1, 1, -1 do
		local a, b = hist[i], hist[i + 1]
		if t >= a[1] then
			local u = (t - a[1]) / math.max(1e-6, b[1] - a[1])
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
		end
	end
	return hist[1][2], hist[1][3], hist[1][4]
end
-- a new position (body centre). false: not believable, so the old one stands
function M:move(id, x, y, z, now)
	local p = self.p[id]
	if not p or p.gone or (self.state ~= "head" and self.state ~= "play") then return false end
	if self.state == "head" and id == self.tagger then return false end
	local h = p.hist
	local l = h[#h]
	if not self.arena.inside(x, y, z) then return false end
	if l then
		local d = math.sqrt((x - l[2]) ^ 2 + (y - l[3]) ^ 2 + (z - l[4]) ^ 2)
		if d > T.MAX_V * math.min(1, now - l[1]) + 2.5 then p.bad = (p.bad or 0) + 1 return false end
	end
	p.bad = 0
	h[#h + 1] = {now, x, y, z}
	while #h > 2 and now - h[2][1] > 1.2 do table.remove(h, 1) end
	return true
end
function M:lunge(id, now)
	local p = self.p[id]
	if self.state ~= "play" or id ~= self.tagger or now - (p.lungeAt or -99) < T.LUNGE_CD - .35 then return false end
	p.lungeAt, p.missed = now, false
	return true
end
function M:juke(id, now)
	local p = self.p[id]
	if self.state ~= "play" or id == self.tagger or not p or p.gone or p.out or now - (p.jukeAt or -99) < T.JUKE_CD - .35 then return false end
	p.jukeAt = now
	return true
end
-- the tagger says "I touched them", as seen on their screen at time seen. Returns true, or false and why
function M:tag(id, target, seen, now)
	local a, b = self.p[id], self.p[target]
	if self.state ~= "play" or id ~= self.tagger or not b or target == id or b.gone or b.out then return false, "turn" end
	if type(seen) ~= "number" or seen ~= seen then return false, "time" end
	seen = math.clamp(seen, now - T.REWIND, now)
	local bx, by, bz = at(b.hist, seen)
	local reach = if a.lungeAt and now - a.lungeAt <= T.LUNGE_T + .3 then T.LUNGE else T.REACH
	if b.jukeAt and seen >= b.jukeAt and seen <= b.jukeAt + T.JUKE_T + .05 then reach *= T.JUKE_REACH end
	-- the tagger moved on while the message travelled: any of their own last moments will do
	local best, ax, ay, az = 1e9, 0, 0, 0
	for i = #a.hist, 1, -1 do
		local h = a.hist[i]
		local d = math.sqrt((h[2] - bx) ^ 2 + (h[3] - by) ^ 2 + (h[4] - bz) ^ 2)
		if d < best then best, ax, ay, az = d, h[2], h[3], h[4] end
		if now - h[1] > T.REWIND then break end
	end
	if best > reach + .4 then return false, "far" end
	if not self.arena.free({ax, ay, az}, {bx, by, bz}, seen - self.t0) then return false, "wall" end
	local r = self.rounds[self.round]
	b.out = true
	r.tags[#r.tags + 1] = {target, now - self.play}
	r.survive[target] = now - self.play
	a.tags += 1
	a.missed, a.lungeAt = nil, if a.lungeAt then math.min(a.lungeAt, now - T.LUNGE_T - .4) else nil
	self.dirty = true
	self.last = {tagger = id, target = target, t = now}
	if #self:runners() == 0 then self:close(now, true) end
	return true
end
function M:close(now, all)                       -- the round is over
	local r = self.rounds[self.round]
	local len = T.SECONDS[self.size]
	for _, id in self:runners() do
		r.survive[id] = len
		if not r.void then self.p[id].survived += 1 end
	end
	local more = false
	for _, id in self.turns do if not self.p[id].gone then more = true end end
	if more then set(self, "break", now + T.BREAK)
	elseif all and self.last and self.last.t == now then self.final = self.last set(self, "finale", now + 2.4)      -- the last tag of the match, in slow motion
	else self:finish(now) end
end

-- Scores. Everyone still here is compared on the same targets: tags on someone who left do not count for or against
-- anybody, and a round whose tagger left counts for nobody.
function M:totals()
	local o = {}
	for _, id in self:here() do o[id] = {id = id, tags = 0, last = 1e9, alive = 0} end
	for _, r in self.rounds do
		if not r.void then
			local q = o[r.tagger]
			if q then
				for _, t in r.tags do if o[t[1]] then q.tags += 1 q.last = if q.last == 1e9 then t[2] else math.max(q.last, t[2]) end end
			end
			for id, s in r.survive do if o[id] then o[id].alive += s end end
		end
	end
	return o
end
local function before(a, b)                      -- 1: a is ahead, 0: level, -1: b is ahead
	if a.tags ~= b.tags then return if a.tags > b.tags then 1 else -1 end
	if math.abs(a.last - b.last) > .005 then return if a.last < b.last then 1 else -1 end
	if math.abs(a.alive - b.alive) > .005 then return if a.alive > b.alive then 1 else -1 end
	return 0
end
M.before = before
function M:finish(now)
	local list, here = {}, self:here()
	if #here == 0 or self.round == 0 then set(self, "done", now) self.cancelled = true return end
	for _, q in self:totals() do list[#list + 1] = q end
	local rank = {}
	for i, id in self.order do rank[id] = i end
	table.sort(list, function(a, b) local c = before(a, b) if c ~= 0 then return c > 0 end return rank[a.id] < rank[b.id] end)
	local res = {places = {}, winners = {}}
	for i, q in list do
		if i > 1 and before(list[i - 1], q) == 0 then q.place = list[i - 1].place else q.place = i end
		if q.place == 1 then res.winners[#res.winners + 1] = q.id end
		res.places[i] = {id = q.id, place = q.place, tags = q.tags, last = if q.last < 1e9 then q.last else nil, alive = q.alive}
	end
	-- most valuable: tags, rounds survived and close escapes together
	local top
	for _, q in list do
		local p = self.p[q.id]
		local v = p.tags * 2 + p.survived * 2 + math.min(5, p.escapes) * .5
		if not top or v > top then top, res.mvp = v, q.id end
	end
	self.result, self.tagger = res, nil
	set(self, "results", now + T.RESULTS)
	self.paid = false                             -- the server pays XP when it sees this
end
function M:leave(id, now)
	local p = self.p[id]
	if not p or p.gone then return end
	p.gone, self.dirty = true, true
	self.votes[id], self.again[id] = nil, nil
	local n = #self:here()
	if self.state == "results" or self.state == "done" then
		if n == 0 then set(self, "done", now) end
		return
	end
	if n <= 1 then return self:finish(now) end      -- one player left: they win
	if self.state == "head" or self.state == "play" then
		local r = self.rounds[self.round]
		if id == self.tagger then
			r.void = true
			self:close(now)
		elseif #self:runners() == 0 then self:close(now) end
	end
end
function M:rematch(id)
	if self.state ~= "results" or not self.p[id] or self.p[id].gone then return false end
	self.again[id], self.dirty = true, true
	return true
end
function M:step(now)
	local s = self.state
	if s == "vote" then
		local n, v = 0, 0
		for _, id in self:people() do n += 1 if self.votes[id] then v += 1 end end
		if now >= self.ends or v == n then self:choose(now) end
	elseif s == "load" or s == "break" then if now >= self.ends then self:next(now) end
	elseif s == "head" then if now >= self.play then set(self, "play", self.play + T.SECONDS[self.size]) end
	elseif s == "play" then
		local a = self.p[self.tagger]
		if a.lungeAt and a.missed == false and now - a.lungeAt > T.LUNGE_T + .3 then a.missed = true self.miss = self.tagger end
		local h = a.hist[#a.hist]
		for _, id in self:runners() do
			local p = self.p[id]
			local q = p.hist[#p.hist]
			local d = math.sqrt((q[2] - h[2]) ^ 2 + (q[3] - h[3]) ^ 2 + (q[4] - h[4]) ^ 2)
			if d < T.CLOSE then p.close = true elseif p.close and d > T.CLEAR then p.close = nil p.escapes += 1 self.escaped = id end
		end
		if now >= self.ends then self:close(now) end
	elseif s == "finale" then if now >= self.ends then self:finish(now) end
	elseif s == "results" then
		local n, v = 0, 0
		for _, id in self:people() do n += 1 if self.again[id] then v += 1 end end
		if now >= self.ends or (n >= 2 or self.robot and n == 1) and v == n then set(self, "done", now) end
	end
end
-- who goes straight into another match
function M:rematchers() local o = {} for _, id in self:here() do if self.again[id] then o[#o + 1] = id end end return if #o >= (if self.robot then 1 else 2) then o else {} end
function M:view()                                -- what the players see
	local list, tot = {}, self:totals()
	for i, id in self.order do
		local p, q = self.p[id], tot[id]
		list[i] = {id = id, gone = p.gone or false, out = p.out, tags = if q then q.tags else 0, alive = if q then q.alive else 0, survived = p.survived, escapes = p.escapes, vote = self.votes[id], again = self.again[id] or false,
			spawn = p.spawn}
	end
	return {id = self.id, state = self.state, ends = self.ends, play = self.play, t0 = self.t0, size = self.size, round = self.round, rounds = self.size, map = self.map, options = self.options, pick = self.pick, bot = self.robot, level = self.level, tagger = self.tagger,
		players = list, result = self.result, final = self.final, last = self.last}
end
return M
