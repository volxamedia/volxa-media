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
				Looped = isMusic,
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

local currentMusic = ""
Fx.musicOn = true
function Fx.music(name: string)
	currentMusic = name
	for _, track in { "LobbyMusic", "MatchMusic" } do
		local sound = sounds[track]
		if sound then
			local on = Fx.musicOn and track == name
			if on and not sound.IsPlaying then
				sound:Play()
			end
			tween(sound, 0.8, { Volume = if on then Config.Volume.Music else 0 })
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

function Fx.winEffect(id: string?, at: Vector3)
	local item = Config.getItem(id or "")
	local colors = if item then item.colors else Config.PlayerColors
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
	Kit.onClick = function()
		Fx.sound("Click")
	end
	RunService:BindToRenderStep("SameBrainCamera", Enum.RenderPriority.Camera.Value + 1, updateCamera)
	task.spawn(lobbyToys)
end

return Fx
