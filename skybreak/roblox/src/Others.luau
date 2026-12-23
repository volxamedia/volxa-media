--!nocheck
-- The other players on the same level: their avatars, names and trail effects, drawn from positions the server passes on.
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Poses, Moves, Build = require(script.Parent.Poses), require(script.Parent.Moves), require(script.Parent.Build)
local Runner, Avatar, Effects = require(script.Parent.Runner), require(script.Parent.Avatar), require(script.Parent.Effects)
local Flair = require(script.Parent.Flair)
local Feel, LevelConfig = require(script.Parent.Feel), require(script.Parent.LevelConfig)
local V, CF = Vector3.new, CFrame.new
local Others = {level = 2, list = {}, now = 0}       -- level: 0 no effects, 1 reduced, 2 full
Others.STATE = {ground = 1, slide = 2, wall = 3, rail = 4, air = 5, bars = 6, scale = 7, dash = 8, dead = 9}      -- plus 10 in FLOW STATE

local function tag(plr, parent)
	local p = Instance.new("Part")
	p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = V(.2, .2, .2), 1, true, false, false, false
	local g, t = Instance.new("BillboardGui"), Instance.new("TextLabel")
	g.Size, g.MaxDistance, g.LightInfluence = UDim2.fromOffset(200, 40), 220, 0
	t.Size, t.BackgroundTransparency, t.Font, t.TextSize, t.TextStrokeTransparency = UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold, 14, .4
	t.RichText = true
	t.Parent, g.Parent, p.Parent = g, p, parent
	return p, t, g
end
function Others.receive(list)
	for _, q in list do
		local o = Others.list[q[1]]
		if not o then o = {} Others.list[q[1]] = o end
		-- the server's clock on each position says how far apart they are
		o.gap = if o.b and q[8] and o.b[8] then math.clamp(q[8] - o.b[8], .03, .3) else .1
		o.a, o.b, o.at, o.seen = o.b, q, 0, Others.now
	end
end
function Others.clear() for id, o in Others.list do Others.drop(id, o) end end
function Others.drop(id, o)
	if o.run then o.run:hide() o.run.model:Destroy() end
	if o.mine then o.mine.model:Destroy() end
	if o.fx then o.fx:destroy() end
	if o.flair then o.flair:destroy() end
	if o.tag then o.tag:Destroy() end
	Others.list[id] = nil
end
local BOT = {GetAttribute = function() return nil end}      -- the practice opponent: NOVA in warning colours, and always labelled
BOT.DisplayName = "BOT"
local function dressUp(o, id, stage)
	o.plr = if id < 0 then BOT else Players:GetPlayerByUserId(id)
	if not o.plr then return false end
	o.run, o.face, o.phase = Runner.new(stage, false), 0, 0
	o.tag, o.text, o.gui = tag(o.plr, stage)
	local box = RS:FindFirstChild("Avatars")
	local m = box and box:FindFirstChild(tostring(id))
	if m then
		local ok, a = pcall(function() return Avatar.new(m:Clone(), Poses.BONES, stage) end)
		if ok and a then o.mine = a o.run:wear(a) end
	end
	o.aura = Feel.aura(o.run:part("chest"))
	if id < 0 then o.run:paint(Color3.fromRGB(255, 150, 40), Color3.fromRGB(255, 220, 60)) end
	return true
