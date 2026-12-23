--!strict
--[[
	RoundService  (ModuleScript, server)
	Picks the rounds, rolls twists, shows rule cards and scoreboards, and runs each round inside a watchdog
	so an error or a stall can only ever cost one round, never the match.
	Also runs the free vote and the paid picks (PickService) between rounds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Monetization = require(ReplicatedStorage.SameBrain:WaitForChild("MonetizationConfig"))
local Match = require(script.Parent:WaitForChild("Match"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local PickService = require(script.Parent:WaitForChild("PickService"))
local Rounds = script.Parent.Parent:WaitForChild("Rounds")

export type RoundModule = {
	name: string,
	icon: string,
	rule: string,
	run: (Match.Match) -> (),
	maxTime: (number) -> number,
	estimate: (number) -> number,
}

local RoundService = {}

local ORDER = { "BrainMatch", "HotSeat", "FloorFlip", "SecretScale", "FakeBrain", "ChaosDraw" }
local modules: { [string]: RoundModule } = {}
for _, id in ORDER do
	modules[id] = (require :: any)(Rounds:WaitForChild(id))
end
local finale: RoundModule = (require :: any)(Rounds:WaitForChild("SyncRush"))
RoundService.modules = modules
RoundService.finale = finale

local TWISTS: { Match.Twist } = {
	{ id = "Double", name = "DOUBLE POINTS", icon = "✌️", text = "Everything is worth twice as much!" },
	{ id = "Speed", name = "SPEED MODE", icon = "⏩", text = "Timers are shorter. Think fast!" },
	{ id = "LowGravity", name = "LOW GRAVITY", icon = "🌙", text = "Boing! Jump like you're on the moon." },
	{ id = "BigHeads", name = "BIG HEADS", icon = "🎈", text = "Extra room for all that brain." },
	{ id = "Comeback", name = "COMEBACK", icon = "🚀", text = "Last place earns 1.5x this round!" },
}

-- Which rounds each twist makes sense for (Double and Comeback fit everything).
local FITS: { [string]: { [string]: boolean } } = {
	Speed = { BrainMatch = true, HotSeat = true, FloorFlip = true, FakeBrain = true, ChaosDraw = true },
	LowGravity = { FloorFlip = true },
	BigHeads = { HotSeat = true, FloorFlip = true, FakeBrain = true },
}

function RoundService.pickRounds(rng: Random): { string }
	local pool = table.clone(ORDER)
	rng:Shuffle(pool)
	if RunService:IsStudio() and Config.TestMode.Enabled then
		for index = #Config.TestMode.ForceRounds, 1, -1 do
			local at = table.find(pool, Config.TestMode.ForceRounds[index])
			if at then
				table.insert(pool, 1, table.remove(pool, at) :: string)
			end
		end
	end
	local picked = {}
	for index = 1, math.min(Config.Match.RoundsPerMatch, #pool) do
		picked[index] = pool[index]
	end
	return picked
end

function RoundService.twistOptions(match: Match.Match, roundId: string): { Match.Twist }
	local standings = match:standings()
	local tied = #standings < 2 or standings[#standings].score == standings[#standings - 1].score
	local options = {}
	for _, twist in TWISTS do
		local fits = FITS[twist.id]
		if (not fits or fits[roundId]) and not (twist.id == "Comeback" and tied) then
			table.insert(options, twist)
		end
	end
	return options
end

local function applyTwist(match: Match.Match, twist: Match.Twist)
	match.twist = twist
	if twist.id == "Speed" then
		match.speed = Config.Twists.SpeedScale
	elseif twist.id == "LowGravity" then
		match:addEffect(function(model)
			return Characters.lowGravity(model, Config.Twists.LowGravityLift)
		end)
	elseif twist.id == "BigHeads" then
		match:addEffect(function(model)
			return Characters.bigHead(model, Config.Twists.BigHeadScale)
		end)
	elseif twist.id == "Comeback" then
		local standings = match:standings()
		match.comebackId = standings[#standings].id
	end
end

-- Runs one round module. Re-throws ABORT; swallows (but logs) everything else.
local function runGuarded(match: Match.Match, id: string, module: RoundModule)
	local done, ok, err = false, true, nil :: any
	local thread = task.spawn(function()
		ok, err = pcall(module.run, match)
		done = true
	end)
	local deadline = os.clock() + module.maxTime(#match:active()) * math.max(1, Match.testScale()) + Config.Match.WatchdogSlack
	while not done and os.clock() < deadline do
		task.wait(0.05)
	end
	if not done then
		pcall(task.cancel, thread)
		warn(`[SameBrain] {id} ran too long and was skipped.`)
		match:toast("That round got stuck, moving on!", "bad")
	elseif not ok and err ~= Match.ABORT then
		warn(`[SameBrain] {id} hit an error and was skipped: {err}`)
		match:toast("Oops, brain glitch! Moving on…", "bad")
	end
	match:cleanRound()
	if not ok and err == Match.ABORT then
		error(Match.ABORT)
	end
end

local function scoreboard(match: Match.Match, title: string)
	local rows = {}
	for _, p in match:standings() do
		table.insert(rows, { id = p.id, name = p.name, color = p.color, before = p.score - p.gained, after = p.score })
	end
	match:sendRoster()
	match:show("scores", { title = title, rows = rows }, Config.Match.ScoreboardTime)
end

local function playRound(match: Match.Match, id: string, module: RoundModule, title: string, twisted: boolean, chosen: { player: Player, name: string, id: string }?)
	for _, p in match.players do
		p.gained = 0
	end
	match:toSpots()
	match:cameraTo("Stage")
	match:screen(module.icon .. " " .. module.name)
	if twisted then
		local options = RoundService.twistOptions(match, id)
		local twist = options[match.rng:NextInteger(1, #options)]
		local by: string? = nil
		for _, option in options do
			if chosen and option.id == chosen.id and PickService.redeem(match, chosen.player, "TwistPick") then
				twist, by = option, chosen.name
			end
		end
		local names = {}
		for index, option in TWISTS do
			names[index] = option.icon .. " " .. option.name
		end
		match:show("twist", { name = twist.name, icon = twist.icon, text = twist.text, spin = names, by = by }, Config.Match.TwistTime)
		applyTwist(match, twist)
	end
	match:show("rule", {
		title = title,
		name = module.name,
		icon = module.icon,
		text = module.rule,
		twist = if match.twist then `{match.twist.icon} {match.twist.name}` else nil,
	}, Config.Match.RuleCardTime)
	runGuarded(match, id, module)
end

-- Every round, for the pick during the lobby countdown.
function RoundService.choices(): { PickService.Choice }
	local list = {}
	for index, id in ORDER do
		list[index] = { id = id, name = modules[id].name, icon = modules[id].icon }
	end
	return list
end

local TWIST_ROUNDS = { [2] = true, [4] = true }

local function describe(id: string): PickService.Choice
	return { id = id, name = modules[id].name, icon = modules[id].icon }
end

-- Rounds that have not been played before position `index`.
local function unplayed(order: { string }, index: number): { string }
	local list = {}
	for _, id in ORDER do
		local at = table.find(order, id)
		if not at or at >= index then
			table.insert(list, id)
		end
	end
	return list
end

-- Puts a round at `index`. If it was due later, the two swap places, so nothing is ever repeated.
local function moveTo(order: { string }, index: number, id: string)
	local at = table.find(order, id)
	if at then
		order[at] = order[index]
	end
	order[index] = id
end

-- What a paid twist may be. Comeback only helps last place, so it can never be bought.
local function paidTwists(match: Match.Match): (string) -> { PickService.Choice }
	return function(id)
		local list: { PickService.Choice } = {}
		for _, twist in RoundService.twistOptions(match, id) do
			if twist.id ~= "Comeback" then
				table.insert(list, twist)
			end
		end
		return list
	end
end

-- One free vote per match. Paid picks are closed for this round.
local function freeVote(match: Match.Match, order: { string }, index: number)
	local options = unplayed(order, index)
	match.rng:Shuffle(options)
	while #options > 3 do
		table.remove(options)
	end
	local names = {}
	for at, id in options do
		names[at] = modules[id].icon .. " " .. modules[id].name
	end
	local votes = match:collect({
		kind = "choice",
		duration = Monetization.VoteSeconds,
		data = function()
			return { title = "🗳️ FREE VOTE", prompt = "Which round should we play next?", options = names, hint = "Everybody gets one vote. Most votes wins!" }
		end,
		parse = Match.choiceParser(#options),
		bot = function()
			return match.rng:NextInteger(1, #options)
		end,
	})
	local counts, best = table.create(#options, 0), 0
	for _, vote in votes do
		counts[vote] += 1
		best = math.max(best, counts[vote])
	end
	local leaders = {}
	for at, count in counts do
		if count == best then
			table.insert(leaders, options[at])
		end
	end
	local winner = leaders[match.rng:NextInteger(1, #leaders)]
	moveTo(order, index, winner)
	match:fx("picked", { name = "Everyone", vote = true, icon = modules[winner].icon, label = modules[winner].name, id = winner })
end

-- Plays the whole game show. Throws Match.ABORT if too many people leave.
function RoundService.play(match: Match.Match)
	local order = RoundService.pickRounds(match.rng)
	local first = match.firstPick
	if first and modules[first.id] and PickService.redeem(match, first.player, "RoundPick") then
		moveTo(order, 1, first.id)
	end
	match:toSpots()
	match:cameraTo("Intro")
	match:sendRoster()
	match:show("intro", { rounds = #order }, Config.Match.IntroTime)

	local twistPick = nil
	for index = 1, #order do
		if index > 1 and index == Monetization.VoteBeforeRound then
			freeVote(match, order, index)
		end
		local id = order[index]
		-- Stretch or squeeze the reveals so the match lands close to the target length.
		local expected = 0
		for later = index, #order do
			expected += modules[order[later]].estimate(#match:active()) + Config.Match.RuleCardTime + Config.Match.ScoreboardTime
		end
		if index < Monetization.VoteBeforeRound then
			expected += Monetization.VoteSeconds
		end
		local ending = finale.estimate(#match:active()) + Config.Match.RuleCardTime + Config.Match.PodiumTime
		local remaining = Config.Match.TargetSeconds - (os.clock() - match.startedAt) - ending
		match.pace = math.clamp(remaining / expected, 0.85, 1.7)

		playRound(match, id, modules[id], `ROUND {index} OF {#order}`, TWIST_ROUNDS[index] == true, twistPick)
		twistPick = nil
		local later = index + 1
		if later > #order then
			scoreboard(match, `After round {index}`)
		elseif later == Monetization.VoteBeforeRound then
			scoreboard(match, `After round {index}  •  FREE VOTE NEXT!`)
		else
			local choices = {}
			for at, other in unplayed(order, later) do
				choices[at] = describe(other)
			end
			PickService.open(match, Monetization.PickSeconds * Match.testScale(), describe(order[later]), choices, if TWIST_ROUNDS[later] then paidTwists(match) else nil)
			local ok, err = pcall(function()
				scoreboard(match, `After round {index}`)
				return nil
			end)
			local roundPick, chosenTwist = PickService.close(match)
			if not ok then
				error(err) -- the match is ending; reserved picks were never charged
			end
			if roundPick and PickService.redeem(match, roundPick.player, "RoundPick") then
				moveTo(order, later, roundPick.id)
			end
			twistPick = chosenTwist
		end
	end
	match.pace = 1
	playRound(match, "SyncRush", finale, "THE GRAND FINALE", false)
end

return RoundService
