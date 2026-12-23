--!strict
--[[
	MatchService  (ModuleScript, server)
	Owns the arenas: starts matches, hands out rewards, runs the podium and "Play Again or Lobby",
	and returns people to the lobby safely however they leave.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Server = script.Parent.Parent
local Arena = require(Server:WaitForChild("World"):WaitForChild("Arena"))
local Build = require(Server.World:WaitForChild("Build"))
local Props = require(Server.World:WaitForChild("Props"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local ContentDeck = require(script.Parent:WaitForChild("ContentDeck"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Match = require(script.Parent:WaitForChild("Match"))
local RoundService = require(script.Parent:WaitForChild("RoundService"))

local MatchService = {}

local arenas: { Arena.Arena } = {}
local decks: { ContentDeck.ContentDeck } = {}
local playing: { [Player]: Match.Match } = {}
local running: { [number]: Match.Match } = {}
local lobbySpawn = CFrame.new()

function MatchService.init(spawnFrame: CFrame)
	lobbySpawn = spawnFrame
	for index = 1, Config.Arenas do
		arenas[index] = Arena.build(index)
		decks[index] = ContentDeck.new()
	end
	Players.PlayerRemoving:Connect(function(player)
		local match = playing[player]
		if match then
			playing[player] = nil
			match:remove(player)
		end
	end)
end

function MatchService.isBusy(index: number): boolean
	return if running[index] then true else false
end

function MatchService.getMatch(player: Player): Match.Match?
	return playing[player]
end

function MatchService.toLobby(player: Player)
	Net.get("State"):FireClient(player, { id = 0, kind = "lobby", duration = 0, endsAt = 0, canAnswer = false })
	Net.get("Fx"):FireClient(player, "camera", nil)
	local rng = Random.new()
	Characters.setWalk(player.Character, true)
	Characters.place(player.Character, lobbySpawn * CFrame.new(rng:NextInteger(-6, 6), 0, rng:NextInteger(-3, 3)))
end

-- A player walks out of a match (Leave button or choosing Lobby at the end).
function MatchService.leave(player: Player)
	local match = playing[player]
	if match then
		playing[player] = nil
		match:remove(player)
		MatchService.toLobby(player)
	end
end

local function buildPodium(match: Match.Match, standings: { Match.Participant })
	local cf = match.arena.origin * CFrame.new(0, 0.4, 10)
	local heights, xs = { 7, 5, 3.5 }, { 0, -9, 9 }
	local colors = { Color3.fromRGB(255, 205, 60), Color3.fromRGB(205, 215, 235), Color3.fromRGB(230, 150, 90) }
	for place = 1, 3 do
		local height = heights[place]
		local spot = cf * CFrame.new(xs[place], 0, 0) * CFrame.Angles(0, math.pi, 0)
		Props.place(match.arena.props, "Podium" .. place, spot, 1, { solid = true })
		local plate = Build.part(match.arena.props, Vector3.new(3, height * 0.5, 0.2), spot * CFrame.new(0, height * 0.46, -4.75), colors[place], { Transparency = 1, CanCollide = false })
		Build.sign(plate, Enum.NormalId.Front, tostring(place), Color3.fromRGB(245, 70, 130))
	end
	for place, p in standings do
		local spot
		if place <= 3 then
			spot = cf * CFrame.new(xs[place], heights[place], 0)
		else
			spot = cf * CFrame.new(({ -18, 18, -25 })[place - 3] or 25, 0, 3) -- beside the blocks, never in front
		end
		match:place(p, spot * CFrame.Angles(0, math.pi, 0), false)
	end
end

-- Bots cannot run the client dance script, so they hop and spin on the server.
local function danceBots(match: Match.Match)
	for _, p in match:active() do
		if p.isBot then
			task.spawn(function()
				local bot = p.bot
				while bot and bot.Parent do
					local parts = Characters.parts(bot)
					if parts then
						parts.model:PivotTo(parts.model:GetPivot() * CFrame.Angles(0, math.rad(45), 0))
						parts.root.AssemblyLinearVelocity = Vector3.new(0, 18, 0)
					end
					task.wait(0.45)
				end
			end)
		end
	end
end

-- Rewards, podium and the "again?" question. Returns the players who want another match.
local function finish(match: Match.Match, short: boolean): { Player }
	match.over = true -- from here on, people leaving no longer cancels anything
	match:cleanRound()
	local standings = match:standings()
	local best = if standings[1] then standings[1].score else 0
	local rewards: { [string]: any } = {}
	local ranking = {}
	for place, p in standings do
		local won = p.score == best and (short or best > 0)
		ranking[place] = { id = p.id, name = p.name, score = p.score, color = p.color, won = won }
		if p.player then
			rewards[p.id] = DataService.finishMatch(p.player, p.score, won)
			local effect = DataService.equipped(p.player, "WinEffect")
			ranking[place].effect = effect and effect.id
		end
	end
	buildPodium(match, standings)
	match:cameraTo("Podium")
	danceBots(match)
	match:screen(if standings[1] then "🏆 " .. standings[1].name else "SAME BRAIN")
	for _, entry in ranking do
		if entry.won then
			match:fx("win", { id = entry.id, effect = entry.effect })
		end
	end
	match:show(
		"podium",
		{ title = if short then "Everyone else left. You win by default!" else "WINNER!", ranking = ranking, rewards = rewards },
		if short then 7 else Config.Match.PodiumTime
	)

	local again: { Player } = {}
	if #match:active() < 2 then
		return again
	end
	match:collect({
		kind = "after",
		duration = Config.Match.AfterMatchTime,
		data = function()
			return { title = "One more round of brains?" }
		end,
		parse = Match.choiceParser(2), -- 1 = Play Again, 2 = Lobby
		bot = function()
			return 1
		end,
		accepted = function(p, choice)
			if p.player and choice == 1 then
				table.insert(again, p.player)
			elseif p.player then
				MatchService.leave(p.player)
			end
		end,
	})
	return again
end

--[[
	Starts a match and keeps it going through every "Play Again".
	onFree runs when the arena is empty again; `stranded` lists people who wanted another
	match but had nobody left to play with (they get re-queued).
]]
function MatchService.start(index: number, players: { Player }, bots: number, onFree: (stranded: { Player }) -> (), firstPick: { player: Player, id: string }?)
	assert(not running[index], "arena is busy")
	if not (RunService:IsStudio() and Config.TestMode.Enabled) then
		bots = 0 -- bots can never appear in the live game
	end
	-- Reserve the arena and the players right away, before anything yields.
	local match = Match.new(arenas[index], decks[index], players, bots)
	match.firstPick = firstPick
	running[index] = match
	for _, player in players do
		playing[player] = match
	end
	task.spawn(function()
		local stranded: { Player } = {}
		while true do
			local current = match
			decks[index]:newMatch()
			current:begin()
			local again: { Player } = {}
			local ok, err = pcall(function()
				RoundService.play(current)
				return nil
			end)
			if not ok and err ~= Match.ABORT then
				warn("[SameBrain] match error:", err)
			end
			local okEnd, result: any = pcall(finish :: any, current, not ok and err == Match.ABORT)
			if okEnd then
				again = result
			else
				warn("[SameBrain] end-of-match error:", result)
			end
			-- Keep only people who are still here.
			local group = {}
			for _, player in again do
				if player.Parent == Players and rawequal(playing[player], current) then
					table.insert(group, player)
				end
			end
			for _, p in current:active() do
				local player = p.player
				if player and not table.find(group, player) then
					playing[player] = nil
					p.active = false
					MatchService.toLobby(player)
				end
			end
			current:destroy()
			if #group >= 1 and #group + bots >= Config.Queue.MinPlayers then
				match = Match.new(arenas[index], decks[index], group, math.min(bots, Config.Queue.MaxPlayers - #group))
				running[index] = match
				for _, player in group do
					playing[player] = match
				end
			else
				for _, player in group do
					playing[player] = nil
					MatchService.toLobby(player)
				end
				stranded = group
				break
			end
		end
		running[index] = nil
		onFree(stranded)
	end)
end

return MatchService
