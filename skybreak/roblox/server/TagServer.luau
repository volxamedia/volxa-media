--!nocheck
-- Parkour Tag on the server: the ten join pads, every running match, who sees whom, and what a match pays.
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local Shared = RS:WaitForChild("Skybreak")
local T, Lobby, Arena, Sim = require(Shared.TagConfig), require(Shared.Lobby), require(Shared.Arena), require(Shared.Sim)
local Match, Leveling = require(script.Parent.TagMatch), require(script.Parent.Leveling)
local S = {pads = {}, matches = {}, count = 0, Match = Match}
for i, p in Lobby.PADS do S.pads[i] = {i = i, x = p.x, y = p.y, size = p.size, list = {}, since = nil, go = nil, yes = {}} end

function S.now() return workspace:GetServerTimeNow() end
local live, call, paid, rng                       -- live: player -> their entry in the server script
function S.start(o) live, call, paid, rng = o.live, o.call, o.paid, o.rng or function(n) return math.random(n) end end
local function tell(plr, what, ...) if plr.Parent then call:FireClient(plr, what, ...) end end

-- what the rules need to know about a map: sight lines and the walls
function S.sight(key, n)
	local a = Arena.build(key, n)
	a.art, a.lamps = nil, nil
	local w = Sim.World.new(a)
	return {start = a.start, spawns = a.spawns, world = w,
		inside = function(x, y, z) return math.abs(x) <= a.hx + .3 and math.abs(y) <= a.hy + .3 and z >= 0 and z <= a.hz + .3 end,
		free = function(p, q, t)
			w.ht = t
			for _, up in {0, .55, -.5} do            -- chest, head or knees: any clear line will do
				local dx, dy, dz = q[1] - p[1], q[2] - p[2], q[3] - p[3]
				local d = math.sqrt(dx * dx + dy * dy + dz * dz)
				if d < .3 or w:raycast({p[1], p[2], p[3] + up}, {dx / d, dy / d, dz / d}, d, 0) >= d - .02 then return true end
			end
			return false
		end}
end

