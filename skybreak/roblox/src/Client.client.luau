--!nocheck
-- SKYBREAK for Roblox. Movement, levels, poses and level art are generated from the Blender game's own source;
-- this script runs the fixed 60 Hz loop, the camera, the runner and the effects.
local Players, RS, Run = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("RunService")
local StarterGui, GuiService, HttpService = game:GetService("StarterGui"), game:GetService("GuiService"), game:GetService("HttpService")
local Shared = RS:WaitForChild("Skybreak")
local S, Art, Poses = require(Shared.Sim), require(Shared.Art), require(Shared.Poses)
local Moves, Avatar = require(Shared.Moves), require(Shared.Avatar)
local Build, Runner, Input, Ui, Audio = require(Shared.Build), require(Shared.Runner), require(Shared.Input), require(Shared.Ui), require(Shared.Audio)
local Shop, FxConfig, ShopUi = require(Shared.ShopConfig), require(Shared.EffectsConfig), require(Shared.ShopUi)
local Effects, Others = require(Shared.Effects), require(Shared.Others)
local Feel, TagUi = require(Shared.Feel), require(Shared.TagUi)
local Flair, Extras = require(Shared.Flair), require(Shared.Extras)
local Remotes = RS:WaitForChild("Remotes")
local player = Players.LocalPlayer
local V, CF, TAU = Vector3.new, CFrame.new, math.pi * 2
local clamp, sin, cos, exp, rnd = math.clamp, math.sin, math.cos, math.exp, function(a, b) return a + (b - a) * math.random() end
local function wrap(a) return (a + math.pi) % TAU - math.pi end
local function ax(x, y, z, a) return CFrame.fromAxisAngle(V(x, y, z), a) end
local function col(c) return Build.color(c) end
local Index = HttpService:JSONDecode(require(Shared.Index))

pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false) end)
pcall(function() GuiService.TouchControlsEnabled = false end)
if not game:IsLoaded() then game.Loaded:Wait() end
local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Scriptable

local loaded = HttpService:JSONDecode(Remotes.Load:InvokeServer())
local G = {shop = loaded.shop, fails = 0, save = loaded.d, safe = loaded.safe, screen = "menu", back = "menu", yaw = 0, pitch = -.2, roll = 0, tilt = 0, dist = 6, fov = 88, lift = .6, shake = 0, acc = 0, t = 0,
	flash = 0, flashC = Color3.new(1, 1, 1), squash = 1, squashV = 0, phase = 0, face = 0, low = 0, styleN = 0, hangT = 9, landT = 0, side = 0, toastT = 0, toast = "", toastC = Color3.new(1, 1, 1),
	pops = {}, trailT = 0, gap = 99, page = 1, rec = {}, inp = S.Inp.new()}
G.page = (G.save.last - 1) // 10 + 1
local set = G.save.settings

Ui.build(player)
local stage = Instance.new("Folder")
stage.Name, stage.Parent = "Stage", workspace
local nova, ghostly = Runner.new(stage, false), Runner.new(stage, true)
ghostly:hide()

-- ------------------------------------------------------------------ effects
local function neon(shape, size, c)
	local p = Instance.new("Part")
	p.Shape, p.Size, p.Color, p.Material = shape, size, c, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = stage
	return p
end
local shadow = neon(Enum.PartType.Cylinder, V(.06, 2.6, 2.6), Color3.new())
shadow.Material = Enum.Material.SmoothPlastic
local rope = neon(Enum.PartType.Cylinder, V(1, .12, .12), Color3.new(1, 1, 1))
local glow = Instance.new("PointLight")
glow.Range, glow.Brightness, glow.Shadows = 16, 1.3, false
local trail = Instance.new("Trail")
local dress
do
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = V(0, .45, 0), V(0, -.45, 0)
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightEmission, trail.FaceCamera = a, b, .5, 1, true
	trail.Transparency, trail.WidthScale = NumberSequence.new(.45, 1), NumberSequence.new(1, .2)
	trail.MinLength = .05
	-- the player's avatar arrives from the server a moment after joining; NOVA stands in until then, or if it never does
	local mine
	dress = function()
		nova:wear(if set.avatar then mine else nil)
		local c = nova:part("chest")
		glow.Parent, a.Parent, b.Parent, trail.Parent = c, c, c, c
	end
	dress()
	task.spawn(function()
		local box = RS:WaitForChild("Avatars", 20)
		local m = box and box:WaitForChild(tostring(player.UserId), 30)
		if not m then return end
		local ok, a2 = pcall(function() return Avatar.new(m:Clone(), Poses.BONES, stage) end)
		if ok and a2 then
			mine = a2
			mine.limbs = function() G.ik = G.ik or Feel.limbs(mine, Input.device ~= "touch") G:hands(G.ik) end
			dress()
		end
	end)
end
local puffs, puffN = {}, 0
for i = 1, 14 do
	local p = neon(Enum.PartType.Block, V(.2, .2, .2), Color3.new())
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.LightEmission, e.SpreadAngle, e.Texture = false, .8, Vector2.new(180, 180), "rbxasset://textures/particles/sparkles_main.dds"
	e.Transparency, e.Parent = NumberSequence.new(0, 1), p
	puffs[i] = {p, e}
end
-- at: metres. up: upward throw. size and life as in the other versions
local function burst(at, n, c, speed, up, size, life, grav)
	puffN = puffN % #puffs + 1
	local p, e = puffs[puffN][1], puffs[puffN][2]
	if set.effects == 0 then n = math.ceil(n * .3) end
	local K = Build.K
	p.Position = Build.pos(at)
	e.Color, e.Size = ColorSequence.new(c), NumberSequence.new(size * K * 2.6, 0)
	e.Speed, e.Lifetime = NumberRange.new(speed * K * .3, speed * K), NumberRange.new(life * .6, life)
	e.Acceleration = V(0, (up - (grav or 9)) * K, 0)
	e:Emit(if Input.device == "touch" then math.ceil(n * .6) else n)
end

function G:hue()
	local f = function(k) return .55 + .45 * sin(self.t * 5 + k * 2.1) end
	return Color3.new(f(0), f(1), f(2))
end
function G:color()
	local c = Poses.TRAILS[self.save.trail][2]
	return if c then col(c) else self:hue()
end

-- ------------------------------------------------------------------ shop: boosts, shields, checkpoints and trail effects
local PAGES = {shop = true, char = true, season = true, pass = true, askreset = true, vote = true}      -- screens that show what the server knows
local function call(act, key) return Remotes.Shop:InvokeServer(act, key or "") end
function G:take(v)                                -- the server's word on what the player has
	if v then self.shop = v end
	self:power()
end
function G:power()                               -- puts running boosts into the movement
	local p, v = self.p, self.shop
	if not p or not v then return end
	local e = self:stats(p)
	if self.mode ~= "level" then                 -- the lobby and tag: what was bought for the levels stays out of it
		p.sm, p.jm, p.extra = e.speed * (if self.missT > 0 then .6 else 1), e.jump, 0
		return
	end
	local fast, high, more = v.boosts.speed > 0 or v.pass.speed and v.speedOn, v.boosts.jump > 0, v.boosts.air > 0
	p.sm, p.jm = (if fast then Shop.SPEED else 1) * e.speed, (if high then math.sqrt(Shop.JUMP) else 1) * e.jump
	local extra = if more then Shop.AIR_JUMPS else 0
	if extra ~= p.extra then
		p.djump = math.max(0, p.djump + extra - p.extra)
		p.extra = extra
	end
	if self.playing and (fast or high or more) then self.assist = true end
end
function G:sync()                                -- the server only runs boost timers while the level itself is running
	if self.mode ~= "level" then return end
	local on = self.screen == "play" and not self.hold
	if on ~= self.playing then
		self.playing = on
		Remotes.Run:FireServer("play", on)
	end
end
function G:drain(dt)
	local ended
	for k, left in self.shop.boosts do
		if left > 0 then
			self.shop.boosts[k] = math.max(0, left - dt)
			if left <= dt then ended = k end
		end
	end
	if ended then
		Audio.play("slowend")
		self:say(ShopUi.PRODUCT[ended].name:upper() .. " ENDED", Color3.fromRGB(190, 200, 220))
	end
	self:power()
	if self.try then self:trying(dt) end
end
function G:trying(dt)
	self.try.left -= dt
	if self.try.left <= 0 then self:say("TRY-ON OVER", Color3.fromRGB(190, 200, 220)) self.try = nil end
end
function G:pause(on)                             -- freezes the run while a purchase window is open
	if on == (self.hold ~= nil) then return end
	if on and self.screen ~= "play" then return end
	self.hold = if on then 0 else nil
	Input.playing = self.screen == "play" and not on
	Input.clear()
	self:sync()
end
function G:buy(key)                              -- only ever called by a tap or key press on a buy button
	if self.asking then return end
	self.asking = true
	self:pause(true)
	task.spawn(function()
		local ok, a = pcall(call, "robux", key)
		self.asking = nil
		if ok and a.view then self:take(a.view) end
		if not ok or not a.ok then
			self:pause(false)
			self:tell(if ok then a.why else "Try again in a moment", true)
		end
	end)
end
function G:ask(act, key, done)                   -- everything that costs no Robux
	task.spawn(function()
		local ok, a = pcall(call, act, key)
		if ok and a.view then self:take(a.view) end
		if ok and a.ok then
			if done then done() end
		else
			self:tell(if ok and a.why then a.why else "Try again in a moment", true)
		end
		if PAGES[self.screen] then self:draw(true) end
	end)