end
function Others.update(dt, stage, eye, small)
	Others.now += dt
	local n = 0
	for id, o in Others.list do
		n += 1
		if Others.now - o.seen > 2 or n > (if Others.role then 8 elseif small then 5 else 10) or not o.run and not dressUp(o, id, stage) then Others.drop(id, o) continue end
		o.at += dt
		local a, b = o.a or o.b, o.b
		local p, q = V(a[2], a[3], a[4]), V(b[2], b[3], b[4])
		local far = (p - q).Magnitude > 8
		local pos = if far then q else p:Lerp(q, math.min(1.3, o.at / o.gap))
		o.pos, o.stamp = pos, if b[8] then (if a[8] and not far then a[8] + (b[8] - a[8]) * math.min(1.3, o.at / o.gap) else b[8]) else nil
		local v = if far then Vector3.zero else (q - p) / o.gap
		o.v = if o.v then o.v:Lerp(v, 1 - math.exp(-8 * dt)) else v
		o.face += ((b[5] - o.face + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-12 * dt))
		local g, flow, st = b[6], b[7] > 10, (b[7] - 1) % 10 + 1
		local flat = V(o.v.X, o.v.Y, 0).Magnitude
		local S, pose, hang = Others.STATE, nil, 0
		if st == S.slide then pose = Moves.slide(1, Others.now)
		elseif st == S.wall then o.phase += flat * dt / 3.7 pose = Poses.wallrun_pose(o.phase, g)
		elseif st == S.rail then pose = Poses.POSES.grind
		elseif st == S.bars then o.phase += flat * dt / 3.2 pose, hang = Poses.bars_pose(o.phase, flat / 7), 1.22
		elseif st == S.scale then o.phase += o.v.Magnitude * dt / 2.6 pose = Poses.scale_pose(o.phase, 1)
		elseif st == S.air or st == S.dash then pose = Poses.POSES[if o.v.Z * g > -1.5 then "jump" else "fall"]
		elseif flat < .9 then pose = Poses.idle_pose(Others.now)
		else o.phase += flat * dt / (2.3 + flat * .13) pose = Moves.run(o.phase, math.min(1.3, flat / 11.5), flow and flat > 11) end
		if o.lungeT and o.lungeT > Others.now then pose = Poses.POSES.dash end
		local wear = Flair.wear(o.plr)
		if o.emote then                              -- standing still and dancing
			o.emoteT -= dt
			if o.emoteT <= 0 or flat > .9 or st ~= S.ground then o.emote = nil else pose = Flair.POSE[o.emote](Others.now) end
		end
		local ride = Others.role == nil and Others.lobby and wear.ride ~= nil and st == S.ground
		if ride and flat > .9 then pose = Poses.POSES.grind end
		o.run:pose(pose, Poses.scarf_pose(Others.now, math.min(1, flat / 11 + .1)), math.max(dt, 1e-4), 20)
		local away = (pos - eye).Magnitude
		if st == S.dead or away < 1.6 then o.run:hide()
		else o.run:place(CF(if ride then pos + V(0, 0, Flair.RIDE_UP) else pos) * CFrame.fromAxisAngle(V(0, 0, 1), o.face - math.pi / 2) * CFrame.fromAxisAngle(V(0, 1, 0), if g > 0 then 0 else math.pi), 1, hang > 0, if st == S.slide then "touch" else nil) end
		if next(wear) and not o.flair then o.flair = Flair.new(stage, if small then .4 else .7) end
		if o.flair then
			local w = wear
			if Others.level == 0 then w = {outfit = wear.outfit, pet = wear.pet, ride = wear.ride} end
			o.flair:follow(dt, o.run, {wear = w, role = Others.role and Others.role(id), lunge = o.lungeT ~= nil and o.lungeT > Others.now, lobby = Others.lobby, v = o.v.Magnitude * Build.K, flow = flow, on = st ~= S.dead and away >= 1.6 and away < 90, ride = ride})
		end
		local vip = o.plr:GetAttribute("VIP")
		o.text.Text, o.text.TextColor3 = (if vip then "👑 " else "") .. o.plr.DisplayName, if vip then Color3.fromRGB(255, 215, 80) else Color3.new(1, 1, 1)
		if Others.role then                          -- a tag match: who is who can be read from anywhere
			local role = Others.role(id)
			o.text.TextColor3 = if role == "tagger" then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(89, 242, 255)
			if role == "tagger" then o.text.Text = "TAGGER  " .. o.plr.DisplayName end
		else o.text.Text ..= "  <font size=\"11\">LV " .. (o.plr:GetAttribute("Char") or 1) .. "</font>" end
		local title = Flair.title(wear)
		if title then o.text.Text ..= '\n<font size="11" color="#ffcf40">' .. title .. "</font>" end
		o.gui.AlwaysOnTop = Others.role ~= nil
		Feel.tint(o.aura, if Others.level > 0 and away < 60 then o.plr:GetAttribute("Aura") or "" else "", LevelConfig.STAT)
		o.tag.CFrame = CF(Build.pos(pos + V(0, 0, 2.3 * g)))
		-- their effect: less detail far away, and only as much as the setting allows
		local want = o.plr:GetAttribute("Effect") or ""
		local detail = if Others.level == 0 or want == "" or away > 90 then 0 elseif Others.level == 1 or small or away > 35 then .2 else .5
		if o.key ~= want or o.detail ~= detail and Others.now > (o.next or 0) then
			if o.fx then o.fx:destroy() o.fx = nil end
			o.key, o.detail, o.next = want, detail, Others.now + 3
			if detail > 0 then o.fx = Effects.new(want, stage, detail) end
		end
		if o.fx then
			local dir = Build.dir(if o.v.Magnitude > 1 then o.v.Unit else V(math.cos(o.face), math.sin(o.face), 0))
			local name = nil
			for k, i in S do if i == st then name = k end end
			local sp = {pos = Build.pos(pos + V(0, 0, .95 * g)), dir = dir, up = V(0, g, 0), v = o.v.Magnitude * Build.K, k = math.clamp(flat / 16, 0, 1), flow = flow, state = name, on = st ~= S.dead, cam = Build.pos(eye),
				reach = 18, body = function() return o.run:body() end}
			if name ~= o.was then
				if name == "dash" then o.fx:event("dash", sp) elseif o.was == "air" and name == "ground" then o.fx:event("land", sp, 4) end
				o.was = name
			end
			o.fx:update(dt, sp)
		end
	end
end
return Others
