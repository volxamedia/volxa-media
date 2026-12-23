--!strict
--[[
	Kit  (ModuleScript, client)
	The look of the game: colors, chunky buttons, text that always fits, and one scaled screen.

	Layout idea: everything is designed on a canvas at least 900 x 500 units big. A UIScale makes that canvas
	fit any phone, tablet, PC or TV, so sizes below are canvas units and text can never be cut off.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Kit = {}

local rgb = Color3.fromRGB
Kit.Colors = {
	Ink = rgb(45, 28, 95),
	Panel = rgb(88, 58, 178),
	PanelLight = rgb(120, 86, 216),
	White = rgb(255, 255, 255),
	Cream = rgb(255, 246, 224),
	Pink = rgb(255, 92, 150),
	Yellow = rgb(255, 208, 64),
	Green = rgb(62, 200, 110),
	Blue = rgb(52, 150, 245),
	Red = rgb(240, 72, 84),
	Orange = rgb(255, 140, 50),
	Gray = rgb(120, 112, 150),
}
local COLORS = Kit.Colors
Kit.Answers = { rgb(235, 70, 80), rgb(45, 135, 235), rgb(235, 165, 20), rgb(45, 175, 95), rgb(165, 90, 235), rgb(245, 120, 35) }

Kit.onClick = function() end -- the sound controller hooks in here

local gui: ScreenGui
local root: Frame
local rootScale: UIScale
Kit.scale = 1

type Props = { [string]: any }

function Kit.new(class: string, props: Props, children: { any }?): any
	local instance: any = Instance.new(class :: any)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in (children or {}) :: { any } do
		child.Parent = instance
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end
local new = Kit.new

function Kit.corner(radius: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Kit.stroke(thickness: number, color: Color3?): any
	return new("UIStroke", { Thickness = thickness, Color = color or COLORS.Ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Kit.tween(instance: Instance, seconds: number, goal: Props, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	tween:Play()
	return tween
end

-- Rounded colored box. Position/Size are canvas units via UDim2.
function Kit.box(props: Props, radius: number?, strokeThickness: number?): Frame
	props.BorderSizePixel = 0
	props.BackgroundColor3 = props.BackgroundColor3 or COLORS.Panel
	local frame = new("Frame", props)
	Kit.corner(radius or 18).Parent = frame
	if strokeThickness ~= 0 then
		Kit.stroke(strokeThickness or 4).Parent = frame
	end
	return frame
end

-- Text that shrinks to fit its box. `max` is the biggest size it may use.
function Kit.text(props: Props, max: number, outlined: boolean?): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or COLORS.White
	props.TextScaled = true
	props.TextWrapped = true
	local label = new("TextLabel", props)
	new("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = 6, Parent = label })
	if outlined then
		new("UIStroke", { Thickness = 2.5, Color = COLORS.Ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
	end
	return label
end

-- Big squishy button. Works with mouse, touch and gamepad.
function Kit.button(props: Props, text: string, max: number, onPress: () -> ()): TextButton
	local color: Color3 = props.BackgroundColor3 or COLORS.Blue
	props.BackgroundColor3 = color
	props.AutoButtonColor = false
	props.BorderSizePixel = 0
	props.Text = ""
	props.Active = true
	props.Selectable = true
	local button = new("TextButton", props)
	Kit.corner(16).Parent = button
	local stroke = Kit.stroke(4)
	stroke.Parent = button
	-- Darker lip along the bottom gives the chunky toy look.
	new("Frame", {
		Name = "Lip",
		BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.28),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 14),
		ZIndex = button.ZIndex,
		Parent = button,
	}, { Kit.corner(14) })
	new("Frame", {
		Name = "Face",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -6),
		ZIndex = button.ZIndex,
		Parent = button,
	}, { Kit.corner(14), new("Frame", {
		-- Candy shine along the top.
		Name = "Shine",
		BackgroundColor3 = COLORS.White,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 7, 0, 4),
		Size = UDim2.new(1, -14, 0.34, 0),
		ZIndex = button.ZIndex,
	}, { Kit.corner(9) }) })
	local label = Kit.text({
		Name = "Caption",
		Text = text,
		Size = UDim2.new(1, -16, 1, -14),
		Position = UDim2.fromOffset(8, 4),
		ZIndex = button.ZIndex + 1,
		Parent = button,
	}, max, true)
	label.TextWrapped = true
	local scale = new("UIScale", { Parent = button })
	local function bounce(to: number)
		Kit.tween(scale, 0.14, { Scale = to }, Enum.EasingStyle.Back)
	end
	button.MouseEnter:Connect(function()
		bounce(1.05)
	end)
	button.MouseLeave:Connect(function()
		bounce(1)
	end)
	button.SelectionGained:Connect(function()
		bounce(1.07)
		stroke.Color = COLORS.Yellow
	end)
	button.SelectionLost:Connect(function()
		bounce(1)
		stroke.Color = COLORS.Ink
	end)
	button.MouseButton1Down:Connect(function()
		bounce(0.92)
	end)
	button.MouseButton1Up:Connect(function()
		bounce(1)
	end)
	button.Activated:Connect(function()
		if button.Active then
			Kit.onClick()
			onPress()
		end
	end)
	return button
end

function Kit.recolor(button: TextButton, color: Color3)
	button.BackgroundColor3 = color;
	(button:FindFirstChild("Face") :: Frame).BackgroundColor3 = color;
	(button:FindFirstChild("Lip") :: Frame).BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.28)
end

function Kit.caption(button: TextButton): TextLabel
	return button:FindFirstChild("Caption") :: TextLabel
end

-- Soft dots that make a big panel look like a party invitation. Call before adding its contents.
function Kit.decorate(frame: Frame, width: number, height: number)
	for index = 1, 14 do
		local size = 26 + index * 37 % 58
		new("Frame", {
			Name = "Dot",
			BackgroundColor3 = COLORS.White,
			BackgroundTransparency = 0.94,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.fromOffset(14 + index * 211 % math.max(1, width - size - 28), 12 + index * 97 % math.max(1, height - size - 24)),
			Parent = frame,
		}, { Kit.corner(size) })
	end
end

-- Greys a button out and makes it unpressable.
function Kit.disable(button: TextButton)
	button.Active = false
	button.Selectable = false
	Kit.recolor(button, COLORS.Gray)
end

function Kit.popIn(frame: GuiObject, delaySeconds: number?)
	local scale = frame:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = frame })
	scale.Scale = 0.01
	task.delay(delaySeconds or 0, function()
		if frame.Parent then
			Kit.tween(scale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
end

function Kit.list(parent: Instance, direction: Enum.FillDirection, gap: number, horizontal: Enum.HorizontalAlignment?, vertical: Enum.VerticalAlignment?): UIListLayout
	return new("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = horizontal or Enum.HorizontalAlignment.Center,
		VerticalAlignment = vertical or Enum.VerticalAlignment.Center,
		Parent = parent,
	})
end

-- Evenly spaced cells that always fill the frame exactly.
function Kit.grid(count: number, columns: number, index: number, width: number, height: number, gap: number): (UDim2, UDim2)
	local rows = math.ceil(count / columns)
	local cellWidth = (width - gap * (columns - 1)) / columns
	local cellHeight = (height - gap * (rows - 1)) / rows
	local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
	-- Centre a short last row.
	local inRow = if row == rows - 1 then count - columns * (rows - 1) else columns
	local shift = (columns - inRow) * (cellWidth + gap) / 2
	return UDim2.fromOffset(cellWidth, cellHeight), UDim2.fromOffset(shift + column * (cellWidth + gap), row * (cellHeight + gap))
end

-- Controllers: move the highlight to a sensible button when a screen opens.
function Kit.focus(target: GuiObject?)
	if target and Kit.usingGamepad() then
		GuiService.SelectedObject = target
	end
end

function Kit.usingGamepad(): boolean
	return UserInputService:GetLastInputType().Name:match("^Gamepad") ~= nil or GuiService:IsTenFootInterface()
end

function Kit.init(): Frame
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	pcall(function()
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	gui = new("ScreenGui", {
		Name = "SameBrainUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		-- Keeps everything clear of notches, rounded corners and Roblox's own top bar.
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Parent = playerGui,
	})
	root = new("Frame", { Name = "Canvas", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	rootScale = new("UIScale", { Parent = root })
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local limit = if GuiService:IsTenFootInterface() then 2.2 else 1.6
		-- Phones need the space; bigger screens keep some room to watch the characters.
		local height = if UserInputService.TouchEnabled and size.Y < 600 then 500 else 640
		local scale = math.min(size.X / 900, size.Y / height, limit)
		Kit.scale = scale
		rootScale.Scale = scale
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Slide everything up when an on-screen keyboard would cover the text box.
	local function dodgeKeyboard()
		local box = UserInputService:GetFocusedTextBox()
		local shift = 0
		if UserInputService.OnScreenKeyboardVisible and box then
			local top = UserInputService.OnScreenKeyboardPosition.Y
			local bottom = box.AbsolutePosition.Y + box.AbsoluteSize.Y - root.Position.Y.Offset + 12
			shift = math.min(0, top - bottom)
		end
		Kit.tween(root, 0.18, { Position = UDim2.fromOffset(0, shift) })
	end
	UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(dodgeKeyboard)
	UserInputService:GetPropertyChangedSignal("OnScreenKeyboardPosition"):Connect(dodgeKeyboard)
	return root
end

function Kit.root(): Frame
	return root
end

return Kit
