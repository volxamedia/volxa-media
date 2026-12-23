--!strict
--[[
	Meshes  (ModuleScript, client)
	Turns the Blender models stored in ReplicatedStorage.SameBrain.Meshes into MeshParts.

	Two ways to get a mesh, best first:
	1. A model called "SameBrainProps" in ReplicatedStorage (made by importing blender/SameBrainProps.glb
	   with Studio's 3D Importer). These are normal uploaded meshes and work everywhere.
	2. Built on the spot with EditableMesh. Works in Studio straight away; a published game needs
	   Experience Settings > Security > "Allow Mesh / Image APIs".
	If neither works, Meshes.get returns nil and the game keeps its simple parts.
]]

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Folder = Shared:WaitForChild("Meshes")

local Meshes = {}

type Info = { size: { number }, center: { number }, verts: number, tris: number, data: string }
export type Template = { part: MeshPart, size: Vector3, center: Vector3 }

local ready: { [string]: Template } = {}
local missing: { [string]: boolean } = {}
local keep: { any } = {} -- EditableMeshes must stay alive while parts use them
local failures = 0

---------------------------------------------------------------- BUILDING

local VERTEX_BYTES = 12 -- three 16-bit positions, three normal bytes, three color bytes

local function construct(info: Info): MeshPart?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- this device has no mesh memory left
	end
	local bytes = EncodingService:Base64Decode(buffer.fromstring(info.data))
	local sx, sy, sz = info.size[1], info.size[2], info.size[3]
	local slice = os.clock()
	local function breathe()
		-- Never hold up a frame for long.
		if os.clock() - slice > 0.005 then
			task.wait()
			slice = os.clock()
		end
	end
	local vertexIds, normalIds, colorIds = table.create(info.verts), table.create(info.verts), table.create(info.verts)
	local normals: { [number]: number }, colors: { [number]: number } = {}, {}
	for index = 1, info.verts do
		local at = (index - 1) * VERTEX_BYTES
		vertexIds[index] = mesh:AddVertex(Vector3.new(
			(buffer.readu16(bytes, at) / 65535 - 0.5) * sx,
			(buffer.readu16(bytes, at + 2) / 65535 - 0.5) * sy,
			(buffer.readu16(bytes, at + 4) / 65535 - 0.5) * sz
		))
		local nx, ny, nz = buffer.readu8(bytes, at + 6), buffer.readu8(bytes, at + 7), buffer.readu8(bytes, at + 8)
		local normalKey = nx * 65536 + ny * 256 + nz
		if not normals[normalKey] then
			normals[normalKey] = mesh:AddNormal(Vector3.new(nx - 128, ny - 128, nz - 128).Unit)
		end
		normalIds[index] = normals[normalKey]
		local r, g, b = buffer.readu8(bytes, at + 9), buffer.readu8(bytes, at + 10), buffer.readu8(bytes, at + 11)
		local colorKey = r * 65536 + g * 256 + b
		if not colors[colorKey] then
			colors[colorKey] = mesh:AddColor(Color3.fromRGB(r, g, b), 1)
		end
		colorIds[index] = colors[colorKey]
		breathe()
	end
	local start = info.verts * VERTEX_BYTES
	for index = 0, info.tris - 1 do
		local at = start + index * 6
		local a, b, c = buffer.readu16(bytes, at) + 1, buffer.readu16(bytes, at + 2) + 1, buffer.readu16(bytes, at + 4) + 1
		local face = mesh:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
		mesh:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
		mesh:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
		breathe()
	end
	-- A fixed-size copy uses far less memory than an editable one.
	local source: any = mesh
	local ok, small = pcall(function(): any
		return AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
	end)
	if ok and small then
		mesh:Destroy()
		source = small
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(source), { CollisionFidelity = Enum.CollisionFidelity.Box })
	table.insert(keep, source)
	return part
end

local function imported(name: string): MeshPart?
	local library = ReplicatedStorage:FindFirstChild("SameBrainProps")
	local found = library and library:FindFirstChild(name, true)
	if found and not found:IsA("MeshPart") then
		found = found:FindFirstChildWhichIsA("MeshPart", true)
	end
	return if found and found:IsA("MeshPart") then found:Clone() else nil
end

local function load(name: string)
	local module = Folder:FindFirstChild(name)
	if not module then
		missing[name] = true
		return
	end
	local info: Info = (require :: any)(module)
	local part = imported(name)
	if not part and failures < 3 then
		local ok, result = pcall(construct, info)
		if ok and result then
			part = result
			failures = 0
		else
			failures += 1
			if RunService:IsStudio() then
				warn(`[SameBrain] Blender mesh "{name}" could not be built, using simple parts instead: {if ok then "out of mesh memory" else result}`)
			end
		end
	end
	if not part then
		missing[name] = true
		return
	end
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	ready[name] = {
		part = part,
		size = Vector3.new(info.size[1], info.size[2], info.size[3]),
		center = Vector3.new(info.center[1], info.center[2], info.center[3]),
	}
end

---------------------------------------------------------------- PUBLIC

local queue: { string } = {}
local wanted: { [string]: boolean } = {}
local working = false

-- Asks for a mesh. It is built in the background; `urgent` ones jump the queue.
function Meshes.request(name: string, urgent: boolean?)
	if not Config.BlenderMeshes or ready[name] or missing[name] then
		return
	end
	if wanted[name] then
		local at = table.find(queue, name)
		if urgent and at then
			table.insert(queue, 1, table.remove(queue, at) :: string)
		end
		return
	end
	wanted[name] = true
	table.insert(queue, if urgent then 1 else #queue + 1, name)
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			load(table.remove(queue, 1) :: string)
			task.wait()
		end
		working = false
	end)
end

function Meshes.get(name: string): Template?
	return ready[name]
end

-- Where a mesh's centre goes when the model stands on `cf`.
function Meshes.frame(template: Template, cf: CFrame, scale: Vector3): CFrame
	return cf * CFrame.new(template.center * scale)
end

function Meshes.clone(template: Template, cf: CFrame, scale: Vector3, tint: Color3?): MeshPart
	local part = template.part:Clone()
	part.Size = template.size * scale
	part.CFrame = Meshes.frame(template, cf, scale)
	if tint then
		part.Color = tint
	end
	return part
end

return Meshes
