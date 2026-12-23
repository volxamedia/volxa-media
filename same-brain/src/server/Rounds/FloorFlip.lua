--!strict
--[[ FLOOR FLIP: run to an answer platform. Biggest group is safe, loners always get slimed. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Server = script.Parent.Parent
local Match = require(Server:WaitForChild("Services"):WaitForChild("Match"))
local Characters = require(Server.Services:WaitForChild("Characters"))
local Build = require(Server:WaitForChild("World"):WaitForChild("Build"))

local C = Config.Rounds.FloorFlip
local Round = { name = "Floor Flip", icon = "🏃", rule = "Run to an answer! The biggest group is safe, loners get slimed." }

local HUB_RADIUS, PAD_RADIUS, PAD_DISTANCE = 15, 17, 30
local SHAPES = { "🔴", "🔵", "🟡", "🟢" }

function Round.maxTime(_players: number): number
	return C.Questions * (C.FirstTime + C.RevealTime * 2 + 5)
end

function Round.estimate(_players: number): number
	return C.Questions * (C.FirstTime - C.TimeStep * 2 + C.RevealTime + 2.6)
end

type Pad = { part: BasePart, trim: { BasePart }, center: Vector3 }

local function padUnder(match: Match.Match, p: Match.Participant, pads: { Pad }): number?
	local parts = Characters.parts(match:model(p))
	if not parts then
		return nil
	end
	local position = parts.root.Position
	for index, pad in pads do
		local offset = position - pad.center
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= PAD_RADIUS + 0.5 and offset.Y > -2 then
			return index
		end
	end
	return nil
end

-- Given how many people stand on each pad, returns which pads are safe.
function Round.safePads(counts: { number }): { boolean }
	local most = 0
	for _, count in counts do
		most = math.max(most, count)
	end
	local safe = {}
	for index, count in counts do
		safe[index] = count == most and count >= 2 -- alone is never safe, even in a tie
	end
	return safe
end

function Round.run(match: Match.Match)
	local pit = match.arena.pit
	match:cameraTo(nil)
	for number = 1, C.Questions do
		match:check()
		match.arena.props:ClearAllChildren()
		local card = match.deck:draw("FloorFlip")
		local question = card[1]
		local options = { table.unpack(card, 2) }
		local hub = Build.disc(match.arena.props, HUB_RADIUS, 2, pit, Color3.new(1, 1, 1), { Name = "Hub" })
		local pads: { Pad } = {}
		for index, option in options do
			-- Two answers sit left and right; three and four spread around the hub.
			local angle = math.rad((index - 1) / #options * 360 + (if #options == 2 then 180 else -90))
			local top = pit * CFrame.new(math.cos(angle) * PAD_DISTANCE, 0.3, math.sin(angle) * PAD_DISTANCE)
			local part = Build.disc(match.arena.props, PAD_RADIUS, 2, top, Config.PlayerColors[index], { Name = "Pad" .. index })
			Build.floating(part, 22, 7, 14, SHAPES[index] .. " " .. option, Color3.new(1, 1, 1))
			-- A pale rim and a darker inner ring, so each answer looks like a giant button.
			local color = Config.PlayerColors[index]
			local trim: { BasePart } = {
				Build.disc(match.arena.props, PAD_RADIUS + 1, 1.6, top * CFrame.new(0, -0.6, 0), color:Lerp(Color3.new(1, 1, 1), 0.65), { CanCollide = false }),
				Build.disc(match.arena.props, PAD_RADIUS * 0.72, 0.3, top * CFrame.new(0, 0.12, 0), color:Lerp(Color3.new(1, 1, 1), 0.22), { CanCollide = false }),
			}
			pads[index] = { part = part, trim = trim, center = top.Position }
		end

		for index, p in match:active() do
			local angle = index / #match:active() * math.pi * 2
			local start = pit * CFrame.new(math.cos(angle) * 6, 0, math.sin(angle) * 6)
			-- Anyone who falls comes back on the viewing ledge until the next question.
			local seat = match.arena.ledge * CFrame.new(-17.5 + (p.slot - 1) * 7, 0, 0)
			match:place(p, start, true, C.WalkSpeed, seat)
		end
		match:screen(question)

		local seconds = math.max(C.MinTime, C.FirstTime - (number - 1) * C.TimeStep) * match.speed
		-- Bots pick a pad and jog to it. If they get stuck they are helped along just before the buzzer.
		for _, p in match:active() do
			if p.isBot then
				local target = pads[match.rng:NextInteger(1, #pads)]
				local goal = target.center + Vector3.new(match.rng:NextNumber(-8, 8), 0, match.rng:NextNumber(-8, 8))
				local parts = Characters.parts(match:model(p))
				if parts and parts.humanoid then
					parts.humanoid:MoveTo(goal)
				end
				task.delay(seconds * Match.testScale() * 0.85, function()
					local now = Characters.parts(match:model(p))
					if target.part.Parent and now and (now.root.Position - goal).Magnitude > 9 then
						Characters.place(now.model, CFrame.new(goal))
					end
				end)
			end
		end
		match:show("run", {
			title = `Floor Flip {number}/{C.Questions}`,
			prompt = question,
			options = options,
		}, seconds)

		---------------- Freeze the result on the server, then flip.
		local counts, standing = {}, {} :: { [string]: number }
		for index in pads do
			counts[index] = 0
		end
		for _, p in match:active() do
			local index = padUnder(match, p, pads)
			if index then
				counts[index] += 1
				standing[p.id] = index
			end
		end
		local safe = Round.safePads(counts)
		local rows: { Match.RevealRow } = {}
		local survivors = 0
		for _, p in match:active() do
			local index = standing[p.id]
			local won = index ~= nil and safe[index]
			if won then
				survivors += 1
			end
			table.insert(rows, {
				id = p.id,
				left = p.name,
				right = if index then options[index] else "Forgot to pick!",
				points = if won then match:award(p, C.SafePoints) else 0,
				good = won,
				group = index,
			})
		end
		table.sort(rows, function(a: any, b: any)
			if (a.points or 0) ~= (b.points or 0) then
				return (a.points or 0) > (b.points or 0)
			end
			return (a.group or 9) < (b.group or 9)
		end)

		-- Drumroll: every pad trembles, then the losers drop away.
		match:fx("drumroll", 1.4)
		match:wait(1.4)
		hub.CanCollide = false
		TweenService:Create(hub, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		for index, pad in pads do
			if not safe[index] then
				pad.part.CanCollide = false
				for _, piece in { pad.part, table.unpack(pad.trim) } do
					TweenService:Create(piece, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
						CFrame = piece.CFrame * CFrame.new(-24, 0, 0) * CFrame.Angles(0, math.rad(150), 0),
						Transparency = 0.6,
					}):Play()
				end
			else
				pad.part.Material = Enum.Material.Neon
			end
		end
		match:fx("shake", 0.7)
		local headline = "Everybody gets slimed!"
		if survivors == #match:active() then
			headline = "ALL SAFE! Same brain!"
		elseif survivors > 0 then
			headline = `{survivors} safe, {#match:active() - survivors} slimed!`
		end
		match:reveal(question, headline, rows, C.RevealTime, { big = survivors > 0, compact = true, quick = true })
	end
end

return Round
