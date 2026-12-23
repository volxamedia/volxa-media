--!nocheck
-- The practice opponent. It plays by a player's rules: its body is the same movement code pressed by the same buttons, it
-- has the same stamina and cooldowns, its tags go through the same checks, and it only knows where you were a moment ago.
-- Bot.new(match, id, level name, skill), :step(dt, now) from the server loop.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Skybreak")
local S, T = require(Shared.Sim), require(Shared.TagConfig)
local D, NavA, NavB = require(script.Parent.BotMoves), require(script.Parent.BotNavA), require(script.Parent.BotNavB)
local B = {}
B.__index = B
B.LEVELS = {easy = .12, medium = .5, hard = 1, adaptive = .4}
B.NAME = {easy = "Easy", medium = "Medium", hard = "Hard", adaptive = "Adaptive"}
local sqrt, floor = math.sqrt, math.floor
local function rnd(a, b) return a + (b - a) * math.random() end
local function lerp(a, b, u) return a + (b - a) * u end
local nav = {}
function B.nav(key)                              -- the map's places and links, read once
	if not nav[key] then nav[key] = D.read(NavA[key] or NavB[key]) end
	return nav[key]
end

function B.new(match, id, level, skill)
	return setmetatable({m = match, id = id, level = level, skill = skill or B.LEVELS[level], acc = 0, inp = S.Inp.new(), shut = {}, stam = T.STAMINA.max, rest = 0, stats = {kinds = {}, moves = {}, stuck = 0, worst = 0}}, B)
end
-- what the skill means: seconds of reaction, share of poor choices, pace, how good the aim and timing are
function B:tune()
	local s = self.skill
	self.react, self.err, self.pace, self.think = lerp(.62, .24, s), lerp(.34, .04, s), lerp(.72, 1, s), lerp(.9, .35, s)
end
function B:ready()                               -- the map is known: a body of its own in a world of its own
	local a = self.m.arena
	self.lv, self.w = a.map, S.World.new(a.map)
	self.g = B.nav(T.MAPS[self.m.map].key)
	self.via = {}
end
function B:spawn(s, now)
	self.w.ht = now - self.m.t0
	local p = S.Player.new(self.w)
	p.own = {pos = {s.pos[1], s.pos[2], s.pos[3]}, yaw = s.yaw, g = 1, cp = 0}
	p:spawn()
	p.can.slow = false
	self.p, self.path, self.at, self.o, self.goal, self.stam, self.tired, self.lungeT, self.jukeT = p, nil, nil, nil, nil, T.STAMINA.max, nil, nil, nil
	self.nextSlide, self.low = nil, nil
	self.plan, self.still, self.sx, self.sy, self.sz, self.free, self.hold = 0, 0, p.x, p.y, p.z, nil, rnd(.15, .5)
	table.clear(self.shut)
end
function B:near(x, y, z, body)                   -- the closest place. body: it must also be possible to walk straight there
	local best, d
	for i, q in self.g do
		local e = (q.x - x) ^ 2 + (q.y - y) ^ 2 + 6 * (q.z - z) ^ 2
		if (not d or e < d) and (not body or e < 2.5 or self:clear(x, y, z + .95, q.x, q.y, q.z + .95)) then best, d = i, e end
	end
	return best, d
end
function B:clear(ax, ay, az, bx, by, bz)
	local dx, dy, dz = bx - ax, by - ay, bz - az
	local d = sqrt(dx * dx + dy * dy + dz * dz)
	return d < .05 or self.w:raycast({ax, ay, az}, {dx / d, dy / d, dz / d}, d, .32) >= d - .01
