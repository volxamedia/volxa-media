--!strict
--[[
	RoundService  (ModuleScript, server)
	Picks the rounds, rolls twists, shows rule cards and scoreboards, and runs each round inside a watchdog
	so an error or a stall can only ever cost one round, never the match.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Match = require(script.Parent:WaitForChild("Match"))
local Characters = require(script.Parent:WaitForChild("Characters"))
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
	match:show("scores", { title = title, rows = rows }, Config.Match.ScoreboardTime * match.pace)
end

local function playRound(match: Match.Match, id: string, module: RoundModule, title: string, twisted: boolean)
	for _, p in match.players do
		p.gained = 0
	end
	match:toSpots()
	match:cameraTo("Stage")
	match:screen(module.icon .. " " .. module.name)
	if twisted then
		local options = RoundService.twistOptions(match, id)
		local twist = options[match.rng:NextInteger(1, #options)]
		local names = {}
		for index, option in TWISTS do
			names[index] = option.icon .. " " .. option.name
		end
		match:show("twist", { name = twist.name, icon = twist.icon, text = twist.text, spin = names }, Config.Match.TwistTime)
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

-- Plays the whole game show. Throws Match.ABORT if too many people leave.
function RoundService.play(match: Match.Match)
	local order = RoundService.pickRounds(match.rng)
	match:toSpots()
	match:cameraTo("Intro")
	match:sendRoster()
	match:show("intro", { rounds = #order }, Config.Match.IntroTime)

	for index, id in order do
		-- Stretch or squeeze the reveals so the match lands close to the target length.
		local expected = 0
		for later = index, #order do
			expected += modules[order[later]].estimate(#match:active()) + Config.Match.RuleCardTime + Config.Match.ScoreboardTime
		end
		local ending = finale.estimate(#match:active()) + Config.Match.RuleCardTime + Config.Match.PodiumTime
		local remaining = Config.Match.TargetSeconds - (os.clock() - match.startedAt) - ending
		match.pace = math.clamp(remaining / expected, 0.85, 1.7)

		playRound(match, id, modules[id], `ROUND {index} OF {#order}`, index == 2 or index == 4)
		scoreboard(match, `After round {index}`)
	end
	match.pace = 1
	playRound(match, "SyncRush", finale, "THE GRAND FINALE", false)
end

return RoundService
