--!strict
--[[ HOT SEAT: one player on the throne secretly picks, everyone else guesses the pick. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Server = script.Parent.Parent
local Match = require(Server:WaitForChild("Services"):WaitForChild("Match"))
local Characters = require(Server.Services:WaitForChild("Characters"))
local DataService = require(Server.Services:WaitForChild("DataService"))
local Props = require(Server.World:WaitForChild("Props"))

local C = Config.Rounds.HotSeat
local Round = { name = "Hot Seat", icon = "👑", rule = "Guess what the player on the throne secretly picked!" }

function Round.maxTime(players: number): number
	return players * (C.PickTime + C.RevealTime * 2 + 5)
end

function Round.estimate(players: number): number
	return players * (C.PickTime * 0.4 + C.RevealTime + 1)
end

-- Whoever owns throne skins gets their own throne on their turn. It only changes how the seat looks.
local function dressThrone(match: Match.Match, star: Match.Participant, old: Model?): Model
	local skin = if star.player then DataService.equipped(star.player, "Throne") else nil
	local mesh = skin and skin.mesh or "Throne"
	if old and old.Name == mesh then
		return old
	elseif old then
		old:Destroy()
	end
	return Props.place(match.arena.props, mesh, match.arena.throne * CFrame.Angles(0, math.pi, 0), 1, { solid = true })
end

local function buildSeat(match: Match.Match): Seat
	local cf = match.arena.throne
	local seat = Instance.new("Seat")
	seat.Anchored = true
	seat.Size = Vector3.new(4.4, 1.2, 4)
	-- Seats face their front (-Z); turn it around to look at the audience.
	seat.CFrame = cf * CFrame.new(0, 4.2, 0) * CFrame.Angles(0, math.pi, 0)
	seat.Transparency = 1 -- the throne model already has a cushion
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.CanTouch = false -- only the server decides who sits here
	seat.Parent = match.arena.props
	return seat
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Throne")
	local seat = buildSeat(match)
	local throne: Model? = nil
	local order = match:active()
	match.rng:Shuffle(order)
	for turn, star in order do
		if not star.active then
			continue
		end
		local card = match.deck:draw("HotSeat")
		local question = card[1]
		local options = { table.unpack(card, 2, 5) }
		match:toSpots()
		throne = dressThrone(match, star, throne)
		star.spot = seat.CFrame
		Characters.sit(match:model(star), seat)
		match:screen(star.name .. "\n" .. question)

		local answers, finished = match:collect({
			kind = "choice",
			duration = C.PickTime,
			data = function(p: Match.Participant)
				local mine = p == star
				return {
					title = if mine then "👑 YOU are in the Hot Seat!" else `👑 {star.name} is in the Hot Seat`,
					prompt = question,
					options = options,
					hint = if mine then "Pick what YOU would choose. Keep a straight face!" else `What will {star.name} pick?`,
				}
			end,
			parse = Match.choiceParser(#options),
			bot = function()
				return match.rng:NextInteger(1, #options)
			end,
			cancel = function()
				return not star.active
			end,
		})

		if not finished or not star.active then
			match:toast("The Hot Seat escaped! Skipping that turn.", "info")
			match:wait(1.5)
			continue
		end
		local pick = answers[star.id]
		if not pick then
			match:reveal(question, `{star.name} fell asleep on the throne!`, {}, 3.5)
			continue
		end
		local rows: { Match.RevealRow } = {}
		local correct = 0
		for _, p in match:active() do
			if p ~= star then
				local guess = answers[p.id]
				local right = guess == pick
				if right then
					correct += 1
				end
				table.insert(rows, {
					id = p.id,
					left = p.name,
					right = if guess then options[guess] else Match.shown(nil),
					points = if right then match:award(p, C.GuessPoints) else 0,
					good = right,
				})
			end
		end
		table.insert(rows, 1, {
			id = star.id,
			left = "👑 " .. star.name,
			right = options[pick],
			points = match:award(star, correct * C.SeatPoints),
			good = correct > 0,
			group = 1,
		})
		match:reveal(`Hot Seat {turn}/{#order}`, `{star.name} picked: {options[pick]}`, rows, C.RevealTime, { big = correct > 0 })
	end
	match:toSpots()
end

return Round
