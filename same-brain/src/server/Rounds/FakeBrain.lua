--!strict
--[[
	FAKE BRAIN: everyone has the same word except one player who has a similar one.
	Nobody is told they are the fake: every player gets exactly the same kind of screen.
	With 2 players it becomes "same word or different words?".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Services = script.Parent.Parent:WaitForChild("Services")
local Content = require(script.Parent.Parent:WaitForChild("Content"))
local Match = require(Services:WaitForChild("Match"))
local TextFilterService = require(Services:WaitForChild("TextFilterService"))

local C = Config.Rounds.FakeBrain
local Round = { name = "Fake Brain", icon = "🕵️", rule = "One player has a different word. Give one-word clues, then vote out the fake!" }

-- Only one person answers at a time here, so big groups get shorter turns.
local function clueTime(players: number): number
	return if players >= 4 then C.BigGroupClueTime else C.ClueTime
end

function Round.maxTime(players: number): number
	return 3 * (players * C.Laps * (clueTime(players) + 5) + C.VoteTime + 5) + C.RevealTime * 2
end

function Round.estimate(players: number): number
	return players * C.Laps * clueTime(players) * 0.45 + C.VoteTime * 0.6 + C.RevealTime
end

-- Given votes per participant id, the fake is caught only with strictly the most votes.
function Round.isCaught(votes: { [string]: number }, fakeId: string): boolean
	local mine = votes[fakeId] or 0
	for id, count in votes do
		if id ~= fakeId and count >= mine then
			return false
		end
	end
	return mine > 0
end

-- Plays one full attempt. Returns false if someone important left and it should restart.
local function attempt(match: Match.Match): boolean
	local card = match.deck:draw("FakeBrain")
	local players = match:active()
	local duo = #players == 2
	-- Either word of the pair can be the common one.
	local flip = match.rng:NextNumber() < 0.5
	local common, odd = if flip then card[2] else card[1], if flip then card[1] else card[2]
	local clueBank: { string } = { table.unpack(card, 3) }
	local spares = table.clone(Content.SpareClues)
	match.rng:Shuffle(spares)
	table.move(spares, 1, #spares, #clueBank + 1, clueBank)

	local words: { [string]: string } = {}
	for _, p in players do
		words[p.id] = common
	end
	local fake = players[match.rng:NextInteger(1, #players)]
	local different = not duo or match.rng:NextNumber() < 0.5
	if different then
		words[fake.id] = odd
	end

	local function broken(): boolean
		local count = #match:active()
		return if duo then count < 2 else not fake.active or count < 3
	end

	local order = table.clone(players)
	match.rng:Shuffle(order)
	local history: { { name: string, clue: string, id: string } } = {}
	local used: { [string]: boolean } = {}
	match:screen(if duo then "Same word… or different?" else "Who has the FAKE BRAIN?")

	for lap = 1, C.Laps do
		for _, speaker in order do
			if not speaker.active then
				continue
			end
			-- Six tappable clues nobody has used yet. They come from the pair, so they never hint at who is fake.
			local presets: { string } = {}
			for _, clue in clueBank do
				if #presets < 6 and not used[TextFilterService.matchKey(clue)] then
					table.insert(presets, clue)
				end
			end
			local answers = match:collect({
				kind = "text",
				duration = clueTime(#order),
				who = { speaker },
				data = function(p: Match.Participant)
					local mine = p == speaker
					return {
						title = `Fake Brain: lap {lap}/{C.Laps}`,
						prompt = if mine then "Your turn! Give a ONE-WORD clue" else `{speaker.name} is thinking of a clue…`,
						badge = words[p.id],
						badgeLabel = "YOUR SECRET WORD",
						hint = if duo then "Do you both have the same word?" else "Careful! YOU might be the fake.",
						presets = if mine then presets else nil,
						history = history,
						oneWord = true,
					}
				end,
				parse = Match.textParser(presets, function(p, text)
					local key = TextFilterService.matchKey(text)
					if text:find("%s") then
						return "One word only!"
					elseif key == TextFilterService.matchKey(words[p.id]) or key == TextFilterService.matchKey((words[p.id]:gsub("%s", ""))) then
						return "You can't say your own word!"
					elseif used[key] then
						return "Someone already said that!"
					end
					return nil
				end),
				bot = function()
					return { preset = match.rng:NextInteger(1, #presets) }
				end,
				cancel = function()
					return broken() or not speaker.active
				end,
			})
			if broken() then
				return false
			end
			if speaker.active then
				local answer = answers[speaker.id]
				if answer then
					used[TextFilterService.matchKey(answer.text)] = true
				end
				table.insert(history, { name = speaker.name, clue = if answer then Match.shown(answer) else "…", id = speaker.id })
			end
		end
	end

	---------------- Vote
	local candidates = match:active()
	local answers = match:collect({
		kind = "choice",
		duration = C.VoteTime,
		data = function(p: Match.Participant)
			if duo then
				return { title = "Fake Brain", prompt = "Were your words the SAME?", options = { "SAME", "DIFFERENT" }, badge = words[p.id], badgeLabel = "YOUR WORD", history = history }
			end
			local options, blocked = {}, nil :: number?
			for index, candidate in candidates do
				options[index] = candidate.name
				if candidate == p then
					blocked = index
				end
			end
			return { title = "Vote!", prompt = "Who has the FAKE BRAIN?", options = options, blocked = blocked, badge = words[p.id], badgeLabel = "YOUR WORD", history = history }
		end,
		parse = function(p: Match.Participant, raw: any): (any?, string?)
			local limit = if duo then 2 else #candidates
			if type(raw) ~= "number" or raw % 1 ~= 0 or raw < 1 or raw > limit then
				return nil, nil
			elseif not duo and candidates[raw] == p then
				return nil, "You can't vote for yourself!"
			end
			return raw, nil
		end,
		bot = function(p: Match.Participant)
			if duo then
				return match.rng:NextInteger(1, 2)
			end
			local pick
			repeat
				pick = match.rng:NextInteger(1, #candidates)
			until candidates[pick] ~= p
			return pick
		end,
		cancel = broken,
	})
	if broken() then
		return false
	end

	local rows: { Match.RevealRow } = {}
	if duo then
		local truth = if different then 2 else 1
		for _, p in match:active() do
			local right = answers[p.id] == truth
			local guess = answers[p.id]
			table.insert(rows, {
				id = p.id,
				left = `{p.name} ({words[p.id]})`,
				right = if guess then "Said " .. (if guess == 1 then "SAME" else "DIFFERENT") else Match.shown(nil),
				points = if right then match:award(p, C.DuoPoints) else 0,
				good = right,
			})
		end
		match:reveal("Fake Brain", if different then `DIFFERENT! {common} and {odd}` else `SAME! You both had {common}`, rows, C.RevealTime, { big = true })
		return true
	end

	local votes: { [string]: number } = {}
	for _, pick in answers do
		local id = candidates[pick].id
		votes[id] = (votes[id] or 0) + 1
	end
	local caught = Round.isCaught(votes, fake.id)
	for _, p in match:active() do
		local pick = answers[p.id]
		local points = 0
		if p == fake then
			points = if caught then 0 else match:award(p, C.EscapePoints)
		elseif caught and pick and candidates[pick] == fake then
			points = match:award(p, C.CatchPoints)
		end
		table.insert(rows, {
			id = p.id,
			left = if p == fake then `🕵️ {p.name} ({odd})` else p.name,
			right = if pick then "Voted " .. candidates[pick].name else Match.shown(nil),
			points = points,
			good = points > 0,
			group = if p == fake then 1 else nil,
		})
	end
	match:reveal(
		`Everyone else had: {common}`,
		if caught then `CAUGHT! {fake.name} was the fake!` else `ESCAPED! {fake.name} was the fake!`,
		rows,
		C.RevealTime,
		{ big = true }
	)
	return true
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Stage")
	for _ = 1, 3 do
		if attempt(match) then
			return
		end
		match:check()
		match:toast("Someone left! New secret words coming up…", "info")
		match:wait(2)
	end
end

return Round
