--!strict
--[[
	Props  (ModuleScript, server)
	Places decorations. Each one is a Model made of a few simple parts plus a tag naming its Blender mesh.
	Every player's own game swaps the parts for the detailed mesh (see the client's Scenery module).
	If meshes are unavailable the simple parts just stay visible, so the game always looks complete.
]]

local CollectionService = game:GetService("CollectionService")
local Build = require(script.Parent:WaitForChild("Build"))

local Props = {}

local rgb = Color3.fromRGB
local WHITE, PINK, HOT, GOLD = Color3.new(1, 1, 1), rgb(255, 150, 190), rgb(245, 70, 130), rgb(255, 205, 60)
local PURPLE, GREEN, LEAF, ROCK = rgb(140, 95, 235), rgb(110, 215, 95), rgb(60, 175, 90), rgb(165, 140, 190)
local BLUE, RED, ORANGE, BROWN = rgb(70, 160, 250), rgb(240, 65, 75), rgb(255, 145, 50), rgb(165, 105, 70)

-- Simple stand-ins: { shape, color, x, y, z, width, height, depth }. y is the centre.
type Piece = { any }
local function throne(base: Color3, step: Color3, chair: Color3, top: Piece): { Piece }
	return {
		{ "Disc", base, 0, 0.7, 0, 17.2, 1.4, 17.2 }, { "Disc", step, 0, 2, 0, 14, 1.4, 14 }, { "Box", chair, 0, 3.6, 0, 6, 1.4, 5 },
		{ "Box", chair, 0, 8, 2.6, 5.6, 8, 1.4 }, { "Box", chair, -3.1, 5.4, -0.1, 1.2, 2.4, 4.6 }, { "Box", chair, 3.1, 5.4, -0.1, 1.2, 2.4, 4.6 }, top,
	}
