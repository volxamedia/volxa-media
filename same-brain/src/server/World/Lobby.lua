--!strict
--[[ Lobby  (ModuleScript, server): builds the floating-island lobby. ]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Build = require(script.Parent:WaitForChild("Build"))
local Props = require(script.Parent:WaitForChild("Props"))

local Lobby = {}

export type Portal = { touch: BasePart, label: TextLabel, glow: BasePart }
export type Lobby = {
	spawnFrame: CFrame,
	portals: { Portal },
	boardRows: { TextLabel },
	finish: BasePart,
	killY: number,
	crownScreen: { part: BasePart, label: TextLabel, crownAt: CFrame },
	vip: { door: BasePart, inside: CFrame, radius: number },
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
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	rays.Parent = Lighting
end

local function portals(parent: Instance, center: CFrame): { Portal }
	local result: { Portal } = {}
	for index = 1, Config.Arenas do
		local angle = math.rad(-180 + (index - 0.5) / Config.Arenas * 180)
		local position = center * CFrame.new(math.cos(angle) * 62, 0, math.sin(angle) * 62)
		local cf = CFrame.lookAt(position.Position, center.Position)
		local color = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1]
		local model = Build.model(parent, "Portal" .. index)
		Props.place(model, "Portal", cf, 1, { tint = color:Lerp(WHITE, 0.3) })
		Build.disc(model, 7.6, 1.2, cf * CFrame.new(0, 1.2, 0), color:Lerp(WHITE, 0.4))
		local glow: BasePart = Build.disc(model, 5.1, 0.6, cf * CFrame.new(0, 8, 0) * CFrame.Angles(math.rad(90), 0, 0), color, {
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
		})
		local touch: BasePart = Build.part(model, Vector3.new(9, 12, 3), cf * CFrame.new(0, 7, 0), color, {
			Transparency = 1,
			CanCollide = false,
			Name = "Touch",
		})
		Props.sparkles(glow, color, 16, 5, 1)
		local label = Build.floating(glow, 15, 6, 14.5, `ARENA {index}\nWalk in to play!`, WHITE)
		Build.floating(glow, 18, 2.6, 10.2, Config.ArenaNames[index] or "", color:Lerp(WHITE, 0.35))
		table.insert(result, { touch = touch, label = label, glow = glow })
	end
	return result
end

local function leaderboard(parent: Instance, cf: CFrame): { TextLabel }
	local model = Build.model(parent, "Leaderboard")
	Props.place(model, "BoardFrame", cf, 1, { solid = true })
	local face = Build.part(model, Vector3.new(22, 25, 0.6), cf * CFrame.new(0, 16, -0.8), rgb(45, 28, 95))
	for _, side in { -1, 1 } do
		Props.place(model, "Trophy", cf * CFrame.new(side * 17, 0, -3), 0.9, { anim = "bob" })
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
	Props.place(model, "Arch", cf * CFrame.new(0, 0.6, 7), 1.1)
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
	Props.place(model, "Star", finish.CFrame * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(0, 8, 0), 2, { anim = "spin" })
	Props.sparkles(finish, YELLOW, 14, 10, 1.2)
	Build.floating(finish, 12, 3, 13, "YOU MADE IT!", YELLOW)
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
		Props.place(model, "Speaker", cf * CFrame.new(side * 20, 0, -12) * CFrame.Angles(0, math.rad(180 + side * 25), 0), 1.3, { solid = true, anim = "hop" })
	end
	Build.part(model, Vector3.new(33, 1.5, 1.5), cf * CFrame.new(0, 20, 0), PURPLE)
	Build.ball(model, 5, cf * CFrame.new(0, 16, 0), WHITE, { Material = Enum.Material.Foil, Reflectance = 0.4, Name = "DiscoBall", CanCollide = false })
	local sign = Build.part(model, Vector3.one, cf * CFrame.new(0, 22, 0), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(sign, 16, 3.5, 1.5, "DANCE FLOOR", PINK)
	Props.place(model, "Brainy", cf * CFrame.new(0, 1.2, -13) * CFrame.Angles(0, math.pi, 0), 1.2, { anim = "hop" })
end

-- A bonus island in the sky. Climb into the cannon to get there; hop off to come home.
local function cloudNine(parent: Instance, center: CFrame): Vector3
	local cf = center * CFrame.new(-120, 34, -58)
	local model = Build.model(parent, "CloudNine")
	Build.disc(model, 26, 3, cf, rgb(140, 228, 110))
	Props.island(model, cf * CFrame.new(0, 0.05, 0), 27)
	Props.place(model, "Trophy", cf * CFrame.new(0, 0, -12) * CFrame.Angles(0, math.pi, 0), 2.2, { solid = true, anim = "bob" })
	Props.place(model, "Mushroom", cf * CFrame.new(13, 0, 4), 1, { solid = true, toy = "bounce" })
	Props.place(model, "Mushroom", cf * CFrame.new(-13, 0, 4), 1.2, { solid = true, toy = "bounce" })
	Props.place(model, "Balloon", cf * CFrame.new(-20, 16, -22) * CFrame.Angles(0, math.pi, 0), 1, { anim = "bob" })
	for _, side in { -1, 1 } do
		Props.place(model, "Swirl", cf * CFrame.new(side * 12, 0, -14) * CFrame.Angles(0, math.pi, 0), 0.9, { anim = "sway" })
		Props.place(model, "Flowers", cf * CFrame.new(side * 7, 0, -15), 1.4)
	end
	local sign = Build.part(model, Vector3.one, cf * CFrame.new(0, 24, -12), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(sign, 26, 5, 0, "CLOUD NINE", YELLOW)
	Props.sparkles(sign, YELLOW, 12, 14, 1.6)
	return (cf * CFrame.new(0, 3, 6)).Position
end

-- The big screen floating beside the logo. Balloons hold it up; the crown lands on top.
local function crownScreen(parent: Instance, center: CFrame): any
	local spot = (center * CFrame.new(60, 43, -58)).Position
	local cf = CFrame.lookAt(spot, Vector3.new(0, spot.Y, 34))
	local model = Build.model(parent, "CrownScreen")
	Build.part(model, Vector3.new(40, 16, 1.6), cf * CFrame.new(0, 0, 0.8), YELLOW)
	local face = Build.part(model, Vector3.new(37, 13, 0.8), cf * CFrame.new(0, 0, -0.3), rgb(45, 28, 95))
	for _, side in { -1, 1 } do
		Props.place(model, "Balloon", cf * CFrame.new(side * 27, -4, 0), 1.2, { anim = "bob" })
		Build.part(model, Vector3.new(9, 0.7, 0.7), cf * CFrame.new(side * 23, -2, 0.8), WHITE)
	end
	local label = Build.sign(face, Enum.NormalId.Front, "SAME BRAIN\nThink alike!", YELLOW)
	return { part = face, label = label, crownAt = cf * CFrame.new(0, 9, 0) }
end

-- A sky island only VIPs can enter. The server checks the pass at the door and again on the island.
local function vipLounge(parent: Instance, center: CFrame): any
	local model = Build.model(parent, "VipLounge")
	local gold = rgb(255, 200, 50)
	local pad = center * CFrame.new(71, 0, 9)
	Build.disc(model, 5, 1, pad * CFrame.new(0, 0.7, 0), gold)
	local door = Build.disc(model, 4, 0.5, pad * CFrame.new(0, 1, 0), rgb(255, 240, 160), { Material = Enum.Material.Neon, Name = "VipDoor" })
	Props.place(model, "Star", pad * CFrame.new(0, 9, 0), 1.6, { anim = "spin" })
	Props.sparkles(door, gold, 14, 8, 1)
	Build.floating(door, 13, 3, 6, "VIP LOUNGE", gold)

	local cf = center * CFrame.new(128, 34, -8) * CFrame.Angles(0, math.rad(90), 0)
	Build.disc(model, 26, 3, cf, rgb(140, 228, 110))
	Props.island(model, cf * CFrame.new(0, 0.05, 0), 27)
	Build.disc(model, 19, 0.5, cf * CFrame.new(0, 0.3, 0), gold)
	Build.disc(model, 17.5, 0.5, cf * CFrame.new(0, 0.4, 0), rgb(130, 60, 190))
	local face = CFrame.Angles(0, math.pi, 0)
	for index, mesh in { "ThroneCandy", "ThroneDuck", "ThroneIce" } do
		local x = (index - 2) * 14
		Props.place(model, mesh, cf * CFrame.new(x, 0.3, -11 + math.abs(x) * 0.35) * CFrame.Angles(0, math.pi - x * 0.035, 0), 0.75, { solid = true })
	end
	for _, side in { -1, 1 } do
		Props.place(model, "Speaker", cf * CFrame.new(side * 20, 0, 3) * face * CFrame.Angles(0, side * 0.7, 0), 1.1, { solid = true, anim = "hop" })
		Props.place(model, "Lamp", cf * CFrame.new(side * 14, 0.3, 11), 1)
		Props.place(model, "Mushroom", cf * CFrame.new(side * 9, 0, 19), 0.8, { solid = true, toy = "bounce" })
	end
	local sign = Build.part(model, Vector3.one, cf * CFrame.new(0, 21, -12), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(sign, 26, 5, 0, "⭐ VIP LOUNGE ⭐", gold)
	Props.sparkles(sign, gold, 14, 14, 1.6)
	return { door = door, inside = cf * CFrame.new(0, 3, 4), radius = 34 }
end

local function decorate(parent: Instance, center: CFrame)
	local function at(x: number, z: number, turn: number?): CFrame
		return center * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn or 0), 0)
	end
	local leaves = { rgb(255, 150, 200), rgb(90, 210, 130), rgb(255, 190, 90), rgb(140, 200, 255), rgb(190, 150, 255) }
	for index, spot in { { -82, 6 }, { 82, 2 }, { -30, 80 }, { 36, 82 }, { -40, -46 }, { 40, -46 }, { -10, -84 }, { 14, -82 }, { -74, -30 }, { 76, -28 }, { -84, 24 } } do
		Props.place(parent, "TreePuff", at(spot[1], spot[2], index * 70), 1 + (index % 3) * 0.18, { tint = leaves[index % #leaves + 1], anim = "sway" })
	end
	for index, spot in { { -52, 66 }, { 60, 74 }, { -22, -76 }, { 26, -76 }, { 86, 20 }, { -66, 58 } } do
		Props.place(parent, "Bush", at(spot[1], spot[2], index * 50), 1.3, { tint = leaves[(index + 1) % #leaves + 1] })
		Props.place(parent, "Rocks", at(spot[1] + 6, spot[2] - 5, index * 80), 0.9)
	end
	local rng = Random.new(12)
	for index = 1, 22 do
		local angle, distance = index * 2.4, rng:NextNumber(38, 84)
		Props.place(parent, "Flowers", at(math.cos(angle) * distance, math.sin(angle) * distance, index * 40), rng:NextNumber(0.8, 1.3))
	end
	for index = 0, 5 do
		local angle = math.rad(index * 60 + 30)
		Props.place(parent, "Lamp", at(math.cos(angle) * 33, math.sin(angle) * 33), 1.1)
	end
	-- Trampolines with faces.
	for index, spot in { { -30, 46 }, { 27, 48 }, { -56, -8 }, { 56, -8 } } do
		local size = 1 + (index % 2) * 0.35
		local mushroom = Props.place(parent, "Mushroom", at(spot[1], spot[2], 180), size, { solid = true, toy = "bounce" })
		Build.floating(mushroom:FindFirstChildWhichIsA("BasePart") :: BasePart, 9, 2, 8 * size, "BOING!", PINK)
	end
	local cannon = Props.place(parent, "Cannon", at(-22, 62, 48), 1.25, { toy = "cannon" })
	cannon:SetAttribute("Target", cloudNine(parent, center))
	Build.floating(cannon:FindFirstChildWhichIsA("BasePart") :: BasePart, 14, 3, 13, "HUMAN CANNON\nClimb in!", YELLOW)

	-- Things floating in the distance: mesh, x, y, z, size, turn.
	local distant: { { any } } = {
		{ "Donut", -210, 10, -150, 4, 30 }, { "Dino", 200, -20, -170, 3.4, -25 }, { "Octopus", -240, -30, 60, 3.4, 70 },
		{ "Pancakes", 230, 0, 40, 3.4, -80 }, { "Cupcake", 40, 10, -260, 4, 0 }, { "Volcano", -120, -40, -260, 3, 20 },
	}
	for index, far in distant do
		local mesh, x, y, z, size, turn = table.unpack(far)
		local spot = center * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(180 + turn), 0)
		Props.island(parent, spot, 38)
		Props.place(parent, mesh, spot, size, { anim = "breathe" })
		Props.place(parent, "TreePuff", spot * CFrame.new(24, 0, 6), 1.6, { tint = leaves[index % #leaves + 1], anim = "sway" })
	end
	for index, spot in { { -90, 40, -110 }, { 110, 55, -90 }, { 130, 30, 70 } } do
		Props.place(parent, "Balloon", center * CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, math.pi, 0), 1.4 + index * 0.2, { anim = "float" })
	end
	for index = 1, 22 do
		local angle, distance = index * 2.4, rng:NextNumber(150, 380)
		Props.place(parent, "Cloud", center * CFrame.new(math.cos(angle) * distance, rng:NextNumber(-70, 80), math.sin(angle) * distance), rng:NextNumber(1.2, 2.6), { anim = "float" })
	end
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
	Props.island(folder, center * CFrame.new(0, 0.04, 0), 93)
	-- A round plaza with paths out to every portal.
	Build.disc(folder, 30, 0.5, center * CFrame.new(0, 0.3, 0), rgb(255, 235, 200))
	Build.disc(folder, 26, 0.5, center * CFrame.new(0, 0.38, 0), rgb(255, 215, 170))
	Build.disc(folder, 23.5, 0.5, center * CFrame.new(0, 0.46, 0), rgb(255, 242, 218))
	for index = 1, Config.Arenas do
		local angle = math.rad(-180 + (index - 0.5) / Config.Arenas * 180)
		for step = 0, 3 do
			local spot = center * CFrame.new(math.cos(angle) * (33 + step * 6.2), 0.25, math.sin(angle) * (33 + step * 6.2))
			Build.disc(folder, 2.7 - step % 2 * 0.4, 0.5, spot, Config.PlayerColors[index]:Lerp(WHITE, 0.55))
		end
	end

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

	Props.place(folder, "LinkedBrains", center * CFrame.new(0, 0.4, -8) * CFrame.Angles(0, math.pi, 0), 1.25, { solid = true, toy = "boing" })
	Props.place(folder, "Logo", center * CFrame.new(0, 27, -34) * CFrame.Angles(0, math.pi, 0), 2.3, { anim = "bob" })
	local portalList = portals(folder, center)
	local rows = leaderboard(folder, CFrame.lookAt(Vector3.new(-62, HEIGHT, 42), Vector3.new(0, HEIGHT, 15)))
	danceFloor(folder, center * CFrame.new(58, 0, 42))
	local finish = obby(folder, center * CFrame.new(0, 0, 72) * CFrame.Angles(0, math.rad(180), 0))

	decorate(folder, center)

	return {
		crownScreen = crownScreen(folder, center),
		vip = vipLounge(folder, center),
		spawnFrame = spawnFrame * CFrame.new(0, 0.5, 0),
		portals = portalList,
		boardRows = rows,
		finish = finish,
		killY = HEIGHT - 45,
	}
end

return Lobby
