--!strict
--[[
	DataService  (ModuleScript, server)
	Saves coins, wins, matches, XP, cosmetics and the daily streak.

	How data stays safe
	  * Saves send only what CHANGED since the last successful sync and add it to whatever is stored
	    (UpdateAsync). A slow or repeated server can never wipe newer progress.
	  * If loading fails the player can still play, nothing is written, and the load is retried in the
	    background. When it finally works, anything earned meanwhile is added on top.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

export type Saved = {
	coins: number,
	wins: number,
	matches: number,
	xp: number,
	owned: { [string]: boolean },
	equipped: { [string]: string },
	dailyDay: number, -- UTC day number of the last claim
	dailyStreak: number,
}
type Profile = {
	data: Saved,
	base: Saved, -- what the store held at the last successful sync
	loaded: boolean,
	saving: boolean,
	touched: boolean, -- equipped / daily changed since last sync
}

local DataService = {}
DataService.Changed = Instance.new("BindableEvent") -- fires (player)

local profiles: { [Player]: Profile } = {}
local store: GlobalDataStore? = nil
local board: OrderedDataStore? = nil
local topList: { { name: string, wins: number } } = {}

local function blank(): Saved
	return { coins = 0, wins = 0, matches = 0, xp = 0, owned = {}, equipped = {}, dailyDay = 0, dailyStreak = 0 }
end

local function count(value: any): number
	if type(value) == "number" and value == value and value >= 0 and value < 1e12 then
		return math.floor(value)
	end
	return 0
end

-- Turns whatever is in the store into a valid table.
local function sanitize(raw: any): Saved
	local data = blank()
	if type(raw) ~= "table" then
		return data
	end
	data.coins, data.wins, data.matches, data.xp = count(raw.coins), count(raw.wins), count(raw.matches), count(raw.xp)
	data.dailyDay, data.dailyStreak = count(raw.dailyDay), count(raw.dailyStreak)
	if type(raw.owned) == "table" then
		for id, owned in raw.owned do
			if type(id) == "string" and owned == true then
				data.owned[id] = true
			end
		end
	end
	if type(raw.equipped) == "table" then
		for kind, id in raw.equipped do
			if type(kind) == "string" and type(id) == "string" then
				data.equipped[kind] = id
			end
		end
	end
	return data
end

local function copy(data: Saved): Saved
	local new = table.clone(data)
	new.owned = table.clone(data.owned)
	new.equipped = table.clone(data.equipped)
	return new
end

local function withRetries(label: string, attempts: number, fn: () -> any): (boolean, any)
	local ok, result = false, nil :: any
	for attempt = 1, attempts do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if attempt < attempts then
			task.wait(Config.Data.RetryDelay * 2 ^ (attempt - 1))
		end
	end
	warn(`[SameBrain] {label} failed: {result}`)
	return false, result
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function level(data: Saved): number
	return Config.levelFromXp(data.xp)
end

local function today(): number
	return math.floor(os.time() / 86400)
end

local function push(player: Player)
	local profile = profiles[player]
	if not profile or player.Parent ~= Players then
		return
	end
	local data = profile.data
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Wins") :: IntValue).Value = data.wins;
		(stats:FindFirstChild("Level") :: IntValue).Value = level(data)
	end
	local current = level(data)
	local floorXp, nextXp = Config.xpForLevel(current), Config.xpForLevel(current + 1)
	local day = today()
	local streak = if data.dailyDay >= day - 1 then data.dailyStreak else 0
	Net.get("Profile"):FireClient(player, {
		coins = data.coins,
		wins = data.wins,
		matches = data.matches,
		level = current,
		xpAlpha = (data.xp - floorXp) / math.max(1, nextXp - floorXp),
		owned = data.owned,
		equipped = data.equipped,
		loaded = profile.loaded,
		streak = streak,
		canClaim = profile.loaded and data.dailyDay < day,
	})
	DataService.Changed:Fire(player)
end

-- Adds this server's changes to whatever is stored right now.
local function merge(stored: Saved, profile: Profile): Saved
	local data, base = profile.data, profile.base
	local result = copy(stored)
	result.coins = math.max(0, stored.coins + data.coins - base.coins)
	result.wins = stored.wins + data.wins - base.wins
	result.matches = stored.matches + data.matches - base.matches
	result.xp = stored.xp + data.xp - base.xp
	for id in data.owned do
		result.owned[id] = true
	end
	if profile.touched then
		result.equipped = table.clone(data.equipped)
		if data.dailyDay > stored.dailyDay then
			result.dailyDay, result.dailyStreak = data.dailyDay, data.dailyStreak
		end
	end
	return result
end

local function hasChanges(profile: Profile): boolean
	local data, base = profile.data, profile.base
	return profile.touched
		or data.coins ~= base.coins
		or data.wins ~= base.wins
		or data.matches ~= base.matches
		or data.xp ~= base.xp
end

local function save(player: Player, attempts: number)
	local profile = profiles[player]
	local target = store
	if not profile or not target or not profile.loaded then
		return
	end
	-- One save at a time. If one is already running, wait for it and then save what is left.
	while profile.saving do
		task.wait(0.1)
	end
	if not hasChanges(profile) then
		return
	end
	profile.saving = true
	-- Freeze what is being sent, so coins earned while the request is in flight stay counted as "unsaved".
	local sent: Profile = {
		data = copy(profile.data),
		base = profile.base,
		loaded = true,
		saving = false,
		touched = profile.touched,
	}
	profile.touched = false
	local written: Saved? = nil
	local ok = withRetries("Saving " .. player.Name, attempts, function()
		target:UpdateAsync(keyFor(player), function(old: any)
			local merged = merge(sanitize(old), sent)
			written = merged
			return merged :: any
		end)
		return nil
	end)
	local result = written :: Saved?
	if ok and result then
		-- Re-base: store now holds `result`; keep only what changed since `sent`.
		local now = profile.data
		local rebased = copy(result)
		rebased.coins = math.max(0, result.coins + now.coins - sent.data.coins)
		rebased.wins += now.wins - sent.data.wins
		rebased.matches += now.matches - sent.data.matches
		rebased.xp += now.xp - sent.data.xp
		for id in now.owned do
			rebased.owned[id] = true
		end
		if profile.touched then
			rebased.equipped = table.clone(now.equipped)
			rebased.dailyDay, rebased.dailyStreak = now.dailyDay, now.dailyStreak
		end
		profile.data = rebased
		profile.base = result
	else
		profile.touched = profile.touched or sent.touched
	end
	profile.saving = false
	local wins = profile.data.wins
	local ordered = board
	if ok and ordered and wins > 0 then
		pcall(function()
			ordered:SetAsync(tostring(player.UserId), wins)
		end)
	end
end

local function load(player: Player)
	local profile = profiles[player]
	local target = store
	if not target then
		push(player)
		return
	end
	while profiles[player] == profile and not profile.loaded do
		local ok, raw = withRetries("Loading " .. player.Name, Config.Data.Retries, function()
			return target:GetAsync(keyFor(player))
		end)
		if profiles[player] ~= profile then
			return
		end
		if ok then
			local stored = sanitize(raw)
			profile.data = merge(stored, profile) -- keeps anything earned while loading
			profile.base = stored
			profile.loaded = true
			push(player)
			return
		end
		push(player)
		Net.get("Toast"):FireClient(player, "Couldn't load your save yet. Your old data is safe, still trying!", "bad")
		task.wait(Config.Data.ReloadSeconds)
	end
end

local function onPlayer(player: Player)
	if profiles[player] then
		return
	end
	profiles[player] = { data = blank(), base = blank(), loaded = false, saving = false, touched = false }
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Wins", "Level" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Value = if name == "Level" then 1 else 0
		value.Parent = stats
	end
	stats.Parent = player
	load(player)
end

local function refreshBoard()
	local ordered = board
	if ordered then
		local ok, entries = pcall(function()
			return ordered:GetSortedAsync(false, 10):GetCurrentPage()
		end)
		if ok then
			local list = {}
			for _, entry in entries :: { any } do
				local okName, name = pcall(function()
					return Players:GetNameFromUserIdAsync(tonumber(entry.key) :: number)
				end)
				table.insert(list, { name = if okName then name else "Mystery Brain", wins = entry.value })
			end
			topList = list
			return
		end
	end
	-- No data store available: show this server's players instead.
	local list = {}
	for player, profile in profiles do
		table.insert(list, { name = player.Name, wins = profile.data.wins })
	end
	table.sort(list, function(a: any, b: any)
		return a.wins > b.wins
	end)
	topList = list
end

---------------------------------------------------------------- PUBLIC

function DataService.init(onBoard: ({ { name: string, wins: number } }) -> ())
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.Data.StoreName)
		board = DataStoreService:GetOrderedDataStore(Config.Data.LeaderboardName)
	end)
	if not ok then
		warn("[SameBrain] Data stores unavailable, progress will not save this session:", err)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player, Config.Data.Retries)
		profiles[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player, 2)
			end
		end
	end)
	task.spawn(function()
		while true do
			refreshBoard()
			onBoard(topList)
			task.wait(Config.Data.LeaderboardSeconds)
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in table.clone(profiles) do
			left += 1
			task.spawn(function()
				save(player, if RunService:IsStudio() then 1 else 3)
				left -= 1
			end)
		end
		local deadline = os.clock() + 25
		while left > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

DataService.push = push

function DataService.get(player: Player): Saved?
	local profile = profiles[player]
	return if profile then profile.data else nil
end

function DataService.getLevel(player: Player): number
	local profile = profiles[player]
	return if profile then level(profile.data) else 1
end

function DataService.addCoins(player: Player, amount: number)
	local profile = profiles[player]
	if profile then
		profile.data.coins += math.max(0, math.floor(amount))
		push(player)
	end
end

-- Called once per finished match. Returns what the player earned.
function DataService.finishMatch(player: Player, score: number, won: boolean): { coins: number, xp: number, levelUp: boolean }
	local rewards = Config.Rewards
	local coins = rewards.Participation + math.floor(score / rewards.PointsPerCoin) + (if won then rewards.WinBonus else 0)
	local xp = rewards.XpPerMatch + math.floor(score / rewards.XpPerPoints) + (if won then rewards.XpPerWin else 0)
	local profile = profiles[player]
	if not profile then
		return { coins = coins, xp = xp, levelUp = false }
	end
	local before = level(profile.data)
	profile.data.coins += coins
	profile.data.xp += xp
	profile.data.matches += 1
	if won then
		profile.data.wins += 1
	end
	push(player)
	task.spawn(save, player, 2)
	return { coins = coins, xp = xp, levelUp = level(profile.data) > before }
end

function DataService.buy(player: Player, id: string): (boolean, string)
	local profile, item = profiles[player], Config.getItem(id)
	if not profile or not item then
		return false, "That item doesn't exist."
	elseif not profile.loaded then
		return false, "Your save is still loading. Try again soon!"
	elseif profile.data.owned[id] then
		return false, "You already own that!"
	elseif profile.data.coins < item.price then
		return false, `You need {item.price - profile.data.coins} more coins.`
	end
	profile.data.coins -= item.price
	profile.data.owned[id] = true
	profile.data.equipped[item.kind] = id
	profile.touched = true
	push(player)
	task.spawn(save, player, 2)
	return true, item.name .. " is yours!"
end

-- Equips an owned item, or takes it off if it is already on.
function DataService.toggleEquip(player: Player, id: string): (boolean, string)
	local profile, item = profiles[player], Config.getItem(id)
	if not profile or not item or not profile.data.owned[id] then
		return false, "You don't own that yet."
	end
	local equipped = profile.data.equipped
	if equipped[item.kind] == id then
		equipped[item.kind] = nil
	else
		equipped[item.kind] = id
	end
	profile.touched = true
	push(player)
	return true, if equipped[item.kind] then item.name .. " equipped!" else item.name .. " taken off."
end

function DataService.claimDaily(player: Player): (boolean, string)
	local profile = profiles[player]
	if not profile or not profile.loaded then
		return false, "Your save is still loading. Try again soon!"
	end
	local data, day = profile.data, today()
	if data.dailyDay >= day then
		return false, "Already claimed. Come back tomorrow!"
	end
	data.dailyStreak = if data.dailyDay == day - 1 then data.dailyStreak + 1 else 1
	data.dailyDay = day
	local daily = Config.Rewards.Daily
	local reward = daily[math.min(data.dailyStreak, #daily)]
	data.coins += reward
	profile.touched = true
	push(player)
	task.spawn(save, player, 2)
	return true, `Day {data.dailyStreak} streak! +{reward} coins`
end

return DataService
