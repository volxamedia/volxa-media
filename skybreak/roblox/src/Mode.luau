--!nocheck
-- The lobby and Parkour Tag on the player's side: walking the arenas, tagging, dodging, stamina, watching, and the
-- slow motion ending. Levels 1 to 100 never come through here. The server decides every tag and every score.
local Players, RS, HttpService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("HttpService")
local P = script.Parent
local S, Art, Poses, Build = require(P.Sim), require(P.Art), require(P.Poses), require(P.Build)
local Arena, Lobby, ArenaView, T, Levels = require(P.Arena), require(P.Lobby), require(P.ArenaView), require(P.TagConfig), require(P.LevelConfig)
local Input, Ui, Audio, Others, ShopUi, Feel, TagUi, Parts = require(P.Input), require(P.Ui), require(P.Audio), require(P.Others), require(P.ShopUi), require(P.Feel), require(P.TagUi), require(P.Parts)
local Flair, Extras, Season = require(P.Flair), require(P.Extras), require(P.SeasonConfig)
local V, CF, RGB, TAU = Vector3.new, CFrame.new, Color3.fromRGB, math.pi * 2
local cos, sin, exp, clamp = math.cos, math.sin, math.exp, math.clamp
local function wrap(a) return (a + math.pi) % TAU - math.pi end
local RED, CYAN, GREEN, GOLD, GREY = RGB(255, 80, 80), RGB(89, 242, 255), RGB(77, 255, 154), RGB(255, 217, 63), RGB(190, 200, 220)
local Mode = {}

