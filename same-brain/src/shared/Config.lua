--!strict
--[[
	Config  (ModuleScript, shared)
	Every number, price, sound and switch in one place.
]]

local Config = {}

---------------------------------------------------------------- SERVER SIZE
-- The real limit is Roblox's own setting, not code:
--   Creator Hub > your experience > Places > (place) > Access > Server Size = 24
--   (or Studio > File > Experience Settings > Places > (place) > Max Players)
-- Arenas x MaxPlayers should cover it (4 x 6 = 24).
Config.ServerSize = 24
Config.Arenas = 4
Config.ArenaNames = { "CANDY KINGDOM", "DEEP SEA DISCO", "BREAKFAST PLANET", "DINO JUNGLE" }

---------------------------------------------------------------- LOOKS
-- true = use the detailed Blender models. false = simple parts only (handy for very old devices).
Config.BlenderMeshes = true

---------------------------------------------------------------- STUDIO TEST MODE
-- Only ever active inside Roblox Studio. The server also checks RunService:IsStudio(),
-- so leaving Enabled = true is harmless in the live game.
Config.TestMode = {
	Enabled = true,
	FillTo = 4, -- bots top the match up to this many players (2 to 6)
	ForceRounds = {} :: { string }, -- e.g. { "FloorFlip", "FakeBrain" } to play these first
	TimeScale = 1, -- 0.5 makes every timer twice as fast
}

---------------------------------------------------------------- QUEUES AND ROOMS
Config.Queue = {
	MinPlayers = 2,
	MaxPlayers = 6,
	Countdown = 30,
	FullCountdown = 5,
	RoomCodeLetters = "BCDFGHJKLMNPQRSTVWXZ23456789", -- no vowels, so codes never spell words
}

---------------------------------------------------------------- MATCH PACING
Config.Match = {
	RoundsPerMatch = 5,
	TargetSeconds = 555, -- reveals stretch or shrink a little to land matches at 8 to 10 minutes
	IntroTime = 6,
	RuleCardTime = 5,
	TwistTime = 4,
	ScoreboardTime = 10, -- the same length whether or not anyone uses a pick
	PodiumTime = 14,
	AfterMatchTime = 15,
	AnswerLength = 20, -- hard limit for typed answers
	FilterTimeout = 4, -- seconds to wait for the text filter before hiding an answer
	WatchdogSlack = 45, -- extra seconds before a stuck round is force-skipped
}

-- Answer timers are 30 seconds. A question still ends as soon as everyone has answered.
Config.Rounds = {
	BrainMatch = { Prompts = 3, AnswerTime = 30, RevealTime = 10, PointsPerMatch = 100 },
	HotSeat = { PickTime = 30, RevealTime = 7, GuessPoints = 150, SeatPoints = 50 },
	FloorFlip = { Questions = 5, FirstTime = 8, TimeStep = 0.75, MinTime = 4.5, RevealTime = 6, SafePoints = 100, WalkSpeed = 26 },
	SecretScale = { ClueTime = 30, OrderTime = 40, RevealTime = 14, PairPoints = 75, TeamBonus = 100, MinGap = 4 },
	FakeBrain = { Laps = 2, ClueTime = 30, BigGroupClueTime = 15, VoteTime = 30, RevealTime = 11, CatchPoints = 200, EscapePoints = 300, DuoPoints = 200 },
	ChaosDraw = { Phrases = 3, PickTime = 30, RevealTime = 10, PointsPerIcon = 50, Picks = 3 },
	SyncRush = {
		Seconds = 60, QuestionTime = 4, BasePoints = 30, ComboPoints = 10, BridgeBonus = 300,
		PiecesNeeded = { [2] = 8, [3] = 7, [4] = 6, [5] = 5, [6] = 4 } :: { [number]: number }, -- by player count
	},
}

Config.Twists = {
	SpeedScale = 0.7,
	LowGravityLift = 0.65, -- fraction of gravity cancelled
	BigHeadScale = 2.2,
	ComebackMultiplier = 1.5,
}

---------------------------------------------------------------- REWARDS
Config.Rewards = {
	Participation = 25,
	WinBonus = 50,
	PointsPerCoin = 50, -- 1 coin per this many points
	XpPerMatch = 50,
	XpPerWin = 50,
	XpPerPoints = 20,
	ObbyCoins = 10, -- once per visit
	Daily = { 25, 35, 50, 65, 80, 100, 150 }, -- day 1..7, then stays on day 7
}

-- Total XP needed to reach a level.
function Config.xpForLevel(level: number): number
	return 100 * (level - 1) + 25 * (level - 1) * (level - 2)
end

function Config.levelFromXp(xp: number): number
	local level = 1
	while level < 999 and xp >= Config.xpForLevel(level + 1) do
		level += 1
	end
	return level
