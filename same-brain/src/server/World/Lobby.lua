--!strict
--[[ Lobby  (ModuleScript, server): builds the floating-island lobby. ]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Build = require(script.Parent:WaitForChild("Build"))

local Lobby = {}

export type Portal = { touch: BasePart, label: TextLabel, glow: BasePart }
export type Lobby = {
	spawnFrame: CFrame,
	portals: { Portal },
	boardRows: { TextLabel },
	finish: BasePart,
	killY: number,
}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local PINK, PURPLE, YELLOW, MINT = rgb(255, 135, 185), rgb(120, 80, 220), rgb(255, 210, 70), rgb(95, 225, 165)
local HEIGHT = 100

local function lighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.Ambient = rgb(130, 120, 160)
	Lighting.OutdoorAmbient = rgb(150, 145, 180)
	Lighting.GlobalShadows = true
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.2
	atmosphere.Color = rgb(200, 225, 255)
	atmosphere.Decay = rgb(255, 190, 230)
	atmosphere.Haze = 1
	atmosphere.Parent = Lighting
	local correction = Instance.new("ColorCorrectionEffect")
	correction.Saturation = 0.18
	correction.Contrast = 0.06
	correction.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.4
	bloom.Size = 20
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

local function tree(parent: Instance, cf: CFrame, color: Color3)
	local model = Build.model(parent, "Tree")
	Build.part(model, Vector3.new(2, 9, 2), cf * CFrame.new(0, 4.5, 0), rgb(150, 95, 70))
	Build.ball(model, 10, cf * CFrame.new(0, 11, 0), color)
	Build.ball(model, 7, cf * CFrame.new(3.5, 9, 1), color:Lerp(WHITE, 0.15))
	Build.ball(model, 6.5, cf * CFrame.new(-3, 9.5, -2), color:Lerp(WHITE, 0.25))
end

-- Two matching brains joined by a glowing link: the game's logo.
local function statue(parent: Instance, cf: CFrame)
	local model = Build.model(parent, "BrainStatue")
	Build.disc(model, 13, 3, cf * CFrame.new(0, 3, 0), PURPLE)
	Build.disc(model, 10, 2, cf * CFrame.new(0, 5, 0), YELLOW)
	for _, side in { -1, 1 } do
		local center = cf * CFrame.new(side * 6.5, 12, 0)
		for index = 1, 9 do
			local angle = index / 9 * math.pi * 2
			local offset = CFrame.new(math.cos(angle) * 2.4, math.sin(angle * 2) * 1.5, math.sin(angle) * 2.8)
			Build.ball(model, 5, center * offset, if index % 2 == 0 then PINK else PINK:Lerp(WHITE, 0.2), { CanCollide = false })
		end
		Build.part(model, Vector3.new(2, 5, 2), cf * CFrame.new(side * 6.5, 7, 0), PINK)
	end
	Build.part(model, Vector3.new(5, 1, 1), cf * CFrame.new(0, 12, 0), rgb(120, 255, 240), { Material = Enum.Material.Neon, CanCollide = false })
	local anchor = Build.part(model, Vector3.one, cf * CFrame.new(0, 21, 0), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(anchor, 34, 7, 2, "SAME BRAIN", YELLOW)
	Build.floating(anchor, 26, 2.6, -2.4, "Think alike. Win together.", WHITE)
end

local function portals(parent: Instance, center: CFrame): { Portal }
	local result: { Portal } = {}
	for index = 1, Config.Arenas do
		local angle = math.rad(-180 + (index - 0.5) / Config.Arenas * 180)
		local position = center * CFrame.new(math.cos(angle) * 62, 0, math.sin(angle) * 62)
		local cf = CFrame.lookAt(position.Position, center.Position)
		local color = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1]
		local model = Build.model(parent, "Portal" .. index)
		Build.disc(model, 9, 1, cf * CFrame.new(0, 0.6, 0), color:Lerp(WHITE, 0.4))
		-- Chunky ring made of blocks.
		for step = 0, 15 do
			local turn = step / 16 * math.pi * 2
			Build.part(
				model,
				Vector3.new(3.4, 2.4, 2.4),
				cf * CFrame.new(math.cos(turn) * 6.5, 8 + math.sin(turn) * 6.5, 0) * CFrame.Angles(0, 0, turn + math.pi / 2),
				if step % 2 == 0 then color else WHITE
			)
		end
		local glow: BasePart = Build.disc(model, 5.8, 0.6, cf * CFrame.new(0, 8, 0) * CFrame.Angles(math.rad(90), 0, 0), color, {
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
		})
		local touch: BasePart = Build.part(model, Vector3.new(9, 12, 3), cf * CFrame.new(0, 7, 0), color, {
			Transparency = 1,
			CanCollide = false,
			Name = "Touch",
		})
		local label = Build.floating(glow, 15, 6, 11.5, `ARENA {index}\nWalk in to play!`, WHITE)
		table.insert(result, { touch = touch, label = label, glow = glow })
	end
	return result
end

local function leaderboard(parent: Instance, cf: CFrame): { TextLabel }
	local model = Build.model(parent, "Leaderboard")
	Build.part(model, Vector3.new(25, 28, 1.6), cf * CFrame.new(0, 16, 0), PURPLE)
	local face = Build.part(model, Vector3.new(22, 25, 0.6), cf * CFrame.new(0, 16, -0.8), rgb(45, 28, 95))
	for _, side in { -1, 1 } do
		Build.part(model, Vector3.new(2, 34, 2), cf * CFrame.new(side * 13, 16, 0), YELLOW)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = face
	local rows = {}
	for index = 0, 10 do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = if index % 2 == 1 then 0.85 else 1
		row.BackgroundColor3 = WHITE
		row.BorderSizePixel = 0
		row.Size = UDim2.fromScale(0.94, 0.08)
		row.Position = UDim2.fromScale(0.03, 0.02 + index * 0.0875)
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.Text = if index == 0 then "🏆 BIGGEST BRAINS" else ""
		row.TextColor3 = if index == 0 then YELLOW else WHITE
		row.TextXAlignment = if index == 0 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		row.Parent = gui
		if index > 0 then
			table.insert(rows, row)
		end
	end
	return rows
end

local function obby(parent: Instance, cf: CFrame): BasePart
	local model = Build.model(parent, "Obby")
	local start = Build.part(model, Vector3.new(12, 1, 12), cf * CFrame.new(0, 0.6, 0), MINT)
	Build.floating(start, 16, 3.5, 10, "OBBY: free coins at the top!", MINT)
	local x, y, z = 0, 0, 0
	for index = 1, 14 do
		x += if index % 4 < 2 then 5 else -5
		y += 2.6
		z -= 9
		local color = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1]
		if index % 3 == 0 then
			Build.disc(model, 3.2, 1.2, cf * CFrame.new(x, y, z), color)
		else
			Build.part(model, Vector3.new(6 - index * 0.15, 1.2, 6 - index * 0.15), cf * CFrame.new(x, y, z), color)
		end
	end
	local finish = Build.disc(model, 7, 1.5, cf * CFrame.new(x, y + 2, z - 12), YELLOW, { Material = Enum.Material.Neon, Name = "ObbyFinish" })
	Build.floating(finish, 12, 3, 8, "YOU MADE IT!", YELLOW)
	return finish
