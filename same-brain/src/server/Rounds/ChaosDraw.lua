--!strict
--[[ CHAOS DRAW: pick 3 of 9 icons for a weird phrase and hope the others picked them too. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Match = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("Match"))

local C = Config.Rounds.ChaosDraw
local Round = { name = "Chaos Draw", icon = "🎨", rule = "Pick 3 icons that fit the phrase. Score for every icon you share!" }

function Round.maxTime(_players: number): number
	return C.Phrases * (C.PickTime + C.RevealTime * 2)
end

function Round.estimate(_players: number): number
	return C.Phrases * (C.PickTime * 0.8 + C.RevealTime)
end

function Round.shared(a: { number }, b: { number }): number
	local total = 0
	for _, icon in a do
		if table.find(b, icon) then
			total += 1
		end
	end
	return total
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Stage")
	for number = 1, C.Phrases do
		local card = match.deck:draw("ChaosDraw")
		local phrase = card[1]
		local icons = { table.unpack(card, 2, 10) }
		match.rng:Shuffle(icons)
		match:screen(phrase)
		local answers = match:collect({
			kind = "icons",
			duration = C.PickTime,
			data = function()
				return { title = `Chaos Draw {number}/{C.Phrases}`, prompt = phrase, icons = icons, picks = C.Picks, hint = `Pick {C.Picks} icons that fit` }
			end,
			parse = function(_: Match.Participant, raw: any): (any?, string?)
				if type(raw) ~= "table" then
					return nil, nil
				end
				local picks: { number } = {}
				for index = 1, C.Picks do
					local value = raw[index]
					if type(value) ~= "number" or not icons[value] or table.find(picks, value) then
						return nil, `Pick {C.Picks} different icons!`
					end
					picks[index] = value
				end
				return picks, nil
			end,
			bot = function()
				local bag = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
				match.rng:Shuffle(bag)
				return { bag[1], bag[2], bag[3] }
			end,
		})
		local rows: { Match.RevealRow } = {}
		local best, totalShared = 0, 0
		local popularity = table.create(#icons, 0)
		for _, p in match:active() do
			local mine = answers[p.id]
			local shared = 0
			if mine then
				for _, icon in mine do
					popularity[icon] += 1
				end
				for _, other in match:active() do
					if other ~= p and answers[other.id] then
						shared += Round.shared(mine, answers[other.id])
					end
				end
			end
			best = math.max(best, shared)
			totalShared += shared
			table.insert(rows, {
				id = p.id,
				left = p.name,
				right = if mine then `{icons[mine[1]]} {icons[mine[2]]} {icons[mine[3]]}` else Match.shown(nil),
				points = match:award(p, shared * C.PointsPerIcon),
				good = shared > 0,
			})
		end
		local top = 1
		for index, count in popularity do
			if count > popularity[top] then
				top = index
			end
		end
		local headline = "Not one shared icon. Impressive!"
		if totalShared > 0 then
			headline = `{icons[top]} was picked by {popularity[top]} brains!`
		end
		match:reveal(phrase, headline, rows, C.RevealTime, { big = best >= 2 })
	end
end

return Round
