--!strict
--[[
	StoreUI  (ModuleScript, client)
	The shop (Featured, Rounds, Cosmetics, Passes, Coins), the pick-the-next-round panel and the big announcement.
	It only shows things and asks the server. Prices are loaded live from Roblox, and Roblox's own purchase
	window only opens after the player taps a button that shows the item and its price.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("SameBrain")
local Config = require(Shared:WaitForChild("Config"))
local Monetization = require(Shared:WaitForChild("MonetizationConfig"))
local Net = require(Shared:WaitForChild("Net"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchUI = require(script.Parent:WaitForChild("MatchUI"))
local Scenery = require(script.Parent:WaitForChild("Scenery"))

local StoreUI = {}

local COLORS = Kit.Colors
local new, text, button, box = Kit.new, Kit.text, Kit.button, Kit.box

type Choice = { id: string, name: string, icon: string, text: string? }
type Picks = { endsAt: number, next: Choice?, rounds: { Choice }?, twists: { Choice }? }

local layer: Frame
local corner: Frame -- small shop and party buttons during a match
local pickBar: Frame
local modal: Frame? = nil
local modalKind = "" -- "shop", "round", "twist" or "test"
local pickTimer: TextLabel? = nil
local shopScroll: ScrollingFrame? = nil
local tab, cosmetic = "Featured", "Trail"
local screenKind = "lobby"
local profile: any = { coins = 0, tokens = {}, passes = {}, owned = {}, equipped = {}, loaded = false }
local picks: Picks? = nil
local draw: () -> ()

local TABS = { "Featured", "Rounds", "Cosmetics", "Passes", "Coins" }
local ON_TAB: { [string]: { string } } = {
	Featured = { "VIP", "Crown", "PartyBomb", "ThronePack" },
	Rounds = { "RoundPick", "RoundPick5", "TwistPick" },
	Passes = { "VIP", "EmotePack", "WinPack", "ThronePack" },
	Coins = { "Coins500", "Coins1500", "Coins4000" },
}

local function send(action: string, value: any?)
	Net.get("Store"):FireServer(action, value)
end

local function tokens(name: string): number
	return profile.tokens[name] or 0
end

---------------------------------------------------------------- PRICES

local TESTING = RunService:IsStudio() and Monetization.FakePurchasesInStudio
local prices: { [string]: number | false } = {} -- false = Roblox would not tell us
local loading = false

-- Items without an ID are hidden in the live game.
local function sellable(key: string): boolean
	return Monetization.id(key) ~= 0 or TESTING
end

local function loadPrices()
	if loading then
		return
	end
	loading = true
	task.spawn(function()
		for _, item in Monetization.Items do
			local id = Monetization.id(item.key)
			if id ~= 0 and not prices[item.key] then
				local found: number | false = false
				for attempt = 1, 3 do
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(id, if item.kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product)
					end)
					if ok then
						if type(info) == "table" and info.IsForSale ~= false and type(info.PriceInRobux) == "number" then
							found = info.PriceInRobux
						end
						break
					end
					task.wait(attempt)
				end
				prices[item.key] = found
				if modal then
					draw()
				end
			end
		end
		loading = false
	end)
end

-- A buy button. Greyed out until the real price is known.
local function buyButton(parent: Instance, item: Monetization.Item, size: UDim2, position: UDim2, max: number, short: string?): TextButton
	local price = prices[item.key]
	local caption, ready = "Loading price…", false
	if price then
		caption, ready = `{price} Robux`, true
	elseif TESTING and Monetization.id(item.key) == 0 then
		caption, ready = `{item.suggested} Robux (test)`, true
	elseif price == false then
		caption = "Price unavailable"
	end
	local made: TextButton
	made = button({ BackgroundColor3 = COLORS.Green, Size = size, Position = position, Parent = parent }, if ready and short then `{short}: {caption}` else caption, max, function()
		-- One tap, one window.
		made.Active = false
		task.delay(1.5, function()
			made.Active = true
		end)
		send("buy", item.key)
	end)
	if not ready then
		Kit.disable(made)
	end
	return made
end

---------------------------------------------------------------- MODAL

function StoreUI.close()
	if modal then
		modal:Destroy()
	end
	modal, modalKind, pickTimer, shopScroll = nil, "", nil, nil
end

local function openModal(kind: string, title: string, width: number, height: number): Frame
	local wasOpen = modalKind == kind
	StoreUI.close()
	modalKind = kind
	local frame = box({
		Name = "Modal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		Active = true,
		Parent = layer,
	}, 24, 5)
	new("UIGradient", { Color = ColorSequence.new(COLORS.White, Color3.fromRGB(205, 195, 235)), Rotation = 90, Parent = frame })
	Kit.decorate(frame, width, height)
	text({ Text = title, TextColor3 = COLORS.Yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(if kind == "shop" then 230 elseif kind == "test" then 440 else 285, 42), Position = UDim2.fromOffset(20, 10), Parent = frame }, 38, true)
	button({ BackgroundColor3 = COLORS.Red, Size = UDim2.fromOffset(56, 46), Position = UDim2.fromOffset(width - 70, 10), Parent = frame }, "X", 28, StoreUI.close)
	if not wasOpen then
		Kit.popIn(frame)
	end
	modal = frame
	return frame
end

local function balance(parent: Instance, x: number, icon: string, amount: number, width: number)
	local pill = box({ BackgroundColor3 = COLORS.Ink, Size = UDim2.fromOffset(width, 36), Position = UDim2.fromOffset(x, 14), Parent = parent }, 12, 2)
	text({ Text = `{icon} {amount}`, Size = UDim2.new(1, -10, 1, -6), Position = UDim2.fromOffset(5, 3), Parent = pill }, 22, true)
end

---------------------------------------------------------------- SHOP

local CARD_COLORS: { [string]: Color3 } = {
	VIP = COLORS.Orange, Crown = COLORS.Pink, PartyBomb = COLORS.Blue, ThronePack = Color3.fromRGB(165, 90, 235),
	RoundPick = COLORS.Blue, RoundPick5 = COLORS.Pink, TwistPick = COLORS.Orange, EmotePack = COLORS.Green, WinPack = COLORS.Red,
	Coins500 = COLORS.Orange, Coins1500 = COLORS.Orange, Coins4000 = COLORS.Orange,
}

local function itemCard(parent: Instance, item: Monetization.Item, size: UDim2, position: UDim2): TextButton?
	local width, height = size.X.Offset, size.Y.Offset
	local card = box({ BackgroundColor3 = COLORS.Ink, Size = size, Position = position, Parent = parent }, 20, 4)
	local art = box({ BackgroundColor3 = CARD_COLORS[item.key] or COLORS.Blue, Size = UDim2.fromOffset(width - 20, 118), Position = UDim2.fromOffset(10, 10), Parent = card }, 16, 3)
	new("UIGradient", { Color = ColorSequence.new(COLORS.White, Color3.fromRGB(165, 145, 205)), Rotation = 90, Parent = art })
	-- The emoji is the picture until the 3D model has loaded, then it becomes a badge.
	if item.mesh then
		Scenery.portrait(art, item.mesh, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	end
	text({ Text = item.icon, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 6), Parent = art }, 40)
	text({ Text = item.name, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(width - 20, 30), Position = UDim2.fromOffset(10, 134), Parent = card }, 26, true)
	text({ Text = item.text, Size = UDim2.fromOffset(width - 24, height - 254), Position = UDim2.fromOffset(12, 166), Parent = card }, 17)

	local note = ""
	if item.token then
		note = `You have {tokens(item.token)}`
	elseif item.kind == "pass" then
		note = if profile.passes[item.key] then "✅ OWNED" else "Yours forever"
	end
	text({ Text = note, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(width - 20, 22), Position = UDim2.fromOffset(10, height - 86), Parent = card }, 19)
	local low = UDim2.fromOffset(10, height - 60)
	if item.kind == "pass" and profile.passes[item.key] then
		local owned = button({ Size = UDim2.fromOffset(width - 20, 50), Position = low, Parent = card }, "Owned", 24, function() end)
		Kit.disable(owned)
		return nil
	elseif (item.token == "PartyBomb" or item.token == "Crown") and tokens(item.token) > 0 then
		local use = item.token
		button({ BackgroundColor3 = COLORS.Orange, Size = UDim2.fromOffset(64, 50), Position = low, Parent = card }, "USE", 24, function()
			send("use", use)
			StoreUI.close()
		end)
		return buyButton(card, item, UDim2.fromOffset(width - 90, 50), UDim2.fromOffset(80, height - 60), 22)
	end
	return buyButton(card, item, UDim2.fromOffset(width - 20, 50), low, 24)
end

local KINDS = { { "Trail", "Trails" }, { "NameColor", "Name colors" }, { "WinEffect", "Win effects" }, { "Throne", "Thrones" } }

local function cosmetics(frame: Frame): TextButton?
	local kinds = {}
	for _, kind in KINDS do
		if kind[1] ~= "Throne" or sellable("ThronePack") or profile.passes.ThronePack then
			table.insert(kinds, kind)
		end
	end
	for index, kind in kinds do
		local size, position = Kit.grid(#kinds, #kinds, index, 820, 40, 8)
		button({ BackgroundColor3 = if cosmetic == kind[1] then COLORS.Pink else COLORS.PanelLight, Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 116), Parent = frame }, kind[2], 21, function()
			cosmetic = kind[1]
			draw()
		end)
	end
	local items = {}
	for _, item in Config.Shop do
		if item.kind == cosmetic and (not item.pass or sellable(item.pass) or profile.passes[item.pass]) then
			table.insert(items, item)
		end
	end
	local viewHeight = 270
	local rows = math.ceil(#items / 4)
	local tall = rows * 136 + (rows - 1) * 8 + 8
	local scroll: ScrollingFrame = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 166),
		Size = UDim2.fromOffset(836, viewHeight),
		CanvasSize = UDim2.fromScale(0, math.max(1, tall / viewHeight)),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = COLORS.Yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = frame,
	})
	shopScroll = scroll
	local first: TextButton? = nil
	for index, item in items do
		local column, row = (index - 1) % 4, (index - 1) // 4
		local card = box({ BackgroundColor3 = COLORS.Ink, Size = UDim2.fromOffset(196, 136), Position = UDim2.fromOffset(4 + column * 205, 4 + row * 144), Parent = scroll }, 16, 3)
		local swatch = box({ BackgroundColor3 = COLORS.White, Size = UDim2.fromOffset(176, 44), Position = UDim2.fromOffset(10, 8), Parent = card }, 10, 2)
		local points = {}
		for at, color in item.colors do
			table.insert(points, ColorSequenceKeypoint.new((at - 1) / math.max(1, #item.colors - 1), color))
		end
		if #points == 1 then
			table.insert(points, ColorSequenceKeypoint.new(1, item.colors[1]))
		end
		new("UIGradient", { Color = ColorSequence.new(points), Parent = swatch })
		if item.icon then
			text({ Text = item.icon, Size = UDim2.fromScale(1, 1), Parent = swatch }, 36)
		end
		text({ Text = item.name, Size = UDim2.fromOffset(180, 26), Position = UDim2.fromOffset(8, 55), Parent = card }, 21, true)
		local pass = item.pass
		local owned = if pass then profile.passes[pass] == true else profile.owned[item.id] == true
		local worn = owned and profile.equipped[item.kind] == item.id
		local caption, color = `🪙 {item.price}`, if profile.coins >= item.price then COLORS.Green else COLORS.Gray
		if worn then
			caption, color = "Take off", COLORS.Orange
		elseif owned then
			caption, color = "Equip", COLORS.Blue
		elseif pass then
			caption, color = "See pass", COLORS.PanelLight
		end
		local act = button({ BackgroundColor3 = color, Size = UDim2.fromOffset(180, 46), Position = UDim2.fromOffset(8, 84), Parent = card }, caption, 22, function()
			if owned then
				Net.get("Shop"):FireServer("equip", item.id)
			elseif pass then
				tab = "Passes"
				draw()
			else
				Net.get("Shop"):FireServer("buy", item.id)
			end
		end)
		first = first or act
	end
	return first
end

local function drawShop()
	local spot = if shopScroll then shopScroll.CanvasPosition else nil
	local wasCosmetic = cosmetic
	local tabs = {}
	for _, name in TABS do
		local shown = name == "Cosmetics"
		for _, key in (ON_TAB[name] or {}) :: { string } do
			shown = shown or sellable(key) or profile.passes[key] == true
		end
		if shown then
			table.insert(tabs, name)
		end
	end
	if not table.find(tabs, tab) then
		tab = tabs[1]
	end
	local frame = openModal("shop", "SHOP", 860, 448)
	balance(frame, 262, "🪙", profile.coins, 134)
	for index, pair in { { "🎯", "RoundPick" }, { "🌀", "TwistPick" }, { "🎉", "PartyBomb" }, { "👑", "Crown" } } do
		balance(frame, 404 + (index - 1) * 94, pair[1], tokens(pair[2]), 86)
	end
	for index, name in tabs do
		local size, position = Kit.grid(#tabs, #tabs, index, 820, 46, 8)
		button({ BackgroundColor3 = if tab == name then COLORS.Yellow else COLORS.PanelLight, Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 64), Parent = frame }, name, 24, function()
			tab = name
			draw()
		end)
	end
	local first: TextButton? = nil
	if tab == "Cosmetics" then
		first = cosmetics(frame)
		local scroll = shopScroll
		if spot and scroll and wasCosmetic == cosmetic then
			scroll.CanvasPosition = spot
		end
	else
		local items = {}
		for _, key in ON_TAB[tab] do
			if sellable(key) or profile.passes[key] then
				table.insert(items, Monetization.get(key) :: Monetization.Item)
			end
		end
		for index, item in items do
			local size, position = Kit.grid(#items, math.max(3, #items), index, 820, 318, 10)
			first = itemCard(frame, item, size, UDim2.fromOffset(20 + position.X.Offset, 118)) or first
		end
	end
	Kit.focus(first)
end

---------------------------------------------------------------- PICKING

local function pickItems(kind: string): (string, { string }, string)
	if kind == "round" then
		return "RoundPick", { "RoundPick", "RoundPick5" }, "🎯"
	end
	return "TwistPick", { "TwistPick" }, "🌀"
end

local function choicesFor(kind: string): { Choice }?
	local now = picks
	if not now then
		return nil
	end
	return if kind == "round" then now.rounds else now.twists
end

-- Only offered when there is something to pick and a way to get a token.
local function canOffer(kind: string): boolean
	local choices = choicesFor(kind)
	local token, keys = pickItems(kind)
	if not choices or #choices == 0 then
		return false
	end
	local offered = tokens(token) > 0
	for _, key in keys do
		offered = offered or sellable(key)
	end
	return offered
end

local function drawPicker(kind: string)
	local choices, now = choicesFor(kind), picks
	if not choices or not now or not canOffer(kind) then
		StoreUI.close()
		return
	end
	local token, keys, icon = pickItems(kind)
	local have = tokens(token)
	local title = "PICK THE NEXT ROUND"
	if kind == "twist" then
		title = "PICK THE TWIST"
	elseif screenKind == "lobby" then
		title = "PICK THE FIRST ROUND"
	end
	local frame = openModal(kind, title, 760, if have > 0 then 306 else 386)
	balance(frame, 580, icon, have, 96)
	pickTimer = text({ Text = "", TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(250, 28), Position = UDim2.fromOffset(310, 18), Parent = frame }, 22, true)
	local hint = if have > 0 then "Tap one to use 1 token. First pick wins!" else "You need a token to pick."
	if kind == "twist" and now.next then
		hint = `For {now.next.name}. ` .. hint
	end
	text({ Text = hint, Size = UDim2.fromOffset(720, 24), Position = UDim2.fromOffset(20, 58), Parent = frame }, 21)
	local columns = if #choices == 4 then 2 else 3
	local first: TextButton? = nil
	for index, choice in choices do
		local size, position = Kit.grid(#choices, columns, index, 720, 200, 10)
		local tile = button({ BackgroundColor3 = Kit.Answers[(index - 1) % #Kit.Answers + 1], Size = size, Position = UDim2.fromOffset(20 + position.X.Offset, 90 + position.Y.Offset), Parent = frame }, `{choice.icon} {choice.name}`, 30, function()
			send(if kind == "round" then "pickRound" else "pickTwist", choice.id)
			StoreUI.close()
		end)
		if have < 1 then
			Kit.disable(tile)
		end
		first = first or tile
	end
	if have < 1 then
		local offers = {}
		for _, key in keys do
			if sellable(key) then
				table.insert(offers, Monetization.get(key) :: Monetization.Item)
			end
		end
		first = nil
		for index, item in offers do
			local size, position = Kit.grid(#offers, #offers, index, 720, 64, 10)
			local made = buyButton(frame, item, size, UDim2.fromOffset(20 + position.X.Offset, 304), 24, item.name)
			first = first or made
		end
	end
	Kit.focus(first)
end

local function drawPickBar()
	pickBar:ClearAllChildren()
	local inLobby = screenKind == "lobby"
	pickBar.Visible = picks ~= nil and (inLobby or screenKind == "scores")
	if not pickBar.Visible then
		return
	end
	if inLobby then
		pickBar.AnchorPoint, pickBar.Position, pickBar.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -110), UDim2.fromOffset(340, 54)
	else
		pickBar.AnchorPoint, pickBar.Position, pickBar.Size = Vector2.new(1, 0), UDim2.new(1, -4, 0, 66), UDim2.fromOffset(100, 216)
	end
	if canOffer("round") then
		button({ BackgroundColor3 = COLORS.Pink, Size = if inLobby then UDim2.fromScale(1, 1) else UDim2.fromOffset(100, 104), Parent = pickBar }, if inLobby then "🎯 Pick the First Round" else "🎯\nPick the Next Round", if inLobby then 25 else 21, function()
			drawPicker("round")
		end)
	end
	if canOffer("twist") then
		button({ BackgroundColor3 = COLORS.Orange, Size = UDim2.fromOffset(100, 92), Position = UDim2.fromOffset(0, 114), Parent = pickBar }, "🌀\nPick the Twist", 21, function()
			drawPicker("twist")
		end)
	end
end

---------------------------------------------------------------- STUDIO TEST WINDOW

-- Stands in for Roblox's purchase window. The server only ever sends this in Studio.
local function drawTest(key: string)
	local item = Monetization.get(key)
	if not item or not RunService:IsStudio() then
		return
	end
	local back = modalKind
	local frame = openModal("test", "TEST PURCHASE", 560, 250)
	text({ Text = `{item.icon} {item.name}`, Size = UDim2.fromOffset(520, 46), Position = UDim2.fromOffset(20, 62), Parent = frame }, 38, true)
	text({ Text = `{prices[key] or item.suggested} Robux. Studio only, nothing is charged.`, TextColor3 = COLORS.Cream, Size = UDim2.fromOffset(520, 28), Position = UDim2.fromOffset(20, 114), Parent = frame }, 22)
	local function answer(caption: string, x: number, color: Color3, action: string): TextButton
		return button({ BackgroundColor3 = color, Size = UDim2.fromOffset(255, 70), Position = UDim2.fromOffset(x, 160), Parent = frame }, caption, 32, function()
			send(action)
			StoreUI.close()
			if back == "shop" then
				drawShop()
			elseif back == "round" or back == "twist" then
				drawPicker(back)
			end
		end)
	end
	Kit.focus(answer("Test buy", 20, COLORS.Green, "fakeYes"))
	answer("Cancel", 285, COLORS.Orange, "fakeNo")
end

---------------------------------------------------------------- PUBLIC

draw = function()
	if modalKind == "shop" then
		drawShop()
	elseif modalKind == "round" or modalKind == "twist" then
		drawPicker(modalKind)
	end
end

function StoreUI.isOpen(): boolean
	return modal ~= nil
end

function StoreUI.open(which: string?)
	tab = which or tab
	loadPrices()
	drawShop()
end

local function drawCorner()
	corner:ClearAllChildren()
	local shows = screenKind == "scores" or screenKind == "reveal" or screenKind == "podium"
	corner.Visible = shows
	if not shows then
		return
	end
	if screenKind == "scores" then
		button({ BackgroundColor3 = COLORS.Blue, Size = UDim2.fromOffset(60, 50), Parent = corner }, "🛒", 28, function()
			StoreUI.open()
		end)
	end
	if tokens("PartyBomb") > 0 then
		button({ BackgroundColor3 = COLORS.Pink, Size = UDim2.fromOffset(60, 50), Position = UDim2.fromOffset(0, 58), Parent = corner }, "🎉", 28, function()
			send("use", "PartyBomb")
		end)
	end
end

function StoreUI.onProfile(data: any)
	local before = profile
	profile = data
	draw()
	drawPickBar()
	if tokens("PartyBomb") ~= (before.tokens.PartyBomb or 0) then
		drawCorner()
	end
end

-- The match says a pick window opened, changed or closed (nil).
function StoreUI.onPicks(now: Picks?)
	picks = now
	if modalKind == "round" or modalKind == "twist" then
		draw()
	end
	drawPickBar()
end

-- The lobby countdown works the same way for the first round.
local lastCountdown = ""
function StoreUI.onLobby(data: any)
	if data.inMatch or screenKind ~= "lobby" then
		lastCountdown = ""
		return
	end
	local slot = data.slot and data.slots[data.slot]
	local open = slot and slot.endsAt and not slot.pickedBy
	local key = if open then `{data.slot}|{slot.endsAt}` else ""
	if key ~= lastCountdown then
		lastCountdown = key
		StoreUI.onPicks(if open then { endsAt = slot.endsAt, rounds = data.rounds } else nil)
	end
end

function StoreUI.onState(state: any)
	screenKind = state.kind
	-- Never leave a shop window over a round.
	StoreUI.close()
	if state.kind ~= "scores" then
		picks = nil
		lastCountdown = ""
	end
	drawPickBar()
	drawCorner()
end

StoreUI.onTest = drawTest

-- "[Name] picked FLOOR FLIP!"
function StoreUI.announce(info: any)
	local vote = info.vote == true -- shown above the rule card, so it is slimmer
	local height = if vote then 88 else 150
	local banner = box({
		Name = "Announcement",
		BackgroundColor3 = COLORS.Pink,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = if vote then UDim2.new(0.5, 0, 0, 4) else UDim2.new(0.5, 0, 0.3, 0),
		Size = UDim2.fromOffset(640, height),
		ZIndex = 55,
		Parent = Kit.root(),
	}, 26, 6)
	new("UIGradient", { Color = ColorSequence.new(COLORS.White, Color3.fromRGB(200, 160, 255)), Rotation = 25, Parent = banner })
	text({ Text = if vote then "Everyone voted for" else `{info.name} picked`, Size = UDim2.fromOffset(440, height * 0.32), Position = UDim2.fromOffset(170, 8), Parent = banner }, 32, true)
	local big = text({ Text = `{info.icon} {info.label:upper()}!`, TextColor3 = COLORS.Yellow, Size = UDim2.fromOffset(450, height * 0.52), Position = UDim2.fromOffset(170, height * 0.4), Parent = banner }, 62, true)
	Scenery.portrait(banner, MatchUI.roundMesh(info.label) or "Swirl", { Size = UDim2.fromOffset(170, height + 40), Position = UDim2.fromOffset(0, -30), ZIndex = 3 })
	Kit.popIn(banner)
	Kit.popIn(big, 0.25)
	Fx.sound("Win")
	Fx.shake(0.6)
	Fx.confetti(50)
	task.delay(2.4, function()
		Kit.tween(banner, 0.35, { Position = UDim2.new(0.5, 0, -0.4, 0) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.4)
		banner:Destroy()
	end)
end

function StoreUI.init()
	layer = new("Frame", { Name = "Store", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = Kit.root() })
	corner = new("Frame", { Name = "StoreButtons", BackgroundTransparency = 1, Size = UDim2.fromOffset(60, 108), Position = UDim2.fromOffset(6, 46), Visible = false, Parent = layer })
	pickBar = new("Frame", { Name = "PickBar", BackgroundTransparency = 1, Visible = false, Parent = layer })
	loadPrices()
	task.spawn(function()
		while true do
			local label, now = pickTimer, picks
			if label and now then
				local left = math.max(0, now.endsAt - workspace:GetServerTimeNow())
				label.Text = `Closes in {math.ceil(left)}`
				if left <= 0 then
					StoreUI.onPicks(nil)
				end
			end
			task.wait(0.2)
		end
	end)
end

return StoreUI
