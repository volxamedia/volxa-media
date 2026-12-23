--!strict
--[[ Build  (ModuleScript, server): tiny helpers for making parts and signs from code. ]]

local Build = {}

function Build.part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cf
	part.Color = color
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
	part.Parent = parent
	return part
end

-- A flat round disc whose TOP is at the given position.
function Build.disc(parent: Instance, radius: number, height: number, top: CFrame, color: Color3, props: { [string]: any }?): Part
	local cf = top * CFrame.new(0, -height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local part = Build.part(parent, Vector3.new(height, radius * 2, radius * 2), cf, color, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function Build.ball(parent: Instance, diameter: number, cf: CFrame, color: Color3, props: { [string]: any }?): Part
	local part = Build.part(parent, Vector3.one * diameter, cf, color, props)
	part.Shape = Enum.PartType.Ball
	return part
end

local function label(parent: Instance, text: string, color: Color3): TextLabel
	local result = Instance.new("TextLabel")
	result.Name = "Label"
	result.BackgroundTransparency = 1
	result.Size = UDim2.fromScale(0.94, 0.9)
	result.Position = UDim2.fromScale(0.03, 0.05)
	result.Font = Enum.Font.FredokaOne
	result.TextScaled = true
	result.TextWrapped = true
	result.Text = text
	result.TextColor3 = color
	result.TextStrokeColor3 = Color3.fromRGB(35, 20, 70)
	result.TextStrokeTransparency = 0.2
	result.Parent = parent
	return result
end

-- Text painted on a face of a part.
function Build.sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = part
	return label(gui, text, color)
end

-- Text floating above a part, always facing the camera. Size is in studs.
function Build.floating(part: BasePart, width: number, height: number, up: number, text: string, color: Color3): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width, height)
	gui.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Parent = part
	return label(gui, text, color)
end

function Build.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

return Build
