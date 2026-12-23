--!strict
--[[ Toasts  (ModuleScript, client): little messages that pop in near the top of the screen. ]]

local Kit = require(script.Parent:WaitForChild("Kit"))
local Fx = require(script.Parent:WaitForChild("Fx"))

local Toasts = {}

local holder: Frame
local order = 0
local live: { Frame } = {}

function Toasts.init()
	holder = Kit.new("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(460, 140),
		ZIndex = 40,
		Parent = Kit.root(),
	})
	Kit.list(holder, Enum.FillDirection.Vertical, 6, nil, Enum.VerticalAlignment.Top)
end

function Toasts.show(text: string, mood: string?)
	order += 1
	local color = Kit.Colors.Blue
	if mood == "good" then
		color = Kit.Colors.Green
		Fx.sound("Good")
	elseif mood == "bad" then
		color = Kit.Colors.Red
		Fx.sound("Bad")
	elseif mood == "coin" then
		color = Kit.Colors.Orange
		Fx.sound("Coin")
	else
		Fx.sound("Pop")
	end
	local box = Kit.box({ BackgroundColor3 = color, Size = UDim2.fromOffset(460, 40), LayoutOrder = order, ZIndex = 40, Parent = holder }, 14, 3)
	Kit.text({ Text = text, Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), ZIndex = 41, Parent = box }, 22, true)
	Kit.popIn(box)
	table.insert(live, box)
	if #live > 3 then
		(table.remove(live, 1) :: Frame):Destroy()
	end
	task.delay(3.2, function()
		local at = table.find(live, box)
		if at then
			table.remove(live, at)
			box:Destroy()
		end
	end)
end

return Toasts
