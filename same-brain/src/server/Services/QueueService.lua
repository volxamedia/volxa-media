--!strict
--[[
	QueueService  (ModuleScript, server)
	Quick Play queues (one per portal/arena) and private rooms with 4-character codes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Monetization = require(Shared:WaitForChild("MonetizationConfig"))
local Lobby = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Lobby"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local RoundService = require(script.Parent:WaitForChild("RoundService"))

local QueueService = {}

type Slot = { members: { Player }, endsAt: number?, pick: { player: Player, id: string }? }
type Room = { code: string, host: Player, members: { Player } }

local C = Config.Queue
local slots: { Slot } = {}
local rooms: { [string]: Room } = {}
local portals: { Lobby.Portal } = {}
local rng = Random.new()

local function toast(player: Player, text: string, mood: string?)
	Net.get("Toast"):FireClient(player, text, mood)
end

local function botFill(humans: number): number
	if RunService:IsStudio() and Config.TestMode.Enabled then
		return math.max(0, math.clamp(Config.TestMode.FillTo, C.MinPlayers, C.MaxPlayers) - humans)
	end
	return 0
end

local function slotOf(player: Player): number?
	for index, slot in slots do
		if table.find(slot.members, player) then
			return index
		end
	end
	return nil
end

local function roomOf(player: Player): Room?
	for _, room in rooms do
		if table.find(room.members, player) then
			return room
		end
	end
	return nil
end

---------------------------------------------------------------- STATE FOR CLIENTS

local lastSent: { [Player]: string } = {}

local function broadcast()
	local public = {}
	for index, slot in slots do
		local busy = MatchService.isBusy(index)
		local count = #slot.members
		public[index] = { count = count, busy = busy, endsAt = slot.endsAt, pickedBy = slot.pick and slot.pick.player.DisplayName }
		local portal = portals[index]
		if portal then
			local status = "Walk in to play!"
			if busy then
				status = "Match in progress"
			elseif slot.endsAt then
				status = `Starting in {math.max(0, math.ceil(slot.endsAt - workspace:GetServerTimeNow()))}`
			elseif count > 0 then
				status = `Waiting for {C.MinPlayers - count} more`
			end
			local text = `ARENA {index}   {count}/{C.MaxPlayers}\n{status}`
			if portal.label.Text ~= text then
				portal.label.Text = text
				portal.glow.Transparency = if busy then 0.8 else 0.35
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local room = roomOf(player)
		local roomData = nil
		if room then
			local names = {}
			for index, member in room.members do
				names[index] = member.DisplayName
			end
			roomData = { code = room.code, isHost = room.host == player, host = room.host.DisplayName, members = names }
		end
		local slotIndex = slotOf(player)
		-- Only send when something this player can see has changed.
		local key = `{slotIndex}|{MatchService.getMatch(player) ~= nil}`
		for _, slot in public do
			key ..= `|{slot.count},{slot.busy},{slot.endsAt},{slot.pickedBy}`
		end
		if roomData then
			key ..= `|{roomData.code},{roomData.isHost},{table.concat(roomData.members, ",")}`
		end
		if lastSent[player] ~= key then
			lastSent[player] = key
			Net.get("LobbyState"):FireClient(player, { slots = public, slot = slotIndex, room = roomData, rounds = RoundService.choices(), inMatch = MatchService.getMatch(player) ~= nil })
		end
	end
end

---------------------------------------------------------------- QUICK PLAY

local function leaveSlot(player: Player)
	for _, slot in slots do
		local at = table.find(slot.members, player)
		if at then
			table.remove(slot.members, at)
			local pick = slot.pick
			if pick and pick.player == player then
				slot.pick = nil -- it was only reserved, so the token was never spent
			end
		end
	end
end

local function leaveRoom(player: Player)
	local room = roomOf(player)
	if not room then
		return
	end
	table.remove(room.members, table.find(room.members, player) :: number)
	if #room.members == 0 then
		rooms[room.code] = nil
	elseif room.host == player then
		room.host = room.members[1]
		toast(room.host, "You're the room host now!", "info")
	end
end

function QueueService.joinSlot(player: Player, index: number, quiet: boolean?)
	local slot = slots[index]
	if not slot or MatchService.getMatch(player) or table.find(slot.members, player) then
		return
	elseif roomOf(player) then
		if not quiet then
			toast(player, "Leave your private room first!", "bad")
		end
		return
	elseif MatchService.isBusy(index) then
		toast(player, "That arena is busy. Try another portal!", "bad")
		return
	elseif #slot.members >= C.MaxPlayers then
		toast(player, "That arena is full. Try another portal!", "bad")
		return
	end
	leaveSlot(player)
	table.insert(slot.members, player)
	toast(player, `You're in line for Arena {index}!`, "good")
end

function QueueService.quickPlay(player: Player)
	if slotOf(player) then
		return
	end
	-- Join the fullest open queue so groups form quickly.
	local best, bestCount = nil :: number?, -1
	for index, slot in slots do
		local count = #slot.members
		if not MatchService.isBusy(index) and count < C.MaxPlayers and count > bestCount then
			best, bestCount = index, count
		end
	end
	if best then
		QueueService.joinSlot(player, best)
	else
		toast(player, "All arenas are busy. One will open soon!", "info")
	end
end

local function launch(index: number, members: { Player }, bots: number, pick: { player: Player, id: string }?)
	MatchService.start(index, members, bots, function(stranded)
		for _, player in stranded do
			if player.Parent == Players and not roomOf(player) then
				toast(player, "Not enough players stayed. Finding new brains…", "info")
				QueueService.quickPlay(player)
			end
		end
	end, pick)
end

local function tickSlot(index: number, slot: Slot)
	if MatchService.isBusy(index) then
		slot.endsAt = nil
		return
	end
	local now = workspace:GetServerTimeNow()
	local humans = #slot.members
	local total = if humans > 0 then humans + botFill(humans) else 0
	if total < C.MinPlayers then
		slot.endsAt = nil
		slot.pick = nil
		return
	end
	if not slot.endsAt then
		slot.endsAt = now + C.Countdown
	end
	if humans >= C.MaxPlayers then
		slot.endsAt = math.min(slot.endsAt :: number, now + C.FullCountdown)
	end
	if now >= (slot.endsAt :: number) then
		local members, pick = slot.members, slot.pick
		slot.members = {}
		slot.endsAt = nil
		slot.pick = nil
		launch(index, members, botFill(#members), pick)
	end
end

-- "Pick the first round" during the countdown. Reserved here, paid for when the match starts.
function QueueService.pickRound(player: Player, id: string): (boolean, string?)
	local index = slotOf(player)
	local slot = if index then slots[index] else nil
	local module = RoundService.modules[id]
	if not slot or not slot.endsAt or workspace:GetServerTimeNow() >= slot.endsAt then
		return false, "Too late for that one! You keep your token."
	elseif not module then
		return false, "That round can't be picked."
	elseif slot.pick then
		return false, `{slot.pick.player.DisplayName} picked first! You keep your token.`
	elseif Monetization.MaxRoundPicks < 1 or DataService.tokens(player, "RoundPick") < 1 then
		return false, "You need a Round Pick token."
	end
	slot.pick = { player = player, id = id }
	for _, member in slot.members do
		Net.get("Fx"):FireClient(member, "picked", { name = player.DisplayName, icon = module.icon, label = module.name, id = id })
	end
	return true, nil
end

---------------------------------------------------------------- PRIVATE ROOMS

local function newCode(): string
	local letters = C.RoomCodeLetters
	local code
	repeat
		code = ""
		for _ = 1, 4 do
			local at = rng:NextInteger(1, #letters)
			code ..= letters:sub(at, at)
		end
	until not rooms[code]
	return code
end

function QueueService.createRoom(player: Player)
	if MatchService.getMatch(player) or roomOf(player) then
		return
	end
	leaveSlot(player)
	local code = newCode()
	rooms[code] = { code = code, host = player, members = { player } }
	toast(player, `Room {code} is open!`, "good")
end

function QueueService.joinRoom(player: Player, code: any)
	if type(code) ~= "string" or #code ~= 4 or MatchService.getMatch(player) then
		toast(player, "Room codes have 4 characters.", "bad")
		return
	end
	local room = rooms[code:upper()]
	if not room then
		toast(player, "No room with that code in this server.", "bad")
		return
	elseif table.find(room.members, player) then
		return
	elseif #room.members >= C.MaxPlayers then
		toast(player, "That room is full!", "bad")
		return
	elseif MatchService.getMatch(room.host) then
		toast(player, "That room is mid-match. Try again soon!", "bad")
		return
	end
	leaveSlot(player)
	leaveRoom(player)
	table.insert(room.members, player)
	for _, member in room.members do
		toast(member, player.DisplayName .. " joined the room!", "good")
	end
end

function QueueService.startRoom(player: Player)
	local room = roomOf(player)
	if not room or room.host ~= player then
		toast(player, "Only the host can start.", "bad")
		return
	end
	local members = {}
	for _, member in room.members do
		if not MatchService.getMatch(member) then
			table.insert(members, member)
		end
	end
	local bots = botFill(#members)
	if #members + bots < C.MinPlayers then
		toast(player, "You need at least 2 players.", "bad")
		return
	elseif MatchService.getMatch(player) then
		return
	end
	-- Use an idle arena that nobody is queueing for.
	for index, slot in slots do
		if not MatchService.isBusy(index) and #slot.members == 0 then
			launch(index, members, bots)
			return
		end
	end
	toast(player, "All arenas are in use. Try again in a moment!", "bad")
end

---------------------------------------------------------------- SETUP

function QueueService.init(lobby: Lobby.Lobby)
	portals = lobby.portals
	for index = 1, Config.Arenas do
		slots[index] = { members = {}, endsAt = nil, pick = nil }
	end
	local touchedAt: { [Player]: number } = {}
	for index, portal in portals do
		portal.touch.Touched:Connect(function(hit)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character :: any)
			if player and os.clock() - (touchedAt[player] or 0) > 1.5 then
				touchedAt[player] = os.clock()
				QueueService.joinSlot(player, index)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		leaveSlot(player)
		leaveRoom(player)
		lastSent[player] = nil
		touchedAt[player] = nil
	end)
	task.spawn(function()
		while true do
			for index, slot in slots do
				tickSlot(index, slot)
			end
			broadcast()
			task.wait(0.25)
		end
	end)
end

-- Every lobby button. Unknown or malformed actions are ignored.
function QueueService.handle(player: Player, action: any, value: any)
	if action == "ready" then
		lastSent[player] = nil
		-- Invites carry the room code; use it if that room lives in this server.
		local ok, join = pcall(function()
			return player:GetJoinData()
		end)
		local code = ok and join and join.LaunchData
		if type(code) == "string" and #code == 4 and rooms[code] and not roomOf(player) then
			QueueService.joinRoom(player, code)
		end
	elseif action == "quick" then
		if roomOf(player) then
			toast(player, "Leave your private room first!", "bad")
		elseif not MatchService.getMatch(player) then
			QueueService.quickPlay(player)
		end
	elseif action == "leaveQueue" then
		leaveSlot(player)
	elseif action == "createRoom" then
		QueueService.createRoom(player)
	elseif action == "joinRoom" then
		QueueService.joinRoom(player, value)
	elseif action == "leaveRoom" then
		leaveRoom(player)
	elseif action == "startRoom" then
		QueueService.startRoom(player)
	elseif action == "leaveMatch" then
		MatchService.leave(player)
	end
end

return QueueService