end

local function danceFloor(parent: Instance, cf: CFrame)
	-- The client animates the tiles and disco ball so nothing has to replicate.
	local model = Build.model(parent, "DanceFloor")
	Build.part(model, Vector3.new(34, 1, 34), cf * CFrame.new(0, 0.3, 0), rgb(40, 25, 80))
	for column = 0, 5 do
		for row = 0, 5 do
			Build.part(
				model,
				Vector3.new(4.8, 0.4, 4.8),
				cf * CFrame.new(-12.5 + column * 5, 1, -12.5 + row * 5),
				Config.PlayerColors[(column + row) % #Config.PlayerColors + 1],
				{ Material = Enum.Material.Neon, Name = "Tile" }
			)
		end
	end
	for _, side in { -1, 1 } do
		Build.part(model, Vector3.new(1.5, 20, 1.5), cf * CFrame.new(side * 16, 10, 0), PURPLE)
	end
	Build.part(model, Vector3.new(33, 1.5, 1.5), cf * CFrame.new(0, 20, 0), PURPLE)
	Build.ball(model, 5, cf * CFrame.new(0, 16, 0), WHITE, { Material = Enum.Material.Foil, Reflectance = 0.4, Name = "DiscoBall", CanCollide = false })
	local sign = Build.part(model, Vector3.one, cf * CFrame.new(0, 22, 0), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(sign, 16, 3.5, 1.5, "DANCE FLOOR", PINK)
end

function Lobby.build(): Lobby
	lighting()
	local folder = Instance.new("Folder")
	folder.Name = "SameBrainLobby"
	folder.Parent = workspace

	-- Remove the default baseplate/spawn if the place has them.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	local center = CFrame.new(0, HEIGHT, 0)
	Build.disc(folder, 92, 6, center, rgb(120, 220, 110), { Name = "Grass" })
	Build.disc(folder, 88, 10, center * CFrame.new(0, -6, 0), rgb(190, 130, 95))
	for index = 1, 5 do
		Build.disc(folder, 82 - index * 14, 12, center * CFrame.new(0, -4 - index * 11, 0), rgb(150, 100, 85):Lerp(rgb(95, 65, 85), index / 5))
	end
	Build.disc(folder, 30, 0.5, center * CFrame.new(0, 0.3, 0), rgb(255, 235, 200))

	local spawnFrame = center * CFrame.new(0, 1, 30)
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Anchored = true
	spawnPad.Size = Vector3.new(16, 1, 10)
	spawnPad.CFrame = spawnFrame
	spawnPad.Color = PINK
	spawnPad.Material = Enum.Material.SmoothPlastic
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	spawnPad.Parent = folder

	statue(folder, center * CFrame.new(0, 0, -8))
	local portalList = portals(folder, center)
	local rows = leaderboard(folder, CFrame.lookAt(Vector3.new(-62, HEIGHT, 42), Vector3.new(0, HEIGHT, 15)))
	danceFloor(folder, center * CFrame.new(58, 0, 42))
	local finish = obby(folder, center * CFrame.new(0, 0, 72) * CFrame.Angles(0, math.rad(180), 0))

	local greens = { rgb(255, 150, 200), rgb(90, 210, 130), rgb(255, 190, 90), rgb(140, 200, 255) }
	for index, spot in { { -80, 10 }, { 80, 8 }, { -30, 78 }, { 34, 78 }, { -36, -40 }, { 36, -40 }, { 0, -80 } } do
		tree(folder, center * CFrame.new(spot[1], 0, spot[2]), greens[index % #greens + 1])
	end
	local rng = Random.new(7)
	for _ = 1, 16 do
		local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(150, 320)
		local cloud = Build.model(folder, "Cloud")
		local at = center * CFrame.new(math.cos(angle) * distance, rng:NextNumber(-40, 70), math.sin(angle) * distance)
		for puff = -1, 1 do
			Build.ball(cloud, rng:NextNumber(16, 28), at * CFrame.new(puff * 14, rng:NextNumber(-3, 3), 0), WHITE, {
				CanCollide = false,
				CastShadow = false,
				Transparency = 0.1,
			})
		end
	end

	return { spawnFrame = spawnFrame * CFrame.new(0, 0.5, 0), portals = portalList, boardRows = rows, finish = finish, killY = HEIGHT - 45 }
end

return Lobby
