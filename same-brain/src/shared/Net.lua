--!strict
--[[
	Net  (ModuleScript, shared)
	Creates every RemoteEvent from code on the server and looks them up on the client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- Client -> server: Lobby, Submit, Emote, Shop, Store (Robux items).   Server -> client: the rest.
local NAMES = { "Lobby", "Submit", "Emote", "Shop", "Store", "State", "Fx", "Toast", "Profile", "LobbyState", "Picks" }

local FOLDER = "SameBrainRemotes"

function Net.init()
	assert(RunService:IsServer(), "Net.init is server only")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
