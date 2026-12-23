--!strict
--[[ BRAIN MATCH: type one answer, score for every player who thought the same thing. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Services = script.Parent.Parent:WaitForChild("Services")
local Match = require(Services:WaitForChild("Match"))
local TextFilterService = require(Services:WaitForChild("TextFilterService"))

local C = Config.Rounds.BrainMatch
local Round = { name = "Brain Match", icon = "🧠", rule = "Type the answer you think everyone ELSE will type!" }

function Round.maxTime(_players: number): number
	return C.Prompts * (C.AnswerTime + C.RevealTime * 2)
end

function Round.estimate(_players: number): number
	return C.Prompts * (C.AnswerTime * 0.45 + C.RevealTime)
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Stage")
	for number = 1, C.Prompts do
		local card = match.deck:draw("BrainMatch")
		local prompt = card[1]
		local presets = { table.unpack(card, 2) }
		match:screen(prompt)
		local answers = match:collect({
			kind = "text",
			duration = C.AnswerTime,
			data = function()
				return { title = `Brain Match {number}/{C.Prompts}`, prompt = prompt, presets = presets, hint = "Think like everyone else…" }
			end,
			parse = Match.textParser(presets),
			bot = function()
				return { preset = match.rng:NextInteger(1, #presets) }
			end,
		})

		-- Group identical brains.
		local groups: { [string]: { Match.Participant } } = {}
		for _, p in match:active() do
			local answer = answers[p.id]
			if answer then
				local key = TextFilterService.matchKey(answer.text)
				groups[key] = groups[key] or {}
				table.insert(groups[key], p)
			end
		end
		local sorted: { { Match.Participant } } = {}
		for _, members in groups do
			table.insert(sorted, members)
		end
		table.sort(sorted, function(a: any, b: any)
			if #a ~= #b then
				return #a > #b
			end
			return a[1].slot < b[1].slot
		end)
		local rows: { Match.RevealRow } = {}
		for index, members in sorted do
			for _, p in members do
				table.insert(rows, {
					id = p.id,
					left = p.name,
					right = Match.shown(answers[p.id]),
					points = match:award(p, (#members - 1) * C.PointsPerMatch),
					good = #members > 1,
					group = if #members > 1 then index else nil,
				})
			end
		end
		for _, p in match:active() do
			if not answers[p.id] then
				table.insert(rows, { id = p.id, left = p.name, right = Match.shown(nil), points = 0 })
			end
		end
		local best = if sorted[1] then #sorted[1] else 0
		local headline = "Zero matches. Wow."
		if best >= 2 and best == #match:active() then
			headline = "ONE GIANT BRAIN! Everyone matched!"
		elseif best >= 2 then
			headline = `{best} brains said "{Match.shown(answers[sorted[1][1].id])}"!`
		end
		match:reveal(prompt, headline, rows, C.RevealTime, { big = best >= 2 })
	end
end

return Round
