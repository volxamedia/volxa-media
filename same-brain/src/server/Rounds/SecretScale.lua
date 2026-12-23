--!strict
--[[ SECRET SCALE: write a clue for your secret number, then sort everybody's clues from low to high. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Match = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("Match"))

local C = Config.Rounds.SecretScale
local Round = { name = "Secret Scale", icon = "🔢", rule = "Write a clue for your secret number, then sort all the clues low to high!" }

type Clue = { number: number, text: string, owner: Match.Participant }

local function perPlayer(players: number): number
	return if players <= 3 then 2 else 1
end

function Round.maxTime(players: number): number
	return (C.ClueTime + 6) * perPlayer(players) + C.OrderTime + C.RevealTime * 2 + 10
end

function Round.estimate(players: number): number
	return C.ClueTime * 0.7 * perPlayer(players) + C.OrderTime * 0.75 + C.RevealTime
end

-- Random numbers from 1 to 100 that are never too close together.
function Round.numbers(rng: Random, amount: number): { number }
	local list: { number } = {}
	while #list < amount do
		local candidate = rng:NextInteger(1, 100)
		local clear = true
		for _, other in list do
			if math.abs(other - candidate) < C.MinGap then
				clear = false
				break
			end
		end
		if clear then
			table.insert(list, candidate)
		end
	end
	return list
end

-- How many neighbours are in the right order.
function Round.pairsRight(clues: { Clue }, order: { number }): number
	local right = 0
	for index = 1, #order - 1 do
		if clues[order[index]].number < clues[order[index + 1]].number then
			right += 1
		end
	end
	return right
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Stage")
	local card = match.deck:draw("SecretScale")
	local theme, low, high = card[1], card[2], card[3]
	local presets = { table.unpack(card, 4) }
	match:screen(`{theme}\n1 = {low}   100 = {high}`)

	local players = match:active()
	local each = perPlayer(#players)
	local numbers = Round.numbers(match.rng, #players * each)
	local clues: { Clue } = {}
	for turn = 1, each do
		local mine: { [string]: number } = {}
		for index, p in players do
			mine[p.id] = numbers[(turn - 1) * #players + index]
		end
		local answers = match:collect({
			kind = "text",
			duration = C.ClueTime,
			data = function(p: Match.Participant)
				-- Each player is sent only their own number.
				return {
					title = if each > 1 then `Secret Scale: number {turn} of {each}` else "Secret Scale",
					prompt = theme,
					badge = tostring(mine[p.id]),
					badgeLabel = "YOUR NUMBER",
					hint = `1 = {low}  •  100 = {high}`,
					presets = presets,
				}
			end,
			parse = Match.textParser(presets, function(_, text)
				return if text:match("%d") then "No numbers in your clue, sneaky!" else nil
			end),
			bot = function(p: Match.Participant)
				return { preset = math.clamp(math.ceil(mine[p.id] / 100 * #presets), 1, #presets) }
			end,
		})
		for _, p in players do
			local answer = answers[p.id]
			-- Missing or hidden clues are left out, so nobody has to sort a mystery.
			if answer and answer.show then
				table.insert(clues, { number = mine[p.id], text = answer.show, owner = p })
			end
		end
	end

	if #clues < 2 then
		match:reveal(theme, "Not enough clues to sort. Sleepy brains!", {}, 4)
		return
	end
	match.rng:Shuffle(clues)
	local texts = {}
	for index, clue in clues do
		texts[index] = clue.text
	end
	local answers = match:collect({
		kind = "order",
		duration = C.OrderTime,
		data = function()
			return { title = "Secret Scale", prompt = theme, low = low, high = high, clues = texts, hint = "Tap the clues from LOWEST to HIGHEST" }
		end,
		parse = function(_: Match.Participant, raw: any): (any?, string?)
			if type(raw) ~= "table" then
				return nil, nil
			end
			local seen, order = {}, {}
			for index = 1, #clues do
				local value = raw[index]
				if type(value) ~= "number" or not clues[value] or seen[value] then
					return nil, "Tap every clue once!"
				end
				seen[value] = true
				order[index] = value
			end
			return order, nil
		end,
		bot = function()
			local order = {}
			for index = 1, #clues do
				order[index] = index
			end
			match.rng:Shuffle(order)
			return order
		end,
	})

	local rows: { Match.RevealRow } = {}
	local perfect, everyone = 0, match:active()
	for _, p in everyone do
		local order = answers[p.id]
		local right = if order then Round.pairsRight(clues, order) else 0
		if order and right == #clues - 1 then
			perfect += 1
		end
		table.insert(rows, {
			id = p.id,
			left = p.name,
			right = if order then `{right}/{#clues - 1} pairs right` else Match.shown(nil),
			points = match:award(p, right * C.PairPoints),
			good = right == #clues - 1,
		})
	end
	local team = perfect == #everyone
	if team then
		for index, p in everyone do
			rows[index].points = (rows[index].points or 0) + match:award(p, C.TeamBonus)
		end
	end
	local solution = table.clone(clues)
	table.sort(solution, function(a: Clue, b: Clue)
		return a.number < b.number
	end)
	local scale = {}
	for index, clue in solution do
		scale[index] = { number = clue.number, text = clue.text, name = clue.owner.name, color = clue.owner.color }
	end
	local headline = `{perfect} perfect brain{if perfect == 1 then "" else "s"}!`
	if team then
		headline = `TEAM PERFECT! +{C.TeamBonus} for everyone!`
	elseif perfect == 0 then
		headline = "Nobody nailed it. Beautiful chaos."
	end
	match:reveal(theme, headline, rows, C.RevealTime, { big = perfect > 0, scale = scale })
end

return Round
