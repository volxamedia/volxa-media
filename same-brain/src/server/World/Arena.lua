--!strict
--[[
	Arena  (ModuleScript, server)
	Builds one match arena with three zones: the Stage, the Slime Pit (Floor Flip) and the Bridge (Sync Rush).
	Round modules add their own temporary props to `arena.props`, which is emptied after every round.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Build = require(script.Parent:WaitForChild("Build"))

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

function Arena.build(index: number): Arena
	local folder = Instance.new("Folder")
	folder.Name = "SameBrainArena" .. index
	local origin = CFrame.new((index - (Config.Arenas + 1) / 2) * 700, 100, -1600)
	local theme = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1]
	local slimeY = origin.Y - 26

	---------------- Stage
	Build.disc(folder, 48, 5, origin, rgb(75, 50, 150))
	Build.disc(folder, 44, 0.6, origin * CFrame.new(0, 0.4, 0), theme:Lerp(WHITE, 0.55))
	Build.disc(folder, 50, 3, origin * CFrame.new(0, -3, 0), theme)
	for step = 1, 4 do
		Build.disc(folder, 44 - step * 9, 9, origin * CFrame.new(0, 1 - step * 8, 0), rgb(75, 50, 150):Lerp(rgb(30, 20, 60), step / 4))
	end
	local spots = {}
	for slot = 1, 6 do
		local angle = math.rad(-90 + (slot - 3.5) * 24)
		local spot = origin * CFrame.new(math.cos(angle) * 30, 0.4, 14 + math.sin(angle) * 22)
		Build.disc(folder, 3.6, 0.8, spot * CFrame.new(0, 0.8, 0), Config.PlayerColors[slot], { Material = Enum.Material.Neon })
		-- Face the audience camera (+Z side).
		spots[slot] = CFrame.lookAt(spot.Position + Vector3.new(0, 0.8, 0), spot.Position + Vector3.new(0, 0.8, 10))
	end
	local board = Build.part(folder, Vector3.new(46, 22, 2), origin * CFrame.new(0, 19, -30), rgb(38, 24, 84))
	Build.part(folder, Vector3.new(50, 26, 1.5), origin * CFrame.new(0, 19, -31), theme)
	for _, side in { -1, 1 } do
		Build.part(folder, Vector3.new(3, 34, 3), origin * CFrame.new(side * 26, 16, -31), rgb(255, 210, 70))
		Build.ball(folder, 6, origin * CFrame.new(side * 26, 35, -31), rgb(255, 135, 185), { Material = Enum.Material.Neon })
	end
	local screen = Build.sign(board, Enum.NormalId.Back, "SAME BRAIN", WHITE)

	---------------- Slime pit
	local pit = origin * CFrame.new(0, 0, 190)
	Build.disc(folder, 78, 4, CFrame.new(pit.X, slimeY - 1, pit.Z), rgb(90, 60, 150))
	Build.disc(folder, 72, 2, CFrame.new(pit.X, slimeY, pit.Z), SLIME, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.1, Name = "Slime" })
	for step = 0, 23 do
		local turn = CFrame.Angles(0, math.rad(step * 15), 0)
		Build.part(folder, Vector3.new(21, 12, 3), CFrame.new(pit.X, slimeY + 1, pit.Z) * turn * CFrame.new(0, 0, 77), if step % 2 == 0 then theme else WHITE)
	end
	local ledge = pit * CFrame.new(0, 0, 66)
	Build.part(folder, Vector3.new(48, 2, 12), ledge * CFrame.new(0, -1, 0), rgb(255, 210, 70))
	Build.part(folder, Vector3.new(48, 5, 1), ledge * CFrame.new(0, 1, 6), theme)
	Build.part(folder, Vector3.new(48, 26, 3), ledge * CFrame.new(0, -15, 4), rgb(75, 50, 150))

	---------------- Bridge
	local bridge = origin * CFrame.new(-60, 0, -190)
	local bridgeLength = 112
	Build.disc(folder, 18, 6, bridge * CFrame.new(-16, 0, 0), theme)
	Build.disc(folder, 18, 6, bridge * CFrame.new(bridgeLength + 16, 0, 0), rgb(255, 210, 70))
	local flag = Build.part(folder, Vector3.new(1.5, 26, 1.5), bridge * CFrame.new(bridgeLength + 22, 13, 0), WHITE)
	Build.floating(flag, 18, 5, 15, "FINISH", rgb(255, 210, 70))
	Build.disc(folder, 95, 2, CFrame.new(bridge.X + 60, slimeY, bridge.Z), SLIME, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.1 })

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
