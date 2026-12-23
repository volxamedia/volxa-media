-- Puts the scripts into a Roblox place file: roblox/SKYBREAK.rbxl. Run by tools/build_roblox.py.
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local Instance, Enum = roblox.Instance, roblox.Enum
local game = Instance.new("DataModel")
local function script(class, name, source, parent)
	local s = Instance.new(class)
	s.Name, s.Source = name, source
	s.Parent = parent
	return s
end
local function service(name, props)
	local s = game:GetService(name)
	for k, v in props or {} do s[k] = v end
	return s
end
service("Workspace", {StreamingEnabled = true, Gravity = 100})
service("Players", {CharacterAutoLoads = false})
service("Lighting", {Technology = Enum.Technology.Future, ClockTime = 0, Brightness = 2})
service("StarterGui", {ShowDevelopmentGui = false})
service("SoundService")

local shared = Instance.new("Folder")
shared.Name = "Skybreak"
for _, dir in {"gen", "src"} do
	for _, f in fs.readDir(dir) do
		local name = f:match("^([%w]+)%.luau$")
		if name then script("ModuleScript", name, fs.readFile(dir .. "/" .. f), shared) end
	end
end
shared.Parent = service("ReplicatedStorage")
script("Script", "SkybreakServer", fs.readFile("src/Server.server.luau"), service("ServerScriptService"))
for _, f in fs.readDir("server") do script("ModuleScript", f:match("^(%w+)%.luau$"), fs.readFile("server/" .. f), service("ServerScriptService")) end

-- open source libraries, unchanged, with their licences (see roblox/CREDITS.md)
local function lib(parent, list)
	local box = Instance.new("Folder")
	box.Name = "Lib"
	for name, kids in list do
		local m = script("ModuleScript", name, fs.readFile("lib/" .. name .. (if fs.isFile("lib/" .. name .. ".luau") then ".luau" else ".lua")), box)
		for _, k in kids do script("ModuleScript", k, fs.readFile("lib/" .. k .. ".lua"), m) end
	end
	local c = Instance.new("StringValue")
	c.Name, c.Value, c.Parent = "Credits", fs.readFile("CREDITS.md"), box
	box.Parent = parent
end
lib(service("ServerScriptService"), {ProfileStore = {}})
lib(shared, {Trove = {}, Spring = {}, CameraShaker = {"CameraShakeInstance", "CameraShakePresets"}})

local player = Instance.new("StarterPlayerScripts")
player.Parent = service("StarterPlayer")
script("LocalScript", "SkybreakClient", fs.readFile("src/Client.client.luau"), player)
-- same-named scripts replace Roblox's own character movement, camera and footsteps: this game has its own
script("ModuleScript", "PlayerModule", "return {}\n", player)
script("LocalScript", "PlayerScriptsLoader", "-- Roblox's default movement and camera are off: SKYBREAK has its own.\n", player)
script("LocalScript", "RbxCharacterSounds", "-- Roblox's default footsteps are off: SKYBREAK has its own.\n", player)

fs.writeFile("SKYBREAK.rbxl", roblox.serializePlace(game))
print("wrote roblox/SKYBREAK.rbxl", #fs.readFile("SKYBREAK.rbxl") // 1024 .. " KB")