end
local SIMPLE: { [string]: { Piece } } = {
	Brainy = { { "Ball", PINK, 0, 2.8, 0, 3.6 }, { "Disc", BLUE, 0, 0.5, 0, 2.4, 1, 2.4 } },
	LinkedBrains = {
		{ "Disc", PURPLE, 0, 0.9, 0, 16.4, 1.8, 16.4 }, { "Disc", GOLD, 0, 2.5, 0, 14, 1.6, 14 },
		{ "Disc", PURPLE, -3.9, 4.6, 0, 2, 3, 2 }, { "Disc", PURPLE, 3.9, 4.6, 0, 2, 3, 2 },
		{ "Ball", PINK, -3.9, 8.4, 0, 5.8 }, { "Ball", PINK, 3.9, 8.4, 0, 5.8 },
	},
	Logo = {},
	Island = { { "Disc", GREEN, 0, -0.5, 0, 19.6, 1, 19.6 }, { "Disc", ROCK, 0, -2.5, 0, 16, 3, 16 }, { "Disc", ROCK, 0, -6, 0, 9, 4, 9 } },
	TreePuff = { { "Disc", BROWN, 0, 4, 0, 1.7, 8, 1.7 }, { "Ball", LEAF, 0, 10, 0, 8 } },
	Swirl = { { "Disc", WHITE, 0, 4.5, 0, 0.9, 9, 0.9 }, { "Ball", HOT, 0, 11, 0, 7 } },
	Mushroom = { { "Disc", WHITE, 0, 1.6, 0, 3, 3.2, 3 }, { "Disc", HOT, 0, 4, 0, 8, 2.4, 8 }, { "Disc", HOT, 0, 5.7, 0, 5, 1.2, 5 } },
	Flowers = { { "Ball", HOT, 0.8, 1.6, 0, 0.8 }, { "Ball", GOLD, -0.7, 1.9, 0.5, 0.8 } },
	Bush = { { "Ball", LEAF, 0, 0.8, 0, 3.2 }, { "Ball", LEAF, 1.6, 0.5, 0, 2.3 }, { "Ball", LEAF, -1.6, 0.5, 0, 2.3 } },
	Rocks = { { "Ball", ROCK, 0, 0.8, 0, 3.4 }, { "Ball", ROCK, -2, 0.4, 0.4, 2 } },
	Cloud = { { "Ball", WHITE, 0, 0, 0, 9 }, { "Ball", WHITE, 6, -0.8, 0, 7 }, { "Ball", WHITE, -6, -0.6, 0, 7.5 } },
	Balloon = { { "Ball", HOT, 0, 12, 0, 11 }, { "Box", BROWN, 0, 1.2, 0, 2.6, 2.2, 2.6 } },
	Portal = {
		{ "Disc", WHITE, 0, 0.6, 0, 15.2, 1.2, 15.2 }, { "Box", WHITE, -6.3, 8, 0, 2, 13, 2 }, { "Box", WHITE, 6.3, 8, 0, 2, 13, 2 },
		{ "Box", WHITE, 0, 14.5, 0, 14.6, 2, 2 }, { "Ball", PINK, 0, 16, 0, 3 },
	},
	BoardFrame = {
		{ "Box", PURPLE, 0, 16, -0.5, 25, 28, 1.2 }, { "Box", GOLD, -12.5, 15.5, 0, 2, 31, 2 }, { "Box", GOLD, 12.5, 15.5, 0, 2, 31, 2 },
	},
	Speaker = { { "Box", PURPLE, 0, 4, 0, 5, 8, 4 }, { "Ball", HOT, 0, 2.7, -1.2, 2.6 }, { "Ball", rgb(110, 235, 240), 0, 6.1, -1.4, 1.8 } },
	Lamp = { { "Disc", PURPLE, 0, 4.3, 0, 0.7, 8.6, 0.7 }, { "Ball", rgb(255, 245, 190), 0, 10, 0, 2.7 } },
	Cannon = { { "Disc", RED, 0, 0.6, 0, 6, 1.2, 6 }, { "Ball", BLUE, 0, 4, 0, 4.4 } },
	Arch = { { "Box", HOT, -6, 6, 0, 1.8, 12, 1.8 }, { "Box", HOT, 6, 6, 0, 1.8, 12, 1.8 }, { "Box", WHITE, 0, 12.6, 0, 13.8, 1.8, 1.8 } },
	Star = { { "Ball", GOLD, 0, 0, 0, 2.2 } },
	StageFrame = {
		{ "Box", GOLD, -24.4, 18.5, -0.4, 2.6, 37, 2.6 }, { "Box", GOLD, 24.4, 18.5, -0.4, 2.6, 37, 2.6 }, { "Box", GOLD, 0, 36, 0, 70, 2.6, 2.4 },
		{ "Box", HOT, -29.5, 18, 0, 8, 32, 1 }, { "Box", HOT, 29.5, 18, 0, 8, 32, 1 },
	},
	Throne = {
		{ "Disc", PURPLE, 0, 0.7, 0, 17.2, 1.4, 17.2 }, { "Disc", GOLD, 0, 2, 0, 14, 1.4, 14 }, { "Disc", HOT, 0, 2.85, 0, 11, 0.4, 11 },
		{ "Box", GOLD, 0, 8.4, 2.6, 6.8, 11, 1.4 }, { "Box", GOLD, -3.1, 5.4, -0.1, 1.2, 3, 4.6 }, { "Box", GOLD, 3.1, 5.4, -0.1, 1.2, 3, 4.6 },
		{ "Box", GOLD, 0, 3.6, 0, 6, 1.4, 5 }, { "Ball", HOT, -3.6, 14, 2.6, 1.9 }, { "Ball", HOT, 3.6, 14, 2.6, 1.9 },
	},
	Crown = { { "Disc", GOLD, 0, 1.4, 0, 10.4, 2.8, 10.4 }, { "Ball", HOT, 0, 3, 0, 8 }, { "Box", GOLD, 0, 4.4, -4.6, 1.6, 5, 1 }, { "Box", GOLD, 0, 4.4, 4.6, 1.6, 5, 1 }, { "Box", GOLD, -4.6, 4.4, 0, 1, 5, 1.6 }, { "Box", GOLD, 4.6, 4.4, 0, 1, 5, 1.6 } },
	ThroneDuck = throne(BLUE, WHITE, GOLD, { "Ball", GOLD, 0, 11.2, 3.3, 5.8 }),
	ThroneCandy = throne(HOT, WHITE, PINK, { "Ball", HOT, 0, 11.2, 2.4, 7 }),
	ThroneIce = throne(BLUE, WHITE, rgb(150, 220, 255), { "Box", rgb(200, 240, 255), 0, 12, 2.6, 3, 8, 2 }),
	ThroneRocket = throne(PURPLE, rgb(200, 210, 230), WHITE, { "Ball", RED, 0, 12.6, 2.8, 5 }),
	ThroneCactus = throne(ORANGE, rgb(250, 210, 140), LEAF, { "Ball", LEAF, 0, 12, 2.8, 5.4 }),
	Podium1 = { { "Box", GOLD, 0, 3.5, 0, 8, 7, 8 } },
	Podium2 = { { "Box", rgb(205, 215, 235), 0, 2.5, 0, 8, 5, 8 } },
	Podium3 = { { "Box", rgb(230, 150, 90), 0, 1.75, 0, 8, 3.5, 8 } },
	Trophy = { { "Disc", PURPLE, 0, 0.5, 0, 3.4, 1, 3.4 }, { "Disc", GOLD, 0, 3.4, 0, 3.4, 4.6, 3.4 }, { "Ball", PINK, 0, 5.8, 0, 3 } },
	Slimey = { { "Ball", GREEN, 0, 4, 0, 11 }, { "Ball", WHITE, -1.7, 7.4, -3.6, 2.8 }, { "Ball", WHITE, 1.8, 7.6, -3.6, 2.6 } },
	Cupcake = { { "Disc", BLUE, 0, 2.2, 0, 7, 4.4, 7 }, { "Ball", PINK, 0, 6.5, 0, 8 }, { "Ball", RED, 0, 11, 0, 2.3 } },
	Donut = { { "Ball", PINK, 0, 5.3, 0, 10 } },
	Octopus = { { "Ball", HOT, 0, 7, 0, 8 }, { "Disc", HOT, 0, 1.5, 0, 9, 3, 9 } },
	Coral = { { "Box", RED, 0, 4, 0, 1.6, 8, 1.6 }, { "Box", PURPLE, -3.4, 2.6, 0, 1.2, 5.2, 1.2 }, { "Box", ORANGE, 3.2, 3, 0, 1.2, 6, 1.2 } },
	Fish = { { "Ball", ORANGE, 0, 0, 0, 5 } },
	Pancakes = { { "Disc", WHITE, 0, 0.5, 0, 13.4, 1, 13.4 }, { "Disc", ORANGE, 0, 3.7, 0, 9.4, 5.6, 9.4 }, { "Box", GOLD, 0, 7.2, 0, 2.2, 1.2, 2.2 } },
	Toast = { { "Box", rgb(230, 165, 95), 0, 4.4, 0, 6.6, 7, 1.5 } },
	Egg = { { "Disc", WHITE, 0, 0.3, 0, 10, 0.7, 10 }, { "Ball", ORANGE, 0, 0.6, 0, 3.6 } },
	Dino = { { "Ball", LEAF, 0, 4.2, 0, 6.4 }, { "Ball", LEAF, 0, 10, -1, 4.8 } },
	Palm = { { "Disc", BROWN, 0, 6, 0, 1.6, 12, 1.6 }, { "Ball", LEAF, 0, 13, 0, 7 } },
	Volcano = { { "Disc", ROCK, 0, 2, 0, 18, 4, 18 }, { "Disc", ROCK, 0, 6, 0, 11, 4, 11 }, { "Disc", ORANGE, 0, 9, 0, 6, 2, 6 } },
}