end
-- cheapest way from one place to all others. avoid: a point whose neighbourhood costs more
function B:flood(from, avoid, stop)
	local g, bad, t = self.g, self.shut, self.p.time
	local cost, back, heap, n = {[from] = 0}, {}, {{0, from}}, 1
	local done = {}
	while n > 0 do
		local top = heap[1]
		heap[1] = heap[n] heap[n] = nil n -= 1
		local i = 1
		while true do
			local l, s = i * 2, i
			if l <= n and heap[l][1] < heap[s][1] then s = l end
			if l + 1 <= n and heap[l + 1][1] < heap[s][1] then s = l + 1 end
			if s == i then break end
			heap[i], heap[s] = heap[s], heap[i]
			i = s
		end
		local at = top[2]
		if done[at] then continue end
		done[at] = true
		if at == stop then break end
		for _, l in g[at].out do
			local to = l[1]
			if not done[to] and (bad[l] or -99) < t then
				local c = top[1] + l[3] + (if l[2] == "w" then 0 else .12)
				if avoid then
					local q = g[to]
					local e = (q.x - avoid[1]) ^ 2 + (q.y - avoid[2]) ^ 2 + 3 * (q.z - avoid[3]) ^ 2
					if e < 36 then c += (36 - e) * .06 end
				end
				if not cost[to] or c < cost[to] then
					cost[to], back[to] = c, {at, l}
					n += 1
					heap[n] = {c, to}
					local k = n
					while k > 1 and heap[k // 2][1] > heap[k][1] do heap[k // 2], heap[k] = heap[k], heap[k // 2] k //= 2 end
				end
			end
		end
	end
	return cost, back
end
function B:route(from, to, back)
	local path, i = {}, to
	while i ~= from do
		local q = back[i]
		if not q then return nil end
		table.insert(path, 1, q[2])
		i = q[1]
	end
	return path
end
-- the other player as a person would know them: a moment late, with a guess at where they are heading
function B:see(now)
	local m = self.m
	local id
	for _, i in m:here() do if i ~= self.id then id = i end end
	local r = id and m.p[id]
	if not r or r.out or #r.hist == 0 then return nil end
	local t, h = now - self.react, r.hist
	local a = h[1]
	local b = a
	for _, q in h do if q[1] <= t then a = b b = q end end
	local dt = math.max(.03, b[1] - a[1])
	local lead = self.react * self.skill
	local vx, vy = (b[2] - a[2]) / dt, (b[3] - a[3]) / dt
	return {id = id, x = b[2] + math.clamp(vx, -12, 12) * lead, y = b[3] + math.clamp(vy, -12, 12) * lead, z = b[4] - .9, vx = vx, vy = vy, t = b[1]}
end

function B:think_(now)                           -- where to go next
	local p, m = self.p, self.m
	local foe = self:see(now)
	self.foe = foe
	if not foe or p.state ~= "ground" then return end
	local here = self:near(p.x, p.y, p.z - p.H, true)
	if not here then return end
	if m.tagger == self.id then
		local goal = self:near(math.clamp(foe.x, -self.lv.hx, self.lv.hx), math.clamp(foe.y, -self.lv.hy, self.lv.hy), foe.z)
		if math.random() < self.err * .5 then local q = self.g[goal].out goal = if #q > 0 then q[math.random(#q)][1] else goal end      -- misjudged it
		local _, back = self:flood(here, nil, goal)
		self.goal, self.path = goal, self:route(here, goal, back)
	else
		-- somewhere it reaches well before the tagger does, and not a corner. Poor players look at fewer places
		local them = self:flood((self:near(foe.x, foe.y, foe.z)))
		local mine, back = self:flood(here, {foe.x, foe.y, foe.z})
		local best, v
		for _ = 1, floor(lerp(7, 46, self.skill)) do
			local i = math.random(#self.g)
			local a, b = mine[i], them[i]
			if a and b and a < 6 then
				local q = self.g[i]
				local s = math.min(b - a, 3.5) * 1.6 + math.min(b, 6) * .5 + math.min(#q.out, 10) * .08 + (if q.z > 2 then .5 else 0) + rnd(0, 1 + 4 * self.err) - (if i == here then 1 else 0)
				if not v or s > v then best, v = i, s end
			end
		end
		if best then self.goal, self.path = best, self:route(here, best, back) end
	end
	self.here, self.k, self.at, self.o = here, 1, nil, nil
end

function B:drive(inp)                            -- presses the buttons for this step
	local p, g = self.p, self.g
	local foot = p.z - p.H
	inp:clear()
	inp.sprint = true
	if p.g < 0 then                                -- on the ceiling: to the nearest pad that turns it back
		local best, d
		for _, b in self.lv.boxes do if b.kind == "flip" and b.z > 5 then local e = (b.x - p.x) ^ 2 + (b.y - p.y) ^ 2 if not d or e < d then best, d = b, e end end end
		if best then d = sqrt(d) if d > .05 then inp.wx, inp.wy = (best.x - p.x) / d, (best.y - p.y) / d end if self.still > .5 then inp.jump = true end end
		self.path, self.at = nil, nil
		return
	end
	local foe = self.foe
	-- close and in the open: straight at them
	if self.m.tagger == self.id and foe and not self.o and p.state == "ground" and math.abs(foe.z - foot) < .8 then
		local dx, dy = foe.x - p.x, foe.y - p.y
		local d = sqrt(dx * dx + dy * dy)
		if d < 7 and d > .1 and self:clear(p.x, p.y, p.z, foe.x, foe.y, foe.z + .95) and self:clear(p.x, p.y, foot + .45, foe.x, foe.y, foe.z + .45) then
			inp.wx, inp.wy = dx / d, dy / d
			self.path = nil
			return
		end
	end
	if self.free then                              -- shaking loose
		self.free.t -= 1 / 60
		inp.wx, inp.wy = math.cos(self.free.a), math.sin(self.free.a)
		inp.jump = self.free.t % .4 < .02
		if self.free.t <= 0 then self.free = nil self.plan = 0 end
		return
	end
	local l = self.at
	if not l then
		local path = self.path
		if not path or not path[self.k] then return end
		l = path[self.k]
		local from = g[if self.k > 1 then path[self.k - 1][1] else self.here]
		-- a string of plain steps over open floor is one run
		if l[2] == "w" and p.state == "ground" then
			while path[self.k + 1] and path[self.k + 1][2] == "w" do
				local a, b = g[path[self.k][1]], g[path[self.k + 1][1]]
				if a.z > .1 or b.z > .1 or foot > .1 or not self:clear(p.x, p.y, .45, b.x, b.y, .45) or not self:clear(p.x, p.y, 1.4, b.x, b.y, 1.4) then break end
				self.k += 1
			end
			l = path[self.k]
		elseif (p.x - from.x) ^ 2 + (p.y - from.y) ^ 2 > .5 and not self.o and foot < from.z + .3 and self.stage ~= l then
			-- everything else starts from its own spot
			self.late = (self.late or 0) + 1 / 60
			local d = sqrt((p.x - from.x) ^ 2 + (p.y - from.y) ^ 2)
			inp.wx, inp.wy = (from.x - p.x) / d, (from.y - p.y) / d
			if self.late > 1 then self.late = nil self.stage = l end
			return
		end
		self.late, self.stage = nil, nil
		self.at, self.o = l, {t = 0}
		if l[4] and not self.via[l] then self.via[l] = D.via(self.lv, l[2], l[4], l[5]) end
	end
	local to = g[l[1]]
	D.press(p, inp, l[2], to, self.via[l], self.o)
	-- a long straight run over open floor: people slide through those, for speed and to stay low
	if l[2] == "w" then
		if p.sliding then inp.slide_held = self.low ~= nil and p.time < self.low
		elseif p.state == "ground" and p:speed() > 6.5 and p.time > (self.nextSlide or 0) then
			self.nextSlide = p.time + rnd(1.2, 3.5)
			if (to.x - p.x) ^ 2 + (to.y - p.y) ^ 2 > 20 and math.abs(to.z - foot) < .2 and math.random() > self.err then inp.slide, inp.slide_held, self.low = true, true, p.time + rnd(.25, .5) end
		end
	end
	if self.o.t > .1 and D.there(p, to) then
		self.stats.kinds[l[2]] = (self.stats.kinds[l[2]] or 0) + 1
		self.at, self.o = nil, nil
		self.k += 1
	elseif self.o.t > (if l[2] == "w" then 1.2 + sqrt((to.x - p.x) ^ 2 + (to.y - p.y) ^ 2) / 4 else D.LIMIT[l[2]]) then      -- something is in the way today
		self.shut[l] = p.time + 8
		self.at, self.o, self.path, self.plan = nil, nil, nil, 0
	end
end

function B:one(now)
	local p, m, inp = self.p, self.m, self.inp
	local dt, st = S.DT, T.STAMINA
	local mine = m.tagger == self.id
	self.plan -= dt
	if self.plan <= 0 and (not self.o or self.at and self.at[2] == "w") then
		self.plan = self.think * rnd(.8, 1.3)
		self:think_(now)
		if math.random() < self.err * .35 then self.hold = rnd(.1, .1 + .5 * self.err) end      -- hesitates
	end
	if self.hold and self.hold > 0 and p.state == "ground" and not self.at then self.hold -= dt inp:clear() else self:drive(inp) end
	-- the same stamina as everyone
	if inp.dash and self.stam < st.dash then inp.dash = false end
	if p:speed() > 4 and inp.sprint and not self.tired then
		self.stam -= st.sprint * dt
		self.rest = 0
		if self.stam <= 0 then self.tired = true end
	else
		self.rest += dt
		if self.rest > st.wait then self.stam = math.min(st.max, self.stam + st.regen * dt) end
	end
	if self.tired then inp.sprint = false if self.stam >= st.back then self.tired = nil end end
	p.sm = (if self.missT and now - self.missT < T.MISS_T then T.MISS_K else 1) * self.pace
	-- lunging and juking, seen late like everything else
	local foe = self.foe
	if foe and m.state == "play" and p.state ~= "rail" then
		local dx, dy = foe.x - p.x, foe.y - p.y
		local d = sqrt(dx * dx + dy * dy)
		if mine and d < T.LUNGE_V * T.LUNGE_T * .55 + T.REACH and math.abs(foe.z + .9 - p.z) < 1.4 and now > (self.nextLunge or 0) and self.stam > st.lunge and now - (self.lungeT or -99) > T.LUNGE_CD and self:clear(p.x, p.y, p.z, foe.x, foe.y, foe.z + .9) then
			self.nextLunge = now + rnd(.2, .5 + self.err)
			if math.random() > self.err and m:lunge(self.id, now) then
				self.lungeT, self.dir, self.fresh = now, math.atan2(dy, dx) + rnd(-1, 1) * lerp(.45, .1, self.skill), "lunge"
				self.stam -= st.lunge
			end
		elseif not mine and d < 3.4 and now > (self.nextLunge or 0) and self.stam > st.juke and now - (self.jukeT or -99) > T.JUKE_CD then
			self.nextLunge = now + rnd(.15, .4 + self.err)
			if math.random() > self.err * 1.6 and m:juke(self.id, now) then
				local side = if math.random() < .5 then 1 else -1
				local away = math.atan2(-dy, -dx)
				if self.w:raycast({p.x, p.y, p.z}, {math.cos(away + side * 1.15), math.sin(away + side * 1.15), 0}, 3, .2) < 2.8 then side = -side end
				self.jukeT, self.dir, self.fresh = now, away + side * 1.15, "juke"
				self.stam -= st.juke
				self.plan = .2
			end
		end
	end
	if p.state == "ground" or p.state == "air" then
		local v = if self.lungeT and now - self.lungeT < T.LUNGE_T then T.LUNGE_V elseif self.jukeT and now - self.jukeT < T.JUKE_T then T.JUKE_V else nil
		if v and not (self.at and self.at[2] ~= "w") then p.vx, p.vy = math.cos(self.dir) * v * p.sm, math.sin(self.dir) * v * p.sm end
	end
	local s = self.phase(self.w.ht)
	p.grip = if p.ground and p.ground.ice then .3 elseif self.lv.ice and s == "on" then .22 else 1
	p:step(inp)
	for _, e in p.events do self.stats.moves[e[1]] = (self.stats.moves[e[1]] or 0) + 1 end
	table.clear(p.events)
	-- the room's own rules, as for players
	self.shoved = (self.shoved or 0) - dt
	if self.shoved <= 0 then
		for _, b in self.lv.shove do
			local q = b:pose(self.w.ht)
			local dx, dy, dz = p.x - q[1], p.y - q[2], p.z - q[3]
			local lx, ly = dx * q[4] + dy * q[5], dy * q[4] - dx * q[5]
			if math.abs(lx) < b.hx + .5 and math.abs(ly) < b.hy + .5 and math.abs(dz) < b.hz + p.H then
				local k = if ly >= 0 then 1 else -1
				p.vx, p.vy, p.vu, p.state, p.ground = -q[5] * k * 9, q[4] * k * 9, 5, "air", nil
				self.shoved, self.at, self.o, self.path, self.plan = .6, nil, nil, nil, 0
				break
			end
		end
	end
	local lv = self.lv
	local x, y = math.clamp(p.x, -lv.hx + .3, lv.hx - .3), math.clamp(p.y, -lv.hy + .3, lv.hy - .3)
	if x ~= p.x then p.x, p.vx = x, 0 end
	if y ~= p.y then p.y, p.vy = y, 0 end
	if p:speed() > 1 then self.face = math.atan2(p.vy, p.vx) end
	-- not getting anywhere?
	self.still += dt
	if (p.x - self.sx) ^ 2 + (p.y - self.sy) ^ 2 + (p.z - self.sz) ^ 2 > 1 then self.still, self.sx, self.sy, self.sz = 0, p.x, p.y, p.z end
	self.stats.worst = math.max(self.stats.worst, self.still)
	if self.still > 1.4 and not self.free then
		self.stats.stuck += 1
		if self.at then self.shut[self.at] = p.time + 8 end
		self.at, self.o, self.path = nil, nil, nil
		self.free = {t = rnd(.4, .8), a = rnd(0, 6.28)}
		if self.still > 3 then inp.slide = true end
	end
end
B.phase = require(Shared.Arena).phase
local STATE = {ground = 1, slide = 2, wall = 3, rail = 4, air = 5, bars = 6, scale = 7, dash = 8, swing = 5, climb = 5, slam = 5}

-- real time in, fixed steps out. Returns "lunge" or "juke" when it just did one
function B:step(dt, now)
	local m = self.m
	if m.p[self.id].gone or m.state ~= "head" and m.state ~= "play" and m.state ~= "break" then self.pose = nil return end
	if not self.lv then self:ready() end
	if self.round ~= m.round then
		self.round = m.round
		self:tune()
		self:spawn(m.p[self.id].spawn, now)
	end
	local p = self.p
	local out = m.p[self.id].out or m.state == "break"
	if m.miss == self.id and self.missed ~= self.lungeT then self.missed, self.missT = self.lungeT, now p.vx *= T.MISS_K p.vy *= T.MISS_K end
	local held = m.state == "head" and m.tagger == self.id      -- the tagger waits; the room moves on around it, as for a player
	if not out then
		self.acc = math.min(self.acc + dt, .15)
		while self.acc >= S.DT do
			self.acc -= S.DT
			self.w.ht = now - m.t0 - self.acc - S.DT
			if held then self.inp:clear() p.vx, p.vy = 0, 0 p:step(self.inp) table.clear(p.events) self.sx, self.sy, self.sz = p.x, p.y, p.z else self:one(now) end
		end
		if not held or p.state ~= "ground" then m:move(self.id, p.x, p.y, p.z, now) end
		if m.tagger == self.id and m.state == "play" then self:touch(now) end
	end
	if out then self.pose = nil return end
	local st = if p.sliding then 2 else STATE[p.state] or 5
	self.pose = {self.id, p.x, p.y, p.z - p.g * p.H, ((self.face or 0) + math.pi) % (2 * math.pi) - math.pi, p.g, st, now}
	local did = self.fresh
	self.fresh = nil
	return did
end
-- a touch: seen with a short delay, and checked by the match like anyone's
function B:touch(now)
	if now < (self.nextTouch or 0) then return end
	self.nextTouch = now + .15
	local foe = nil
	for _, id in self.m:here() do if id ~= self.id then foe = id end end
	local h = foe and self.m.p[foe].hist
	if not h or #h == 0 then return end
	local q, p = h[#h], self.p
	local reach = if self.lungeT and now - self.lungeT < T.LUNGE_T + .1 then T.LUNGE else T.REACH
	if (q[2] - p.x) ^ 2 + (q[3] - p.y) ^ 2 + (q[4] - p.z) ^ 2 < reach * reach then self.tagged = self.m:tag(self.id, foe, now - .08, now) and foe or nil end
end
-- adaptive: a little better after losing, a little kinder after winning
function B.adapt(skill, botWon, close) return math.clamp(skill + (if botWon then -.12 else .12) * (if close then .5 else 1), .05, 1) end
return B