end
function G:tell(t, bad)
	if self.screen == "season" or self.screen == "pass" then ShopUi.note = t return self:draw(true) end
	if self.screen == "askreset" then Extras.note = t return self:draw(true) end
	if self.screen == "vote" or self.screen == "podium" then return self:draw(true) end
	if self.screen == "play" then self:say(t:upper(), if bad then Color3.fromRGB(255, 170, 120) else Color3.fromRGB(77, 255, 154), 2)
	elseif self.screen == "shop" then ShopUi.note = t self:draw(true) elseif self.screen == "char" then TagUi.note = t self:draw(true) end
end

-- the last platform that is safe to stand on: still, solid, clear of its edges and of anything deadly
function G:footing()
	local p, w = self.p, self.w
	local b = p.ground
	if p.state ~= "ground" or not b or b.motion or b.collapse or (b.belt or 0) ~= 0 or b.kind == "flip" or b.kind == "bounce" or b.kind == "drum" or b.kind == "phase" then return nil end
	local dx, dy = p.x - b.x, p.y - b.y
	local lx, ly = dx * b.c + dy * b.s, dy * b.c - dx * b.s
	local ix, iy = math.max(0, b.hx - .6), math.max(0, b.hy - .6)
	lx, ly = clamp(lx, -ix, ix), clamp(ly, -iy, iy)
	local x, y, z = b.x + lx * b.c - ly * b.s, b.y + lx * b.s + ly * b.c, b.z + b.sl * lx + p.g * b.hz
	for _, k in w:near(x, y) do
		if k.kind == "kill" then
			local ex, ey = x - k.x, y - k.y
			local kx, ky = math.abs(ex * k.c + ey * k.s), math.abs(ey * k.c - ex * k.s)
			local spin = k.motion and k.motion[1] == "spin"
			local hx, hy = if spin then math.sqrt(k.hx ^ 2 + k.hy ^ 2) else k.hx, if spin then math.sqrt(k.hx ^ 2 + k.hy ^ 2) else k.hy
			if kx < hx + k.ext + .9 and ky < hy + k.ext + .9 and math.abs(z + p.g * .9 - k.z) < k.hz + k.ext + 1.2 then return nil end
		end
	end
	if not w:free(x, y, z + p.g * (S.HALF + .02), S.HALF - .02) then return nil end
	local q = w:path_at(p.prog_s + 4)[1]
	local far = math.sqrt((q[1] - x) ^ 2 + (q[2] - y) ^ 2) > .5
	return {pos = {x, y, z}, yaw = if far then math.atan2(q[2] - y, q[1] - x) else p.yaw, g = p.g, cp = p.cp}
end
local function shielded(p, why)                  -- asked before every death; true means it never happened
	if G.screen ~= "play" or G.shop.shields < 1 or G.p ~= p then return false end
	G.shop.shields -= 1
	G.assist = true
	task.spawn(pcall, call, "shield")
	p.here = G.spot or G.lv.cps[p.cp + 1]
	p:spawn()
	p.here = nil
	p.safe_t = Shop.SAFE_TIME
	p.why = why
	p:ev("shield")
	return true
end
local flag = {}
do
	for i, q in {{V(.18, 6, .18), Color3.fromRGB(230, 232, 236), V(0, 3, 0)}, {V(1.9, 1.2, .1), Color3.fromRGB(77, 255, 154), V(1, 5.3, 0)}, {V(1.6, .2, 1.6), Color3.fromRGB(60, 66, 78), V(0, .1, 0)}} do
		local p = neon(Enum.PartType.Block, q[1], q[2])
		if i ~= 2 then p.Material = Enum.Material.SmoothPlastic end
		flag[i] = {p, q[3]}
	end
end
function G:plant(o)                              -- shows the placed checkpoint, or puts it away
	for _, q in flag do q[1].CFrame = if o then CF(Build.pos(V(o.pos[1], o.pos[2], o.pos[3])) + q[2] * V(1, o.g, 1)) else CF(0, 60000, 0) end
end
function G:place()
	local p = self.p
	if self.shop.flags < 1 or p.finished or p.dead > 0 then return end
	local o = self:footing()
	if not o then self:tell("Stand on a safe platform first", true) return end
	self.shop.flags -= 1
	self.assist, p.own, self.fails = true, o, 0
	self:plant(o)
	self:say("YOUR CHECKPOINT", Color3.fromRGB(77, 255, 154))
	Audio.play("checkpoint")
	self:ask("flag")
end
function G:useSkip() self:ask("skip") end        -- a free skip saved from earlier

-- what follows the runner right now: a try-on, else the equipped effect
function G:effect()
	local kind, what = Extras.show(self.screen)
	local key = if self.try then self.try.key elseif kind then (if kind == "fx" then what else "") else self.shop.fxOn
	if key ~= self.fxKey then
		if self.fx then self.fx:destroy() end
		self.fxKey, self.fx = key, nil
		if key ~= "" then self.fx = Effects.new(key, stage, (if Input.device == "touch" then .5 else ({.45, .75, 1})[set.quality + 1]) * (if set.effects == 0 then .4 else 1)) end
	end
	return self.fx
end

-- ------------------------------------------------------------------ levels
local decoded = {}
local function tone(real)                        -- daylight places glow less
	glow.Enabled, glow.Color = not real, G.trim
	rope.Color, rope.Material = if real then Color3.fromRGB(196, 170, 128) else G.accent, if real then Enum.Material.Fabric else Enum.Material.Neon
	trail.LightEmission = if real then 0 else 1
	for _, q in puffs do q[2].LightEmission = if real then .15 else .8 end
end
function G:load(n)
	if self.mode ~= "level" then                 -- out of the lobby
		Others.clear()
		Others.lobby, self.emoting = nil, nil
		Others.role, Input.act, self.match, self.podium = nil, nil, nil, nil
		self:stage(nil)
		self.mode = "level"
	end
	local w = (n - 1) // 10 + 1
	if not decoded[w] then decoded = {[w] = HttpService:JSONDecode(require(Shared["World" .. w]))} end
	local lv = table.clone(decoded[w][(n - 1) % 10 + 1])
	local boxes, rails = {}, {}
	for i, b in lv.boxes do boxes[i] = S.Box.new(table.unpack(b, 1, 15)) end
	for i, r in lv.rails do rails[i] = S.Rail.new(r.pts, r.seg, r.hang) end
	lv.boxes, lv.rails = boxes, rails
	self.lv, self.style = lv, Index.worlds[w][3]
	self.pal = Art.PALETTES[self.style]
	self.trim, self.accent = col(self.pal.trim), col(self.pal.accent)
	if self.view then self.view:destroy() end
	self.view = Build.load(lv, self.style, ({.3, .6, 1})[set.quality + 1] * (if Input.device == "touch" then .5 else 1))
	local real = Build.real(self.style)
	self.real = real
	tone(real)
	Audio.music(w - 1)
	Input.arrange(n)
	self:begin()
end
function G:begin()
	self.w = S.World.new(self.lv)
	self.p = S.Player.new(self.w)
	self.pops, self.rec, self.result, self.toastT, self.acc, self.style1, self.ghost = {}, {}, nil, 0, 0, nil, nil
	self.p.guard, self.spot, self.assist, self.fails, self.playing = shielded, nil, false, 0, nil
	self.tricks = 0
	self:plant(nil)
	self:power()
	if self.fx then self.fx.fin = nil end
	self.view:reset()
	self:look0()
	Ui.card()
	local n = self.lv.n
	if set.ghost and self.save.best[tostring(n)] then
		if self.ghosts and self.ghosts[n] then
			self.ghost = self.ghosts[n]
		else
			task.spawn(function()
				local ok, s = pcall(function() return Remotes.Ghost:InvokeServer(n) end)
				if ok and s and self.lv.n == n then
					local fine, r = pcall(function() return HttpService:JSONDecode(s) end)
					if fine then self.ghost = r self.ghosts = self.ghosts or {} self.ghosts[n] = r end
				end
			end)
		end
	end
end
function G:look0()
	local p = self.p
	self.yaw, self.face, self.pitch, self.roll, self.dist = p.yaw, p.yaw, -.2, 0, 5.6
	self.prev = V(p.x, p.y, p.z)
	Input.look = Vector2.zero
	trail:Clear()
end
function G:play(n)
	if self.match then return end                 -- never out of a match, from its first vote to the podium
	if self.mode ~= "level" or self.lv.n ~= n then self:load(n) else self:begin() end
	self.save.last = n
	Remotes.Run:FireServer("start", n)
	self.playing = true
	self:go("play")
end
function G:restart()
	if not self.p.finished then
		self.p:spawn()
		self.p:ev("respawn")
	end
end

-- ------------------------------------------------------------------ menus
function G:draw(stay)
	Ui.draw(self.screen, {save = self.save, safe = self.safe, index = Index, page = self.page, n = self.lv.n, name = self.lv.name, times = self.lv.times, result = self.result, stay = stay, shop = self.shop, g = self})
end
function G:go(s)
	self.screen, self.hold = s, nil
	if s ~= "shop" and s ~= "season" and s ~= "pass" then ShopUi.note = "" end
	if s == "menu" and self.mode == "level" then return self:home("menu") end      -- the menu belongs to the lobby
	if self.playing ~= nil then self:sync() end
	Input.playing = s == "play"
	Input.clear()
	self:draw()
	Input.show(s == "play")
	Audio.grind(false, 0)
	Audio.pitch(1)
	Audio.volume(if s == "pause" or s == "settings" then .55 else 1)
