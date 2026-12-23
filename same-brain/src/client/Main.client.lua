--!strict
--[[ Main  (LocalScript, client): starts the controllers and routes server messages to them. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Net = require(Shared:WaitForChild("Net"))
local Controllers = script.Parent:WaitForChild("Controllers")
local Kit = require(Controllers:WaitForChild("Kit"))
local Fx = require(Controllers:WaitForChild("Fx"))
local Scenery = require(Controllers:WaitForChild("Scenery"))
local Toasts = require(Controllers:WaitForChild("Toasts"))
local MatchUI = require(Controllers:WaitForChild("MatchUI"))
local StoreUI = require(Controllers:WaitForChild("StoreUI"))
local LobbyUI = require(Controllers:WaitForChild("LobbyUI"))
local Config = require(Shared:WaitForChild("Config"))

Kit.init()
Fx.init()
Scenery.init()
Toasts.init()
MatchUI.init()
StoreUI.init()
LobbyUI.init()
Fx.music("LobbyMusic")

Net.get("State").OnClientEvent:Connect(function(state)
	LobbyUI.setVisible(state.kind == "lobby")
	Scenery.inLobby = state.kind == "lobby"
	if state.kind == "intro" or state.kind == "podium" then
		Scenery.cheer(1)
	elseif state.kind == "reveal" then
		Scenery.cheer(if state.data.big then 0.9 else 0.45)
	end
	if state.kind == "intro" or state.kind == "rule" or state.kind == "podium" then
		Fx.wipe()
	end
	MatchUI.onState(state)
	StoreUI.onState(state)
end)
Net.get("Toast").OnClientEvent:Connect(Toasts.show)
Net.get("Profile").OnClientEvent:Connect(function(data)
	LobbyUI.onProfile(data)
	MatchUI.onProfile(data)
	StoreUI.onProfile(data)
end)
Net.get("LobbyState").OnClientEvent:Connect(function(data)
	LobbyUI.onLobby(data)
	StoreUI.onLobby(data)
end)
Net.get("Picks").OnClientEvent:Connect(StoreUI.onPicks)
Net.get("Store").OnClientEvent:Connect(StoreUI.onTest)

local effects: { [string]: (any) -> () } = {
	roster = MatchUI.onRoster,
	answered = MatchUI.onAnswered,
	rejected = MatchUI.onRejected,
	camera = Fx.camera,
	shake = Fx.shake,
	splat = Fx.splat,
	confetti = Fx.confetti,
	drumroll = function(seconds)
		task.spawn(Fx.drumroll, seconds)
	end,
	emote = function(info)
		local emote = Config.emote(info.emote)
		if emote then
			Fx.bubble(info.id, emote.icon, 1.6)
			Fx.sound("Pop", 1.3, 0.6)
		end
	end,
	picked = StoreUI.announce,
	party = function(info)
		Toasts.show(`🎉 {info.name} set off a PARTY BOMB!`, "good")
		Scenery.cheer(1)
		Fx.party(info.seconds)
	end,
	bridge = function(info)
		Fx.sound("Good", 1 + info.combo * 0.08)
		Fx.shake(0.4)
		Fx.burst(info.at, Config.PlayerColors, { amount = 24, size = 1.2, speed = 16, up = 24, gravity = 26, life = 1.3, ball = true })
		if info.combo > 1 then
			Toasts.show(`TEAM COMBO x{info.combo}!`, "good")
		end
	end,
	win = function(info)
		-- Give characters a moment to land on the podium.
		task.delay(0.6, function()
			local at = Fx.positionOf(info.id)
			if at then
				Fx.winEffect(info.effect, at)
			end
		end)
	end,
}
Net.get("Fx").OnClientEvent:Connect(function(kind, data)
	local effect = effects[kind]
	if effect then
		effect(data)
	end
end)

-- Everything is connected: ask the server for the current state.
Net.get("Lobby"):FireServer("ready")
