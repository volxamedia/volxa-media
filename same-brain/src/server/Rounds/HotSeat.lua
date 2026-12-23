--!strict
--[[ HOT SEAT: one player on the throne secretly picks, everyone else guesses the pick. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Server = script.Parent.Parent
local Match = require(Server:WaitForChild("Services"):WaitForChild("Match"))
local Characters = require(Server.Services:WaitForChild("Characters"))
local Build = require(Server:WaitForChild("World"):WaitForChild("Build"))

local C = Config.Rounds.HotSeat
local Round = { name = "Hot Seat", icon = "👑", rule = "Guess what the player on the throne secretly picked!" }

function Round.maxTime(players: number): number
	return players * (C.PickTime + C.RevealTime * 2 + 5)
end

function Round.estimate(players: number): number
	return players * (C.PickTime * 0.8 + C.RevealTime + 1)
end

local function buildThrone(match: Match.Match): Seat
	local cf = match.arena.throne
	local model = Build.model(match.arena.props, "Throne")
	local gold, red = Color3.fromRGB(255, 205, 60), Color3.fromRGB(235, 60, 90)
	Build.disc(model, 9, 1.5, cf * CFrame.new(0, 1.5, 0), Color3.fromRGB(120, 80, 220))
	Build.disc(model, 7, 1.5, cf * CFrame.new(0, 3, 0), gold)
	Build.part(model, Vector3.new(7, 12, 1.5), cf * CFrame.new(0, 9, -2.6), gold)
	Build.part(model, Vector3.new(5.4, 9, 0.6), cf * CFrame.new(0, 9, -1.7), red)
	for _, side in { -1, 1 } do
		Build.part(model, Vector3.new(1.4, 3, 5), cf * CFrame.new(side * 3, 5.5, 0), gold)
		Build.ball(model, 2, cf * CFrame.new(side * 3, 15.6, -2.6), red, { Material = Enum.Material.Neon })
	end
	Build.ball(model, 2.6, cf * CFrame.new(0, 16, -2.6), Color3.fromRGB(120, 255, 240), { Material = Enum.Material.Neon })
	local seat = Instance.new("Seat")
	seat.Anchored = true
	seat.Size = Vector3.new(4.4, 1.2, 4)
	-- Seats face their front (-Z); turn it around to look at the audience.
	seat.CFrame = cf * CFrame.new(0, 4.2, 0) * CFrame.Angles(0, math.pi, 0)
	seat.Color = red
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.CanTouch = false -- only the server decides who sits here
	seat.Parent = model
	return seat
end

function Round.run(match: Match.Match)
	match:toSpots()
	match:cameraTo("Throne")
	local seat = buildThrone(match)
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
