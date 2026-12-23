--!strict
--[[ Cosmetics  (ModuleScript, server): name tags, name colors and trails on characters. ]]

local Players = game:GetService("Players")
local DataService = require(script.Parent:WaitForChild("DataService"))

local Cosmetics = {}
local GOLD = Color3.fromRGB(255, 205, 50)

function Cosmetics.nameTag(model: Model, name: string, subtitle: string, color: Color3)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("NameTag")
	if old then
		old:Destroy()
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromScale(7, 1.7)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 120
	for index, text in { name, subtitle } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, if index == 1 then 0.62 else 0.38)
		label.Position = UDim2.fromScale(0, if index == 1 then 0 else 0.62)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = if index == 1 then color else Color3.new(1, 1, 1)
		label.TextStrokeColor3 = Color3.fromRGB(35, 20, 70)
		label.TextStrokeTransparency = 0
		label.Parent = gui
	end
	gui.Parent = head
end

function Cosmetics.trail(model: Model, colors: { Color3 }?)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	for _, name in { "SBTrail", "SBTrailTop", "SBTrailBottom" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if not colors then
		return
	end
	local top = Instance.new("Attachment")
	top.Name = "SBTrailTop"
	top.Position = Vector3.new(0, 1, 0.6)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "SBTrailBottom"
	bottom.Position = Vector3.new(0, -1.6, 0.6)
	bottom.Parent = root
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / math.max(1, #colors - 1), color))
	end
	if #points == 1 then
		table.insert(points, ColorSequenceKeypoint.new(1, colors[1]))
	end
	local trail = Instance.new("Trail")
	trail.Name = "SBTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(points)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Lifetime = 0.7
	trail.LightEmission = 0.5
	trail.FaceCamera = true
	trail.Parent = root
end

function Cosmetics.refresh(player: Player)
	local character = player.Character
	local data = DataService.get(player)
	if not character or not data then
		return
	end
	local nameItem = DataService.equipped(player, "NameColor")
	local trailItem = DataService.equipped(player, "Trail")
	local vip = DataService.hasPass(player, "VIP")
	Cosmetics.nameTag(
		character,
		if vip then "⭐ " .. player.DisplayName else player.DisplayName,
		(if vip then "VIP  •  Level " else "Level ") .. DataService.getLevel(player),
		if nameItem then nameItem.colors[1] elseif vip then GOLD else Color3.new(1, 1, 1)
	)
	Cosmetics.trail(character, if trailItem then trailItem.colors else nil)
end

function Cosmetics.init()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			character:WaitForChild("HumanoidRootPart", 10)
			Cosmetics.refresh(player)
		end)
		if player.Character then
			Cosmetics.refresh(player)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		task.spawn(hook, player)
	end
	-- Only redo the tag when something visible changed.
	local last: { [Player]: string } = {}
	DataService.Changed.Event:Connect(function(player: Player)
		local data = DataService.get(player)
		if data then
			local look = `{data.equipped.NameColor}|{data.equipped.Trail}|{DataService.getLevel(player)}|{DataService.hasPass(player, "VIP")}`
			if last[player] ~= look then
				last[player] = look
				Cosmetics.refresh(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return Cosmetics
