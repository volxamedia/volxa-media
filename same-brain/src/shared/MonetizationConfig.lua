--!strict
--[[
	MonetizationConfig  (ModuleScript, shared)
	Every Robux item in one place.

	1. Create the item in Creator Hub > your experience > Monetization (Developer Products or Passes).
	2. Paste its ID below, in place of the 0.
	An item whose ID is 0 is hidden in the live game and cannot be bought.
	The real price is whatever you set in Creator Hub. The shop loads it live from Roblox.
]]

local M = {}

---------------------------------------------------------------- PASTE YOUR IDS HERE
M.IDs = {
	-- Developer Products
	RoundPick = 0, -- Pick the Round (suggested 25 Robux)
	RoundPick5 = 0, -- Round Pick 5-Pack (suggested 99 Robux)
	TwistPick = 0, -- Pick the Twist (suggested 19 Robux)
	PartyBomb = 0, -- Party Bomb (suggested 15 Robux)
	Crown = 0, -- Crown the Lobby (suggested 49 Robux)
	Coins500 = 0, -- 500 Coins (suggested 49 Robux)
	Coins1500 = 0, -- 1,500 Coins (suggested 129 Robux)
	Coins4000 = 0, -- 4,000 Coins (suggested 299 Robux)
	-- Game Passes
	VIP = 0, -- VIP (suggested 199 Robux)
	EmotePack = 0, -- Emote Pack (suggested 99 Robux)
	WinPack = 0, -- Win Effects Pack (suggested 149 Robux)
	ThronePack = 0, -- Throne Skins (suggested 129 Robux)
} :: { [string]: number }

---------------------------------------------------------------- STUDIO TESTING
-- true = in Studio, buy buttons open a pretend purchase window instead of Roblox's.
-- The server also checks RunService:IsStudio(), so this can never work in the live game.
M.FakePurchasesInStudio = true

---------------------------------------------------------------- RULES
M.MaxRoundPicks = 2 -- paid round picks per match
M.MaxTwistPicks = 1 -- paid twist picks per match
M.PickSeconds = 10 -- how long the pick buttons stay up between rounds
M.VoteBeforeRound = 3 -- the free vote. Paid picks are closed for this round
M.VoteSeconds = 8
M.PartySeconds = 8
M.CrownSeconds = 300
M.MaxReceipts = 1000 -- newest purchase IDs remembered per player

---------------------------------------------------------------- ITEMS
export type Reward = { coins: number?, tokens: { [string]: number }? }
export type Item = {
	key: string,
	kind: string, -- "product" or "pass"
	name: string,
	icon: string,
	mesh: string?,
	text: string,
	suggested: number, -- only shown in Studio while the ID is 0
	reward: Reward?,
	token: string?, -- which balance to show on the card
}

M.Items = {
	{ key = "RoundPick", kind = "product", name = "Pick the Round", icon = "🎯", mesh = "Brainy", suggested = 25, token = "RoundPick", reward = { tokens = { RoundPick = 1 } }, text = "1 token. Choose the next round from the ones not played yet." },
	{ key = "RoundPick5", kind = "product", name = "Round Pick 5-Pack", icon = "🎯", mesh = "LinkedBrains", suggested = 99, token = "RoundPick", reward = { tokens = { RoundPick = 5 } }, text = "5 Round Pick tokens. Unused tokens stay yours." },
	{ key = "TwistPick", kind = "product", name = "Pick the Twist", icon = "🌀", mesh = "Swirl", suggested = 19, token = "TwistPick", reward = { tokens = { TwistPick = 1 } }, text = "1 token. Choose a twist that fits the next round." },
	{ key = "PartyBomb", kind = "product", name = "Party Bomb", icon = "🎉", mesh = "Speaker", suggested = 15, token = "PartyBomb", reward = { tokens = { PartyBomb = 1 } }, text = "Confetti, music and dancing for everyone. Works in the lobby and during reveals." },
	{ key = "Crown", kind = "product", name = "Crown the Lobby", icon = "👑", mesh = "Crown", suggested = 49, token = "Crown", reward = { tokens = { Crown = 1 } }, text = "A giant crown and your name on the lobby screen for 5 minutes. Extra crowns wait in line." },
	{ key = "Coins500", kind = "product", name = "500 Coins", icon = "🪙", mesh = "Coin", suggested = 49, reward = { coins = 500 }, text = "For trails, name colors and win effects." },
	{ key = "Coins1500", kind = "product", name = "1,500 Coins", icon = "🪙", mesh = "Coin", suggested = 129, reward = { coins = 1500 }, text = "For trails, name colors and win effects." },
	{ key = "Coins4000", kind = "product", name = "4,000 Coins", icon = "🪙", mesh = "Coin", suggested = 299, reward = { coins = 4000 }, text = "For trails, name colors and win effects." },
	{ key = "VIP", kind = "pass", name = "VIP", icon = "⭐", mesh = "Star", suggested = 199, text = "Gold name tag, VIP lounge, Gold Rush trail and 1 free Round Pick token every UTC day." },
	{ key = "EmotePack", kind = "pass", name = "Emote Pack", icon = "🤪", mesh = "Fan", suggested = 99, text = "12 extra emotes: 🤪 🤯 🥳 😴 🤖 👻 🦄 🍕 💯 👀 🫠 🐸" },
	{ key = "WinPack", kind = "pass", name = "Win Effects Pack", icon = "🎆", mesh = "Trophy", suggested = 149, text = "6 podium shows: fireworks, meteor, giant dancing brain, donuts, tornado and coins." },
	{ key = "ThronePack", kind = "pass", name = "Throne Skins", icon = "🪑", mesh = "ThroneDuck", suggested = 129, text = "5 Hot Seat thrones shown on your turn: duck, candy, ice, rocket and cactus." },
} :: { Item }

M.TokenNames = { RoundPick = "Round Pick", TwistPick = "Twist Pick", PartyBomb = "Party Bomb", Crown = "Crown" } :: { [string]: string }

function M.get(key: any): Item?
	for _, item in M.Items do
		if item.key == key then
			return item
		end
	end
	return nil
end

function M.id(key: string): number
	return M.IDs[key] or 0
end

return M
