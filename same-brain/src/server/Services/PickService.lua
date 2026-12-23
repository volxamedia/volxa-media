--!strict
--[[
	PickService  (ModuleScript, server)
	Paid "pick the next round" and "pick the twist" choices during the scoreboard.

	A pick is only RESERVED when it is accepted. The token leaves the player's save at the moment the picked
	round really starts, so a match that ends early or a player who leaves can never lose a token.
	The scoreboard lasts exactly as long with or without picks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Monetization = require(Shared:WaitForChild("MonetizationConfig"))
local Net = require(Shared:WaitForChild("Net"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Match = require(script.Parent:WaitForChild("Match"))

export type Choice = { id: string, name: string, icon: string, text: string? }
type Pick = { player: Player, name: string, id: string }
type Window = {
	endsAt: number,
	next: Choice,
	rounds: { Choice }, -- rounds nobody has played yet
	twistsFor: ((string) -> { Choice })?, -- nil when the next round has no twist
	round: Pick?,
	twist: Pick?,
}

local PickService = {}
local windows: { [Match.Match]: Window } = {}

local function find(list: { Choice }, id: any): Choice?
	for _, choice in list do
		if choice.id == id then
			return choice
		end
	end
	return nil
end

-- Why this player can't pick a round now, or nil if they can.
local function roundBlock(match: Match.Match, window: Window, player: Player): string?
	local round, paid = window.round, match.paid
	if round then
		return `{round.name} picked first! You keep your token.`
	elseif window.twist then
		return "The twist is set, so this round is locked in. You keep your token."
	elseif paid.rounds >= Monetization.MaxRoundPicks then
		return `This match already used its {Monetization.MaxRoundPicks} round picks.`
	elseif paid.by[player.UserId] then
		return "You already picked a round this match."
	end
	return nil
end

local function twistBlock(match: Match.Match, window: Window): string?
	local twist = window.twist
	if twist then
		return `{twist.name} picked first! You keep your token.`
	elseif not window.twistsFor then
		return "The next round has no twist."
	elseif match.paid.twists >= Monetization.MaxTwistPicks then
		return "This match already used its twist pick."
	end
	return nil
end

local function send(match: Match.Match, window: Window)
	local round = window.round
	for _, p in match:active() do
		local player = p.player
		if player then
			local canTwist = twistBlock(match, window) == nil
			Net.get("Picks"):FireClient(player, {
				endsAt = window.endsAt,
				next = window.next,
				rounds = if roundBlock(match, window, player) == nil then window.rounds else nil,
				twists = if canTwist and window.twistsFor then window.twistsFor(window.next.id) else nil,
				roundBy = if round then round.name else nil,
			})
		end
	end
end

function PickService.open(match: Match.Match, seconds: number, nextRound: Choice, rounds: { Choice }, twistsFor: ((string) -> { Choice })?)
	local window: Window = { endsAt = match:now() + seconds, next = nextRound, rounds = rounds, twistsFor = twistsFor, round = nil, twist = nil }
	windows[match] = window
	send(match, window)
end

-- Ends the window and hands back whatever was reserved.
function PickService.close(match: Match.Match): (Pick?, Pick?)
	local window = windows[match]
	if not window then
		return nil, nil
	end
	windows[match] = nil
	for _, p in match:active() do
		if p.player then
			Net.get("Picks"):FireClient(p.player, nil)
		end
	end
	return window.round, window.twist
end

local TOO_LATE = "Too late for that one! You keep your token."

function PickService.pickRound(match: Match.Match, player: Player, id: any): (boolean, string?)
	local window, p = windows[match], match:find(player)
	if not window or not p or match:now() >= window.endsAt then
		return false, TOO_LATE
	end
	local problem = roundBlock(match, window, player)
	local choice = find(window.rounds, id)
	if problem or not choice then
		return false, problem or "That round can't be picked."
	elseif DataService.tokens(player, "RoundPick") < 1 then
		return false, "You need a Round Pick token."
	end
	window.round = { player = player, name = p.name, id = choice.id }
	window.next = choice
	match:fx("picked", { name = p.name, icon = choice.icon, label = choice.name, id = choice.id })
	send(match, window)
	return true, nil
end

function PickService.pickTwist(match: Match.Match, player: Player, id: any): (boolean, string?)
	local window, p = windows[match], match:find(player)
	if not window or not p or match:now() >= window.endsAt then
		return false, TOO_LATE
	end
	local problem = twistBlock(match, window)
	local choice = if window.twistsFor then find(window.twistsFor(window.next.id), id) else nil
	if problem or not choice then
		return false, problem or "That twist doesn't fit the next round."
	elseif DataService.tokens(player, "TwistPick") < 1 then
		return false, "You need a Twist Pick token."
	end
	window.twist = { player = player, name = p.name, id = choice.id }
	match:fx("picked", { name = p.name, icon = choice.icon, label = choice.name })
	send(match, window)
	return true, nil
end

-- Charges for a reserved pick just before it is used. False means it is off and nothing was charged.
function PickService.redeem(match: Match.Match, player: Player, token: string): boolean
	local paid = match.paid
	if match:find(player) and DataService.spendToken(player, token) then
		if token == "RoundPick" then
			paid.rounds += 1
			paid.by[player.UserId] = true
		else
			paid.twists += 1
		end
		return true
	end
	match:toast(player.DisplayName .. "'s pick was cancelled.", "info")
	return false
end

return PickService
