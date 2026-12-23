--!strict
--[[ SYNC RUSH (finale): rapid this-or-that. Full-group matches build a glowing bridge and a team combo. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Server = script.Parent.Parent
local Match = require(Server:WaitForChild("Services"):WaitForChild("Match"))
local Build = require(Server:WaitForChild("World"):WaitForChild("Build"))

local C = Config.Rounds.SyncRush
local Round = { name = "SYNC RUSH", icon = "⚡", rule = "Match the group! When EVERYONE agrees, the bridge grows." }

function Round.maxTime(_players: number): number
	return C.Seconds + 30
end

function Round.estimate(_players: number): number
	return C.Seconds + 9
end

export type Outcome = { unanimous: boolean, winner: number?, base: { [string]: number } }

--[[
	picks = { [id] = 1 or 2 }, players = how many are playing.
	  * Clear majority (3+ players): majority earns double, everyone else who answered earns base points.
	  * 2 players, or a tied vote: points only if everyone picked the same.
]]
function Round.score(picks: { [string]: number }, players: number): Outcome
	local count = { 0, 0 }
	for _, pick in picks do
		count[pick] += 1
	end
	local unanimous = players >= 2 and (count[1] == players or count[2] == players)
	local winner: number? = nil
	if count[1] > count[2] then
		winner = 1
	elseif count[2] > count[1] then
		winner = 2
	end
	local base = {}
	for id, pick in picks do
		if unanimous then
			base[id] = C.BasePoints * 2
		elseif players > 2 and winner then
			base[id] = if pick == winner then C.BasePoints * 2 else C.BasePoints
		else
			base[id] = 0
		end
	end
	return { unanimous = unanimous, winner = winner, base = base }
end

function Round.run(match: Match.Match)
	local arena = match.arena
	match:cameraTo("Bridge")
	match:screen("SYNC RUSH")
	local needed = C.PiecesNeeded[math.clamp(#match:active(), 2, 6)]
	local pieceLength = arena.bridgeLength / needed
	local built, combo, bestCombo = 0, 0, 0
	local last: any = nil

	local function lineUp(distance: number)
		for _, p in match:active() do
			match:place(p, arena.bridge * CFrame.new(distance, 0.2, (p.slot - 3.5) * 2.6) * CFrame.Angles(0, -math.pi / 2, 0), false)
		end
	end
	lineUp(-12)

	local questions = math.floor(C.Seconds / C.QuestionTime)
	local complete = false
	for number = 1, questions do
		local card = match.deck:draw("SyncRush")
		-- Always runs the full 4 seconds, so the finale is a steady beat for everyone.
		local started = os.clock()
		local answers = match:collect({
			kind = "rush",
			duration = C.QuestionTime - 0.5, -- the server's 0.5 s grace makes this 4 s in total
			data = function(p: Match.Participant)
				return {
					title = `{number}/{questions}`,
					options = { card[1], card[2] },
					last = last,
					lastEarned = if last then last.earned[p.id] or 0 else 0,
					combo = combo,
					built = built,
					needed = needed,
				}
			end,
			parse = Match.choiceParser(2),
			bot = function()
				return if match.rng:NextNumber() < 0.75 then 1 else 2
			end,
		})
		local everyone = match:active()
		local picks: { [string]: number } = {}
		for _, p in everyone do
			picks[p.id] = answers[p.id]
		end
		local outcome = Round.score(picks, #everyone)
		if outcome.unanimous then
			combo += 1
			bestCombo = math.max(bestCombo, combo)
		else
			combo = 0
		end
		local earned = {}
		for _, p in everyone do
			local points = outcome.base[p.id] or 0
			if outcome.unanimous then
				points += C.ComboPoints * combo
			end
			earned[p.id] = match:award(p, points)
		end
		last = { unanimous = outcome.unanimous, winner = if outcome.winner then card[outcome.winner] else nil, earned = earned }

		if outcome.unanimous and built < needed then
			built += 1
			local target = arena.bridge * CFrame.new((built - 0.5) * pieceLength, -0.6, 0)
			local plank = Build.part(arena.props, Vector3.new(pieceLength - 0.6, 1.4, 18), target * CFrame.new(0, -14, 0), Config.PlayerColors[(built - 1) % 6 + 1], {
				Material = Enum.Material.Neon,
				Name = "BridgePiece",
			})
			TweenService:Create(plank, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = target }):Play()
			match:fx("bridge", { built = built, needed = needed, combo = combo, at = target.Position })
			task.delay(0.4, function()
				if plank.Parent and not match.over then
					-- Lamp posts pop up on both sides once the piece is in place.
					for _, side in { -1, 1 } do
						local post = target * CFrame.new(0, 2.2, side * 8.4)
						Build.disc(arena.props, 0.6, 3.6, post * CFrame.new(0, 1.8, 0), Color3.new(1, 1, 1))
						Build.ball(arena.props, 2, post * CFrame.new(0, 2.6, 0), Config.PlayerColors[built % 6 + 1], { Material = Enum.Material.Neon, CanCollide = false })
					end
					lineUp((built - 0.5) * pieceLength)
				end
			end)
			if built == needed and not complete then
				complete = true
				for _, p in everyone do
					match:award(p, C.BridgeBonus)
				end
				match:toast(`BRIDGE COMPLETE! +{C.BridgeBonus} for everyone!`, "good")
			end
		end
		local left = C.QuestionTime * Match.testScale() - (os.clock() - started)
		if left > 0 and number < questions then
			match:wait(left / Match.testScale())
		end
	end

	if complete then
		lineUp(arena.bridgeLength + 14)
		match:fx("confetti", 80)
	end
	match:sendRoster()
	local rows: { Match.RevealRow } = {}
	for _, p in match:standings() do
		table.insert(rows, { id = p.id, left = p.name, right = "this round", points = p.gained, good = p.gained > 0 })
	end
	match:reveal(
		"SYNC RUSH",
		if complete then `YOU BUILT THE BRIDGE! +{C.BridgeBonus} each!` else `Bridge: {built}/{needed} pieces. Best combo: {bestCombo}`,
		rows,
		8,
		{ big = complete }
	)
end

return Round
