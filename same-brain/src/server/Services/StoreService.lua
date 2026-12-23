--!strict
--[[
	StoreService  (ModuleScript, server)
	Everything that involves Robux: purchase prompts, the one ProcessReceipt callback, Game Pass checks,
	Party Bombs, lobby crowns and the VIP extras. The client can only ask; every decision is made here.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Monetization = require(Shared:WaitForChild("MonetizationConfig"))
local Net = require(Shared:WaitForChild("Net"))
local Lobby = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Lobby"))
local Props = require(script.Parent.Parent.World:WaitForChild("Props"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local PickService = require(script.Parent:WaitForChild("PickService"))
local QueueService = require(script.Parent:WaitForChild("QueueService"))

local StoreService = {}

local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
local RETRY = Enum.ProductPurchaseDecision.NotProcessedYet

local lobby: Lobby.Lobby

local function toast(player: Player, text: string, mood: string?)
	Net.get("Toast"):FireClient(player, text, mood)
end

-- Pretend purchases need BOTH the setting and Studio, so they can never happen in the live game.
local function fakeMode(): boolean
	return RunService:IsStudio() and Monetization.FakePurchasesInStudio
end

---------------------------------------------------------------- PARTY BOMB

local REVEALS = { reveal = true, scores = true, podium = true }
local partyUntil: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any -- one party at a time per arena or lobby

local function useParty(player: Player): (boolean, string)
	local match = MatchService.getMatch(player)
	local place: any = match or lobby
	if DataService.tokens(player, "PartyBomb") < 1 then
		return false, "You don't have a Party Bomb."
	elseif match and not REVEALS[match.showing or ""] then
		return false, "Save it for a reveal, a scoreboard or the lobby!"
	elseif os.clock() < (partyUntil[place] or 0) then
		return false, "A party is already going! Try again in a moment."
	elseif not DataService.spendToken(player, "PartyBomb") then
		return false, "Your save is still loading. Try again soon!"
	end
	partyUntil[place] = os.clock() + Monetization.PartySeconds
	local payload = { name = player.DisplayName, seconds = Monetization.PartySeconds }
	if match then
		match:fx("party", payload)
	else
		for _, other in Players:GetPlayers() do
			if not MatchService.getMatch(other) then
				Net.get("Fx"):FireClient(other, "party", payload)
			end
		end
	end
	return true, "PARTY TIME!"
end

---------------------------------------------------------------- CROWN THE LOBBY

type Crowning = { player: Player, name: string }
local crownLine: { Crowning } = {}

local function useCrown(player: Player): (boolean, string)
	-- Waiting in line costs nothing. The token is only spent when the crown goes up.
	local waiting = 0
	for _, entry in crownLine do
		if entry.player == player then
			waiting += 1
		end
	end
	if DataService.tokens(player, "Crown") <= waiting then
		return false, if waiting > 0 then "Your crown is already in line!" else "You don't have a crown."
	end
	table.insert(crownLine, { player = player, name = player.DisplayName })
	return true, `Your crown is number {#crownLine} in line!`
end

local function crownLoop()
	local screen = lobby.crownScreen
	local idle = screen.label.Text
	while true do
		task.wait(0.5)
		local entry = table.remove(crownLine, 1)
		if entry and entry.player.Parent == Players and DataService.spendToken(entry.player, "Crown") then
			local crown = Props.place(screen.part.Parent :: Instance, "Crown", screen.crownAt, 2.4, { anim = "spin" })
			for _, player in Players:GetPlayers() do
				if not MatchService.getMatch(player) then
					toast(player, `👑 {entry.name} wears the lobby crown!`, "good")
				end
			end
			local endsAt = os.clock() + Monetization.CrownSeconds
			while os.clock() < endsAt do
				local left = math.ceil(endsAt - os.clock())
				screen.label.Text = `👑 {entry.name} 👑\n{left // 60}:{string.format("%02d", left % 60)}`
				task.wait(0.5)
			end
			crown:Destroy()
			screen.label.Text = idle
		end
	end
end

---------------------------------------------------------------- DEVELOPER PRODUCTS

local USES: { [string]: (Player) -> (boolean, string) } = { PartyBomb = useParty, Crown = useCrown }

-- Saves the purchase first. Only then are instant items set off, by spending the token that was just saved.
local function grant(player: Player, item: Monetization.Item, purchaseId: string): Enum.ProductPurchaseDecision
	local reward = item.reward
	if not reward then
		return RETRY
	end
	local outcome = DataService.grantPurchase(player, purchaseId, reward)
	if not outcome then
		return RETRY -- not saved, so Roblox must ask again later
	elseif outcome == "granted" and player.Parent == Players then
		toast(player, `{item.name} is yours. Thank you!`, "coin")
		local use = USES[item.token or ""]
		if use then
			local ok, message = use(player)
			toast(player, if ok then message else "Saved for later. " .. message, "info")
		end
	end
	return GRANTED
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local item: Monetization.Item? = nil
	for _, candidate in Monetization.Items do
		local id = Monetization.id(candidate.key)
		if candidate.kind == "product" and id ~= 0 and id == receipt.ProductId then
			item = candidate
		end
	end
	if not item then
		warn(`[SameBrain] A purchase of product {receipt.ProductId} came in, but that ID is not in MonetizationConfig.`)
		return RETRY
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	-- Roblox re-sends unfinished receipts right when someone joins, so give their save a moment to load.
	local deadline = os.clock() + 8
	while player and player.Parent == Players and not DataService.isLoaded(player) and os.clock() < deadline do
		task.wait(0.25)
	end
	if not player or player.Parent ~= Players or not DataService.isLoaded(player) then
		return RETRY
	end
	return grant(player, item, tostring(receipt.PurchaseId))
end

---------------------------------------------------------------- GAME PASSES

local checking: { [Player]: { [string]: boolean } } = {}

--[[
	Asks Roblox whether the player owns a pass. After a purchase Roblox can keep answering "no" for a while,
	and the "purchase finished" signal can be faked by exploiters, so only this check ever unlocks anything.
]]
local function checkPass(player: Player, item: Monetization.Item, delays: { number }, justBought: boolean)
	local id = Monetization.id(item.key)
	local busy = checking[player]
	if id == 0 or not busy or busy[item.key] or DataService.hasPass(player, item.key) then
		return
	end
	busy[item.key] = true
	for _, delaySeconds in delays do
		task.wait(delaySeconds)
		if player.Parent ~= Players then
			break
		end
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok and owns then
			DataService.setPass(player, item.key)
			break
		elseif ok and not justBought then
			break -- a clear "no" on joining is final; only failures are tried again
		end
	end
	busy[item.key] = nil
end

local function vipToken(player: Player)
	if DataService.claimVip(player) then
		toast(player, "⭐ Your free VIP Round Pick for today is here!", "good")
	end
end

local function onPlayer(player: Player)
	checking[player] = {}
	while player.Parent == Players and not DataService.get(player) do
		task.wait(0.1)
	end
	for _, item in Monetization.Items do
		if item.kind == "pass" then
			task.spawn(checkPass, player, item, { 0, 2, 5, 10 }, false)
		end
	end
end

---------------------------------------------------------------- BUY BUTTONS

local fakeOffer: { [Player]: string } = {}

local function buy(player: Player, key: any)
	local item = if type(key) == "string" then Monetization.get(key) else nil
	if not item then
		return
	elseif item.kind == "pass" and DataService.hasPass(player, item.key) then
		toast(player, "You already own that!", "info")
		return
	elseif not DataService.isLoaded(player) then
		toast(player, "Your save hasn't loaded, so buying is off for now. Try again soon!", "bad")
		return
	end
	if fakeMode() then
		fakeOffer[player] = item.key
		Net.get("Store"):FireClient(player, item.key)
		return
	end
	local id = Monetization.id(item.key)
	if id == 0 then
		return -- not for sale
	end
	local ok, err = pcall(function()
		if item.kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
		return nil
	end)
	if not ok then
		warn("[SameBrain] Could not open a purchase window:", err)
		toast(player, "Roblox couldn't open that right now. Nothing was charged.", "bad")
	end
end

-- Studio's pretend window was answered. Runs the same grant code as a real purchase.
local function fakeAnswer(player: Player, bought: boolean)
	local key = fakeOffer[player]
	fakeOffer[player] = nil
	local item = Monetization.get(key)
	if not fakeMode() or not item or not bought then
		return
	elseif item.kind == "pass" then
		DataService.setPass(player, item.key)
		toast(player, `{item.name} unlocked (Studio test, not saved).`, "coin")
		if item.key == "VIP" then
			vipToken(player)
		end
	elseif grant(player, item, "studio-" .. HttpService:GenerateGUID(false)) ~= GRANTED then
		toast(player, "The save failed, so nothing was given.", "bad")
	end
end

-- Every shop remote ends up here (rate limited by Guard). Unknown or malformed requests are ignored.
function StoreService.handle(player: Player, action: any, value: any)
	local ok: boolean, message: string? = true, nil
	if action == "buy" then
		buy(player, value)
	elseif action == "fakeYes" or action == "fakeNo" then
		fakeAnswer(player, action == "fakeYes")
	elseif action == "use" and type(value) == "string" and USES[value] then
		ok, message = USES[value](player)
	elseif (action == "pickRound" or action == "pickTwist") and type(value) == "string" and #value <= 20 then
		local match = MatchService.getMatch(player)
		if not match then
			ok, message = QueueService.pickRound(player, if action == "pickRound" then value else "")
		elseif action == "pickRound" then
			ok, message = PickService.pickRound(match, player, value)
		else
			ok, message = PickService.pickTwist(match, player, value)
		end
	end
	if message then
		toast(player, message, if ok then "good" else "bad")
	end
end

---------------------------------------------------------------- VIP LOUNGE

local function lounge()
	local vip = lobby.vip
	local told: { [Player]: number } = {}
	vip.door.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character :: any)
		if not player or MatchService.getMatch(player) or os.clock() - (told[player] or -9) < 4 then
			return
		end
		told[player] = os.clock()
		if DataService.hasPass(player, "VIP") then
			Characters.place(player.Character, vip.inside)
			toast(player, "⭐ Welcome to the VIP lounge! Hop off the edge to go back.", "good")
		else
			toast(player, "The lounge is for VIPs. You can see the pass in the shop.", "info")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		told[player] = nil
	end)
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local parts = Characters.parts(player.Character)
			if parts and not MatchService.getMatch(player) and not DataService.hasPass(player, "VIP") then
				if (parts.root.Position - vip.inside.Position).Magnitude < vip.radius then
					Characters.place(player.Character, lobby.spawnFrame)
				end
			end
		end
	end
end

function StoreService.init(builtLobby: Lobby.Lobby)
	lobby = builtLobby
	MarketplaceService.ProcessReceipt = processReceipt :: any -- the only one in the game
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: any, passId: number, purchased: boolean)
		if not purchased or not player then
			return
		end
		for _, item in Monetization.Items do
			if item.kind == "pass" and passId ~= 0 and Monetization.id(item.key) == passId then
				checkPass(player, item, { 0, 2, 5, 10, 15, 30, 60 }, true)
				if DataService.hasPass(player, item.key) then
					toast(player, `{item.name} is yours. Thank you!`, "coin")
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checking[player] = nil
		fakeOffer[player] = nil
	end)
	task.spawn(crownLoop)
	task.spawn(lounge)
	-- Hands out the daily VIP token soon after joining, and again if the day changes while they play.
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				if DataService.hasPass(player, "VIP") then
					task.spawn(vipToken, player)
				end
			end
			task.wait(5)
		end
	end)
end

return StoreService
