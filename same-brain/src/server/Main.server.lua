--!strict
--[[ Main  (Script, server): builds the world, starts every service and wires up the remotes. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
Net.init() -- must run before any service looks up a remote

local Server = script.Parent
local Services = Server:WaitForChild("Services")
local Characters = require(Services:WaitForChild("Characters"))
local Cosmetics = require(Services:WaitForChild("Cosmetics"))
local DataService = require(Services:WaitForChild("DataService"))
local Guard = require(Services:WaitForChild("Guard"))
local MatchService = require(Services:WaitForChild("MatchService"))
local QueueService = require(Services:WaitForChild("QueueService"))
local StoreService = require(Services:WaitForChild("StoreService"))
local Lobby = require(Server:WaitForChild("World"):WaitForChild("Lobby"))

local lobby = Lobby.build()
MatchService.init(lobby.spawnFrame)
QueueService.init(lobby)
Cosmetics.init()
DataService.init(function(top)
	for index, row in lobby.boardRows do
		local entry = top[index]
		row.Text = if entry then `  {index}. {entry.name}  -  {entry.wins} wins` else ""
	end
end)

StoreService.init(lobby)

---------------------------------------------------------------- REMOTES (all rate limited by Guard)

Guard.listen("Lobby", 3, 6, function(player, action, value)
	QueueService.handle(player, action, value)
	if action == "ready" then
		DataService.push(player)
	end
end)

Guard.listen("Submit", 5, 8, function(player, phaseId, value)
	local match = MatchService.getMatch(player)
	if match then
		match:submit(player, phaseId, value)
	end
end)

Guard.listen("Emote", 4, 8, function(player, index)
	if not Guard.isInt(index, 1, #Config.Emotes + #Config.PackEmotes) then
		return
	elseif index > #Config.Emotes and not DataService.hasPass(player, "EmotePack") then
		return
	end
	local payload = { id = tostring(player.UserId), emote = index }
	local match = MatchService.getMatch(player)
	if match then
		match:fx("emote", payload)
	else
		local remote = Net.get("Fx")
		for _, other in Players:GetPlayers() do
			if not MatchService.getMatch(other) then
				remote:FireClient(other, "emote", payload)
			end
		end
	end
end)

Guard.listen("Shop", 2, 4, function(player, action, id)
	local ok, message
	if action == "daily" then
		ok, message = DataService.claimDaily(player)
	elseif type(id) == "string" and #id <= 40 and action == "buy" then
		ok, message = DataService.buy(player, id)
	elseif type(id) == "string" and #id <= 40 and action == "equip" then
		ok, message = DataService.toggleEquip(player, id)
	else
		return
	end
	Net.get("Toast"):FireClient(player, message, if ok then "coin" else "bad")
end)

Guard.listen("Store", 3, 6, function(player, action, value)
	StoreService.handle(player, action, value)
end)

---------------------------------------------------------------- LOBBY CARETAKING

local obbyDone: { [Player]: boolean } = {}
lobby.finish.Touched:Connect(function(hit)
	local character = hit.Parent
	local player = character and Players:GetPlayerFromCharacter(character :: any)
	if player and not obbyDone[player] then
		obbyDone[player] = true
		DataService.addCoins(player, Config.Rewards.ObbyCoins)
		Net.get("Toast"):FireClient(player, `Obby complete! +{Config.Rewards.ObbyCoins} coins`, "coin")
		Net.get("Fx"):FireClient(player, "confetti", 50)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	obbyDone[player] = nil
end)

-- Anyone who falls off the island pops back to the spawn.
task.spawn(function()
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local parts = Characters.parts(player.Character)
			if parts and not MatchService.getMatch(player) and parts.root.Position.Y < lobby.killY then
				Characters.place(player.Character, lobby.spawnFrame)
			end
		end
	end
end)