end

---------------------------------------------------------------- DATA
Config.Data = {
	StoreName = "SameBrain_v1",
	LeaderboardName = "SameBrain_Wins_v1",
	Retries = 4,
	RetryDelay = 1.5,
	AutosaveSeconds = 120,
	ReloadSeconds = 30, -- how often a failed load is retried in the background
	LeaderboardSeconds = 90,
}

---------------------------------------------------------------- COSMETICS
-- Items with a price cost coins. Items with a pass come with that Game Pass instead (see MonetizationConfig).
export type ShopItem = { id: string, kind: string, name: string, price: number, colors: { Color3 }, pass: string?, icon: string?, mesh: string? }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local RAINBOW = { rgb(255, 77, 109), rgb(255, 190, 60), rgb(90, 220, 120), rgb(70, 170, 255), rgb(170, 100, 255) }

Config.Shop = {
	{ id = "trail_bubblegum", kind = "Trail", name = "Bubblegum", price = 100, colors = { rgb(255, 130, 200), rgb(255, 210, 240) } },
	{ id = "trail_slime", kind = "Trail", name = "Slime Time", price = 150, colors = { rgb(120, 240, 80), rgb(30, 160, 70) } },
	{ id = "trail_ocean", kind = "Trail", name = "Big Splash", price = 200, colors = { rgb(70, 200, 255), rgb(40, 80, 220) } },
	{ id = "trail_lava", kind = "Trail", name = "Hot Sauce", price = 300, colors = { rgb(255, 210, 60), rgb(240, 60, 30) } },
	{ id = "trail_galaxy", kind = "Trail", name = "Galaxy Brain", price = 500, colors = { rgb(150, 80, 255), rgb(255, 90, 200), rgb(60, 60, 160) } },
	{ id = "trail_rainbow", kind = "Trail", name = "Rainbow", price = 800, colors = RAINBOW },
	{ id = "name_mint", kind = "NameColor", name = "Mint", price = 75, colors = { rgb(120, 255, 200) } },
	{ id = "name_sunny", kind = "NameColor", name = "Sunny", price = 75, colors = { rgb(255, 225, 80) } },
	{ id = "name_coral", kind = "NameColor", name = "Coral", price = 125, colors = { rgb(255, 130, 115) } },
	{ id = "name_sky", kind = "NameColor", name = "Sky", price = 125, colors = { rgb(120, 210, 255) } },
	{ id = "name_grape", kind = "NameColor", name = "Grape", price = 200, colors = { rgb(200, 150, 255) } },
	{ id = "name_gold", kind = "NameColor", name = "Solid Gold", price = 600, colors = { rgb(255, 200, 40) } },
	{ id = "win_bubbles", kind = "WinEffect", name = "Bubble Blast", price = 150, colors = { rgb(170, 230, 255), rgb(255, 200, 240) } },
	{ id = "win_slime", kind = "WinEffect", name = "Slime Geyser", price = 250, colors = { rgb(120, 240, 80), rgb(60, 190, 70) } },
	{ id = "win_stars", kind = "WinEffect", name = "Star Shower", price = 350, colors = { rgb(255, 230, 90), rgb(255, 255, 255) } },
	{ id = "win_fireworks", kind = "WinEffect", name = "Fireworks", price = 500, colors = RAINBOW },
	{ id = "win_brains", kind = "WinEffect", name = "Brain Storm", price = 750, colors = { rgb(255, 150, 190), rgb(255, 105, 160) } },
	{ id = "trail_vip", kind = "Trail", name = "Gold Rush", price = 0, pass = "VIP", colors = { rgb(255, 245, 170), rgb(255, 200, 40), rgb(255, 140, 30) } },
	{ id = "pack_fireworks", kind = "WinEffect", name = "Fireworks Finale", price = 0, pass = "WinPack", icon = "🎆", colors = RAINBOW },
	{ id = "pack_meteor", kind = "WinEffect", name = "Meteor", price = 0, pass = "WinPack", icon = "☄️", colors = { rgb(255, 120, 40), rgb(255, 220, 90), rgb(90, 60, 90) } },
	{ id = "pack_brain", kind = "WinEffect", name = "Giant Dancing Brain", price = 0, pass = "WinPack", icon = "🧠", colors = { rgb(255, 150, 190), rgb(255, 105, 160) } },
	{ id = "pack_donuts", kind = "WinEffect", name = "Donut Rain", price = 0, pass = "WinPack", icon = "🍩", colors = { rgb(255, 150, 200), rgb(230, 170, 100) } },
	{ id = "pack_tornado", kind = "WinEffect", name = "Confetti Tornado", price = 0, pass = "WinPack", icon = "🌪️", colors = RAINBOW },
	{ id = "pack_coins", kind = "WinEffect", name = "Coin Fountain", price = 0, pass = "WinPack", icon = "🪙", colors = { rgb(255, 215, 70), rgb(255, 245, 170) } },
	{ id = "throne_duck", kind = "Throne", name = "Rubber Duck", price = 0, pass = "ThronePack", icon = "🦆", mesh = "ThroneDuck", colors = { rgb(255, 214, 70), rgb(255, 145, 50) } },
	{ id = "throne_candy", kind = "Throne", name = "Candy Throne", price = 0, pass = "ThronePack", icon = "🍭", mesh = "ThroneCandy", colors = { rgb(255, 150, 200), rgb(255, 255, 255) } },
	{ id = "throne_ice", kind = "Throne", name = "Ice Throne", price = 0, pass = "ThronePack", icon = "🧊", mesh = "ThroneIce", colors = { rgb(150, 230, 255), rgb(80, 150, 240) } },
	{ id = "throne_rocket", kind = "Throne", name = "Rocket Chair", price = 0, pass = "ThronePack", icon = "🚀", mesh = "ThroneRocket", colors = { rgb(240, 65, 75), rgb(255, 255, 255) } },
	{ id = "throne_cactus", kind = "Throne", name = "Cactus Throne", price = 0, pass = "ThronePack", icon = "🌵", mesh = "ThroneCactus", colors = { rgb(60, 175, 90), rgb(255, 150, 190) } },
} :: { ShopItem }