-- ------------------------------------------------------------------ matches
local function people(m)                         -- everyone who should hear about it: players, then watchers
	local o = {}
	for plr, q in live do if q.match == m or q.watch == m then o[#o + 1] = plr end end
	return o
end
local function names(ids) local o = {} for _, id in ids do local p = Players:GetPlayerByUserId(id) o[tostring(id)] = if p then p.DisplayName else "Player" end return o end
local function send(m)
	local v = m:view()
	v.names = m.names
	for _, plr in people(m) do tell(plr, "match", v) end
end
function S.begin(plrs)
	local ids, now = {}, S.now()
	for i, p in plrs do ids[i] = p.UserId end
	S.count += 1
	local m = Match.new(S.count, ids, now, rng, S.sight)
	m.names = names(ids)
	S.matches[m.id] = m
	for _, p in plrs do
		S.quit(p)
		local q = live[p]
		q.match, q.lobby, q.pose, q.watch = m, false, nil, nil
	end
	return m
end
-- takes a player out of whatever they are in: a pad, a match, or watching one
function S.quit(plr)
	local q = live[plr]
	for _, p in S.pads do
		local i = table.find(p.list, plr)
		if i then table.remove(p.list, i) p.yes[plr] = nil S.fresh = true end
	end
	if not q then return end
	q.watch = nil
	local m = q.match
	if m then
		q.match, q.pose = nil, nil
		m:leave(plr.UserId, S.now())
	end
end
local function pay(m)
	m.paid = true
	local here = m:here()
	for _, id in here do
		local plr = Players:GetPlayerByUserId(id)
		local q = plr and live[plr]
		if q then
			local p, others = m.p[id], {}
			for _, o in m.order do if o ~= id then others[#others + 1] = o end end
			local won = table.find(m.result.winners, id) ~= nil
			paid(plr, q, {tags = p.tags, survived = p.survived, escapes = p.escapes, won = won, others = others})
		end
	end
end
local function finished(m)
	S.matches[m.id] = nil
	local again = {}
	if not m.cancelled then for _, id in m:rematchers() do local p = Players:GetPlayerByUserId(id) if p and live[p] and live[p].match == m then again[#again + 1] = p end end end
	for _, plr in people(m) do
		local q = live[plr]
		q.match, q.watch, q.pose = nil, nil, nil
		if not table.find(again, plr) then tell(plr, "home") end
	end
	if #again >= 2 then S.begin(again) end
end

-- ------------------------------------------------------------------ the pads
local function padStep(p, now)
	for plr, q in live do
		local z = q.pose
		local on = q.lobby and not q.match and z ~= nil and (z[2] - p.x) ^ 2 + (z[3] - p.y) ^ 2 < T.PAD_R ^ 2 and math.abs(z[4]) < 1.6
		local i = table.find(p.list, plr)
		if on and not i and #p.list < p.size then
			table.insert(p.list, plr)
			S.fresh = true
		elseif i and not on then
			table.remove(p.list, i)
			p.yes[plr] = nil
			S.fresh = true
		end
	end
	local n = #p.list
	if n == 0 then p.since, p.go = nil, nil return end
	if not p.since then p.since = now S.fresh = true end
	if n >= p.size then
		if not p.go then p.go = now + T.FULL S.fresh = true end
	else
		local offer, yes = n >= 2 and now - p.since >= T.OFFER, 0
		if offer ~= p.offer then p.offer = offer S.fresh = true end
		for _, plr in p.list do if p.yes[plr] then yes += 1 end end
		if offer and yes * 2 > n then
			if not p.go then p.go = now + 3 S.fresh = true end
		elseif p.go then p.go = nil S.fresh = true end
	end
	if p.go and now >= p.go then
		local list = p.list
		p.list, p.yes, p.since, p.go, p.offer = {}, {}, nil, nil, nil
		S.fresh = true
		S.begin(list)
	end
end
function S.padView()
	local o = {}
	for i, p in S.pads do
		local n, yes, ids = 0, 0, {}
		for k, plr in p.list do ids[k] = plr.UserId if p.yes[plr] then yes += 1 end end
		o[i] = {n = #p.list, since = p.since, go = p.go, offer = p.offer or false, yes = yes, ids = ids}
	end
	return o
end
function S.liveView()                            -- for the big screens
	local o = {}
	for id, m in S.matches do
		if m.state ~= "vote" and m.state ~= "done" then
			local v, list = m:totals(), {}
			for _, i in m:here() do list[#list + 1] = {m.names[tostring(i)], v[i].tags} end
			table.sort(list, function(a, b) return a[2] > b[2] end)
			o[#o + 1] = {id = id, map = m.map, round = m.round, size = m.size, list = list, tagger = m.tagger and m.names[tostring(m.tagger)]}
		end
	end
	table.sort(o, function(a, b) return a.id < b.id end)
	return o
end

-- ------------------------------------------------------------------ what players ask for
local ASK = {}
function ASK.lobby(plr, q)                        -- they are (back) in the lobby
	if q.match then return end
	q.lobby, q.watch, q.run, q.pose = true, nil, nil, nil
	tell(plr, "pads", S.padView(), S.liveView())
end
function ASK.out(plr, q) if not q.match then S.quit(plr) q.lobby, q.pose = false, nil end end
function ASK.quit(plr, q) if q.match or q.watch then S.quit(plr) tell(plr, "home") end end
function ASK.quick(plr, q)                        -- the pad that will start soonest
	if q.match then return end
	local best, score
	for _, p in S.pads do
		local n = #p.list
		local v = if p.go and n >= p.size then -9 else (if n > 0 then 10 - (p.size - n) else 0) - p.size * .1
		if n < p.size and not table.find(p.list, plr) and (not score or v > score) then best, score = p, v end
	end
	if best then tell(plr, "goto", best.i) end
end
function ASK.start(plr) for _, p in S.pads do if table.find(p.list, plr) and p.offer then p.yes[plr] = true S.fresh = true end end end
function ASK.vote(plr, q, k) if q.match then q.match:vote(plr.UserId, k) end end
function ASK.rematch(plr, q) if q.match then q.match:rematch(plr.UserId) end end
function ASK.lunge(plr, q)
	local m = q.match
	if m and m:lunge(plr.UserId, S.now()) then for _, p in people(m) do if p ~= plr then tell(p, "lunge", plr.UserId) end end end
end
function ASK.juke(plr, q)
	local m = q.match
	if m and m:juke(plr.UserId, S.now()) then for _, p in people(m) do if p ~= plr then tell(p, "juke", plr.UserId) end end end
end
function ASK.tag(plr, q, target, seen)
	local m = q.match
	if not m then return end
	if type(target) ~= "number" then return end
	local ok, why = m:tag(plr.UserId, target, seen, S.now())
	if ok then
		for _, p in people(m) do tell(p, "tagged", plr.UserId, target) end
		send(m)
		m.dirty = false
	else
		tell(plr, "notag", target, why)
	end
end
function ASK.watch(plr, q, id)                    -- from the balcony. id: a match, or nothing for the next one
	if q.match then return end
	local ids = {}
	for i, m in S.matches do if m.state ~= "vote" and m.state ~= "done" and m.map then ids[#ids + 1] = i end end
	table.sort(ids)
	if #ids == 0 then return tell(plr, "nowatch") end
	local pick = if type(id) == "number" and table.find(ids, id) then id else ids[1]
	if q.watch and type(id) ~= "number" then for _, i in ids do if i > q.watch.id then pick = i break end end end
	S.quit(plr)
	q.lobby, q.pose, q.watch = false, nil, S.matches[pick]
	local v = q.watch:view()
	v.names = q.watch.names
	tell(plr, "match", v)
end
local LIMIT = 30                                  -- messages a second from one player
function S.ask(plr, what, ...)
	local q = live[plr]
	if not q or type(what) ~= "string" or not ASK[what] then return end
	local now = os.clock()
	if now - (q.askAt or -9) > 1 then q.askAt, q.asks = now, 0 end
	q.asks += 1
	if q.asks > LIMIT then return end
	ASK[what](plr, q, ...)
end

-- a position from a player. true: it may be passed on
function S.moved(plr, q, pose)
	if not q.match then return q.lobby == true end
	local now = S.now()
	if q.match:move(plr.UserId, pose[2], pose[3], pose[4] + pose[6] * .9, now) then return true end
	local p = q.match.p[plr.UserId]
	if p and (p.bad or 0) >= 12 then              -- too far from where they were, again and again: put them back
		p.bad = 0
		local h = p.hist[#p.hist]
		if h then tell(plr, "snap", h[2], h[3], h[4]) end
	end
	return false
end

local slow = 0
function S.step(dt)
	local now = S.now()
	for _, p in S.pads do padStep(p, now) end
	for _, m in S.matches do
		m:step(now)
		if m.miss then for _, p in people(m) do tell(p, "missed", m.miss) end m.miss = nil end
		if m.escaped then local p = Players:GetPlayerByUserId(m.escaped) if p then tell(p, "escape") end m.escaped = nil end
		if m.state == "results" and not m.paid then pay(m) end
		if m.dirty then m.dirty = false if m.state ~= "done" then send(m) end end
		if m.state == "done" then finished(m) end
	end
	slow += dt
	if S.fresh or slow > 2 then
		slow, S.fresh = 0, nil
		local a, b = S.padView(), S.liveView()
		for plr, q in live do if q.lobby then tell(plr, "pads", a, b) end end
	end
end
return S
