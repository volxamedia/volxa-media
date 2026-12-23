--!strict
--[[
	Fx  (ModuleScript, client)
	Sounds, music, camera moves, shake, confetti, splats, win effects, emote bubbles and dances.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local Fx = {}
local new, tween = Kit.new, Kit.tween
local rng = Random.new()
local localPlayer = Players.LocalPlayer

---------------------------------------------------------------- SOUND

local sounds: { [string]: Sound } = {}

local function setupSounds()
	for name, id in Config.Sounds :: { [string]: number } do
		if id > 0 then
			local isMusic = name:match("Music$") ~= nil
			sounds[name] = new("Sound", {
				Name = "SB_" .. name,
				SoundId = "rbxassetid://" .. string.format("%d", id),
				Volume = if isMusic then 0 else Config.Volume.Effects,
				Looped = name == "LobbyMusic",
				Parent = SoundService,
			})
		end
	end
end

function Fx.sound(name: string, speed: number?, volume: number?)
	local source = sounds[name]
	if source then
		-- A short-lived copy lets the same sound overlap itself.
		local copy = source:Clone()
		copy.PlaybackSpeed = speed or 1
		copy.Volume = Config.Volume.Effects * (volume or 1)
		copy.Parent = SoundService
		copy:Play()
		Debris:AddItem(copy, 5)
	end
end

-- Matches play a short list of tunes in turn, so no single loop gets on anyone's nerves.
local PLAYLIST = { "MatchAMusic", "MatchBMusic" }
local currentMusic, matchTrack = "", 1
local partying = false
Fx.musicOn = true

function Fx.music(name: string)
	currentMusic = name
	local wanted = if name == "MatchMusic" then PLAYLIST[matchTrack] else name
	if not sounds[wanted] and name == "MatchMusic" then
		wanted = PLAYLIST[matchTrack % #PLAYLIST + 1]
	end
	for track, sound in sounds do
		if track:match("Music$") then
			local on = Fx.musicOn and track == wanted
			if on and not sound.IsPlaying then
				sound:Play()
			end
			local volume = if name == "MatchMusic" then Config.Volume.MatchMusic else Config.Volume.Music
			sound.PlaybackSpeed = if partying then 1.18 else 1
			tween(sound, 0.8, { Volume = if on then volume * (if partying then 2.2 else 1) else 0 })
		end
	end
end

local function setupPlaylist()
	for index, track in PLAYLIST do
		local sound = sounds[track]
		if sound then
			sound.Ended:Connect(function()
				if currentMusic == "MatchMusic" and matchTrack == index then
					matchTrack = index % #PLAYLIST + 1
					Fx.music(currentMusic)
				end
			end)
		end
	end
end

function Fx.toggleMusic(): boolean
	Fx.musicOn = not Fx.musicOn
	Fx.music(currentMusic)
	return Fx.musicOn
end

-- Speeding ticks plus a gentle shake. Yields for `seconds`.
function Fx.drumroll(seconds: number)
	local started = os.clock()
	while true do
		local alpha = (os.clock() - started) / seconds
		if alpha >= 1 then
			break
		end
		Fx.sound("Tick", 0.7 + alpha * 0.7, 0.35 + alpha * 0.5)
		Fx.shake(0.12 + alpha * 0.12)
		task.wait(0.11 - alpha * 0.06)
	end
end

---------------------------------------------------------------- CAMERA

local shot: { pos: Vector3, look: Vector3 }? = nil
local current = CFrame.new()
local trauma = 0

function Fx.shake(amount: number)
	trauma = math.min(1, math.max(trauma, amount))
end

-- shot = nil gives the camera back to the player.
function Fx.camera(target: { pos: Vector3, look: Vector3 }?)
	local camera = workspace.CurrentCamera
	if target then
		if not shot then
			-- Arriving from the lobby or a running round: cut, don't fly across the map.
			current = CFrame.lookAt(target.pos, target.look)
		end
		shot = target
		camera.CameraType = Enum.CameraType.Scriptable
	else
		shot = nil
		camera.CameraType = Enum.CameraType.Custom
		local character = localPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

local function updateCamera(dt: number)
	local camera = workspace.CurrentCamera
	local target = shot
	trauma = math.max(0, trauma - dt * 1.6)
	local strength = trauma * trauma
	local jitter = CFrame.identity
	if strength > 0.001 then
		jitter = CFrame.new(rng:NextNumber(-1, 1) * strength, rng:NextNumber(-1, 1) * strength, 0)
			* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-3, 3) * strength))
	end
	if target then
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable -- respawning resets this
		end
		local drift = Vector3.new(math.sin(os.clock() * 0.4) * 1.2, math.sin(os.clock() * 0.6) * 0.5, 0)
		-- Narrow screens need a slightly wider view.
		current = current:Lerp(CFrame.lookAt(target.pos + drift, target.look), 1 - math.exp(-dt * 4))
		camera.CFrame = current * jitter
	elseif strength > 0.001 then
		camera.CFrame *= jitter
	end