function Config.getItem(id: string): ShopItem?
	for _, item in Config.Shop do
		if item.id == id then
			return item
		end
	end
	return nil
end

---------------------------------------------------------------- EMOTES (anim = a dance built into the default Animate script)
Config.Emotes = {
	{ icon = "😂", anim = "laugh" },
	{ icon = "😱", anim = "" },
	{ icon = "🔥", anim = "cheer" },
	{ icon = "👏", anim = "cheer" },
	{ icon = "🧠", anim = "point" },
	{ icon = "🙈", anim = "" },
	{ icon = "👋", anim = "wave" },
	{ icon = "💃", anim = "dance" },
}
-- Come with the Emote Pack. They are numbered after the free ones.
Config.PackEmotes = {
	{ icon = "🤪", anim = "dance2" }, { icon = "🤯", anim = "" }, { icon = "🥳", anim = "cheer" }, { icon = "😴", anim = "" },
	{ icon = "🤖", anim = "dance3" }, { icon = "👻", anim = "" }, { icon = "🦄", anim = "dance" }, { icon = "🍕", anim = "" },
	{ icon = "💯", anim = "cheer" }, { icon = "👀", anim = "point" }, { icon = "🫠", anim = "laugh" }, { icon = "🐸", anim = "wave" },
}

function Config.emote(index: number): { icon: string, anim: string }?
	return Config.Emotes[index] or Config.PackEmotes[index - #Config.Emotes]
end

---------------------------------------------------------------- SOUND
-- Every ID below was looked up in the Creator Store and is published by the official "Roblox" account.
-- Set any of them to 0 to turn that sound off. The game never depends on a sound loading.
Config.Sounds = {
	Click = 15675059323, -- Roblox_UI_Bright_Click
	Tick = 12221976, -- clickfast.wav (also used, sped up, for drumrolls)
	Pop = 15675055424, -- Roblox_UI_Cute_Pop
	Whoosh = 15674975792, -- Roblox_UI_Whoosh_03
	Ding = 12221990, -- electronicpingshort.wav
	Coin = 127645268874265, -- CoinTransfer_01
	Splat = 12222152, -- splat.wav
	Boing = 12222124, -- Short spring sound.wav
	Win = 12222253, -- victory.wav
	Good = 17208361335, -- Roblox GUI - Notification High
	Bad = 17208372272, -- Roblox GUI - Notification Low
	LobbyMusic = 15930255433, -- Roblox_RetroFluteMusic_01
	-- Two longer tunes take turns during matches, instead of one 13 second beep loop.
	-- Swap the order or set one to 0 to change it. Any name ending in Music is treated as music.
	MatchAMusic = 15930255433, -- Roblox_RetroFluteMusic_01 (1:48)
	MatchBMusic = 15675069601, -- Roblox_UI_Loop_Calm_Music (1:35)
}
Config.Volume = { Effects = 0.5, Music = 0.16, MatchMusic = 0.12 }

---------------------------------------------------------------- PLAYER COLORS
Config.PlayerColors = {
	rgb(255, 92, 92), rgb(66, 165, 255), rgb(255, 200, 50),
	rgb(80, 210, 120), rgb(190, 110, 255), rgb(255, 140, 50),
}

return Config