export type Options = {
	tint: Color3?, -- recolors the pale meshes (trees, bushes, portals, curtains)
	anim: string?, -- "bob", "sway", "spin", "float", "swim", "hop" or "breathe"
	solid: boolean?, -- can be stood on / bumped into
	toy: string?, -- "bounce", "cannon" or "boing": something players can play with
}

-- scale is a number, or a Vector3 to stretch. The prop stands on `cf` and faces its LookVector.
function Props.place(parent: Instance, mesh: string, cf: CFrame, scale: (number | Vector3)?, options: Options?): Model
	local simple = SIMPLE[mesh]
	assert(simple, "No prop called " .. mesh)
	local size: Vector3 = if type(scale) == "number" then Vector3.one * scale elseif scale then scale else Vector3.one
	local chosen: Options = options or {}
	local model = Instance.new("Model")
	model.Name = mesh
	for _, piece in simple do
		local shape, color, x, y, z, w = piece[1], piece[2], piece[3], piece[4], piece[5], piece[6]
		local h, d = piece[7] or w, piece[8] or w
		if chosen.tint and color ~= GOLD and color ~= BROWN and color ~= PINK then
			color = chosen.tint
		end
		local at = cf * CFrame.new(x * size.X, y * size.Y, z * size.Z)
		local extra = { CanCollide = chosen.solid == true, CanTouch = chosen.toy ~= nil }
		if shape == "Disc" then
			Build.disc(model, w * size.X / 2, h * size.Y, at * CFrame.new(0, h * size.Y / 2, 0), color, extra)
		elseif shape == "Ball" then
			Build.ball(model, w * math.min(size.X, size.Y, size.Z), at, color, extra)
		else
			Build.part(model, Vector3.new(w * size.X, h * size.Y, d * size.Z), at, color, extra)
		end
	end
	model:SetAttribute("Mesh", mesh)
	model:SetAttribute("At", cf)
	model:SetAttribute("Scale", size)
	model:SetAttribute("Tint", chosen.tint)
	model:SetAttribute("Anim", chosen.anim)
	model:SetAttribute("Toy", chosen.toy)
	CollectionService:AddTag(model, "SameBrainProp")
	model.Parent = parent
	return model
end

-- A small floating island with things standing on it.
function Props.island(parent: Instance, cf: CFrame, radius: number, solid: boolean?): Model
	return Props.place(parent, "Island", cf, Vector3.new(radius / 10, radius / 10 * 0.9, radius / 10), { solid = solid })
end

-- Glittery particles, using the sparkle texture built into Roblox.
function Props.sparkles(part: BasePart, color: Color3, rate: number, speed: number, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.6
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1.2, 2.4)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Parent = part
end

return Props