end

---------------------------------------------------------------- CONFETTI AND PARTICLES

local confettiLayer: Frame

function Fx.confetti(amount: number)
	-- The screen version is cheap 2D paper that falls, spins and fades.
	for _ = 1, math.min(amount, 90) do
		local size = rng:NextInteger(8, 16)
		local paper = new("Frame", {
			BackgroundColor3 = Config.PlayerColors[rng:NextInteger(1, #Config.PlayerColors)],
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(size, size * 0.6),
			Position = UDim2.fromScale(rng:NextNumber(0, 1), -0.05),
			Rotation = rng:NextInteger(0, 360),
			Parent = confettiLayer,
		})
		local fall = rng:NextNumber(1.6, 3.4)
		tween(paper, fall, {
			Position = UDim2.fromScale(paper.Position.X.Scale + rng:NextNumber(-0.12, 0.12), 1.08),
			Rotation = paper.Rotation + rng:NextInteger(-720, 720),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		Debris:AddItem(paper, fall + 0.1)
	end
end

-- Colored stripes that whip across the screen between scenes and hide the camera cut.
function Fx.wipe()
	local count = 7
	for index = 1, count do
		local fromLeft = index % 2 == 1
		local stripe = new("Frame", {
			Name = "Wipe",
			BackgroundColor3 = Config.PlayerColors[(index - 1) % #Config.PlayerColors + 1],
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1.02, 1 / count + 0.01),
			Position = UDim2.fromScale(0, (index - 1) / count),
			ZIndex = 60,
			Parent = Kit.root(),
		})
		task.delay(0.1 + index * 0.035, function()
			tween(stripe, 0.38, { Position = UDim2.fromScale(if fromLeft then 1.1 else -1.1, (index - 1) / count) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		end)
		Debris:AddItem(stripe, 0.9)
	end
end

type Burst = { amount: number, size: number, speed: number, up: number, gravity: number, life: number, ball: boolean, text: string? }

-- Throws little anchored parts around by hand: no assets needed and no physics cost.
function Fx.burst(origin: Vector3, colors: { Color3 }, options: Burst)
	for _ = 1, options.amount do
		local size = options.size * rng:NextNumber(0.6, 1.3)
		local bit: Part = new("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Shape = if options.ball then Enum.PartType.Ball else Enum.PartType.Block,
			Size = Vector3.one * size,
			Color = colors[rng:NextInteger(1, #colors)],
			Position = origin,
		})
		if options.text then
			bit.Transparency = 1
			new("BillboardGui", { Size = UDim2.fromScale(3, 3), Parent = bit }, {
				new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), TextScaled = true, Text = options.text }),
			})
		end
		bit.Parent = workspace
		local angle = rng:NextNumber(0, math.pi * 2)
		local velocity = Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(0.2, 1) * options.speed
			+ Vector3.new(0, options.up * rng:NextNumber(0.6, 1), 0)
		-- Two tweens fake an arc: out-and-up, then down.
		local rise = options.life * 0.45
		local peak = origin + velocity * rise
		local finish = peak + Vector3.new(velocity.X, 0, velocity.Z) * rise + Vector3.new(0, -options.gravity * rise, 0)
		tween(bit, rise, { Position = peak }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(rise, function()
			if bit.Parent then
				tween(bit, options.life - rise, { Position = finish, Size = Vector3.one * 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		Debris:AddItem(bit, options.life + 0.1)
	end
end

function Fx.splat(at: Vector3)
	Fx.sound("Splat")
	Fx.burst(at, { Color3.fromRGB(125, 240, 70), Color3.fromRGB(60, 190, 70) }, {
		amount = 14, size = 1.8, speed = 14, up = 26, gravity = 30, life = 1, ball = true,
	})
end

-- Slides one of the Blender models from one place to another. Returns nothing if the model isn't loaded.
local function fly(mesh: string, size: number, from: CFrame, to: CFrame, seconds: number, style: Enum.EasingStyle?): BasePart?
	local template = Meshes.get(mesh)
	if not template then
		return nil
	end
	local scale = Vector3.one * size
	local part = Meshes.clone(template, from, scale)
	part.Parent = workspace
	tween(part, seconds, { CFrame = Meshes.frame(template, to, scale) }, style or Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(part, seconds + 0.05)
	return part
end

-- The six Win Effects Pack shows. Each lasts about 5 seconds and cleans up after itself.
local SHOWS: { [string]: (Vector3, { Color3 }) -> () } = {}

function SHOWS.pack_fireworks(at, colors)
	for shot = 1, 9 do
		local color = colors[(shot - 1) % #colors + 1]
		local from = at + Vector3.new((shot % 3 - 1) * 14, 0, 6)
		local top = from + Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(20, 32), 0)
		Fx.burst(from, { color, Color3.new(1, 1, 1) }, { amount = 4, size = 0.5, speed = 2, up = 30, gravity = 20, life = 0.7, ball = true })
		Fx.sound("Whoosh", 1.4, 0.5)
		task.wait(0.3)
		Fx.burst(top, { color, color:Lerp(Color3.new(1, 1, 1), 0.5) }, { amount = 34, size = 0.9, speed = 30, up = 14, gravity = 24, life = 1.5, ball = true })
		Fx.sound("Pop", 0.6 + shot * 0.04, 1.4)
		Fx.shake(0.25)
		task.wait(0.2)
	end
end

function SHOWS.pack_meteor(at, colors)
	local from, to = at + Vector3.new(45, 70, 40), at + Vector3.new(0, 2, 12) -- lands behind the winner
	local rock: Part = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = colors[1], Size = Vector3.one * 9, Position = from, Parent = workspace })
	Fx.sound("Whoosh", 0.6, 1.4)
	tween(rock, 1.5, { Position = to }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(rock, 1.55)
	for _ = 1, 14 do
		Fx.burst(rock.Position, colors, { amount = 3, size = 2, speed = 4, up = 3, gravity = 4, life = 0.7, ball = true })
		task.wait(0.1)
	end
	Fx.sound("Splat", 0.6, 1.6)
	Fx.shake(1)
	Fx.burst(to, colors, { amount = 44, size = 2, speed = 30, up = 36, gravity = 40, life = 1.8, ball = true })
	Fx.confetti(60)
end

function SHOWS.pack_brain(at, colors)
	local template = Meshes.get("Brainy")
	if not template then
		Fx.burst(at, colors, { amount = 16, size = 2, speed = 12, up = 30, gravity = 34, life = 2.4, ball = true, text = "🧠" })
		return
	end
	local base = CFrame.new(at + Vector3.new(0, -4, 16)) -- towers over the podium
	local part = Meshes.clone(template, base, Vector3.one)
	part.Parent = workspace
	Debris:AddItem(part, 7)
	local started = os.clock()
	while part.Parent do
		local age = os.clock() - started
		if age > 6 then
			break
		end
		local size = 4.5 * math.min(1, age * 1.6) * math.min(1, (6 - age) * 2)
		local bop = math.abs(math.sin(age * 5))
		local scale = Vector3.new(size * (1.06 - bop * 0.08), size * (0.92 + bop * 0.12), size)
		part.Size = template.size * scale
		part.CFrame = Meshes.frame(template, base * CFrame.new(math.sin(age * 2.5) * 5, bop * 3, 0) * CFrame.Angles(0, math.sin(age * 2.5) * 0.7, math.sin(age * 5) * 0.16), scale)
		task.wait()
	end
	part:Destroy()
end

function SHOWS.pack_donuts(at, colors)
	for drop = 1, 22 do
		local spot = at + Vector3.new(rng:NextNumber(-22, 22), 34, rng:NextNumber(4, 14))
		local turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		if not fly("Donut", 0.5, CFrame.new(spot) * turn, CFrame.new(spot - Vector3.new(0, 40, 0)) * turn * CFrame.Angles(2, 1, 0), 1.5) then
			Fx.burst(spot, colors, { amount = 2, size = 1.5, speed = 4, up = 1, gravity = 40, life = 1.8, ball = true, text = "🍩" })
		end
		if drop % 3 == 0 then
			Fx.sound("Boing", 0.8 + drop * 0.02, 0.5)
		end
		task.wait(0.16)
	end
end

function SHOWS.pack_tornado(at, colors)
	local bits: { Part } = {}
	for index = 1, 48 do
		bits[index] = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Size = Vector3.new(1.2, 0.2, 0.8), Color = colors[(index - 1) % #colors + 1], Position = at, Parent = workspace })
		Debris:AddItem(bits[index], 6)
	end
	Fx.sound("Whoosh", 0.7, 1.4)
	local started = os.clock()
	while os.clock() - started < 5 do
		local age = os.clock() - started
		for index, bit in bits do
			local height = (index / #bits + age * 0.25) % 1
			local angle = index * 2.4 + age * (7 - height * 3)
			local radius = (2 + height * 9) * math.min(1, age)
			bit.CFrame = CFrame.new(at + Vector3.new(math.cos(angle) * radius, height * 24 - 2, math.sin(angle) * radius)) * CFrame.Angles(angle, angle * 1.3, 0)
		end
		task.wait()
	end
	for _, bit in bits do
		bit:Destroy()
	end
	Fx.burst(at + Vector3.new(0, 18, 0), colors, { amount = 40, size = 1, speed = 24, up = 10, gravity = 24, life = 1.5, ball = false })
	Fx.sound("Pop", 0.7, 1.4)
end

function SHOWS.pack_coins(at, colors)
	for wave = 1, 24 do
		local angle = wave * 2.4
		local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(5, 14)
		local top = at + side * 0.5 + Vector3.new(0, 18, 0)
		local template = Meshes.get("Coin")
		if template then
			-- Up, then down: two short slides look like a throw.
			local size = Vector3.one * 1.1
			local coin = Meshes.clone(template, CFrame.new(at), size)
			coin.Parent = workspace
			Debris:AddItem(coin, 1.7)
			tween(coin, 0.7, { CFrame = Meshes.frame(template, CFrame.new(top) * CFrame.Angles(0, 3, 0), size) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(0.7, function()
				if coin.Parent then
					tween(coin, 0.9, { CFrame = Meshes.frame(template, CFrame.new(at + side - Vector3.new(0, 8, 0)) * CFrame.Angles(0, 6, 0), size) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
		else
			Fx.burst(at, colors, { amount = 3, size = 1, speed = 12, up = 34, gravity = 38, life = 1.7, ball = true })
		end
		if wave % 2 == 0 then
			Fx.sound("Coin", 0.9 + wave * 0.02, 0.4)
		end
		task.wait(0.16)
	end
end

-- Party Bomb: dancing, confetti, livelier music and a slow color wash (no flashing).
function Fx.party(seconds: number)
	task.spawn(function()
		local wash = new("Frame", { Name = "PartyWash", BackgroundColor3 = Config.PlayerColors[1], BackgroundTransparency = 0.86, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.6, 1.8), ZIndex = 0, Parent = Kit.root() })
		Debris:AddItem(wash, seconds + 1)
		partying = true
		Fx.music(currentMusic)
		Fx.sound("Win")
		Fx.shake(0.5)
		Fx.dance(({ "dance", "dance2", "dance3" })[rng:NextInteger(1, 3)])
		for beat = 1, math.floor(seconds) do
			Fx.confetti(28)
			tween(wash, 1, { BackgroundColor3 = Config.PlayerColors[beat % #Config.PlayerColors + 1] })
			local character = localPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				Fx.burst(root.Position + Vector3.new(rng:NextNumber(-10, 10), 2, rng:NextNumber(-10, 10)), Config.PlayerColors, { amount = 14, size = 0.8, speed = 12, up = 26, gravity = 26, life = 1.4, ball = beat % 2 == 0 })
			end
			task.wait(1)
		end
		partying = false
		Fx.music(currentMusic)
		wash:Destroy()
	end)
end

function Fx.winEffect(id: string?, at: Vector3)
	local item = Config.getItem(id or "")
	local colors = if item then item.colors else Config.PlayerColors
	local show = SHOWS[if item then item.id else ""]
	if show then
		task.spawn(show, at, colors)
		return
	end
	local kind = if item then item.id else ""
	for wave = 0, 3 do
		task.delay(wave * 1.3, function()
			local above = at + Vector3.new(rng:NextInteger(-8, 8), rng:NextInteger(6, 14), rng:NextInteger(-3, 3))
			if kind == "win_bubbles" then
				Fx.burst(at, colors, { amount = 22, size = 1.8, speed = 7, up = 14, gravity = -10, life = 2.4, ball = true })
				Fx.sound("Pop", 1.2)
			elseif kind == "win_slime" then
				Fx.burst(at, colors, { amount = 30, size = 1.6, speed = 8, up = 40, gravity = 44, life = 1.6, ball = true })
				Fx.sound("Splat")
			elseif kind == "win_stars" then
				Fx.burst(at + Vector3.new(0, 24, 0), colors, { amount = 16, size = 1, speed = 16, up = 2, gravity = 34, life = 2.2, ball = false, text = "⭐" })
				Fx.sound("Ding", 1 + wave * 0.15)
			elseif kind == "win_brains" then
				Fx.burst(at, colors, { amount = 14, size = 1, speed = 12, up = 28, gravity = 34, life = 2, ball = true, text = "🧠" })
				Fx.sound("Boing", 1 + wave * 0.1)
			elseif kind == "win_fireworks" then
				Fx.burst(above + Vector3.new(0, 10, 0), colors, { amount = 34, size = 0.9, speed = 26, up = 14, gravity = 24, life = 1.4, ball = true })
				Fx.sound("Pop", 0.7, 1.4)
			else
				Fx.burst(at, colors, { amount = 22, size = 0.7, speed = 14, up = 26, gravity = 28, life = 1.8, ball = false })
				Fx.sound("Pop")
			end
		end)
	end
end

---------------------------------------------------------------- CHARACTERS

function Fx.modelFor(id: string): Model?
	local userId = tonumber(id)
	if userId then
		local player = Players:GetPlayerByUserId(userId)
		return if player then player.Character else nil
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("BrainId") == id then
			return child
		end
	end
	return nil
end

function Fx.positionOf(id: string): Vector3?
	local model = Fx.modelFor(id)
	return if model then model:GetPivot().Position else nil
end

-- Plays one of the dances that ship inside Roblox's default Animate script.
function Fx.dance(name: string)
	local character = localPlayer.Character
	local animate = character and character:FindFirstChild("Animate")
	local play = animate and animate:FindFirstChild("PlayEmote")
	if name ~= "" and play and play:IsA("BindableFunction") then
		task.spawn(function()
			pcall(function()
				play:Invoke(name)
			end)
		end)
	end
end

function Fx.bubble(id: string, text: string, seconds: number, wide: boolean?)
	local model = Fx.modelFor(id)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = new("BillboardGui", {
		Name = "Bubble",
		Size = if wide then UDim2.fromScale(8, 2.6) else UDim2.fromScale(3.4, 3.4),
		StudsOffsetWorldSpace = Vector3.new(if wide then 0 else rng:NextNumber(-1.5, 1.5), 3.6, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 200,
		Parent = head,
	})
	local label = new("TextLabel", {
		BackgroundTransparency = if wide then 0 else 1,
		BackgroundColor3 = Kit.Colors.White,
		TextColor3 = Kit.Colors.Ink,
		Font = Enum.Font.FredokaOne,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.2, 0.2),
		TextScaled = true,
		TextWrapped = true,
		Text = text,
		Parent = gui,
	}, { new("UICorner", { CornerRadius = UDim.new(0.3, 0) }), new("UIPadding", {
		PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0),
	}) })
	tween(label, 0.25, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
	if not wide then
		tween(gui, seconds, { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3, 0) })
	end
	Debris:AddItem(gui, seconds)
end

---------------------------------------------------------------- LOBBY TOYS

local function lobbyToys()
	local lobby = workspace:WaitForChild("SameBrainLobby", 60)
	local floor = lobby and lobby:WaitForChild("DanceFloor", 30)
	if not floor then
		return
	end
	local dancing = false
	while true do
		local character = localPlayer.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		local near: number = rootPart and rootPart:IsA("BasePart") and (rootPart.Position - (floor :: Model):GetPivot().Position).Magnitude or 1e9
		if near < 160 then
			for _, child in floor:GetChildren() do
				if child:IsA("BasePart") and child.Name == "Tile" then
					child.Color = Config.PlayerColors[rng:NextInteger(1, #Config.PlayerColors)]
				elseif child:IsA("BasePart") and child.Name == "DiscoBall" then
					child.CFrame *= CFrame.Angles(0, math.rad(25), 0)
				end
			end
		end
		-- Stand still on the floor and you start dancing.
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if near < 18 and humanoid and humanoid.MoveDirection.Magnitude < 0.1 then
			if not dancing then
				dancing = true
				Fx.dance(({ "dance", "dance2", "dance3" })[rng:NextInteger(1, 3)])
			end
		else
			dancing = false
		end
		task.wait(0.5)
	end
end

function Fx.init()
	confettiLayer = new("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50, Parent = Kit.root() })
	setupSounds()
	setupPlaylist()
	Kit.onClick = function()
		Fx.sound("Click")
	end
	RunService:BindToRenderStep("SameBrainCamera", Enum.RenderPriority.Camera.Value + 1, updateCamera)
	task.spawn(lobbyToys)
end

return Fx
