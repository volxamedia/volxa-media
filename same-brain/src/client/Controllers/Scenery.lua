--!strict
--[[
	Scenery  (ModuleScript, client)
	Swaps tagged props for their Blender meshes, brings them to life, fills the grandstands with fans,
	runs the lobby toys and draws little 3D portraits inside the UI. Purely visual: nothing here affects scores.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local Scenery = {}
Scenery.inLobby = true -- toys only work in the lobby

local RANGE = 620 -- studs; arenas are further apart than this, so each device only draws what it can see
local WHITE = Color3.new(1, 1, 1)
local localPlayer = Players.LocalPlayer

type Prop = {
	mesh: string,
	at: CFrame,
	scale: Vector3,
	tint: Color3?,
	anim: string?,
	toy: string?,
	target: Vector3?,
	phase: number,
	part: MeshPart?,
	template: Meshes.Template?,
	squash: number, -- 0 = resting; goes up when poked and springs back
	busyUntil: number,
	watched: boolean?,
}
type Fan = { part: MeshPart, at: CFrame, phase: number }

local props: { [Instance]: Prop } = {}
local stands: { [BasePart]: { Fan } } = {}
local folder: Folder
local clock = 0
local energy = 0 -- how hard the crowd is cheering

---------------------------------------------------------------- PLACING

local function hide(instance: Instance)
	if instance:IsA("BasePart") then
		instance.Transparency = 1
	end
end

local function show(model: Instance, prop: Prop)
	local template = Meshes.get(prop.mesh)
	if not template then
		Meshes.request(prop.mesh)
		return
	end
	local part = Meshes.clone(template, prop.at, prop.scale, prop.tint)
	part.CastShadow = prop.mesh ~= "Cloud"
	part.Parent = folder
	prop.part, prop.template = part, template
	-- The simple parts stay for standing on, but nobody needs to see them any more.
	for _, piece in model:GetDescendants() do
		hide(piece)
	end
	if not prop.watched then
		prop.watched = true
		model.DescendantAdded:Connect(hide)
	end
end

local function track(model: Instance)
	local at, mesh = model:GetAttribute("At"), model:GetAttribute("Mesh")
	if typeof(at) ~= "CFrame" or type(mesh) ~= "string" then
		return
	end
	local scale: any = model:GetAttribute("Scale")
	props[model] = {
		mesh = mesh,
		at = at,
		scale = if typeof(scale) == "Vector3" then scale else Vector3.one,
		tint = model:GetAttribute("Tint") :: any,
		anim = model:GetAttribute("Anim") :: any,
		toy = model:GetAttribute("Toy") :: any,
		target = model:GetAttribute("Target") :: any,
		phase = (at.X * 0.13 + at.Z * 0.07) % 6.28,
		squash = 0,
		busyUntil = 0,
	}
	if Scenery.near(at.Position) then
		show(model, props[model])
	end
end

local function untrack(model: Instance)
	local prop = props[model]
	if prop and prop.part then
		prop.part:Destroy()
	end
	props[model] = nil
end

function Scenery.near(position: Vector3): boolean
	return (workspace.CurrentCamera.CFrame.Position - position).Magnitude < RANGE
end

local function fillStand(row: BasePart)
	local template = Meshes.get("Fan")
	if not template then
		Meshes.request("Fan")
		return
	end
	local fans: { Fan } = {}
	local count = math.floor(row.Size.X / 3.6)
	for index = 1, count do
		local at = row.CFrame * CFrame.new((index - (count + 1) / 2) * 3.6, row.Size.Y / 2, 0)
		local color = Config.PlayerColors[(index * 5 + math.floor(row.Position.Y)) % #Config.PlayerColors + 1]
		local part = Meshes.clone(template, at, Vector3.one, color:Lerp(WHITE, 0.3))
		part.CastShadow = false
		part.Parent = folder
		table.insert(fans, { part = part, at = at, phase = index * 1.7 + row.Position.Y })
	end
	stands[row] = fans
end

-- Twice a second: build what came into range, drop what went out of it.
local function patrol()
	while true do
		for model, prop in props do
			local near = Scenery.near(prop.at.Position)
			if near and not prop.part then
				show(model, prop)
			elseif not near and prop.part then
				prop.part:Destroy()
				prop.part = nil
			end
		end
		for _, row in CollectionService:GetTagged("SameBrainStand") do
			if row:IsA("BasePart") then
				local near, fans = Scenery.near(row.Position), stands[row]
				if near and not fans then
					fillStand(row)
				elseif not near and fans then
					for _, fan in fans do
						fan.part:Destroy()
					end
					stands[row] = nil
				end
			end
		end
		task.wait(0.5)
	end
end

---------------------------------------------------------------- MOVING

local motions: { [string]: (CFrame, number) -> CFrame } = {
	bob = function(at, t)
		return at * CFrame.new(0, math.sin(t * 1.6) * 0.7, 0)
	end,
	sway = function(at, t)
		return at * CFrame.Angles(math.sin(t * 0.9) * 0.025, 0, math.sin(t * 1.2) * 0.04)
	end,
	spin = function(at, t)
		return at * CFrame.Angles(0, t * 1.4, 0) * CFrame.new(0, math.sin(t * 2) * 0.4, 0)
	end,
	float = function(at, t)
		return at * CFrame.new(math.sin(t * 0.11) * 14, math.sin(t * 0.35) * 3, 0)
	end,
	swim = function(at, t)
		return at * CFrame.Angles(0, t * 0.4, 0) * CFrame.new(0, math.sin(t * 1.3) * 2, 14) * CFrame.Angles(0, 0, math.sin(t * 3) * 0.08)
	end,
	hop = function(at, t)
		return at * CFrame.new(0, math.abs(math.sin(t * 2.4)) * 1.6, 0) * CFrame.Angles(0, 0, math.sin(t * 2.4) * 0.06)
	end,
	breathe = function(at, t)
		return at * CFrame.Angles(0, math.sin(t * 0.7) * 0.12, math.sin(t * 1.1) * 0.03)
	end,
}

type Portrait = { frame: ViewportFrame, part: MeshPart }
local portraits: { Portrait } = {}

local function animate(dt: number)
	clock += dt
	energy = math.max(0, energy - dt * 0.35)
	for _, prop in props do
		local part, template = prop.part, prop.template
		if part and template and (prop.anim or prop.squash > 0) then
			local at, scale = prop.at, prop.scale
			local motion = prop.anim and motions[prop.anim]
			if motion then
				at = motion(at, clock + prop.phase)
			end
			if prop.squash > 0 then
				prop.squash = math.max(0, prop.squash - dt * 1.5)
				local wobble = math.sin(prop.squash * 26) * prop.squash * 0.3
				scale *= Vector3.new(1 + wobble * 0.6, 1 - wobble, 1 + wobble * 0.6)
				part.Size = template.size * scale
			end
			part.CFrame = Meshes.frame(template, at, scale)
		end
	end
	local fanTemplate = Meshes.get("Fan")
	if fanTemplate then
		for _, fans in stands do
			for _, fan in fans do
				local hop = math.abs(math.sin(clock * (2.5 + energy * 4) + fan.phase)) * (0.25 + energy * 2.6)
				local lean = math.sin(clock * 2 + fan.phase) * (0.06 + energy * 0.15)
				fan.part.CFrame = Meshes.frame(fanTemplate, fan.at * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, lean), Vector3.one)
			end
		end
	end
	for index = #portraits, 1, -1 do
		local item = portraits[index]
		if item.frame.Parent then
			item.part.CFrame = CFrame.Angles(0, math.sin(clock * 1.6) * 0.45, math.sin(clock * 2.3) * 0.05)
				* CFrame.new(0, math.abs(math.sin(clock * 2.6)) * item.part.Size.Y * 0.05, 0)
		else
			table.remove(portraits, index)
		end
	end
end

function Scenery.cheer(amount: number)
	energy = math.max(energy, amount)
end

---------------------------------------------------------------- TOYS

local function launch(root: BasePart, humanoid: Humanoid, target: Vector3)
	local seconds = 1.9
	local offset = target - root.Position
	-- Let physics carry the player; walking controls would drag them to a stop in mid-air.
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = Vector3.new(offset.X / seconds, offset.Y / seconds + workspace.Gravity * seconds / 2, offset.Z / seconds)
	Fx.sound("Boing", 0.6, 1.4)
	Fx.shake(0.6)
	Fx.burst(root.Position, { WHITE, Color3.fromRGB(255, 214, 70), Color3.fromRGB(255, 145, 50) }, {
		amount = 26, size = 1.6, speed = 16, up = 14, gravity = 14, life = 1, ball = true,
	})
	task.delay(seconds + 0.05, function()
		if humanoid.Parent then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end)
end

local function toys()
	if not Scenery.inLobby then
		return
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.PlatformStand then
		return
	end
	local now = os.clock()
	for _, prop in props do
		if prop.toy and now > prop.busyUntil then
			local offset = root.Position - prop.at.Position
			local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if prop.toy == "bounce" then
				local top = 6.4 * prop.scale.Y
				if flat < 4.4 * prop.scale.X and offset.Y > top - 1.5 and offset.Y < top + 4 and root.AssemblyLinearVelocity.Y < 2 then
					prop.busyUntil = now + 0.35
					prop.squash = 1
					root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 105, root.AssemblyLinearVelocity.Z)
					Fx.sound("Boing", 0.9 + math.random() * 0.4)
				end
			elseif prop.toy == "cannon" and prop.target then
				if flat < 4.6 and math.abs(offset.Y) < 9 then
					prop.busyUntil = now + 3
					prop.squash = 1
					launch(root, humanoid, prop.target)
				end
			elseif prop.toy == "boing" then
				if flat < 9 * prop.scale.X and offset.Y < 16 * prop.scale.Y then
					prop.busyUntil = now + 2.5
					prop.squash = 1
					Fx.sound("Boing", 1.3)
					Fx.burst(prop.at.Position + Vector3.new(0, 16 * prop.scale.Y, 0), { WHITE }, {
						amount = 8, size = 1, speed = 10, up = 14, gravity = 22, life = 1.4, ball = true, text = "🧠",
					})
				end
			end
		end
	end
end

---------------------------------------------------------------- PORTRAITS

-- A small 3D model inside the UI. Shows up as soon as its mesh is ready.
function Scenery.portrait(parent: Instance, name: string, properties: { [string]: any }): ViewportFrame
	properties.BackgroundTransparency = 1
	properties.Ambient = Color3.fromRGB(190, 180, 215)
	properties.LightColor = Color3.fromRGB(255, 250, 240)
	properties.LightDirection = Vector3.new(0.5, -1, 0.8)
	properties.Parent = parent
	local frame: ViewportFrame = Kit.new("ViewportFrame", properties)
	Meshes.request(name, true)
	task.spawn(function()
		local tries = 0
		while not Meshes.get(name) and frame.Parent and tries < 40 do
			tries += 1
			task.wait(0.1)
		end
		local template = Meshes.get(name)
		if not template or not frame.Parent then
			return
		end
		local part = template.part:Clone()
		part.CFrame = CFrame.identity
		part.Parent = frame
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		-- Far enough back to fit it while it wiggles. Models face -Z.
		local reach = math.max(part.Size.X, part.Size.Y) * 0.6 + part.Size.Z * 0.2
		local distance = reach / math.tan(math.rad(15))
		camera.CFrame = CFrame.lookAt(Vector3.new(0, distance * 0.16, -distance), Vector3.zero)
		camera.Parent = frame
		frame.CurrentCamera = camera
		table.insert(portraits, { frame = frame, part = part })
	end)
	return frame
end

function Scenery.init()
	folder = Kit.new("Folder", { Name = "SameBrainScenery", Parent = workspace })
	-- These appear inside menus, so have them ready early.
	for _, name in { "Brainy", "Island", "LinkedBrains", "Logo", "Portal", "TreePuff", "Mushroom" } do
		Meshes.request(name)
	end
	for _, model in CollectionService:GetTagged("SameBrainProp") do
		track(model)
	end
	CollectionService:GetInstanceAddedSignal("SameBrainProp"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("SameBrainProp"):Connect(untrack)
	task.spawn(patrol)
	RunService.Heartbeat:Connect(function(dt)
		animate(dt)
		toys()
	end)
end

return Scenery
