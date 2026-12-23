--!strict
--[[
	Characters  (ModuleScript, server)
	Everything that touches a character: finding parts, placing, freezing, big heads, low gravity, bots.
]]

local Players = game:GetService("Players")

local Characters = {}

local LOBBY_SPEED = 20
local JUMP = 7.2

export type Parts = { model: Model, root: BasePart, humanoid: Humanoid? }

function Characters.parts(model: Model?): Parts?
	if not model or not model.Parent then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return { model = model, root = root, humanoid = model:FindFirstChildOfClass("Humanoid") }
	end
	return nil
end

function Characters.place(model: Model?, cf: CFrame)
	local parts = Characters.parts(model)
	if not parts then
		return
	end
	local humanoid = parts.humanoid
	if humanoid and humanoid.SeatPart then
		local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
	end
	parts.root.AssemblyLinearVelocity = Vector3.zero
	parts.root.AssemblyAngularVelocity = Vector3.zero
	parts.model:PivotTo(cf + Vector3.new(0, 3.2, 0))
end

-- walk = false keeps feet planted (little hops still allowed, because hopping is funny).
function Characters.setWalk(model: Model?, walk: boolean, speed: number?)
	local parts = Characters.parts(model)
	local humanoid = parts and parts.humanoid
	if humanoid then
		humanoid.UseJumpPower = false
		humanoid.WalkSpeed = if walk then speed or LOBBY_SPEED else 0
		humanoid.JumpHeight = if walk then JUMP else 2.5
	end
end

function Characters.sit(model: Model?, seat: Seat)
	local parts = Characters.parts(model)
	if parts and parts.humanoid then
		Characters.place(model, seat.CFrame)
		parts.humanoid.JumpHeight = 0
		seat:Sit(parts.humanoid)
	elseif parts then
		Characters.place(model, seat.CFrame)
	end
end

-- Both effects return a function that undoes them.
function Characters.bigHead(model: Model, scale: number): () -> ()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local head = model:FindFirstChild("Head")
	local value = humanoid and humanoid:FindFirstChild("HeadScale")
	if value and value:IsA("NumberValue") then
		local before = value.Value
		value.Value = before * scale
		return function()
			value.Value = before
		end
	elseif head and head:IsA("BasePart") then
		local mesh = head:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			local before = mesh.Scale
			mesh.Scale = before * scale
			return function()
				mesh.Scale = before
			end
		end
	end
	return function() end
end

function Characters.lowGravity(model: Model, lift: number): () -> ()
	local parts = Characters.parts(model)
	if not parts then
		return function() end
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "FloatyAttachment"
	attachment.Parent = parts.root
	local force = Instance.new("VectorForce")
	force.Name = "Floaty"
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Attachment0 = attachment
	force.Force = Vector3.new(0, parts.root.AssemblyMass * workspace.Gravity * lift, 0)
	force.Parent = parts.root
	return function()
		force:Destroy()
		attachment:Destroy()
	end
end

-- Studio test bots. Tries a real R15 body, falls back to a simple block buddy.
function Characters.makeBot(name: string, color: Color3): Model
	local ok, result = pcall(function(): Model
		local description = Instance.new("HumanoidDescription")
		description.HeadColor = color
		description.LeftArmColor = color
		description.RightArmColor = color
		description.TorsoColor = color:Lerp(Color3.new(1, 1, 1), 0.4)
		description.LeftLegColor = color:Lerp(Color3.new(0, 0, 0), 0.4)
		description.RightLegColor = color:Lerp(Color3.new(0, 0, 0), 0.4)
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	local model: Model
	if ok and result and result:FindFirstChild("HumanoidRootPart") then
		model = result
	else
		model = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Size = Vector3.new(2, 4, 2)
		root.Color = color
		root.Parent = model
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Shape = Enum.PartType.Ball
		head.Size = Vector3.new(2, 2, 2)
		head.Color = color
		head.CFrame = root.CFrame * CFrame.new(0, 3, 0)
		head.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = head
		weld.Parent = root
		model.PrimaryPart = root
	end
	model.Name = name
	return model
end

return Characters