end
Input.changed = function()
	Ui.device()
	Input.show(G.screen == "play")
	if G.screen ~= "play" and G.lv then
		if Input.device == "pad" then Ui.focus() else GuiService.SelectedObject = nil end
		if G.screen == "controls" or G.screen == "levels" then G:draw(true) end
	end
end
Input.lost = function() if G.screen == "play" and G.mode == "level" then G:go("pause") end end
local function away() G:go(if G.mode == "lobby" then "menu" elseif G.mode == "tag" then "tagpause" else "pause") end
Input.menuKey = function(k)
	if G.hold then
		if k == Enum.KeyCode.ButtonB or k == Enum.KeyCode.P then G:pause(false) end
		return
	end
	if k == Enum.KeyCode.ButtonB or k == Enum.KeyCode.P or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonSelect then
		if G.screen == "pause" or G.screen == "menu" or G.screen == "tagpause" then G:go("play") elseif G.screen == "bot" or G.screen == "askreset" or G.screen ~= "results" and G.screen ~= "vote" and G.screen ~= "podium" then Ui.press("back") end
	elseif k == Enum.KeyCode.Return and Input.device == "keys" then
		if G.screen == "menu" then Ui.press("continue") elseif G.screen == "pause" then G:go("play") elseif G.screen == "results" then Ui.press(if G.lv.n < 100 then "next" else "menu") end
	end
end
local STEP = {mouse = {.2, 3, .1}, shake = {0, 1.5, .25}, tilt = {0, 1.5, .25}, fov = {.8, 1.25, .05}, sfx = {0, 1, .1}, music = {0, 1, .1}, big = {.7, 1.4, .1}}
Ui.press = function(k, v)
	local s = G.save
	if k == "unhold" then G:pause(false) return end
	if k ~= "confirm" and k ~= "resetchar" then Audio.play("ok") end
	if k == "continue" then G:play(math.min(100, s.unlocked))
	elseif k == "season" then
		if G.match then return end
		if G.screen ~= "season" and G.screen ~= "pass" then G.back = if G.screen == "shop" then G.back else G.screen end
		G:go("season")
	elseif k == "pass" then Extras.reward = "p50" G:go("pass")
	elseif k == "reward" then Extras.reward = v ShopUi.note = "" G:draw(true)
	elseif k == "claim" then G:ask("claim", v, function() Audio.play("gem") ShopUi.note = "Added to your locker: SHOP, then TAG" end)
	elseif k == "wear" then G:ask("wear", v)
	elseif k == "tagkind" then Extras.choose(v) ShopUi.note = "" G:draw(true)
	elseif k == "tagpick" then Extras.pick = v ShopUi.note = "" G:draw(true)
	elseif k == "side" then                        -- the small buttons beside the course
		if G.screen ~= "play" or G.hold then return end
		if v == "skip" then if G.lv.n >= 100 then return elseif G.shop.skips > 0 then G:useSkip() elseif ShopUi.PRODUCT.skip.id ~= 0 then G:buy("product:skip") end
		elseif v == "boost" then if ShopUi.PRODUCT.speed.id ~= 0 and not G.shop.pass.speed then G:buy("product:speed") end
		elseif v == "flag" then G:place()
		elseif v == "lobby" then G:home()
		elseif v == "shop" then G.back = "pause" ShopUi.tab = "boosts" G:go("shop") end
	elseif k == "robux" then G:buy(v)
	elseif k == "coins" then G:ask("coins", v, function() Audio.play("gem") ShopUi.note = Extras.name(v) .. " is yours, and equipped" G:draw(true) end)
	elseif k == "equip" then G:ask("equip", v)
	elseif k == "speed" then G:ask("speed")
	elseif k == "use" then
		if v == "skip" then G:useSkip()
		elseif G.back == "pause" then G:go("play") G:place()
		else G:tell("Start a level, then place it with the flag button", true) end
	elseif k == "tab" then ShopUi.tab, ShopUi.note = v, "" G:draw()
	elseif k == "pick" then ShopUi.pick, ShopUi.note = v, "" G:draw(true)
	elseif k == "try" then
		G.try = {key = v, left = FxConfig.TRY_SECONDS}
		if G.back == "pause" or G.mode == "lobby" then G:go("play") else G:play(s.last) end
	elseif k == "levels" or k == "settings" or k == "custom" or k == "controls" or k == "shop" then
		if G.match and (k == "levels" or k == "shop") then return end
		if G.screen == "menu" or G.screen == "pause" or G.screen == "results" or G.screen == "tagpause" or G.screen == "play" then G.back = G.screen end
		if k == "levels" then G.page = if G.mode == "level" then G.lv.world + 1 else (math.min(100, s.unlocked) - 1) // 10 + 1 end
		G:go(k)
	elseif k == "back" then
		if G.screen == "settings" then Remotes.Set:FireServer("settings", set) end
		G:go(if G.screen == "pass" then "season" elseif G.screen == "askreset" then "char" else G.back)
	elseif k == "resume" then G:go("play")
	elseif k == "checkpoint" then G:go("play") G:restart()
	elseif k == "retry" then G:play(G.lv.n)
	elseif k == "next" then G:play(G.lv.n + 1)
	elseif k == "menu" then G:home()
	elseif k == "world" then G.page = v G:draw(true)
	elseif k == "level" then G:play(v)
	elseif k == "quick" or k == "char" or k == "vote" or k == "rematch" or k == "leavematch" or k == "follow" or k == "use" or k == "lobbyshop" or k == "plus" or k == "undo" or k == "confirm" or k == "resetchar" or k == "askreset" or k == "bot" or k == "botgo" or k == "botwait" or k == "switch" or k == "picking" or k == "pickmap" or k == "emote" then G:press(k, v)
	elseif k == "jacket" or k == "trail" then
		s[k] = v
		Remotes.Set:FireServer(k, v)
		G:draw(true)
	elseif k == "tog" then
		if v == "others" then set.others = (set.others + 1) % 3 Others.level = set.others
		elseif v == "avatar" then set.avatar = not set.avatar dress() Remotes.Set:FireServer("settings", set)
		elseif v == "quality" then set.quality = (set.quality + 1) % 3 G.stale = true elseif v == "effects" then set.effects = 1 - set.effects G.fxKey = nil else set[v] = not set[v] end
		if v == "all" then Remotes.Set:FireServer("settings", set) end
		if v == "stats" then G:power() end
		G:draw(true)
	elseif k == "inc" or k == "dec" then
		local q = STEP[v]
		set[v] = math.round(clamp(set[v] + (if k == "inc" then q[3] else -q[3]), q[1], q[2]) * 100) / 100
		Audio.sfx, Audio.mus, Input.big = set.sfx, set.music, set.big
		Audio.volume(.55)
		Input.arrange(G.lv.n)
		G:draw(true)
	end
end

-- ------------------------------------------------------------------ what just happened
function G:say(t, c, s) self.toast, self.toastC, self.toastT = t, c, s or 1.6 end
local ALIAS = {slidejump = {"jump", 1, .85}, mantle = {"vault", .8, 1.1}, railoff = {"release", .6, 1}, fling = {"release", .6, 1.2}, barsdrop = {"release", .6, 1.2},
	bars = {"vault", .9, 1.35}, scale = {"wallrun", .8, 1.2}, leap = {"wallrun", .8, 1.4}, trickstart = {"trick", 1, 1}}
