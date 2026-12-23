--!strict
--[[
	Match  (ModuleScript, server)
	One running match: who is in it, scores, timers, collecting secret answers, and placing characters.
	Round modules only talk to this object, so every rule about secrecy and validation lives here.

	Secrecy: answers stay in server memory. While a phase is open other players are only told THAT
	someone has answered, never WHAT they answered.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Janitor = require(Shared:WaitForChild("Janitor"))
local Net = require(Shared:WaitForChild("Net"))
local Arena = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Arena"))
local Characters = require(script.Parent:WaitForChild("Characters"))
local ContentDeck = require(script.Parent:WaitForChild("ContentDeck"))
local TextFilterService = require(script.Parent:WaitForChild("TextFilterService"))

export type Participant = {
	id: string, -- UserId as text (bots use "bot1"...). Text keys survive the trip through remotes.
	name: string,
	player: Player?,
	bot: Model?,
	isBot: boolean,
	active: boolean,
	score: number,
	gained: number, -- points earned this round
	missed: number, -- answers missed in a row
	slot: number,
	color: Color3,
	spot: CFrame?, -- where to stand after a respawn or a slime bath
	walk: boolean,
	speed: number?,
	falling: boolean,
}

-- A typed or tapped answer. `show` is the filtered version; nil means it must stay hidden.
export type TextAnswer = { text: string, show: string?, pending: boolean }

export type CollectSpec = {
	kind: string, -- which screen the client shows
	duration: number,
	data: (Participant) -> any, -- private payload for one player
	parse: (Participant, any) -> (any?, string?), -- validate; nil + reason rejects
	bot: (Participant) -> any,
	who: { Participant }?, -- who may answer (everyone if nil)
	cancel: (() -> boolean)?,
	accepted: ((Participant, any) -> ())?,
}

type Phase = {
	id: number,
	spec: CollectSpec,
	allowed: { [string]: boolean },
	answers: { [string]: any },
	open: boolean,
}

export type Twist = { id: string, name: string, icon: string, text: string }

local Match = {}
Match.__index = Match

-- Thrown to unwind a round when the match cannot continue.
Match.ABORT = table.freeze({ name = "SameBrainAbort" })

type Fields = {
	arena: Arena.Arena,
	deck: ContentDeck.ContentDeck,
	players: { Participant }, -- everyone who started, including leavers
	rng: Random,
	janitor: Janitor.Janitor, -- cleaned after every round
	matchJanitor: Janitor.Janitor, -- cleaned when the match ends
	phase: Phase?,
	phaseId: number,
	pace: number,
	speed: number, -- Speed Mode
	twist: Twist?,
	comebackId: string?,
	over: boolean,
	effects: { (Model) -> () -> () },
	undo: { [string]: { () -> () } },
	camera: Arena.Shot?,
	showing: string?, -- the results screen everybody is looking at right now
	startedAt: number,
	firstPick: { player: Player, id: string }?, -- round 1, picked during the lobby countdown
	paid: { rounds: number, twists: number, by: { [number]: boolean } }, -- paid picks used this match
}
export type Match = typeof(setmetatable({} :: Fields, Match))

function Match.new(arena: Arena.Arena, deck: ContentDeck.ContentDeck, players: { Player }, bots: number): Match
	local self: Match = setmetatable({
		arena = arena,
		deck = deck,
		players = {},
		rng = Random.new(),
		janitor = Janitor.new(),
		matchJanitor = Janitor.new(),
		phase = nil,
		phaseId = 0,
		pace = 1,
		speed = 1,
		twist = nil,
		comebackId = nil,
		over = false,
		effects = {},
		undo = {},
		camera = nil,
		showing = nil,
		startedAt = os.clock(),
		firstPick = nil,
		paid = { rounds = 0, twists = 0, by = {} },
	} :: Fields, Match)
	local function add(id: string, name: string, player: Player?): Participant
		local slot = #self.players + 1
		local participant: Participant = {
			id = id,
			name = name,
			player = player,
			bot = nil,
			isBot = player == nil,
			active = true,
			score = 0,
			gained = 0,
			missed = 0,
			slot = slot,
			color = Config.PlayerColors[slot],
			spot = nil,
			walk = false,
			speed = nil,
			falling = false,
		}
		table.insert(self.players, participant)
		return participant
	end
	for _, player in players do
		add(tostring(player.UserId), player.DisplayName, player)
	end
	if RunService:IsStudio() then
		local names = { "Bot Noodle", "Bot Waffle", "Bot Pickle", "Bot Biscuit", "Bot Turnip" }
		for index = 1, bots do
			add("bot" .. index, names[index], nil)
		end
	end
	return self
end

---------------------------------------------------------------- PEOPLE

function Match.active(self: Match): { Participant }
	local list = {}
	for _, p in self.players do
		if p.active then
			table.insert(list, p)
		end
	end
	return list
end

function Match.find(self: Match, player: Player): Participant?
	for _, p in self.players do
		if p.player == player and p.active then
			return p
		end
	end
	return nil
end

function Match.byId(self: Match, id: any): Participant?
	for _, p in self.players do
		if p.id == id then
			return p
		end
	end
	return nil
end

function Match.model(_self: Match, p: Participant): Model?
	local player = p.player
	return if player then player.Character else p.bot
end

-- Fewer than 2 brains, or only bots left: there is no match any more.
function Match.canContinue(self: Match): boolean
	local total, humans = 0, 0
	for _, p in self.players do
		if p.active then
			total += 1
			if not p.isBot then
				humans += 1
			end
		end
	end
	return total >= 2 and humans >= 1
end

function Match.check(self: Match)
	if not self.over and not self:canContinue() then
		error(Match.ABORT)
	end
end

---------------------------------------------------------------- TIME

function Match.now(_self: Match): number
	return workspace:GetServerTimeNow()
end

function Match.wait(self: Match, seconds: number)
	local deadline = os.clock() + seconds * Match.testScale()
	repeat
		self:check()
		task.wait(0.1)
	until os.clock() >= deadline
	self:check()
end

function Match.testScale(): number
	if RunService:IsStudio() and Config.TestMode.Enabled then
		return math.clamp(Config.TestMode.TimeScale, 0.05, 5)
	end
	return 1
end

---------------------------------------------------------------- TALKING TO CLIENTS

function Match.fx(self: Match, kind: string, data: any?)
	local remote = Net.get("Fx")
	for _, p in self.players do
		if p.active and p.player then
			remote:FireClient(p.player, kind, data)
		end
	end
end

function Match.toast(self: Match, text: string, mood: string?)
	local remote = Net.get("Toast")
	for _, p in self.players do
		if p.active and p.player then
			remote:FireClient(p.player, text, mood)
		end
	end
end

function Match.sendRoster(self: Match)
	local roster = {}
	for _, p in self.players do
		table.insert(roster, { id = p.id, name = p.name, color = p.color, score = p.score, active = p.active, bot = p.isBot })
	end
	self:fx("roster", roster)
end

function Match.cameraTo(self: Match, shot: string?)
	self.camera = if shot then self.arena.shots[shot] else nil
	self:fx("camera", self.camera)
end

function Match.screen(self: Match, text: string)
	self.arena.screen.Text = text
end

-- Shows a screen to everybody and waits. Use `reveal` for paced result screens.
function Match.show(self: Match, kind: string, data: any, seconds: number)
	self.phaseId += 1
	local duration = seconds * Match.testScale()
	local remote = Net.get("State")
	for _, p in self:active() do
		if p.player then
			remote:FireClient(p.player, {
				id = self.phaseId,
				kind = kind,
				duration = duration,
				endsAt = self:now() + duration,
				data = data,
				canAnswer = false,
			})
		end
	end
	self.showing = kind
	self:wait(seconds)
	self.showing = nil
end

export type RevealRow = {
	id: string?, -- whose row it is (adds their color)
	left: string,
	right: string?,
	points: number?,
	good: boolean?,
	group: number?, -- rows in the same group share a color
}
function Match.reveal(self: Match, title: string, headline: string, rows: { RevealRow }, seconds: number, extra: { [string]: any }?)
	-- `earned` lets each client pop up its own points without working anything out.
	local earned: { [string]: number } = {}
	for _, row in rows do
		if row.id and row.points then
			earned[row.id] = (earned[row.id] or 0) + row.points
		end
	end
	local data: { [string]: any } = { title = title, headline = headline, rows = rows, earned = earned }
	for key, value in (extra or {}) :: { [string]: any } do
		data[key] = value
	end
	self:show("reveal", data, seconds * self.pace)
end

---------------------------------------------------------------- SCORE

-- Adds points (with twist multipliers) and returns what was really awarded.
function Match.award(self: Match, p: Participant, points: number): number
	local twist = self.twist
	if twist and twist.id == "Double" then
		points *= 2
	elseif twist and twist.id == "Comeback" and self.comebackId == p.id then
		points *= Config.Twists.ComebackMultiplier
	end
	points = math.floor(points + 0.5)
	if p.active then
		p.score += points
		p.gained += points
	end
	return points
end

function Match.standings(self: Match): { Participant }
	local list = self:active()
	table.sort(list, function(a: Participant, b: Participant)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.slot < b.slot
	end)
	return list
end

---------------------------------------------------------------- COLLECTING ANSWERS

local function accept(self: Match, phase: Phase, p: Participant, raw: any)
	if self.phase ~= phase or not phase.open or not p.active then
		return
	elseif not phase.allowed[p.id] or phase.answers[p.id] ~= nil then
		return -- not your turn, or already answered
	end
	local value, reason = phase.spec.parse(p, raw)
	if value == nil then
		if p.player then
			Net.get("Fx"):FireClient(p.player, "rejected", { phase = phase.id, reason = reason or "That didn't work. Try again!" })
		end
		return
	end
	phase.answers[p.id] = value
	self:fx("answered", { phase = phase.id, id = p.id })
	if phase.spec.accepted then
		phase.spec.accepted(p, value)
	end
	-- Typed text is filtered straight away so the reveal does not have to wait for it.
	if type(value) == "table" and value.pending and p.player then
		local userId = p.player.UserId
		task.spawn(function()
			value.show = TextFilterService.filter(value.text, userId)
			value.pending = false
		end)
	end
end

function Match.submit(self: Match, player: Player, phaseId: any, raw: any)
	local p, phase = self:find(player), self.phase
	if p and phase and phase.id == phaseId then
		accept(self, phase, p, raw)
	end
end

--[[
	Opens a question, waits for answers (or the timer) and returns { [participant id] = answer }.
	Second result is false if `cancel` stopped it early.
]]
function Match.collect(self: Match, spec: CollectSpec): ({ [string]: any }, boolean)
	self:check()
	self.phaseId += 1
	local seconds = spec.duration * self.speed * Match.testScale()
	local phase: Phase = { id = self.phaseId, spec = spec, allowed = {}, answers = {}, open = true }
	local who = spec.who or self:active()
	for _, p in who do
		phase.allowed[p.id] = true
	end
	self.phase = phase
	local remote = Net.get("State")
	local endsAt = self:now() + seconds
	for _, p in self:active() do
		if p.player then
			remote:FireClient(p.player, {
				id = phase.id,
				kind = spec.kind,
				duration = seconds,
				endsAt = endsAt,
				data = spec.data(p),
				canAnswer = phase.allowed[p.id] == true,
			})
		elseif phase.allowed[p.id] then
			task.delay(math.min(seconds, 16) * self.rng:NextNumber(0.25, 0.7), function()
				if self.phase == phase and phase.open then
					accept(self, phase, p, spec.bot(p))
				end
			end)
		end
	end

	-- A small grace period covers answers sent right at the buzzer.
	local deadline = os.clock() + seconds + 0.5
	local finished = true
	while os.clock() < deadline do
		self:check()
		if spec.cancel and spec.cancel() then
			finished = false
			break
		end
		local waiting = false
		for _, p in who do
			-- Players who slept through the last 3 questions no longer hold everyone up.
			if p.active and phase.answers[p.id] == nil and p.missed < 3 then
				waiting = true
				break
			end
		end
		if not waiting then
			break
		end
		task.wait(0.1)
	end
	phase.open = false
	self.phase = nil

	if finished then
		for _, p in who do
			p.missed = if phase.answers[p.id] == nil then p.missed + 1 else 0
		end
	end
	-- Let the text filter finish. Anything still pending after that stays hidden.
	local filterDeadline = os.clock() + Config.Match.FilterTimeout
	for _, answer in phase.answers do
		while type(answer) == "table" and answer.pending and os.clock() < filterDeadline do
			task.wait(0.05)
		end
	end
	self:check()
	return phase.answers, finished
end

-- Parser for screens where you type OR tap a preset. `rule` can reject an answer with a reason.
function Match.textParser(presets: { string }, rule: ((Participant, string) -> string?)?): (Participant, any) -> (any?, string?)
	return function(p: Participant, raw: any): (any?, string?)
		if type(raw) ~= "table" then
			return nil, nil
		end
		local answer: TextAnswer
		local index = raw.preset
		if type(index) == "number" and presets[index] then
			answer = { text = presets[index], show = presets[index], pending = false }
		else
			local text, reason = TextFilterService.clean(raw.text)
			if not text then
				return nil, reason
			end
			answer = { text = text, show = nil, pending = true }
		end
		local problem = rule and rule(p, answer.text)
		if problem then
			return nil, problem
		end
		return answer, nil
	end
end

-- Parser for screens with numbered buttons.
function Match.choiceParser(options: number): (Participant, any) -> (any?, string?)
	return function(_: Participant, raw: any): (any?, string?)
		if type(raw) == "number" and raw % 1 == 0 and raw >= 1 and raw <= options then
			return raw, nil
		end
		return nil, nil
	end
end

function Match.shown(answer: TextAnswer?): string
	if not answer then
		return "💤 no answer"
	end
	return answer.show or TextFilterService.HIDDEN
end

---------------------------------------------------------------- CHARACTERS

local function applyTo(self: Match, p: Participant, model: Model)
	Characters.setWalk(model, p.walk, p.speed)
	local undo = {}
	for _, effect in self.effects do
		table.insert(undo, effect(model))
	end
	self.undo[p.id] = undo
end

local function undoFor(self: Match, p: Participant)
	for _, undo in (self.undo[p.id] or {}) :: { () -> () } do
		pcall(undo)
	end
	self.undo[p.id] = nil
end

-- Put someone somewhere. `fallback` is where they go after falling or respawning (defaults to the same place).
function Match.place(self: Match, p: Participant, cf: CFrame, walk: boolean, speed: number?, fallback: CFrame?)
	p.spot = fallback or cf
	p.walk = walk
	p.speed = speed
	local model = self:model(p)
	Characters.setWalk(model, walk, speed)
	Characters.place(model, cf)
end

function Match.toSpots(self: Match)
	for _, p in self:active() do
		self:place(p, self.arena.spots[p.slot], false)
	end
end

-- Applies a character change (big heads...) until the end of the round, surviving respawns.
function Match.addEffect(self: Match, effect: (Model) -> () -> ())
	table.insert(self.effects, effect)
	for _, p in self:active() do
		local model = self:model(p)
		if model and Characters.parts(model) then
			local undo = self.undo[p.id] or {}
			table.insert(undo, effect(model))
			self.undo[p.id] = undo
		end
	end
end

-- Resets everything a round may have changed.
function Match.cleanRound(self: Match)
	self.phase = nil
	self.showing = nil
	self.janitor:clean()
	self.arena.props:ClearAllChildren()
	self.effects = {}
	for _, p in self.players do
		undoFor(self, p)
	end
	self.speed = 1
	self.twist = nil
	self.comebackId = nil
end

function Match.begin(self: Match)
	for _, p in self.players do
		local player = p.player
		if player then
			self.matchJanitor:add(player.CharacterAdded:Connect(function(character)
				self.undo[p.id] = nil
				character:WaitForChild("HumanoidRootPart", 10)
				task.wait() -- let Roblox finish its own spawn placement first
				if p.active and player.Character == character then
					applyTo(self, p, character)
					if p.spot then
						Characters.place(character, p.spot)
					end
				end
			end))
		else
			task.spawn(function()
				local bot = Characters.makeBot(p.name, p.color)
				if self.over or not p.active then
					bot:Destroy()
					return
				end
				self.matchJanitor:add(bot)
				p.bot = bot
				bot:SetAttribute("BrainId", p.id)
				bot.Parent = workspace
				applyTo(self, p, bot)
				if p.spot then
					Characters.place(bot, p.spot)
				end
			end)
		end
	end
	-- Slime patrol: anyone below the slime line splats, then comes back.
	local running = true
	self.matchJanitor:add(function()
		running = false
	end)
	task.spawn(function()
		while running do
			for _, p in self.players do
				local parts = Characters.parts(self:model(p))
				if p.active and parts and not p.falling and parts.root.Position.Y < self.arena.slimeY + 1.5 then
					p.falling = true
					self:fx("splat", parts.root.Position)
					task.delay(1, function()
						p.falling = false
						if p.active and running and p.spot then
							Characters.place(self:model(p), p.spot)
						end
					end)
				end
			end
			task.wait(0.2)
		end
	end)
end

-- Someone left. Returns them to normal; the caller decides where they go.
function Match.remove(self: Match, player: Player)
	local p = self:find(player)
	if not p then
		return
	end
	undoFor(self, p)
	p.active = false
	self:sendRoster()
	self:toast(p.name .. " left the match.", "info")
end

function Match.destroy(self: Match)
	self.over = true
	self:cleanRound()
	self.matchJanitor:clean()
	self:screen("SAME BRAIN")
end

return Match