function Mode.install(G, o)                      -- o: stage, nova, remotes, burst
	local me, cam, set = Players.LocalPlayer.UserId, workspace.CurrentCamera, G.save.settings
	local stage, nova, burst = o.stage, o.nova, o.burst
	local Call = o.remotes:WaitForChild("Tag")
	local function ask(...) Call:FireServer(...) end
	local function now() return workspace:GetServerTimeNow() end
	G.eventAt, G.list = Arena.phase, function() return Others.list end
	G.now, G.me, G.mode, G.stam, G.missT, G.padV, G.liveV, G.hist, G.stamMax = now, me, "level", 100, 0, {}, {}, {}, 100
	G.near = nil                                 -- the lobby zone or pad the player stands in

	local function mine() return G.match and G.match.byId[me] end
	function G.wearOf(id)
		if id == me then return G.shop.on end
		return if id < 0 then {} else Flair.wear(Players:GetPlayerByUserId(id))
	end
	function G:arena() return self.mode ~= "level" end
	function G:tagger() return self.match ~= nil and self.match.tagger == me end
	-- in the field right now, and allowed to move
	function G:free()
		if self.mode ~= "tag" then return true end
		local m, q = self.match, mine()
		return m ~= nil and q ~= nil and not q.out and not q.gone and (m.state == "play" or m.state == "head" and m.tagger ~= me)
	end
	function G:fielded()                         -- has a body in the field, even if it must wait
		if self.mode ~= "tag" then return true end
		local m, q = self.match, mine()
		return m ~= nil and q ~= nil and not q.out and not q.gone and (m.state == "play" or m.state == "head")
	end
	function G:mapTime() return if self.mode == "tag" and self.match and self.match.t0 then math.max(0, now() - self.match.t0) else now() % 36000 end

	-- ------------------------------------------------------------ going in and out
	local function build(m)
		if G.view then G.view:destroy() end
		G:plant(nil)
		G.lv, G.style, G.pal, G.real, G.ghost, G.result, G.assist = m, "neon", Art.PALETTES.neon, false, nil, nil, false
		m.times, m.name, m.gimmick = {1e9, 1e9, 1e9, 1e9}, m.name or "LOBBY", ""
		G.trim, G.accent = m.pal.trim[1], m.pal.accent[1]
		local small = Input.device == "touch"
		G.view = ArenaView.build(m, {rich = ({.3, .6, 1})[set.quality + 1] * (if small then .6 else 1), small = small or set.quality == 0})
		o.tone(false)
		G.w = S.World.new(m)
		G:body(m.start)
		G.pops, G.rec, G.toastT, G.acc, G.style1, G.fails, G.stam, G.missT, G.lunge, G.juke, G.spec = {}, {}, 0, 0, nil, 0, 100, 0, nil, nil, nil
		Input.arrange(m.n)
	end
	function G:body(s)                           -- a fresh runner at a starting place
		self.w.ht = self:mapTime()
		local p = S.Player.new(self.w)
		p.own = {pos = {s.pos[1], s.pos[2], s.pos[3]}, yaw = s.yaw, g = 1, cp = 0}
		self.p = p
		p:spawn()
		p.events = {}
		p.can.slow = false                       -- the shared clock runs at one speed for everyone
		self:power()
		self:look0()
		if self.fx then self.fx.fin = nil end
	end
	function G:home(screen)
		o.remotes.Run:FireServer("leave")
		self.playing, self.match, self.podium = nil, nil, nil
		self.rival, self.switching, self.emoting, Extras.picking = nil, nil, nil, nil
		Others.lobby = true
		if self.mode ~= "lobby" then
			self.mode = "lobby"
			Others.clear()
			Others.role = nil
			Input.act = nil
			build(Lobby.build(({.3, .6, 1})[set.quality + 1]))
			self.view.found = self.shop.found
			Audio.music(0)
		else self:body(self.lv.start) end
		self:stage(nil)
		ask("lobby")
		self:boards()
		self:go(screen or "play")
		local z = self.shop.season                  -- an end date is announced to everyone who comes in
		if z.on and z.ends and self.told ~= z.ends then self.told = z.ends self:say("SEASON " .. z.id .. " ENDS ON " .. Season.date(z.ends):upper(), GOLD, 5) end
	end

	-- ------------------------------------------------------------ what the stats give, by place
	function G:stats(p)
		local where = if self.mode == "tag" then "tag" elseif self.mode == "lobby" then "free" else "level"
		local c = self.shop.char
		local e = Levels.effects(if where == "level" and set.stats == false then Levels.fresh() else c.stats, where)
		p.ag, p.wt, p.sk = e.agility, e.wall, e.skills
		self.stamMax = T.STAMINA.max * e.stamina
		return e
	end

	-- ------------------------------------------------------------ one step of the movement
	local ACT = {}
	function ACT.lunge(p)
		if now() - (G.lunge or -99) < T.LUNGE_CD or G.stam < T.STAMINA.lunge then return Audio.play("ui", .5, .6) end
		G.lunge, G.lungeDir = now(), if p:speed() > 3 then math.atan2(p.vy, p.vx) else G.yaw
		-- it goes where you look, or to a runner right in front
		local best
		for id, q in Others.list do
			local r = G.match.byId[id]
			if q.pos and r and not r.out then
				local dx, dy = q.pos.X - p.x, q.pos.Y - p.y
				local d, a = math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx)
				if d < 6 and math.abs(wrap(a - G.yaw)) < .6 and (not best or d < best) then best, G.lungeDir = d, a end
			end
		end
		if not best and math.abs(wrap(G.lungeDir - G.yaw)) > 1.2 then G.lungeDir = G.yaw end
		G.stam -= T.STAMINA.lunge
		ask("lunge")
		G.style1 = {turn = 0, secs = T.LUNGE_T + .1, pose = "dash", u = 0, name = "lunge"}
		Audio.play("dash", 1, .85)
		Input.rumble(.5, 90)
		G:bump(.12)
	end
	function ACT.juke(p, inp)
		if now() - (G.juke or -99) < T.JUKE_CD or G.stam < T.STAMINA.juke then return Audio.play("ui", .5, .6) end
		local face = if p:speed() > 1 then math.atan2(p.vy, p.vx) else G.yaw
		local side = inp.wx * -sin(face) + inp.wy * cos(face)
		G.jukeSide = if math.abs(side) > .25 then math.sign(side) else -(G.jukeSide or 1)
		G.juke, G.jukeDir = now(), face + G.jukeSide * 1.15
		G.stam -= T.STAMINA.juke
		ask("juke")
		G.style1 = {turn = 3, secs = .36, pose = "spin", u = 0, name = "juke"}
		Audio.play("walljump", 1, 1.25)
		Input.rumble(.3, 70)
	end
	function G:before(inp)                       -- just before a step, in an arena
		local p, w, lv = self.p, self.w, self.lv
		w.ht = self:mapTime() - self.acc
		if self.screen ~= "play" or not self:free() then
			inp:clear()
			inp.sprint = false
			if self.mode == "tag" and not self:free() then p.vx, p.vy = 0, 0 end
		end
		-- slippery floors
		local s = Arena.phase(w.ht)
		p.grip = if p.ground and p.ground.ice then .3 elseif lv.ice and s == "on" then .22 else 1
		if self.mode ~= "tag" then inp.slow = false return end
		-- stamina: sprinting, dashing, lunging and juking share it; running and every basic move are always there
		local st, dt = T.STAMINA, S.DT
		if inp.slow and self:free() and self.match.state == "play" and p.dead <= 0 then if self:tagger() then ACT.lunge(p) else ACT.juke(p, inp) end end
		inp.slow = false
		if inp.dash then
			if self.stam < st.dash then inp.dash = false elseif p.state == "air" and p.dashes > 0 and p.dash_cd <= 0 then self.stam -= st.dash end
		end
		local run = inp.sprint and (inp.wx ~= 0 or inp.wy ~= 0) and not self.tired
		if run and p:speed() > 4 then
			self.stam -= st.sprint * dt
			self.rest = 0
			if self.stam <= 0 then self.tired = true end
		else
			self.rest = (self.rest or 0) + dt
			if self.rest > st.wait then self.stam += st.regen * dt end
		end
		self.stam = clamp(self.stam, 0, self.stamMax)
		if self.tired then inp.sprint = false if self.stam >= st.back then self.tired = nil end end
		-- a lunge or a juke carries the body for a moment
		local function carry(a, v)
			if p.state == "ground" or p.state == "air" then p.vx, p.vy = cos(a) * v * p.sm, sin(a) * v * p.sm end
		end
		if self.lunge and now() - self.lunge < T.LUNGE_T then carry(self.lungeDir, T.LUNGE_V)
		elseif self.juke and now() - self.juke < T.JUKE_T then carry(self.jukeDir, T.JUKE_V) end
	end
	local shoveT = 0
	function G:after()                           -- just after it
		local p, w, m = self.p, self.w, self.lv
		-- swinging things throw the runner clear instead of hurting them
		shoveT -= S.DT
		if shoveT <= 0 and self:free() then
			for _, b in m.shove do
				local q = b:pose(w.ht)
				local dx, dy, dz = p.x - q[1], p.y - q[2], p.z - q[3]
				local lx, ly = dx * q[4] + dy * q[5], dy * q[4] - dx * q[5]
				if math.abs(lx) < b.hx + .5 and math.abs(ly) < b.hy + .5 and math.abs(dz) < b.hz + p.H then
					local s = if ly >= 0 then 1 else -1
					p.vx, p.vy, p.vu = -q[5] * s * 9, q[4] * s * 9, 5
					p.state, p.ground = "air", nil
					shoveT = .6
					self:bump(.3)
					Audio.play("bonk")
					Input.rumble(.6, 120)
					break
				end
			end
		end
		-- nobody leaves the room, whatever happens
		local x, y = clamp(p.x, -m.hx + .3, m.hx - .3), clamp(p.y, -m.hy + .3, m.hy - .3)
		if x ~= p.x then p.x, p.vx = x, 0 end
		if y ~= p.y then p.y, p.vy = y, 0 end
		if p.z < -1 or p.z ~= p.z then p:spawn() end
		if self.missT > 0 then
			self.missT -= S.DT
			if self.missT <= 0 then self:power() end
		end
		if self.mode == "tag" and self.match and self.match.state == "play" and self:tagger() then self:reach() end
	end
	local tried = {}
	function G:reach()                           -- touching a runner: tell the server who, and when it was seen
		local p, t = self.p, now()
		local far = if self.lunge and t - self.lunge < T.LUNGE_T + .1 then T.LUNGE else T.REACH
		for id, q in Others.list do
			local r = self.match.byId[id]
			if r and not r.out and not r.gone and q.pos and q.stamp and t - (tried[id] or -9) > .15 then
				local dx, dy, dz = q.pos.X - p.x, q.pos.Y - p.y, q.pos.Z + q.b[6] * .9 - p.z
				local d = math.sqrt(dx * dx + dy * dy + dz * dz)
				if d < far and (d < .3 or self.w:raycast({p.x, p.y, p.z}, {dx / d, dy / d, dz / d}, d, 0) >= d - .02) then
					tried[id] = t
					self:send(true)
					ask("tag", id, q.stamp)
				end
			end
		end
	end

	-- ------------------------------------------------------------ the match
	function G:bump(v) if set.shake > 0 then Feel.bump(v) end end
	local function name(id) return G.match and G.match.names[tostring(id)] or "Player" end
	G.nameOf = name
	function G:follow(step)                      -- who to watch: the next player still in the round
		local ids = {}
		for _, q in self.match.players do if q.id ~= me and not q.gone and not q.out then ids[#ids + 1] = q.id end end
		if #ids == 0 then self.spec = nil return end
		local i = table.find(ids, self.spec)
		if i and step == 0 then return end
		self.spec = ids[((i or 0) - 1 + (if i then step else 1)) % #ids + 1]
		local f = Others.list[self.spec]
		if f and f.face then self.yaw = f.face end
	end
	local TAGPLAY = {load = true, head = true, play = true, ["break"] = true, finale = true}
	function G:onMatch(v)
		local was = self.match
		v.byId = {}
		for _, q in v.players do v.byId[q.id] = q end
		self.match = v
		Others.lobby = nil
		if not v.bot then self.rival, self.switching = nil, nil end
		self.watching = v.byId[me] == nil
		if v.state == "vote" then
			self.podium = nil
			self:stage(nil)
			if self.screen ~= "vote" then Audio.play("checkpoint") self:go("vote") else self:draw(true) end
			return
		end
		if TAGPLAY[v.state] and (self.mode ~= "tag" or self.mapOf ~= v.id) then
			self.mode, self.mapOf, self.podium = "tag", v.id, nil
			Others.clear()
			Others.role = function(id) return if self.match and self.match.tagger == id then "tagger" else "runner" end
			Input.act = true
			self.hist, self.round = {}, nil
			local d = T.MAPS[v.map]
			local m = Arena.build(d.key, v.size)
			m.name = d.name:upper()
			build(m)
			Audio.music(({0, 1, 1, 8, 4, 5, 2, 6, 3, 9})[v.map])
			self:go("play")
			self:say(d.name:upper(), CYAN, 3)
		end
		if v.state == "head" and self.round ~= v.round then
			if v.round == 1 then                     -- match entrances
				for _, q in v.players do
					local key = G.wearOf(q.id).entrance
					if key and q.spawn and (q.id == me or set.others > 0) then Flair.enter(key, Build.pos(V(q.spawn.pos[1], q.spawn.pos[2], q.spawn.pos[3]))) end
				end
			end
			self.round, self.spec, self.lunge, self.juke, self.missT, self.tired, self.stam = v.round, nil, nil, nil, 0, nil, self.stamMax
			local q = v.byId[me]
			if q and q.spawn then self:body(q.spawn) end
			if self.screen ~= "play" then self:go("play") end
			if not q then self:say("ROUND " .. v.round, CYAN, 2)
			elseif v.tagger == me then self:say("YOU ARE THE TAGGER", RED, 2.6) Audio.play("slam")
			else self:say("RUN!  " .. name(v.tagger):upper() .. " IS THE TAGGER", CYAN, 2.6) Audio.play("flow", .7) end
		end
		if was and was.id == v.id and was.state ~= v.state then
			if v.state == "play" then
				Audio.play("rail", 1, .7)
				if v.tagger == me then self:say("GO GET THEM", RED, 1.4) end
			elseif v.state == "break" then
				Audio.play("medal", .6)
				self:say("ROUND OVER", GOLD, 2)
			elseif v.state == "finale" then self.replay = {t = 0} self:say("FINAL TAG", GOLD, 2.2) Audio.play("slow")
			end
		end
		if not self:fielded() and TAGPLAY[v.state] then self:follow(0) end
		if v.state == "results" then
			if self.screen ~= "podium" then
				self.replay = nil
				self.xpShown = 0
				self:stage(v)
				Audio.play(if v.result and table.find(v.result.winners, me) then "finish" else "medal")
				self:go("podium")
			else self:draw(true) end
		end
	end
	local HEAR = {}
	function HEAR.match(v) G:onMatch(v) end
	function HEAR.home() G:home() end
	function HEAR.pads(a, b)
		local mineNow
		for i, q in a do if table.find(q.ids, me) then mineNow = i end end
		if mineNow and mineNow ~= G.onPad then Audio.play("ok") end
		G.onPad, G.padV, G.liveV = mineNow, a, b
		if G.mode == "lobby" then G:boards() end
	end
	HEAR["goto"] = function(i)                    -- quick play: straight onto the best pad
		if G.mode ~= "lobby" then return end
		local pad = Lobby.PADS[i]
		local k = 0
		if G.padV[i] then k = G.padV[i].n end
		local p = G.p
		p.here = {pos = {pad.x + .9 * cos(k * 1.1), pad.y + .9 * sin(k * 1.1), 0}, yaw = pad.a + math.pi, g = 1}
		p:spawn()
		p.here = nil
		G:look0()
		G:go("play")
		G:say(({[2] = "1 V 1", [3] = "1 V 2", [4] = "1 V 3", [5] = "1 V 4", [6] = "1 V 5"})[pad.size] .. " PAD", CYAN, 1.6)
		Audio.play("dash")
	end
	function HEAR.tagged(by, target)
		local q = Others.list[target]
		local at = if target == me then V(G.p.x, G.p.y, G.p.z) elseif q and q.pos then q.pos + V(0, 0, 1) else nil
		local wear = G.wearOf(by)                 -- the tagger's own effect and sound
		if at and wear.effect and Flair.FX[wear.effect] and (by == me or set.others > 0) then Flair.FX[wear.effect](Build.pos(at)) elseif at then burst(at, 46, RED, 8, 5, .1, .8) end
		local rang = wear.sound ~= nil and Flair.sound(wear.sound)
		if by == me then
			G:say("TAGGED " .. name(target):upper() .. "!", GREEN, 1.6)
			if not rang then Audio.play("gem") end
			G:bump(.3)
			Input.rumble(.9, 200)
			if G.shop.char.stats.skills >= Levels.STAT_MAX then      -- the signature finisher: a flourish of your own
				G.style1 = {turn = 4, secs = .6, pose = "cork", u = 0, name = "finisher"}
				burst(V(G.p.x, G.p.y, G.p.z), 60, G:color(), 9, 6, .1, 1)
			end
		elseif target == me then
			G:say("TAGGED BY " .. name(by):upper(), RED, 2)
			G.flash, G.flashC = .5, RED
			if not rang then Audio.play("die") end
			G:bump(.4)
			Input.rumble(1, 260)
		else
			table.insert(G.pops, {name(by) .. " tagged " .. name(target), RED, 0})
			if not rang then Audio.play("clean", .6) end
		end
		if q and G.match and G.match.state ~= "finale" then Others.drop(target, q) end
	end
	function HEAR.notag() end
	function HEAR.missed(id)
		if id ~= me then return end
		G.missT = T.MISS_T
		G:power()
		G.p.vx *= T.MISS_K
		G.p.vy *= T.MISS_K
		G:say("MISSED", GREY, .9)
		Audio.play("badland", .7)
	end
	function HEAR.escape() G:say("CLOSE ESCAPE  +" .. Levels.XP.escape .. " XP", GOLD, 1.5) Audio.play("clean") end
	function HEAR.lunge(id) local q = Others.list[id] if q then q.lungeT = Others.now + T.LUNGE_T Audio.play("dash", .5, .8) end end
	function HEAR.juke(id) local q = Others.list[id] if q then q.lungeT = Others.now + T.JUKE_T Audio.play("walljump", .5, 1.3) end end
	function HEAR.snap(x, y, z)
		local p = G.p
		p.x, p.y, p.z, p.vx, p.vy, p.vu, p.state, p.ground = x, y, z, 0, 0, 0, "air", nil
		G.prev = V(x, y, z)
	end
	function HEAR.rival(name)
		G.rival = name
		G:say(name:upper() .. " WANTS TO PLAY", GREEN, 2.4)
		Audio.play("checkpoint")
		if G.screen == "podium" or G.screen == "tagpause" then G:draw(true) end
	end
	function HEAR.switching() G.switching = true G:say("SWITCHING AFTER THIS ROUND", GREEN, 2) if G.screen == "tagpause" then G:draw(true) end end
	function HEAR.nopick() Extras.picking = nil if G.screen == "vote" then G:draw(true) end end
	function HEAR.emote(id, key)
		local q = Others.list[id]
		if q and Flair.POSE[key] then q.emote, q.emoteT = key, Flair.EMOTE_T end
		if G.podium then for i, who in G.podium do local s = G.view.statues["p" .. i] if who == id and s then s.emote, s.emoteT = key, Flair.EMOTE_T end end end
	end
	function HEAR.nowatch() G:say("NO MATCHES RIGHT NOW", GREY, 1.6) end
	Call.OnClientEvent:Connect(function(what, ...) if HEAR[what] then HEAR[what](...) end end)
	function G:seen(list)                         -- positions of the others: kept for the replay of the last tag
		if self.mode ~= "tag" then return end
		for _, q in list do
			local h = self.hist[q[1]] or {}
			self.hist[q[1]] = h
			h[#h + 1] = q
			if #h > 60 then table.remove(h, 1) end
		end
	end
	local sent = 0
	function G:send(quick)
		local p = self.p
		local st = if p.dead > 0 then "dead" elseif p.sliding then "slide" else p.state
		local n = (Others.STATE[st] or 5) + (if p.flow_t > 0 then 10 else 0)
		o.remotes.Move:FireServer(p.x, p.y, p.z - p.g * p.H, wrap(self.face), p.g, n)
		if self.mode == "tag" and not quick then self:seen({{me, p.x, p.y, p.z - p.g * p.H, wrap(self.face), p.g, n, now()}}) end
	end

	-- ------------------------------------------------------------ every frame
	local function key(k) if Input.edge[k] then Input.edge[k] = nil return true end return false end
	function G:arenaFrame(dt)
		-- the character level badge and the big moment, but never in the middle of a match
		if self.mode == "lobby" and self.xp and self.xp.ups > 0 and not self.xp.rang and self.screen == "play" then self.xp.rang = true self:levelUp() end
		if self.screen ~= "play" then return end
		if self.mode == "lobby" then
			local p = self.p
			local x, y, z = p.x, p.y, p.z - p.H
			self.near = nil
			for _, q in Lobby.ZONES do if (q.x - x) ^ 2 + (q.y - y) ^ 2 < q.r ^ 2 and math.abs(q.z - z) < 1.8 then self.near = q end end
			if key("quick") or Input.device == "pad" and key("restart") then self:press("quick") return end
			if key("char") then self:press("char") return end
			local offer = self.onPad and self.padV[self.onPad] and self.padV[self.onPad].offer
			if key("levels") then Ui.press("levels") return end
			if key("cont") then Ui.press("continue") return end
			if key("season") then Ui.press("season") return end
			if key("emote") then self:press("emote") end
			local bot = self.onPad and self.padV[self.onPad] and self.padV[self.onPad].bot
			if bot and (key("skip") or Input.device == "pad" and key("trick2")) then self:press("botwait") return end
			if (self.near or offer or bot) and Input.edge.grapple then
				key("grapple")
				self:press("use")
				return
			end
			for i, c in Lobby.COINS do
				if not self.shop.found[tostring(i)] and (c[1] - x) ^ 2 + (c[2] - y) ^ 2 + (c[3] - z) ^ 2 < 2.6 and not (self.grab and self.grab[i]) then
					self.grab = self.grab or {}
					self.grab[i] = true
					self:send()
					burst(V(c[1], c[2], c[3] + 1), 40, GOLD, 6, 6, .08, .9)
					Audio.play("gem")
					self:say("HIDDEN COIN  +" .. Lobby.COIN_VALUE, GOLD, 1.8)
					self:ask("found", tostring(i), function() self.view.found = self.shop.found end)
				end
			end
		elseif self.rival and not self.switching and (key("skip") or Input.device == "pad" and key("trick2")) then self:press("switch")
		elseif not self:fielded() and self.match then
			if key("jump") then self:follow(1) elseif key("slide") then self:follow(-1) end
		end
		if self.lobbyT == nil or self.t - self.lobbyT > .25 then self.lobbyT = self.t if self.mode == "lobby" then self:boards() end end
	end
	function G:press(k, v)                        -- buttons of the lobby and the match
		if k == "quick" then
			if self.mode ~= "lobby" then self:home() end
			ask("quick")
		elseif k == "lobbyshop" then self.back = "play" ShopUi.tab = "boosts" self:go("shop")
		elseif k == "plus" then
			local c, n = self.shop.char, 0
			for _, x in TagUi.plan do n += x end
			if n < c.level - Levels.spent(c.stats) and c.stats[Levels.STATS[v].key] + TagUi.plan[v] < Levels.STAT_MAX then TagUi.plan[v] += 1 TagUi.note = "" self:draw(true) end
		elseif k == "undo" then TagUi.plan = {0, 0, 0, 0, 0} self:draw(true)
		elseif k == "confirm" then
			local was = table.clone(self.shop.char.stats)
			self:ask("upgrade", table.concat(TagUi.plan, ","), function()
				TagUi.plan, TagUi.note = {0, 0, 0, 0, 0}, "Upgraded!"
				for _, s in Levels.STATS do if was[s.key] < Levels.STAT_MAX and self.shop.char.stats[s.key] >= Levels.STAT_MAX then TagUi.note = s.name .. " IS MAXED: you now have its aura" end end
				Audio.play("gem")
				burst(V(self.p.x, self.p.y, self.p.z), 50, GOLD, 6, 5, .09, 1)
			end)
		elseif k == "resetchar" then self:ask("reset", "", function() TagUi.plan, TagUi.note = {0, 0, 0, 0, 0}, "All points are back" Audio.play("flow") self:go("char") end)
		elseif k == "askreset" then Extras.note = nil self:go("askreset")
		elseif k == "bot" then
			if self.mode == "tag" then return end
			self.back = "play"
			self:go("bot")
		elseif k == "botgo" then ask("bot", v) self:go("play") self:say("GETTING THE BOT READY", CYAN, 1.6)
		elseif k == "botwait" then ask("wait") if self.onPad and self.padV[self.onPad] then self.padV[self.onPad].bot = false end
		elseif k == "switch" then ask("switch")
		elseif k == "picking" then Extras.picking = true self:draw(true)
		elseif k == "pickmap" then ask("map", v) Extras.picking = nil
		elseif k == "emote" then
			local e = v or self.shop.on.emote
			if not e or not Flair.POSE[e] or self.mode == "tag" and self.screen ~= "podium" then return end
			if self.screen == "shop" then self:go("play") end
			self.emoting = {key = e, left = Flair.EMOTE_T}
			ask("emote", e)
			HEAR.emote(me, e)
		elseif k == "vote" then ask("vote", v) if self.match then self.voted = v end
		elseif k == "rematch" then ask("rematch")
		elseif k == "leavematch" then ask("quit")
		elseif k == "start" then ask("start") self:say("READY TO START", GREEN, 1.4)
		elseif k == "follow" then if self.match then self:follow(v) end
		elseif k == "char" then
			if self.mode == "tag" then return end
			if self.screen == "play" or self.screen == "menu" or self.screen == "results" or self.screen == "pause" then self.back = self.screen end
			TagUi.plan, TagUi.note = {0, 0, 0, 0, 0}, ""
			self:go("char")
		elseif k == "use" then
			local z = self.near
			if self.onPad and self.padV[self.onPad] and self.padV[self.onPad].offer then return self:press("start") end
			if self.onPad and self.padV[self.onPad] and self.padV[self.onPad].bot then return self:press("bot") end
			if not z then return end
			Audio.play("ok")
			if z.key == "watch" then ask("watch") return end
			self.back = "play"
			if z.key == "char" then self:press("char")
			elseif z.key == "bot" then self:press("bot")
			elseif z.key == "levels" then self.page = (self.save.last - 1) // 10 + 1 self:go("levels")
			else ShopUi.tab = if z.key == "tryon" then "effects" else "boosts" self:go("shop") end
		end
	end
	function G:levelUp2(n) self.ups = (self.ups or 0) + n self:levelUp() end      -- on the results screen of a level
	function G:levelUp()
		local n = self.ups or (self.xp and self.xp.ups) or 1
		self.ups = nil
		self.burstT = 2.6
		self:say("LEVEL UP!  +" .. n .. (if n == 1 then " POINT" else " POINTS"), GOLD, 3)
		self.flash, self.flashC = .3, GOLD
		Audio.play("finish", .8, 1.2)
		local p = if self.podium then {x = 0, y = 1, z = 421.5} else self.p
		for i = 0, 2 do burst(V(p.x, p.y, p.z + i * .5), 40, if i == 1 then CYAN else GOLD, 7, 6, .1, 1.1) end
	end

	-- ------------------------------------------------------------ boards, signs and statues in the lobby
	local read
	function G:boards()
		local v = self.view
		if self.mode ~= "lobby" or not v or not v.write then return end
		TagUi.signs(self, v, Lobby)
		local s = RS:FindFirstChild("SkybreakBoards")
		if s and (s.Value ~= read or v.fresh == nil) and s.Value ~= "" then
			read, v.fresh = s.Value, true
			local ok, b = pcall(function() return HttpService:JSONDecode(s.Value) end)
			if ok then TagUi.boards(v, b) end
		end
		local box = RS:FindFirstChild("Podium")
		for i, at in self.lv.podium do v:statue(i, box and box:FindFirstChild(tostring(i)), V(at[1], at[2], at[3]), math.pi / 2) end
	end

	-- ------------------------------------------------------------ the podium after a match, high above the arena
	local HIGH = 420
	function G:stage(v)
		if self.pod then self.pod:Destroy() self.pod = nil end
		for i = 1, 3 do local s = self.view and self.view.statues and self.view.statues["p" .. i] if s then s.run:hide() if s.flair then s.flair:destroy() end self.view.statues["p" .. i] = nil end end
		self.podium = nil
		if not v or not v.result then return end
		local f, p, pal = Instance.new("Folder"), Parts.new(), Lobby.PAL
		f.Name = "Podium"
		p:cyl({0, 0, HIGH - .2}, 7, .2, "dark", 32)
		for i = 0, 2 do p:ring({0, 0, HIGH + .02}, 6.6 - i * .8, .08, if i % 2 == 0 then "accent" else "trim", 0, 40, true) end
		for i = 0, 8 do local a = math.pi * (.1 + i * .1) p:box({6.4 * cos(a), 6.4 * sin(a), HIGH + 2.4}, {.12, .12, 2.4}, if i % 2 == 0 then "trim" else "accent") end
		local spot = {{0, 1.5, "gold"}, {-2.4, 1, "silver"}, {2.4, .65, "bronze"}}
		for _, q in spot do p:box({q[1], 1, HIGH + q[2] / 2}, {1.1, 1.1, q[2] / 2}, q[3]) p:box({q[1], -.12, HIGH + q[2] / 2}, {1.12, .03, q[2] / 2 - .1}, "dark") end
		for _, q in p.list do Build.part(q, pal, f, false) end
		f.Parent = stage
		self.pod = f
		local box = RS:FindFirstChild("Avatars")
		self.podium = {}
		for i = 1, math.min(3, #v.result.places) do
			local id = v.result.places[i].id
			local m = box and box:FindFirstChild(tostring(id))
			self.view:statue("p" .. i, m, V(spot[i][1], 1, HIGH + spot[i][2]), -math.pi / 2, if i == 1 or v.result.places[i].place == 1 then "cheer" else "idle", G.wearOf(id))
			self.podium[i] = id
		end
	end

	-- ------------------------------------------------------------ pictures that are not the runner's own
	local function film(eye, at, fov, dt)
		cam.CameraType, cam.FieldOfView = Enum.CameraType.Scriptable, fov
		cam.CFrame, cam.Focus = CFrame.lookAt(Build.pos(eye), Build.pos(at)), CF(Build.pos(at))
		G.eye = eye
	end
	local function clear(from, dir, far) return math.max(.6, G.w:raycast({from.X, from.Y, from.Z}, {dir.X, dir.Y, dir.Z}, far, .25) - .1) end
	local function hideSelf() nova:hide() o.quiet() G:flair(0, false) end
	-- true: the picture is done. Otherwise the normal camera behind the runner takes it
	function G:arenaPicture(dt)
		local m = self.match
		local small = Input.device == "touch"
		if self.mode ~= "tag" or not m then return false end
		if self.screen == "podium" and self.podium then
			hideSelf()
			Others.clear()
			local wide = cam.ViewportSize.X > cam.ViewportSize.Y * 1.1
			local a = -math.pi / 2 + .3 * sin(self.t * .35)
			local r = if wide then 9.5 else 13
			local at = V(0, 1, HIGH + 1.5)
			film(at + V(cos(a) * r, sin(a) * r, 1.4), at, 50)
			local h = 2 * r * Build.K * math.tan(math.rad(25))      -- into the half of the screen the results leave free
			cam.CFrame *= if wide then CFrame.new(-.25 * h * cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y), 0, 0) else CFrame.new(0, -.3 * h, 0)
		elseif m.state == "finale" and self.replay and m.final then
			hideSelf()
			local q, f = self.replay, m.final
			q.t += dt
			local t = f.t - .85 + q.t * .42         -- the last second again, at 40% speed
			local at
			for id, h in self.hist do
				local a, b
				for i = 1, #h - 1 do if h[i][8] <= t and h[i + 1][8] >= t then a, b = h[i], h[i + 1] end end
				if not a then a, b = h[#h], h[#h] if #h > 0 and h[1][8] > t then a, b = h[1], h[1] end end
				if a and (id == f.tagger or id == f.target or not (m.byId[id] or {out = true}).out) then
					local g = math.max(.03, b[8] - a[8])
					local x = Others.list[id] or {}
					Others.list[id] = x
					x.a, x.b, x.gap, x.at, x.seen = a, b, g, clamp((t - a[8]) / g, 0, 1) * g - dt * .42, Others.now
					local pos = V(a[2], a[3], a[4]):Lerp(V(b[2], b[3], b[4]), clamp((t - a[8]) / g, 0, 1))
					if id == f.target then at = if at then (at + pos) / 2 else pos elseif id == f.tagger then at = if at then (at + pos) / 2 else pos end
				end
			end
			if at then
				at += V(0, 0, 1)
				q.at = if q.at then q.at:Lerp(at, 1 - exp(-6 * dt)) else at
				local a = self.yaw + .8 + q.t * .5
				local d = V(cos(a), sin(a), .28).Unit
				film(q.at + d * clear(q.at, d, 4.6 - q.t * .5), q.at, 62 - q.t * 5)
			end
			dt *= .42
		elseif not self:fielded() or self.watching then
			hideSelf()
			local f = self.spec and Others.list[self.spec]
			if f and f.pos and m.state ~= "break" and m.state ~= "load" then
				-- behind the player being watched; the mouse or stick still looks around
				if Input.idle > .8 then self.yaw += wrap(f.face - self.yaw) * (1 - exp(-3 * dt)) end
				local head = f.pos + V(0, 0, 1.5 * f.b[6])
				self.at = if self.at and (self.at - head).Magnitude < 6 then self.at:Lerp(head, 1 - exp(-14 * dt)) else head
				local c = cos(self.pitch)
				local d = V(-cos(self.yaw) * c, -sin(self.yaw) * c, .12 - sin(self.pitch)).Unit
				film(self.at + d * clear(self.at, d, 5.2), self.at, 74)
			else                                      -- between rounds: a slow look over the whole map
				self.at = nil
				local a, L = self.t * .16, self.lv
				local at = V(cos(a) * -L.hx * .3, sin(a) * -L.hy * .3, 1.5)
				film(V(cos(a) * L.hx * .8, sin(a) * L.hy * .8, L.hz - 1.3), at, 74)
				if m.state == "load" and not self.spec then self:follow(0) end
			end
		else self.at = nil return false end
		self.view:update(self.w, self.p, Vector3.zero, self.eye, self.t, dt)
		Others.update(dt, stage, self.eye, small)
		Build.flush()
		self.target = nil
		Ui.screen(self, 0, Color3.new(1, 1, 1), dt)
		return true
	end
end
return Mode
