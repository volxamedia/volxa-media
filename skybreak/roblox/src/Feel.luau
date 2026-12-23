--!nocheck
-- Small things that make a body feel alive: shake, springs, auras, and hands and feet that find the world.
local Shaker, Spring = require(script.Parent.Lib.CameraShaker), require(script.Parent.Lib.Spring)
local CF, V = CFrame.new, Vector3.new
local Feel = {}

-- ------------------------------------------------------------------ camera shake (Sleitnick's CameraShaker)
local shaker = Shaker.new(Enum.RenderPriority.Camera.Value, function() end)
function Feel.bump(v) shaker:ShakeOnce(math.min(.5, v) * 3.2, 11, .02, .12 + v * .7) end
function Feel.shake(dt) return shaker:Update(dt).Position end
Feel.spring = Spring.new

-- ------------------------------------------------------------------ aura for a maxed stat
function Feel.aura(parent)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.LightEmission, e.Rate, e.Enabled = "Aura", "rbxasset://textures/particles/sparkles_main.dds", 1, 14, false
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(.6, 1.1), NumberRange.new(2, 4), Vector2.new(180, 180)
	e.Size, e.Transparency, e.LockedToPart = NumberSequence.new(.5, 0), NumberSequence.new(.35, 1), false
	e.Parent = parent
	return e
end
function Feel.tint(e, keys, stats)               -- keys: maxed stats, "speed,skills"
	if e:GetAttribute("Keys") == keys then return end
	e:SetAttribute("Keys", keys)
	local c = {}
	for k in keys:gmatch("%a+") do if stats[k] then c[#c + 1] = stats[k].color end end
	e.Enabled = #c > 0
	if #c == 0 then return end
	if #c == 1 then c[2] = c[1] end
	local q = {}
	for i, x in c do q[i] = ColorSequenceKeypoint.new((i - 1) / (#c - 1), x) end
	e.Color = ColorSequence.new(q)
end

-- ------------------------------------------------------------------ hands and feet
-- The avatar's parts are placed by this game, so Roblox's IKControl works on a hidden copy of each limb. Its elbow or
-- knee says which way the real one bends; the exact reach is then solved here, so hands always meet the wall.
local LIMB = {LeftHand = {"LeftUpperArm", "LeftLowerArm"}, RightHand = {"RightUpperArm", "RightLowerArm"}, LeftFoot = {"LeftUpperLeg", "LeftLowerLeg"}, RightFoot = {"RightUpperLeg", "RightLowerLeg"}}
local Ik = {}
Ik.__index = Ik
function Feel.limbs(avatar, controls)            -- controls: use IKControl too
	local ik = setmetatable({a = avatar, id = {}, own = {}, rig = {}, w = {}}, Ik)
	for i, p in avatar.parts do if avatar.joints[i] then ik.id[p.Name] = i ik.own[i] = avatar.joints[i].c1:Inverse() end end
	if controls then for name, q in LIMB do pcall(function() ik.rig[name] = ik:copy(name, q) end) end end
	return ik
end
function Ik:copy(name, q)
	local a, id = self.a, self.id
	local m = Instance.new("Model")
	m.Name = "IK " .. name
	local parts = {}
	for i, n in {"Root", q[1], q[2], name} do
		local p = Instance.new("Part")
		p.Name, p.Transparency, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = n, 1, false, false, false, true
		p.Size = if i == 1 then V(.4, .4, .4) else a.parts[id[n]].Size
		p.CFrame, p.Anchored, p.Parent = CF(), i == 1, m
		parts[i] = p
	end
	for i = 2, 4 do
		local j = Instance.new("Motor6D")
		local s = a.joints[id[parts[i].Name]]
		j.Part0, j.Part1, j.C0, j.C1 = parts[i - 1], parts[i], if i == 2 then CF() else s.c0, s.c1:Inverse()
		j.Parent = parts[i - 1]
	end
	local c, goal = Instance.new("AnimationController"), Instance.new("Attachment")
	Instance.new("Animator").Parent = c
	c.Parent = m
	goal.Name, goal.Parent = "Goal", parts[1]
	local k = Instance.new("IKControl")
	k.Type, k.ChainRoot, k.EndEffector, k.Target = Enum.IKControlType.Position, parts[2], parts[4], goal
	k.SmoothTime, k.Weight, k.Enabled = .05, 1, false
	k.Parent = c
	m.PrimaryPart, m.Parent = parts[1], a.model.Parent
	return {model = m, root = parts[1], mid = parts[3], tip = parts[4], goal = goal, ik = k}
end
local function turn(from, to)
	local c = from:Cross(to)
	if c.Magnitude < 1e-5 or from.Magnitude < 1e-5 or to.Magnitude < 1e-5 then return CF() end
	return CFrame.fromAxisAngle(c.Unit, math.atan2(c.Magnitude, from:Dot(to)))
end
-- name: "LeftHand"... goal: where it should be (studs), k: how much, 0 to 1
function Ik:reach(name, goal, k)
	local w = self.w[name] or 0
	w += ((k or 0) - w) * .3
	self.w[name] = w
	local rig = self.rig[name]
	if w < .03 or not goal then if rig and rig.ik.Enabled then rig.ik.Enabled = false end return end
	local cfs, id, own = self.a.cfs, self.id, self.own
	local u, l, e = id[LIMB[name][1]], id[LIMB[name][2]], id[name]
	local S, K, H = (cfs[u] * own[u]).Position, (cfs[l] * own[l]).Position, (cfs[e] * own[e]).Position
	local a, b = (K - S).Magnitude, (H - K).Magnitude
	local to = H:Lerp(goal, w) - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + .02, (a + b) * .998)
	if to.Magnitude < .01 or a < .05 or b < .05 then return end
	local dir = to.Unit
	local pole = K - S
	if rig then
		rig.ik.Enabled = true
		rig.root.CFrame = CF(S) * cfs[u].Rotation
		rig.goal.CFrame = rig.root.CFrame:ToObjectSpace(CF(S + dir * d))
		-- last frame's answer, if it really got there
		local base = rig.base
		if base and (rig.tip.CFrame.Position - base[2]).Magnitude < .6 then pole = pole:Lerp(rig.mid.CFrame.Position - base[1], .5) end
		rig.base = {S, S + dir * d}
	end
	local side = pole - dir * pole:Dot(dir)
	if side.Magnitude < .02 then side = V(0, 0, 1) - dir * dir.Z if side.Magnitude < .02 then return end end
	local x = (a * a - b * b + d * d) / (2 * d)
	local K2 = S + dir * x + side.Unit * math.sqrt(math.max(0, a * a - x * x))
	local H2 = S + dir * d
	local r1 = turn(K - S, K2 - S)
	local mid = r1 * (H - K)
	local r2 = turn(mid, H2 - K2) * r1
	cfs[u] = CF(S) * r1 * CF(-S) * cfs[u]
	cfs[l] = CF(K2) * r2 * CF(-K) * cfs[l]
	local hold = cfs[e].Rotation
	cfs[e] = CF(H2) * (r2 * hold).Rotation * CF(-own[e].Position)
end
function Ik:at(name) local e = self.id[name] return (self.a.cfs[e] * self.own[e]).Position end
function Ik:destroy() for _, r in self.rig do r.model:Destroy() end self.rig = {} end
return Feel
