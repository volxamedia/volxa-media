--!strict
--[[
	Arena  (ModuleScript, server)
	Builds one match arena with three zones: the Stage, the Slime Pit (Floor Flip) and the Bridge (Sync Rush).
	Round modules add their own temporary props to `arena.props`, which is emptied after every round.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Build = require(script.Parent:WaitForChild("Build"))
local Props = require(script.Parent:WaitForChild("Props"))

local Arena = {}

export type Shot = { pos: Vector3, look: Vector3 }
export type Arena = {
	index: number,
	origin: CFrame,
	spots: { CFrame },
	shots: { [string]: Shot },
	screen: TextLabel,
	props: Folder,
	pit: CFrame, -- centre of the slime pit, at platform height
	ledge: CFrame,
	bridge: CFrame, -- start of the bridge; it runs along +X
	bridgeLength: number,
	slimeY: number,
	throne: CFrame,
}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local SLIME = rgb(125, 240, 70)

-- What stands around each arena. Every arena is its own silly little world.
type World = { left: string, right: string, small: string, floater: string, floor: Color3, trees: Color3 }
local WORLDS: { World } = {
	{ left = "Cupcake", right = "Donut", small = "Swirl", floater = "Donut", floor = rgb(255, 205, 225), trees = rgb(255, 150, 200) },
	{ left = "Octopus", right = "Coral", small = "Coral", floater = "Fish", floor = rgb(175, 230, 255), trees = rgb(120, 160, 255) },
	{ left = "Pancakes", right = "Toast", small = "Egg", floater = "Egg", floor = rgb(255, 236, 170), trees = rgb(255, 190, 90) },
	{ left = "Dino", right = "Volcano", small = "Palm", floater = "Balloon", floor = rgb(200, 245, 180), trees = rgb(110, 215, 100) },
}

local TURN = CFrame.Angles(0, math.pi, 0)

function Arena.build(index: number): Arena
	local folder = Instance.new("Folder")
	folder.Name = "SameBrainArena" .. index
	local origin = CFrame.new((index - (Config.Arenas + 1) / 2) * 700, 100, -1600)
	local theme = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1]
	local world = WORLDS[(index - 1) % #WORLDS + 1]
	local slimeY = origin.Y - 26
	local rng = Random.new(index * 31)
	-- Faces the audience camera (+Z) and stands at a spot measured from the stage.
	local function facing(x: number, y: number, z: number, turn: number?): CFrame
		return origin * CFrame.new(x, y, z) * CFrame.Angles(0, math.pi + math.rad(turn or 0), 0)
	end

	---------------- Stage
	Build.disc(folder, 48, 5, origin, rgb(75, 50, 150))
	Build.disc(folder, 44, 0.6, origin * CFrame.new(0, 0.4, 0), world.floor)
	Build.disc(folder, 31, 0.2, origin * CFrame.new(0, 0.5, 6), world.floor:Lerp(theme, 0.35), { CanCollide = false })
	Build.disc(folder, 28.5, 0.2, origin * CFrame.new(0, 0.56, 6), world.floor:Lerp(WHITE, 0.35), { CanCollide = false })
	Build.disc(folder, 50, 3, origin * CFrame.new(0, -3, 0), theme)
	Props.island(folder, origin * CFrame.new(0, -3.4, 0), 54)
	-- Marquee bulbs around the edge of the stage.
	for step = 0, 35 do
		local turn = math.rad(step * 10)
		Build.ball(folder, 1.5, origin * CFrame.new(math.cos(turn) * 48.3, -1.1, math.sin(turn) * 48.3), if step % 2 == 0 then rgb(255, 235, 140) else WHITE, {
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
	end
	local spots = {}
	for slot = 1, 6 do
		local angle = math.rad(-90 + (slot - 3.5) * 24)
		local spot = origin * CFrame.new(math.cos(angle) * 30, 0.4, 14 + math.sin(angle) * 22)
		Build.disc(folder, 4.3, 0.5, spot * CFrame.new(0, 0.5, 0), WHITE)
		Build.disc(folder, 3.6, 0.8, spot * CFrame.new(0, 0.8, 0), Config.PlayerColors[slot], { Material = Enum.Material.Neon })
		-- Face the audience camera (+Z side).
		spots[slot] = CFrame.lookAt(spot.Position + Vector3.new(0, 0.8, 0), spot.Position + Vector3.new(0, 0.8, 10))
	end
	local board = Build.part(folder, Vector3.new(46, 26, 2), origin * CFrame.new(0, 19.5, -30), rgb(38, 24, 84))
	Props.place(folder, "StageFrame", facing(0, 0, -28.4), 1, { tint = theme:Lerp(WHITE, 0.12), solid = true })
	local screen = Build.sign(board, Enum.NormalId.Back, "SAME BRAIN", WHITE)

	---------------- Grandstands full of fans (each player's game adds the fans)
	for _, side in { -1, 1 } do
		local base = CFrame.lookAt((origin * CFrame.new(side * 60, 0, -16)).Position, (origin * CFrame.new(side * 6, 0, 30)).Position)
		Props.island(folder, base * CFrame.new(0, -1, 6), 19)
		for row = 0, 2 do
			local bench = Build.part(folder, Vector3.new(24, 4, 5), base * CFrame.new(0, 1 + row * 3.4, row * 5), if row % 2 == 0 then theme else WHITE)
			CollectionService:AddTag(bench, "SameBrainStand")
		end
	end

	---------------- Scenery
	for _, side in { -1, 1 } do
		local mesh, x, z, turn = if side < 0 then world.left else world.right, side * 92, -78, side * 24
		Props.island(folder, origin * CFrame.new(x, -6, z), 30)
		Props.place(folder, mesh, facing(x, -6, z, turn), 3, { anim = "breathe" })
		Props.place(folder, world.small, facing(x * 1.2, -6, z + 12, turn), 1.5, { anim = "sway" })
		Props.place(folder, "TreePuff", facing(x * 0.8, -6, z - 14), 1.3, { tint = world.trees, anim = "sway" })
		Props.place(folder, "Bush", facing(x * 0.86, -6, z + 20), 2, { tint = world.trees })
	end
	for step = 1, 3 do
		Props.place(folder, world.floater, facing(rng:NextNumber(-150, 150), rng:NextNumber(26, 60), rng:NextNumber(-170, -110)), 1.8, { anim = if world.floater == "Fish" then "swim" else "float" })
		Props.place(folder, "Cloud", facing(-160 + step * 80, rng:NextNumber(-20, 40), rng:NextNumber(-260, -180)), rng:NextNumber(1.4, 2.4), { anim = "float" })
	end

	---------------- Slime pit
	local pit = origin * CFrame.new(0, 0, 190)
	Build.disc(folder, 78, 4, CFrame.new(pit.X, slimeY - 1, pit.Z), rgb(90, 60, 150))
	local slime = Build.disc(folder, 72, 2, CFrame.new(pit.X, slimeY, pit.Z), SLIME, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.1, Name = "Slime" })
	Props.sparkles(slime, SLIME, 14, 6, 2.4)
	for step = 0, 23 do
		local turn = CFrame.Angles(0, math.rad(step * 15), 0)
		local rim = CFrame.new(pit.X, slimeY + 1, pit.Z) * turn
		Build.part(folder, Vector3.new(21, 12, 3), rim * CFrame.new(0, 0, 77), if step % 2 == 0 then theme else WHITE)
		Build.ball(folder, 4, rim * CFrame.new(0, 7.5, 77), if step % 2 == 0 then WHITE else theme, { CanCollide = false })
	end
	-- Slimey, who is very happy to see you fall in.
	Props.place(folder, "Slimey", CFrame.new(pit.X, slimeY, pit.Z - 66) * TURN, 2.3, { anim = "breathe" })
	for _, side in { -1, 1 } do
		Props.place(folder, "Slimey", CFrame.new(pit.X + side * 58, slimeY, pit.Z - 30) * CFrame.Angles(0, math.pi + side * 0.9, 0), 0.9, { anim = "hop" })
		Props.island(folder, pit * CFrame.new(side * 104, -8, -46), 24)
		Props.place(folder, if side < 0 then world.left else world.right, pit * CFrame.new(side * 104, -8, -46) * CFrame.Angles(0, math.pi + side * 0.6, 0), 2.2, { anim = "breathe" })
		Props.place(folder, world.small, pit * CFrame.new(side * 92, -8, -28) * CFrame.Angles(0, math.pi + side * 0.6, 0), 1.2, { anim = "sway" })
	end
	local ledge = pit * CFrame.new(0, 0, 66)
	Build.part(folder, Vector3.new(48, 2, 12), ledge * CFrame.new(0, -1, 0), rgb(255, 210, 70))
	Build.part(folder, Vector3.new(48, 5, 1), ledge * CFrame.new(0, 1, 6), theme)
	Build.part(folder, Vector3.new(48, 26, 3), ledge * CFrame.new(0, -15, 4), rgb(75, 50, 150))

	---------------- Bridge
	local bridge = origin * CFrame.new(-60, 0, -190)
	local bridgeLength = 112
	local finish = bridge * CFrame.new(bridgeLength + 16, 0, 0)
	Build.disc(folder, 18, 6, bridge * CFrame.new(-16, 0, 0), theme)
	Build.disc(folder, 18, 6, finish, rgb(255, 210, 70))
	Props.island(folder, bridge * CFrame.new(-16, -3, 0), 21)
	Props.island(folder, finish * CFrame.new(0, -3, 0), 21)
	Props.place(folder, "Arch", bridge * CFrame.new(-4, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), 1.5)
	Props.place(folder, "Arch", finish * CFrame.new(-12, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), 1.5)
	Props.place(folder, "Trophy", finish * CFrame.new(10, 0, -4) * TURN, 2, { anim = "bob" })
	local flag = Build.part(folder, Vector3.one, finish * CFrame.new(0, 24, 0), WHITE, { Transparency = 1, CanCollide = false })
	Build.floating(flag, 24, 6, 4, "FINISH", rgb(255, 210, 70))
	Props.sparkles(flag, rgb(255, 235, 140), 10, 12, 1.6)
	Build.disc(folder, 95, 2, CFrame.new(bridge.X + 60, slimeY, bridge.Z), SLIME, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.1 })
	Props.place(folder, "Slimey", CFrame.new(bridge.X + bridgeLength / 2, slimeY, bridge.Z - 34) * TURN, 2, { anim = "breathe" })
	for _, x in { -40, 156 } do
		Props.island(folder, bridge * CFrame.new(x, -8, -52), 22)
		Props.place(folder, if x < 0 then world.left else world.right, bridge * CFrame.new(x, -8, -52) * TURN, 2.2, { anim = "breathe" })
	end

	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = folder
	folder.Parent = workspace

	local function shot(from: CFrame, offset: Vector3, look: Vector3): Shot
		return { pos = (from * CFrame.new(offset)).Position, look = (from * CFrame.new(look)).Position }
	end

	return {
		index = index,
		origin = origin,
		spots = spots,
		shots = {
			-- Looking a little low keeps characters above the answer panel.
			Stage = shot(origin, Vector3.new(0, 15, 48), Vector3.new(0, -14, -8)),
			Intro = shot(origin, Vector3.new(34, 26, 62), Vector3.new(0, 8, -10)),
			Throne = shot(origin, Vector3.new(0, 16, 44), Vector3.new(0, -2, 14)),
			Podium = shot(origin, Vector3.new(0, 14, 46), Vector3.new(0, -1, 10)),
			Pit = shot(pit, Vector3.new(0, 48, 62), Vector3.new(0, 0, 0)),
			Bridge = shot(bridge, Vector3.new(bridgeLength / 2, 40, 88), Vector3.new(bridgeLength / 2, -12, 0)),
		},
		screen = screen,
		props = props,
		pit = pit,
		ledge = ledge * CFrame.new(0, 0.2, 0),
		bridge = bridge,
		bridgeLength = bridgeLength,
		slimeY = slimeY,
		throne = origin * CFrame.new(0, 0.8, 14),
	}
end

return Arena
