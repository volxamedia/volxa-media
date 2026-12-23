--!nocheck
-- The player's own Roblox avatar, posed by this game's animation. Every body part is placed directly from the
-- R15 rig's own joint attachments, so any avatar shape, clothing and accessories work.
local Build = require(script.Parent.Build)
local CF, V = CFrame.new, Vector3.new
local Avatar = {}
Avatar.__index = Avatar
local TURN = CFrame.fromMatrix(Vector3.zero, V(1, 0, 0), V(0, 0, -1), V(0, 1, 0))      -- game axes to Roblox axes
local BACK = TURN:Inverse()

-- part, parent part, joint attachment, bones that turn it
local RIG = {
	{"LowerTorso", nil, "RootRigAttachment", {"root"}}, {"UpperTorso", "LowerTorso", "WaistRigAttachment", {"spine", "chest"}}, {"Head", "UpperTorso", "NeckRigAttachment", {"head"}},
}
for _, q in {{"Left", ".L"}, {"Right", ".R"}} do
	local s, b = q[1], q[2]
	for _, j in {{"UpperArm", "UpperTorso", "Shoulder", "arm"}, {"LowerArm", "UpperArm", "Elbow", "fore"}, {"Hand", "LowerArm", "Wrist", "hand"},
		{"UpperLeg", "LowerTorso", "Hip", "thigh"}, {"LowerLeg", "UpperLeg", "Knee", "shin"}, {"Foot", "LowerLeg", "Ankle", "foot"}} do
		table.insert(RIG, {s .. j[1], if j[2]:find("Torso") then j[2] else s .. j[2], s .. j[3] .. "RigAttachment", {j[4] .. b}})
	end
end

-- model: an R15 character. Returns nil when it is not a complete one
function Avatar.new(model, bones, parent)
	local a = setmetatable({model = model, joints = {}, parts = {}, cfs = {}, rel = {}}, Avatar)
	local index = {}
	for i, b in bones do index[b[1]] = i end
	local at = {}
	for i, q in RIG do
		local p, up = model:FindFirstChild(q[1]), q[2] and model:FindFirstChild(q[2])
		local own = p and p:FindFirstChild(q[3])
		local base = up and up:FindFirstChild(q[3])
		if not own or q[2] and not base then return nil end
		local use = {}
		for k, b in q[4] do use[k] = index[b] end
		at[q[1]] = i
		a.joints[i] = {up = q[2] and at[q[2]], c0 = if base then base.CFrame else CF(), c1 = own.CFrame:Inverse(), bones = use}
		a.parts[i] = p
	end
	-- hats, hair, bags and layered clothes follow the body part they are attached to
	for _, acc in model:GetChildren() do
		local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if h then
			local rel, to
			for _, t in h:GetChildren() do
				if t:IsA("Attachment") and not rel then
					for i in RIG do
						local o = a.parts[i]:FindFirstChild(t.Name)
						if o and o:IsA("Attachment") then rel, to = o.CFrame * t.CFrame:Inverse(), i break end
					end
				end
			end
			local w = h:FindFirstChildWhichIsA("Weld")
			if not rel and w and w.Part1 and at[w.Part1.Name] then rel, to = w.C1 * w.C0:Inverse(), at[w.Part1.Name] end
			if rel then
				table.insert(a.parts, h)
				a.rel[#a.parts] = {to, rel}
			else
				acc:Destroy()
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then d:Destroy()
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then d.Enabled = false      -- this game places every part itself
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = true, false, false, false, true
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck, hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false, false
		hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	-- stand it up once to find how far the hips are above the soles
	a.hip = 0
	a:solve(CF(), nil, 0)
	local low, high = 0, 0
	for i, p in a.parts do
		if i <= #RIG then low, high = math.min(low, a.cfs[i].Y - p.Size.Y / 2), math.max(high, a.cfs[i].Y + p.Size.Y / 2) end
	end
	a.hip, a.tall = -low, high - low
	a.hands = {at.LeftHand, at.RightHand}
	a.chest = model.UpperTorso
	model.Name = "Runner"
	model.Parent = parent
	return a
end

function Avatar:solve(base, cur, z)
	local cfs = self.cfs
	for i, j in self.joints do
		local q = CF()
		if cur then for _, b in j.bones do q *= cur[b] end end
		local from = if j.up then cfs[j.up] * j.c0 else base * CF(0, self.hip + z, 0)
		cfs[i] = from * (TURN * q * BACK) * j.c1
	end
	for i, r in self.rel do cfs[i] = cfs[r[1]] * r[2] end
end

-- model: feet, in game space. reach: height the hands must have (hanging from bars), studs above the feet
function Avatar:place(model, cur, z, reach, ground)
	local base = Build.cf(model) * BACK
	self:solve(base, cur, z * Build.K * self.hip / (.95 * Build.K))
	if reach then
		local up = -1e9
		for _, i in self.hands do up = math.max(up, base:PointToObjectSpace(self.cfs[i].Position).Y) end
		local lift = base:VectorToWorldSpace(V(0, reach - up, 0))
		for i, c in self.cfs do self.cfs[i] = c + lift end
	elseif ground then
		local low = 1e9
		for i in self.joints do                      -- lowest corner of the body
			local c, s = base:ToObjectSpace(self.cfs[i]), self.parts[i].Size
			low = math.min(low, c.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) * .47)
		end
		if ground == "touch" or low < 0 then
			local lift = base:VectorToWorldSpace(V(0, -low, 0))
			for i, c in self.cfs do self.cfs[i] = c + lift end
		end
	end
	if self.limbs then self.limbs(self) for i, q in self.rel do self.cfs[i] = self.cfs[q[1]] * q[2] end end
	workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
function Avatar:hide()
	for i in self.parts do self.cfs[i] = CF(0, 60000, 0) end
	workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
function Avatar:hand() return self.cfs[self.hands[2]].Position end
return Avatar