local PURE = {checkpoint = true, gem = true, flow = true, finish = true}
local RGB = Color3.fromRGB
local DUST, SPARK, GOLD = RGB(196, 188, 176), RGB(255, 215, 130), RGB(255, 230, 130)
function G:event(name, val, x, y, z)
	local p, q, r = self.p, V(x, y, z), V(x, y, z + 1)
	local function bump(v) self:bump(v) end
	self:restyle(name, val)
	if self.fx then
		if name == "finish" then
			self.fx:finish(self:where())
		else
			self.fx:event(name, self:where(), val)
		end
	end
	local m = ALIAS[name]
	if m then Audio.play(m[1], m[2], m[3]) elseif name ~= "land" and name ~= "trick" and name ~= "combo_lost" then Audio.play(name, 1, if PURE[name] then 1 else rnd(.96, 1.05)) end
	if name == "jump" or name == "slidejump" then
		self.squashV += 3.2
		burst(q, 6, DUST, 2, .8, .1, .35, 2)
	elseif name == "djump" then
		self.squashV += 2.5
		burst(q, 14, self.trim, 3.4, .4, .08, .4, 2)
	elseif name == "land" then
		local f = math.min(1, val / 9)
		self.squashV -= 2 + 5 * f
		self.landT = if val > 2.2 then .1 + .16 * f else 0
		if val > 3 then bump(.1 * f) Input.rumble(.3 * f, 60) end
		burst(q, math.floor(5 + 12 * f), DUST, 2.2 + 3 * f, .8, .12, .45, 2)
		Audio.play("land", .35 + .65 * f, rnd(.9, 1.1))
	elseif name == "slamhit" or name == "bounce" then
		self.squashV += 5
		bump(if name == "slamhit" or val > 7 then .3 else .08)
		Input.rumble(.8, 140)
		burst(q, 34, self.accent, 8, 3.5, .12, .6, 10)
	elseif name == "rail" then burst(q, 12, SPARK, 4, 3, .05, .4)
	elseif name == "dash" then
		bump(.06)
		Input.rumble(.4, 80)
		burst(r, 18, self.trim, 3.5, 0, .09, .4, 0)
	elseif name == "bars" or name == "fling" then
		self.squashV += 2
		self.hangT = 0
		burst(V(x, y, z + 2.1), 12, self.accent, 2.6, 1.5, .06, .4)
	elseif name == "scale" or name == "leap" then burst(V(x, y, z + .4), 10, DUST, 1.6, 2.2, .08, .4, 4)
	elseif name == "wallrun" or name == "walljump" then burst(V(x, y, z + .3), 10, self.trim, 2.5, 2, .07, .4)
	elseif name == "flip" then self.flash, self.flashC = .35, RGB(210, 140, 255)
	elseif name == "slow" then self.flash, self.flashC = .3, RGB(120, 185, 255)
	elseif name == "crack" then burst(q, 10, RGB(200, 175, 145), 2, 1, .1, .5)
	elseif name == "clean" then
		self.tricks = (self.tricks or 0) + 1
		local h = p.hist
		local l, rep = h[#h], false
		for i = math.max(1, #h - 5), #h - 1 do if h[i] == l then rep = true end end
		table.insert(self.pops, {S.TRICKS[l][1] .. (if rep then "  repeat" else ""), if rep then RGB(170, 170, 187) else RGB(255, 217, 63), 0})
		burst(q, 16, GOLD, 4, 2.5, .07, .5)
	elseif name == "badland" then
		bump(.22)
		Input.rumble(.7, 200)
		table.insert(self.pops, {"BAD LANDING", RGB(255, 106, 90), 0})
	elseif name == "combo_lost" and val > 1 then table.insert(self.pops, {"COMBO LOST", RGB(255, 122, 102), 0})
	elseif name == "flow" then
		self:say("FLOW STATE", RGB(255, 133, 236), 1.2)
		self.flash, self.flashC = .35, RGB(170, 255, 255)
	elseif name == "checkpoint" then
		self.fails, self.p.own = 0, nil
		self:plant(nil)
		self:say("CHECKPOINT", RGB(77, 255, 154))
		burst(r, 40, RGB(120, 255, 180), 6, 5, .08, .8)
		Input.rumble(.25, 90)
	elseif name == "gem" then
		self:say("HIDDEN SHARD", RGB(255, 217, 63), 2.2)
		burst(r, 50, GOLD, 7, 6, .08, 1)
	elseif name == "shield" then
		self:look0()
		self.view:reset()
		self:say(if self.shop.shields > 0 then "SHIELD SAVED YOU   " .. self.shop.shields .. " LEFT" else "LAST SHIELD USED", RGB(120, 200, 255), 2)
		self.flash, self.flashC = .3, RGB(120, 200, 255)
		burst(r, 34, RGB(120, 200, 255), 6, 4, .08, .7)
		Input.rumble(.5, 120)
		Audio.play("checkpoint", 1, .7)
	elseif name == "die" then
		self.fails += 1
		local f = p.why == "fall"
		self.flash, self.flashC = .8, if f then Color3.new() else RGB(255, 60, 60)
		if not f then bump(.35) end
		Input.rumble(.9, 220)
		burst(r, 40, col(Poses.JACKETS[self.save.jacket][2]), 8, 6, .09, .8)
	elseif name == "respawn" then
		self:look0()
		self.dist = 3.5
		self.view:reset()
		burst(q, 24, self.trim, 3, 6, .07, .6, 4)
	elseif name == "finish" and self.screen == "play" then self:finish()
	end
	self.shake = if set.shake > 0 then math.min(self.shake, .5) else 0
end
function G:restyle(name, val)                   -- free style: the next vault, twist, flip or roll
	-- roll out of any real drop, and out of every second slide
	if name == "land" and val > 1.3 and self.p:speed() > 4.5 or name == "slideout" and self.slideN % 2 == 0 and self.p:speed() > 6 then
		self.rollN, self.rolls = (self.rollN or 0) % 2 + 1, (self.rolls or 0) + 1
		self.style1 = {turn = 0, roll = if name == "land" then self.rollN else 3, secs = if name == "land" then .5 else .42, u = 0, name = "roll"}
		Audio.play("vault", .5, .8)
		return
	end
	if name == "roll" or name == "slideout" then return end
	if name == "vault" or name == "mantle" then      -- the vault that suits the obstacle: its height, and the speed it is met at
		local top, sp = self.p.vt or 1, self.p.vsp or 0
		self.styleN += 1
		local q
		if name == "mantle" then q = if sp > 8 then {0, .34, "kong"} else nil
		elseif top <= .75 then q = if sp < 7 then {0, .34, "vault"} elseif sp > 11 and self.styleN % 3 == 0 then {3, .4, "spin"} else {0, .3, "vault"}
		elseif top <= 1.35 then q = if sp > 9 then (if self.styleN % 4 == 0 then {1, .44, "tuck"} else {0, .36, "kong"}) else {0, .38, "vault"}
		else q = if sp > 9 then {0, .42, "kong"} else {0, .46, "tuck"} end
		self.style1 = q and {turn = q[1], secs = q[2], pose = q[3], u = 0, name = "vault"}
		return
	end
	local L = Poses.STYLE[name]
	if L then
		self.styleN += 1
		local q = L[self.styleN % #L + 1]
		self.style1 = {turn = q[1], secs = q[2], pose = q[3], u = 0, name = name}
	end
end
function G:finish()
	local p, n, s = self.p, self.lv.n, self.save
	local k, t = tostring(n), math.round(p.time * 100) / 100
	local old, was, msg = s.best[k], #s.gems, ""
	local isNew = not self.assist and (not old or t < old)
	s.done[k] = true
	local packed
	if isNew then
		s.best[k] = t
		packed = HttpService:JSONEncode(self.rec)
		self.ghosts = self.ghosts or {}
		self.ghosts[n] = self.rec
	end
	if p.gem and not table.find(s.gems, n) then table.insert(s.gems, n) end
	for _, q in {{Poses.JACKETS, Poses.JACKET_NEED, "jacket"}, {Poses.TRAILS, Poses.TRAIL_NEED, "trail"}} do
		for i, c in q[1] do if was < q[2][i] and q[2][i] <= #s.gems then msg = "New " .. q[3] .. " unlocked: " .. c[1] end end
	end
	if n == s.unlocked and n < 100 then
		s.unlocked = n + 1
		if n % 10 == 0 then msg = "WORLD " .. (n // 10 + 1) .. " UNLOCKED: " .. Index.worlds[n // 10 + 1][1]:upper() end
	end
	s.last = math.min(100, n + 1)
	local m = Ui.medal(self.lv.times, t)
	self.result = {assist = self.assist, show = if self.fx and self.fx.fin then 3 else nil, time = t, old = old, isNew = isNew, medal = if self.assist then 5 else m, deaths = p.deaths, combo = p.best_combo, score = p.score, gem = table.find(s.gems, n) ~= nil, unlock = msg}
	Remotes.Finish:FireServer(n, p.time, p.gem, p.score, packed, p.best_combo, p.deaths, self.tricks or 0)
	self.playing = nil
	if p.sk.finisher then self.style1 = {turn = 4, secs = .8, pose = "cork", u = 0, name = "vault"} end      -- the signature finisher
	if m < 5 and not self.assist then Audio.play("medal", .8) end
	self:go("results")
end

-- ------------------------------------------------------------------ news from the server
local GOT = {refund = "You already had that, so you got its price in coins", fx = "It is yours, and equipped"}
local HEAR = {}
function HEAR.xp(q) G.xp, G.xpShown = q, 0 if G.screen == "podium" then G:draw(true) end end      -- what the match paid
function HEAR.closed() if G.hold then G:pause(false) end end
function HEAR.view() end
function HEAR.gift(n)                            -- the season is over: what was earned is handed out
	Audio.play("gem")
	G:say(n .. (if n == 1 then " SEASON REWARD" else " SEASON REWARDS") .. " ADDED TO YOUR LOCKER", Color3.fromRGB(255, 217, 63), 5)
end
function HEAR.reload(text)                       -- the real save has arrived, after a start on a temporary one
	local d = HttpService:JSONDecode(text)
	local keep = d.settings
	for k, v in keep do set[k] = v end
	d.settings = set
	table.clear(G.save)
	for k, v in d do G.save[k] = v end
	G.safe, G.ghosts, G.stale = true, nil, nil
	Audio.sfx, Audio.mus, Input.big, Others.level = set.sfx, set.music, set.big, set.others
	dress()
	G:say("YOUR SAVE HAS LOADED", Color3.fromRGB(77, 255, 154), 4)
	if G.screen ~= "play" then G:draw(true) end
end
function HEAR.got(q)                             -- paid for: works from this moment
	local key = q.reward
	local fx, pass = key:match("^fx:(.+)$"), key:match("^pass:(.+)$")
	local item = if fx then ShopUi.EFFECT[fx] elseif pass then ShopUi.PASS[pass] elseif key:find(":") then {name = Extras.name(key)} else ShopUi.PRODUCT[key]
	Audio.play("gem")
	if key == "reset" then
		TagUi.plan = {0, 0, 0, 0, 0}
		if q.as == "reset" then if G.screen == "askreset" or G.screen == "char" then G:go("char") end G:tell("All your points are back") else G:tell("Saved as a free reset: use it on the character screen") if G.screen == "askreset" then G:draw(true) end end
		return
	end
	if key == "map" then if G.screen == "vote" then Extras.picking = true G:draw(true) else G:tell("Saved: pick a map at your next map vote") end return end
	if key:find("^season:") and q.as == "season" then G:tell("The pass is yours! Every pass reward up to your tier is ready to claim") return end
	if key == "skip" then return end             -- its own news follows if a level is running
	G:tell(if GOT[q.as] then item.name .. ": " .. GOT[q.as] else item.name .. " is yours. Thank you!")
	if key == "flag" and G.screen == "play" and G:footing() then G:place() end
end
function HEAR.skip(n)
	G.save.unlocked = G.shop.unlocked
	if not G.save.done[tostring(n)] then G.save.skipped[tostring(n)] = true end
	if G.lv.n == n and n < 100 then
		G:play(n + 1)
		G:say("LEVEL SKIPPED", Color3.fromRGB(89, 242, 255))
	end
end
function HEAR.result(q)
	local r = G.result
	if not r or G.lv.n ~= q.n then return end
	r.points, r.refused = q.points, q.points == nil
	if r.points and r.points.ups > 0 then G:levelUp2(r.points.ups) end
	if r.points then G:draw(true) end
	if r.refused then G.save.unlocked = G.shop.unlocked end
end
Remotes.State.OnClientEvent:Connect(function(what, v, info)
	G:take(v)
	HEAR[what](info)
	if PAGES[G.screen] and G.screen ~= "vote" then G:draw(true) end
end)
Remotes.Move.OnClientEvent:Connect(function(list)
	if G.screen == "podium" or G.match and G.match.state == "finale" then return end
	Others.receive(list)
	G:seen(list)
end)
-- VIP: a gold name and a tag in the chat
pcall(function()
	game:GetService("TextChatService").OnIncomingMessage = function(m)
		local who = m.TextSource and Players:GetPlayerByUserId(m.TextSource.UserId)
		if not who or not who:GetAttribute("VIP") then return nil end
		local o = Instance.new("TextChatMessageProperties")
		o.PrefixText = '<font color="#FFD750"><b>[VIP]</b> ' .. m.PrefixText .. "</font>"
		return o
	end
end)

-- ------------------------------------------------------------------ the loop
local AIR = {air = true, swing = true, dash = true}
function G:step()
	local p = self.p
	self.prev = V(p.x, p.y, p.z)
	if self.screen == "results" then self.inp:clear() elseif self.auto then self.auto(self.inp) else Input.fill(self.inp, self.yaw, p.g) end
	local slow, arena = p.slow_t > 0, self.mode ~= "level"
	if arena then self:before(self.inp) end
	p:step(self.inp)
	if arena then self:after() end
	if not arena and self.screen == "play" and p.tick % 4 == 0 and not p.finished and #self.rec < 9000 then
		table.insert(self.rec, {math.round(p.x * 20), math.round(p.y * 20), math.round((p.z - p.g * p.H) * 20), math.round(wrap(self.face) * 1000), p.g * (if AIR[p.state] then 2 else 1)})
	end
	if p.tick % 6 == 0 and p.state == "ground" and self.screen == "play" and not arena then self.spot = self:footing() or self.spot end
	if slow and p.slow_t <= 0 then Audio.play("slowend") end
	local e = p.events
	p.events = {}
	for _, q in e do self:event(table.unpack(q)) end
end
function G:look(dt)
	local p, k, L = self.p, .0024 * set.mouse, Input.look
	self.yaw -= L.X * k * p.g
	self.pitch = clamp(self.pitch - L.Y * k * (if set.invert then -1 else 1), -1.35, 1.15)
	Input.look = Vector2.zero
	-- thumbs are busy: let the camera swing in behind the runner once the player stops looking around
	if set.assist and Input.device ~= "keys" and Input.idle > .45 and p:speed() > 4 and p.dead <= 0 then
		local r = clamp((Input.idle - .45) * 1.6, 0, 1) * (if p.state == "rail" or p.state == "wall" then 3 else 2)
		local d = wrap(math.atan2(p.vy, p.vx) - self.yaw)
		if math.abs(d) < 2.4 then self.yaw += d * (1 - exp(-r * dt)) end
		self.pitch += (-.22 - self.pitch) * (1 - exp(-.8 * dt))
	end
end
local SHOW = {menu = true, custom = true, levels = true, settings = true, controls = true, char = true}
function G:frame(dt)
	dt = clamp(dt, 0, .1)
	self.t += dt
	Input.poll(dt)
	if self.mode ~= "level" then
		self:arenaFrame(dt)
		TagUi.tick(self, dt)
		if self.screen == "play" and self.mode == "lobby" and Input.edge.shop then
			Input.edge.shop = nil
			Ui.press("lobbyshop")
		end
	elseif self.screen == "play" and not self.hold then
		for _, k in {"skip", "boost", "flag", "shop"} do
			if Input.edge[k] then
				Input.edge[k] = nil
				Ui.press("side", k)
				break
			end
		end
	end
	if self.screen == "play" and not self.hold then
		if Input.edge.pause then
			Audio.play("ui")
			away()
		elseif Input.edge.restart and self.mode ~= "tag" then
			Input.edge.restart = nil
			self:restart()
		end
	end
	local arena = self.mode ~= "level"
	local live = (arena or self.screen == "play" or self.screen == "results") and not self.hold and not (arena and self.screen == "podium")
	if live and self.screen == "play" then
		self:look(dt)
		if arena then if self.try then self:trying(dt) end else self:drain(dt) end
	end
	if live then
		self.acc += dt
		local n = 0
		while self.acc >= S.DT and n < 6 do
			self.acc -= S.DT
			n += 1
			self:step()
		end
		if n == 6 then self.acc = 0 end
	end
	if self.screen == "results" and self.result then
		Ui.count(self.result, dt, function(u) Audio.play("clean", .5, .8 + u * .3) end)
	end
	if live and self:fielded() then
		self.sendT = (self.sendT or 0) - dt
		if self.sendT <= 0 then
			self.sendT = if self.mode == "tag" then .05 else .1
			self:send()
		end
	end
	self:present(if self.screen == "pause" or self.hold then 0 else dt, if live then math.min(1, self.acc / S.DT) else 1)
	self.flash = math.max(0, self.flash - dt * 3)
	self.toastT -= dt
	for i = #self.pops, 1, -1 do
		self.pops[i][3] += dt
		if self.pops[i][3] > 1.6 then table.remove(self.pops, i) end
	end
	if self.screen == "play" then Ui.hud(self, dt) end
end

-- ------------------------------------------------------------------ picture
function G:present(dt, a)
	local p, w = self.p, self.w
	if self.mode == "tag" and self:arenaPicture(dt) then return end
	local now = V(p.x, p.y, p.z)
	local pos = if (now - self.prev).Magnitude > 4 then now else self.prev:Lerp(now, a)
	self.roll += ((if p.g > 0 then 0 else math.pi) - self.roll) * (1 - exp(-9 * dt))
	local lean = 0
	if p.state == "wall" and p.wn then lean = .22 * clamp(p.wn[1] * sin(self.yaw) - p.wn[2] * cos(self.yaw), -1, 1) * p.g elseif p.state == "rail" then lean = .05 * sin(self.t * 2.5) end
	self.tilt += (lean * set.tilt - self.tilt) * (1 - exp(-8 * dt))
	local show = SHOW[self.screen] and self.mode ~= "tag"
	if show and self.mode ~= "tag" then
		self.yaw = (if self.mode == "lobby" then self.face else self.lv.cps[1].yaw) + 2.75 + .5 * sin(self.t * .22)
		self.pitch = -.12
	end
	local kind, what = Extras.show(self.screen)
	if kind then return self:preview(dt, kind, what) end
	if self.stand then self.stand.Parent = nil self.plate.Parent = nil end
	self:runner(dt, pos)
	self:camera(dt, pos, show)
	self.view:update(w, p, pos, self.eye, self.t, dt)
	self:drawGhost(dt)
	self:effects(pos)
	Others.update(dt, stage, self.eye, Input.device == "touch")
	self:flair(dt, p.dead <= 0)
	Flair.update(dt)
	local fx = self:effect()
	if fx then fx:update(dt, self:where(pos)) end
	Build.flush()
	local k, sp = if p.dead > 0 then 0 else clamp((p:speed() - 13) / 11, 0, 1), self.screen == "play"
	if p.state == "dash" then k = 1 end
	if p.flow_t > 0 then k = math.max(k, .45) end
	Audio.grind(p.state == "rail" and sp, p.rail_v)
	if sp then Audio.pitch(if p.slow_t > 0 then .72 else 1) end
	self.target = if p.can.grapple and #self.lv.anchors > 0 and not self.near then p:best_anchor(cos(self.yaw), sin(self.yaw)) else nil
	self.gap = 99
	local c = self.lv.chase
	if c and w.chase_t >= 0 then self.gap = if c.kind == "lava" then (p:feet() - w:lava_z()) * 3 else p.prog_s - w:chase_s() end
	if self.gap < 12 and sp and set.shake > 0 then self.shake = math.max(self.shake, .05 * (1 - self.gap / 12)) end
	Ui.screen(self, k, if p.flow_t > 0 then self:color() else Color3.new(1, 1, 1), dt)
end

local function trickTurn(n, u)
	local a = TAU * u * u * (3 - 2 * u)
	if n == 1 then return ax(1, 0, 0, -a), "tuck" elseif n == 2 then return ax(1, 0, 0, a), "tuck" elseif n == 3 then return ax(0, 0, 1, a), "spin" end
	local v = V(.35, 1, .25).Unit
	return CFrame.fromAxisAngle(v, a) * ax(0, 0, 1, a), "cork"
end
local MAP = {swing = "grapple", dash = "dash", slam = "slam", climb = "vault"}
-- where the runner is and what they are doing, as the trail effects need it
function G:where(pos)
	local p = self.p
	pos = pos or V(p.x, p.y, p.z)
	local v = V(p.vx, p.vy, p.vu * p.g)
	local live = self.screen == "play" or self.screen == "results"
	local dir = if v.Magnitude > 1 then v.Unit else V(cos(self.face), sin(self.face), 0)
	return {pos = Build.pos(pos), dir = Build.dir(dir), up = V(0, p.g, 0), v = v.Magnitude * Build.K, k = clamp((p:pace() - 4) / 14, 0, 1), flow = p.flow_t > 0, state = p.state,
		wall = if p.state == "wall" and p.wn then Build.dir(V(p.wn[1], p.wn[2], 0)) else nil, on = p.dead <= 0 and live, reach = clamp((self.dist or 5) * Build.K - 4, 3, 13),
		cam = self.eye and Build.pos(self.eye), body = function() return nova:body() end}
end
-- the shop's live preview: a real run with the real effect on a loop of track high above the level, filmed from the side
local ROUND = 34
local STILL = {dance = true, emote = true, card = true, title = true, sound = true, coins = true, effect = true, entrance = true}
function G:preview(dt, kind, what)
	if not self.stand then
		self.stand, self.plate = Instance.new("Folder"), Instance.new("Part")
		self.stand.Name = "Preview"
		for i = 1, 40 do
			local a = i / 40 * TAU
			local p = neon(Enum.PartType.Block, V(ROUND * TAU / 40 * Build.K + .6, .6, 9), if i % 2 == 0 then Color3.fromRGB(44, 48, 62) else Color3.fromRGB(56, 61, 78))
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CF(Build.pos(V(cos(a) * ROUND, sin(a) * ROUND, 400)) - V(0, .3, 0)) * CFrame.Angles(0, a + math.pi / 2, 0)
			p.Parent = self.stand
		end
		-- a name, card or title floats over the runner
		local h = self.plate
		h.Size, h.Transparency, h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch = V(.2, .2, .2), 1, true, false, false, false
		local g, f, t = Instance.new("BillboardGui"), Instance.new("Frame"), Instance.new("TextLabel")
		g.Size, g.LightInfluence, g.AlwaysOnTop, f.Size, f.BorderSizePixel, f.Name = UDim2.fromOffset(220, 48), 0, true, UDim2.fromScale(1, 1), 0, "Card"
		t.Size, t.BackgroundTransparency, t.Font, t.TextSize, t.TextColor3, t.RichText, t.TextStrokeTransparency = UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold, 17, Color3.new(1, 1, 1), true, .4
		t.Parent, f.Parent, g.Parent = f, g, h
		self.plateF, self.plateT = f, t
	end
	self.stand.Parent, self.plate.Parent = stage, stage
	local q = self.show or {t = 0, a = 0, h = 0, v = 0, turn = 0}
	self.show = q
	local still, id = STILL[kind] == true, kind .. what
	if q.id ~= id then                              -- something else was picked: from the start
		q.id, q.t, q.again = id, 0, .5
		for _, c in self.plateF:GetChildren() do if c ~= self.plateT then c:Destroy() end end
		self.plateF.BackgroundTransparency = 1
		if kind == "card" then Flair.card(self.plateF, what) end
		self.plateT.Text = if kind == "title" then player.DisplayName .. '\n<font size="13" color="#ffcf40">' .. ShopUi.ITEM[what].name .. "</font>" else player.DisplayName
	end
	self.plate.Parent = if kind == "card" or kind == "title" then stage else nil
	local pace = if still then 0 else 13
	q.t += dt
	q.a += pace * dt / ROUND
	-- a jump, a double jump and a dash every few seconds, with FLOW STATE in the second half
	local beat, was = q.t % 4, (q.t - dt) % 4
	local function now(t) return not still and beat >= t and (was < t or was > beat) end
	local flow = q.t % 8 > 4 and not still
	if now(1) then q.v = 9 end
	local name = if now(1.5) then "djump" elseif now(3) then "dash" elseif flow and now(.02) then "flow" else nil
	if name == "djump" then q.v = 9 end
	q.v -= 28 * dt
	local fell = q.h
	q.h = math.max(0, q.h + q.v * dt)
	if q.h == 0 then q.v = 0 end
	local air = q.h > .02
	local ride = kind == "ride"
	local feet = V(cos(q.a) * ROUND, sin(q.a) * ROUND, 400 + q.h)
	local dir = V(-sin(q.a), cos(q.a), 0)
	local out = V(cos(q.a), sin(q.a), 0)
	self.phase += pace * dt / 4
	local pose = if kind == "dance" or kind == "emote" then Flair.POSE[what](q.t) elseif still then Poses.idle_pose(self.t) elseif air then Poses.POSES[if q.v > -1.5 then "jump" else "fall"] elseif ride then Poses.POSES.grind elseif kind == "lunge" and beat > 2.4 and beat < 3.4 then Poses.POSES.dash else Moves.run(self.phase, 1.15, flow)
	nova:pose(pose, Poses.scarf_pose(self.t, if still then .1 else 1), math.max(dt, 1e-4), if air then 12 else 30)
	nova:paint(col(Poses.JACKETS[self.save.jacket][2]), self:color())
	nova:place(CF(if ride then feet + V(0, 0, Flair.RIDE_UP) else feet) * ax(0, 0, 1, if still then q.a - math.pi / 2 else q.a), 1, false, if kind == "dance" then "touch" else nil)      -- standing: faces the camera
	nova:fade(0)
	rope.Transparency, shadow.Transparency, trail.Enabled = 1, 1, false
	if self.ghostOn then ghostly:hide() self.ghostOn = false end
	-- the picked cosmetic on top of what is already worn
	self.tryOn = self.tryOn or {}
	table.clear(self.tryOn)
	self.tryOn.outfit = self.shop.on.outfit
	if kind ~= "fx" and kind ~= "coins" then self.tryOn[kind] = what end
	self.extra = self.extra or Flair.new(stage, if Input.device == "touch" then .5 else 1)
	self.extra:follow(dt, nova, {wear = self.tryOn, role = if kind == "tagaura" then "tagger" elseif kind == "runaura" then "runner" else nil, lunge = kind == "lunge" and beat > 2.4 and beat < 3.4, lobby = kind == "pet" or ride, v = pace * Build.K, flow = flow, on = true, ride = ride})
	self.extra:fade(0)
	if kind == "effect" or kind == "entrance" or kind == "sound" then      -- played again every few seconds; a sound only twice
		q.again -= dt
		if q.again <= 0 then
			q.again = 2.6
			if kind == "effect" then Flair.FX[what](Build.pos(feet + V(0, 0, .95))) elseif kind == "entrance" then Flair.enter(what, Build.pos(feet)) elseif q.t < 4 then Flair.sound(what) end
		end
	end
	self.plate.CFrame = CF(Build.pos(feet + V(0, 0, 2.5)))
	Flair.update(dt)
	-- from the side and a little behind, shifted so the runner stands in the free part of the screen
	local view = cam.ViewportSize
	local wide = view.X > view.Y * 1.1
	local mid = feet * V(1, 1, 0) + V(0, 0, 401 + q.h * .5) - dir * (if still then 0 elseif kind == "pet" then .8 else 1.3)
	local eye = mid + out * (if still then 6.4 elseif wide then 8 else 8.6) - dir * (if still then 1 else 2.6) + V(0, 0, if still then .7 else 1.5)
	local at = CFrame.lookAt(Build.pos(eye), Build.pos(mid))
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Scriptable, 50
	local h = 2 * (mid - eye).Magnitude * Build.K * math.tan(math.rad(25))
	cam.CFrame = at * (if wide then CF(-.27 * h * view.X / math.max(1, view.Y), 0, 0) else CF(0, -.3 * h, 0))
	cam.Focus = CF(Build.pos(feet))
	self.eye, self.fov = eye, 70
	local fx = self:effect()
	if fx then
		local s = {pos = Build.pos(feet + V(0, 0, .95)), dir = Build.dir(dir), up = V(0, 1, 0), v = 13 * Build.K, k = .75, flow = flow, state = if air then "air" else "ground", on = true, reach = 17, body = function() return nova:body() end}
		s.side = s.dir:Cross(s.up)
		if name then fx:event(name, s) elseif fell > .02 and not air then fx:event("land", s, 5) end
		fx:update(dt, s)
	end
	Build.flush()
	Ui.screen(self, 0, Color3.new(1, 1, 1), dt)
end
function G:flair(dt, on)                         -- the player's own outfit, auras, pet and board
	if not self.extra then
		if not next(self.shop.on) then return end
		self.extra = Flair.new(stage, if Input.device == "touch" then .5 else 1)
	end
	local p = self.p
	local role = if self.mode == "tag" and self.match and self.match.state ~= "results" then (if self:tagger() then "tagger" else "runner") else nil
	local w = self.shop.on
	self.extra:follow(dt, nova, {wear = w, role = role, lunge = self.lunge ~= nil and self.now() - self.lunge < .4, lobby = self.mode == "lobby", v = p:speed() * Build.K, flow = p.flow_t > 0, on = on, ride = self.riding})
	self.extra:fade(nova.a or 0)
end
function G:runner(dt, pos)
	local p = self.p
	local sp, st, res, P = p:speed(), p.state, self.screen == "results", Poses.POSES
	local h = self.face
	if st == "rail" then h = math.atan2(p.vy, p.vx) elseif res then h = self.face elseif st == "scale" then h = math.atan2(-p.wn[2], -p.wn[1]) elseif sp > .8 then h = math.atan2(p.vy, p.vx) end
	local d = wrap(h - self.face)
	self.face += d * (1 - exp(-15 * dt))
	local pose, rate, flip, side = nil, 16, nil, 0
	local cyc, foot = self.phase, pos - V(0, 0, p.g * p.H)
	if p.trick ~= 0 and st == "air" then
		local u = p.trick_t / S.TRICKS[p.trick][3]
		local name
		flip, name = trickTurn(p.trick, math.min(1, u))
		pose, rate = if u < .82 then P[name] else P.fall, 20
	elseif res then pose = P.cheer
	elseif st == "ground" then
		if p.sliding then
			if not self.wasSlide then self.slideN = (self.slideN or 0) + 1 end
			pose, rate = Moves.slide((self.slideN - 1) % Moves.SLIDES + 1, self.t), 20
			if sp > 5 and dt > 0 and math.random() < 34 * dt then burst(foot, 3, if self.real then DUST else SPARK, 2.4, 1.6 * p.g, if self.real then .16 else .05, .5, 4) end
		elseif p.stumble > 0 then pose = P.stumble
		elseif sp < .9 then pose, rate = Poses.idle_pose(self.t), 10
		else
			self.phase += sp * dt / (2.3 + sp * .13)
			pose, rate = Moves.run(self.phase, math.min(1.3, sp / 11.5), p.flow_t > 0 and sp > 11), 30
			if self.landT > 0 then pose = P.land end
		end
	elseif st == "wall" then
		self.phase += sp * dt / 3.7
		side = p.wn[1] * sin(self.face) - p.wn[2] * cos(self.face)
		pose, rate = Poses.wallrun_pose(self.phase, (if side > 0 then -1 else 1) * p.g), 30
		if dt > 0 and math.random() < .2 then burst(pos + V(-p.wn[1] * .35, -p.wn[2] * .35, -p.g * .8), 2, self.trim, 1, 1.5, .05, .4, 5) end
	elseif st == "rail" then
		pose = P.grind
		if dt > 0 and math.random() < .6 then burst(foot, 3, SPARK, 2.5, 2.5, .045, .4, 12) end
	elseif st == "bars" then
		self.phase += math.abs(p.rail_v) * dt / 3.2
		self.hangT += dt
		pose, rate = Poses.bars_pose(self.phase, math.abs(p.rail_v) / 7), 26
	elseif st == "scale" then
		local v = math.abs(p.vu) + sp
		self.phase += v * dt / 2.6
		pose, rate = Poses.scale_pose(self.phase, v / 4), 26
	else
		pose = P[MAP[st] or (if p.vu > -1.5 then "jump" else "fall")]
		rate = if st == "dash" or st == "climb" or st == "slam" then 24 else 11
	end
	if self.screen ~= "play" and not res and st == "air" then pose = Poses.idle_pose(self.t) end
	-- the lobby: an emote while standing still, and the hoverboard underfoot
	local emote = self.emoting
	if emote then
		emote.left -= dt
		if emote.left <= 0 or sp > .9 or st ~= "ground" then self.emoting = nil else pose, rate = Flair.POSE[emote.key](self.t), 14 end
	end
	self.riding = self.mode == "lobby" and self.shop.on.ride ~= nil and st == "ground" and not p.sliding
	if self.riding and sp > .9 then pose = P.grind end
	if self.wasSlide and not p.sliding and st == "ground" and p.dead <= 0 then self:restyle("slideout") end
	self.wasSlide = p.sliding and st == "ground"
	local o = self.style1
	if o and o.roll then
		o.u += dt / o.secs
		if o.u >= 1 or st ~= "ground" or p.dead > 0 or p.sliding or p.stumble > 0 then
			self.style1 = nil
		else
			pose, rate = Moves.roll(o.u), 28
			flip = Moves.turn(o.roll, o.u)
			if dt > 0 and math.random() < 30 * dt then burst(foot, 2, DUST, 1.8, .9 * p.g, .13, .4, 3) end
		end
	elseif o then
		local free = (if o.name == "vault" or o.name == "roll" then st == "ground" or st == "climb" else st == "air") and not p.sliding
		o.u += dt / o.secs * (if free then 1 else 3)
		if o.u >= 1 or p.trick ~= 0 or p.dead > 0 or not free and o.turn == 0 then
			self.style1 = nil
		else
			if o.turn ~= 0 then flip = trickTurn(o.turn, o.u) end
			if free and o.u < .8 then pose, rate = P[o.pose], 24 end
		end
	end
	self.landT -= dt
	-- lean into the turn like a motorbike, on a spring
	self.bankS = self.bankS or Feel.spring(0, .1)
	self.bankS.Target = if st == "ground" and sp > 3 and not flip then clamp(d * 1.5, -.42, .42) else 0
	self.bank = self.bankS:Update(math.max(dt, 1e-4))
	if math.floor(self.phase * 2) ~= math.floor(cyc * 2) then
		self.side = 1 - self.side
		Audio.play("step" .. self.side, 1, rnd(.85, 1.15) * (if st == "bars" then 1.7 else 1))
	end
	local drag = if st ~= "ground" or sp > 1 then math.min(1, math.sqrt(sp * sp + p.vu * p.vu * .5 + .01) / 11) else .08
	nova:pose(pose, Poses.scarf_pose(self.t, drag, if st ~= "ground" then clamp(-p.vu / 14, -1, 1) else 0, clamp(d * 3, -1, 1)), math.max(dt, 1e-4), rate, flip)
	self.squashV += (1 - self.squash) * 260 * dt
	self.squashV *= exp(-15 * dt)
	self.squash = clamp(self.squash + self.squashV * dt, .72, 1.25)
	local fx, fy = cos(self.face), sin(self.face)
	local roll, ex = ax(fx, fy, 0, self.roll), ax(fx, fy, 0, -self.bank * p.g)
	if st == "swing" and p.anchor then
		local A = self.lv.anchors[p.anchor + 1]
		local v, u = V(A[1], A[2], A[3]) - pos, roll * V(0, 0, 1)
		local c = u:Cross(v)
		if c.Magnitude > 1e-6 then ex = CFrame.fromAxisAngle(c.Unit, .75 * math.atan2(c.Magnitude, u:Dot(v))) end
	elseif st == "wall" then ex = ax(fx, fy, 0, if side > 0 then .16 else -.16)
	elseif st == "bars" then
		ex = ax(fy, -fx, 0, exp(-2.6 * self.hangT) * sin(6.5 * self.hangT + .5) + .26 * sin(self.phase * 2 * TAU) * math.min(1, math.abs(p.rail_v) / 6))
	end
	local q = ex * roll * ax(0, 0, 1, self.face - math.pi / 2)
	local hang = if st == "bars" then S.HANG else 0
	nova:paint(col(Poses.JACKETS[self.save.jacket][2]), self:color())
	if p.dead > 0 then nova:hide() else nova:place(q + pos + V(0, 0, hang + (if self.riding then Flair.RIDE_UP else 0)) - q:VectorToWorldSpace(V(0, 0, 1)) * (p.H + hang), self.squash, st == "bars", if st ~= "ground" then nil elseif p.sliding or self.style1 and self.style1.roll then "touch" else "above") end
	if st == "swing" and p.anchor and p.dead <= 0 then
		local A = self.lv.anchors[p.anchor + 1]
		local a, b = nova:hand(), Build.pos(V(A[1], A[2], A[3]))
		rope.Size = V((b - a).Magnitude, .14, .14)
		rope.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		rope.Transparency = 0
	else
		rope.Transparency = 1
	end
end

-- hands and feet on what they touch. ik: the avatar's limbs, moved a moment before the picture is drawn
function G:hands(ik)
	local p, st, K = self.p, self.p.state, Build.K
	local at = Build.pos(V(p.x, p.y, p.z))
	local function wall(name, k, off)            -- onto the surface of the wall
		local n = Build.dir(V(p.wn[1], p.wn[2], 0))
		local h = ik:at(name)
		local d = (h - at):Dot(n) + S.RADIUS * K - (off or .15)      -- how far this hand is from the wall
		ik:reach(name, h - n * d, if d < 2.6 then k else 0)
	end
	local live = p.dead <= 0 and p.trick == 0 and (self.screen == "play" or SHOW[self.screen])
	local f = Build.dir(V(cos(self.face), sin(self.face), 0))
	if live and st == "wall" and p.wn and not self.style1 then
		local n = Build.dir(V(p.wn[1], p.wn[2], 0))
		local left = f:Cross(V(0, p.g, 0)):Dot(n) > 0          -- which hand is at the wall
		wall(if left then "LeftHand" else "RightHand", .85)
		ik:reach(if left then "RightHand" else "LeftHand", nil, 0)
		wall("LeftFoot", .6, .3) wall("RightFoot", .6, .3)
	elseif live and st == "scale" and p.wn then
		for _, k in {"LeftHand", "RightHand", "LeftFoot", "RightFoot"} do wall(k, .9) end
	elseif live and st == "climb" and p.climb then    -- palms on the top edge
		local c = p.climb
		local top = Build.pos(V(p.x, p.y, c[3][3] - p.g * p.H)).Y
		local u = clamp(1.4 - math.abs(at.Y - top) / K * .7, 0, 1)
		for _, k in {"LeftHand", "RightHand"} do local h = ik:at(k) ik:reach(k, V(h.X, top + p.g * .1, h.Z) + f * .4, u) end
		ik:reach("LeftFoot", nil, 0) ik:reach("RightFoot", nil, 0)
	elseif live and st == "bars" then                -- the hand that holds on holds the bar itself
		local y = at.Y + p.g * (p.H + S.HANG) * K
		for _, k in {"LeftHand", "RightHand"} do local h = ik:at(k) ik:reach(k, V(h.X, y, h.Z), if math.abs(h.Y - y) < 1 then .8 else 0) end
		ik:reach("LeftFoot", nil, 0) ik:reach("RightFoot", nil, 0)
	else
		ik:reach("LeftHand", nil, 0) ik:reach("RightHand", nil, 0)
		-- standing on a slope or a step: each foot finds its own ground
		local still = live and st == "ground" and not p.sliding and p:speed() < .9
		for _, k in {"LeftFoot", "RightFoot"} do
			if still then
				local h = ik:at(k)
				local x, z = p.x + (h.X - at.X) / K, p.y - (h.Z - at.Z) / K
				local far = self.w:raycast({x, z, p.z}, {0, 0, -p.g}, p.H + .5, 0)
				local d = far - p.H                      -- metres below the feet
				ik:reach(k, h - V(0, p.g * d * K, 0), if math.abs(d) < .45 and math.abs(d) > .01 then .9 else 0)
			else ik:reach(k, nil, 0) end
		end
	end
end
function G:camera(dt, pos, show)
	local p = self.p
	local c, s, cr, sr, cp, sp = cos(self.yaw), sin(self.yaw), cos(self.roll), sin(self.roll), cos(self.pitch), sin(self.pitch)
	local f, right, up = V(c, s, 0), V(s * cr, -c * cr, sr), V(-s * sr, c * sr, cr)
	local look, cup = f * cp + up * sp, up * cp - f * sp
	local function ray(o, d, far, pad) return self.w:raycast({o.X, o.Y, o.Z}, {d.X, d.Y, d.Z}, far, pad) end
	self.lift = math.min(math.max(0, ray(pos, up, .62, .3) - .02), self.lift + 2.5 * (if dt > 0 then dt else 1))
	local head = pos + up * self.lift
	local view = cam.ViewportSize
	local asp = view.X / math.max(1, view.Y)
	local want = if show then 3.7 else 5.4 + math.min(1.6, math.max(0, p:speed() - 9) * .12) + (if p.state == "swing" or p.state == "rail" or p.state == "bars" then 1 else 0)
	local sh = if show then (if asp > 1 then -1.35 else 0) else .25
	-- drop the camera under the bars, and close to the ground for slides and rolls
	local low = if p.state == "bars" then 1 elseif p.sliding then .5 elseif self.style1 and self.style1.roll then .34 else 0
	self.lowS, self.fovS = self.lowS or Feel.spring(0, .14), self.fovS or Feel.spring(self.fov, .16)
	self.lowS.Target, self.lowS.SmoothTime = low, if low > self.low then .14 else .36
	self.low = self.lowS:Update(math.max(dt, 1e-4))
	local b = look * -want + up * (if show then .1 else .55 - 1.9 * self.low) + right * sh
	-- under something low, or against it: come down level behind the runner and follow through the gap
	local level = f * -want + up * .22 + right * sh
	local steep, straight = ray(head, b.Unit, b.Magnitude, .28), ray(pos, level.Unit, level.Magnitude, .16)
	local under = not show and (p.sliding and straight > steep * .8 or steep < 2.6 and straight > steep + .3)
	self.flat = (self.flat or 0) + ((if under then 1 else 0) - (self.flat or 0)) * (1 - exp(-(if under then 22 else 4) * dt))
	b, head = b:Lerp(level, self.flat), head:Lerp(pos, self.flat)
	local L, d = b.Magnitude, b.Unit
	local hit = math.max(0, ray(head, d, L, .28 - .12 * self.flat) - .05)
	self.dist = if hit < self.dist then hit else self.dist + (hit - self.dist) * (1 - exp(-6 * dt))
	local eye = head + d * math.min(self.dist, hit)
	if self.shake > .001 then
		local k = self.shake * set.shake * .35
		eye += right * (sin(self.t * 71) * k) + cup * (sin(self.t * 83 + 1) * k)
		self.shake *= exp(-6.5 * dt)
	end
	local j = Feel.shake(math.max(dt, 1e-4)) * set.shake * .5
	eye += right * j.X + cup * j.Y
	self.eye = eye
	nova:fade(if (eye - head).Magnitude < 1.7 then .75 else 0)
	local lp = self.pitch * (1 - .85 * self.flat)          -- look ahead, not at the floor, while down there
	look, cup = f * cos(lp) + up * sin(lp), up * cos(lp) - f * sin(lp)
	local ct, st = cos(self.tilt), sin(self.tilt)
	local R, U = right * ct + cup * st, cup * ct - right * st
	local fov = if show then 70 else 86 + math.min(16, math.max(0, p:speed() - 9) * 1.5) + (if p.flow_t > 0 then 7 else 0) + (if p.state == "dash" then 9 elseif p.sliding then 5 else 0) - (if p.slow_t > 0 then 6 else 0)
	self.fovS.Target = fov
	self.fov = self.fovS:Update(math.max(dt, 1e-4))
	local ty = math.min(.95, math.tan(math.min(130, self.fov * set.fov) * math.pi / 360) / asp)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = math.deg(2 * math.atan(ty))
	local at = CFrame.fromMatrix(Build.pos(eye), Build.dir(R), Build.dir(U), -Build.dir(look))
	if self.screen == "char" and asp <= 1 then at *= CFrame.Angles(-math.atan(.6 * ty), 0, 0) end      -- upright phone: above the page
	cam.CFrame, cam.Focus = at, CF(Build.pos(pos))
end

function G:effects(pos)
	local p = self.p
	local ray = if p.dead > 0 then 26 else self.w:raycast({pos.X, pos.Y, pos.Z}, {0, 0, -p.g}, 26, 0)
	if ray < 26 then
		local k = math.max(0, ray - p.H) / 26
		shadow.Size = V(.06, 2.5 + 3 * k, 2.5 + 3 * k)
		shadow.CFrame = CF(Build.pos(pos - V(0, 0, p.g * (ray - .02)))) * CFrame.Angles(0, 0, math.pi / 2)
		shadow.Transparency = (if self.real then .62 else .45) + .36 * k
	else
		shadow.Transparency = 1
	end
	local flow = p.flow_t > 0
	local wide = if flow then 1 else clamp((p:speed() - 10) / 8, 0, 1) * .5
	trail.Enabled = p.dead <= 0 and wide > .02 and self.screen == "play" and not self.fx
	trail.Color = ColorSequence.new(self:color())
	trail.Transparency = NumberSequence.new(if self.real and not flow then .8 else .45, 1)
	trail.WidthScale = NumberSequence.new(math.max(.02, wide), .1)
end

function G:drawGhost(dt)
	local d, i = self.ghost, self.p.time * 15 + 1
	local k = math.floor(i)
	local a, b = d and d[k], d and d[k + 1]
	if a and b and self.screen == "play" then
		local x, y = V(a[1], a[2], a[3]) / 20, V(b[1], b[2], b[3]) / 20
		local l = if (x - y).Magnitude < 6 then x:Lerp(y, i - k) else x
		if (l - V(self.p.x, self.p.y, self.p.z)).Magnitude > 2.2 then
			ghostly:pose(if math.abs(a[5]) == 2 then Poses.POSES.jump else Poses.run_pose(self.t * 2.7, 1), Poses.scarf_pose(self.t, .9), math.max(dt, 1e-4), 18)
			ghostly:place(CF(l) * ax(0, 0, 1, a[4] / 1000 - math.pi / 2) * ax(0, 1, 0, if a[5] > 0 then 0 else math.pi), 1)
			self.ghostOn = true
			return
		end
	end
	if self.ghostOn then
		self.ghostOn = false
		ghostly:hide()
	end
end

-- ------------------------------------------------------------------ go
Input.connect()
Input.big = set.big
Audio.sfx, Audio.mus = set.sfx, set.music
Others.level = set.others
require(Shared.Mode).install(G, {stage = stage, nova = nova, remotes = Remotes, burst = burst, tone = tone, quiet = function() rope.Transparency, shadow.Transparency, trail.Enabled = 1, 1, false end})
Ui.device()
G:home()                                         -- straight into the lobby
if G.shop.why then G:say(if G.shop.why == "loading" then "YOUR SAVE IS STILL LOADING" elseif G.shop.why == "studio" then "TEST MODE: NOTHING IS SAVED" else "PROGRESS IS NOT BEING SAVED", Color3.fromRGB(255, 170, 120), 6) end
ShopUi.fetch(function() if PAGES[G.screen] then G:draw(true) end end)
GuiService.MenuOpened:Connect(function() if G.screen == "play" and G.mode == "level" then G:go("pause") end end)
cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() Input.arrange(G.lv.n) end)
Run:BindToRenderStep("Skybreak", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if G.stale and G.screen ~= "settings" then      -- a new scenery setting rebuilds the level, but never mid-run
		if G.mode == "lobby" then G.stale, G.mode = nil, "level" G:home(G.screen)
		elseif G.mode == "level" and G.screen ~= "pause" and G.screen ~= "play" then G.stale = nil G:load(G.lv.n) end
	end
	G:frame(dt)
end)
_G.SKYBREAK = G
