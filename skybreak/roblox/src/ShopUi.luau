--!nocheck
-- The shop pages and the small shop buttons beside the course. Every button only asks: the server decides.
local Market = game:GetService("MarketplaceService")
local Shop, FxC = require(script.Parent.ShopConfig), require(script.Parent.EffectsConfig)
local ShopUi = {tab = "boosts", pick = "neon", price = {}, note = ""}
local Items, Season = require(script.Parent.TagShopConfig), require(script.Parent.SeasonConfig)
local RGB = Color3.fromRGB
local GOLD, GREEN, DIM, INK, SOFT = RGB(255, 207, 64), RGB(77, 255, 154), RGB(150, 160, 185), RGB(12, 14, 28), RGB(190, 200, 220)
ShopUi.GOLD = GOLD
local MID = Enum.TextXAlignment.Center
local PRODUCT, PASS, EFFECT = {}, {}, {}
for _, p in Shop.PRODUCTS do PRODUCT[p.key] = p end
for _, p in Shop.PASSES do PASS[p.key] = p end
for _, e in FxC.EFFECTS do EFFECT[e.key] = e end
ShopUi.PRODUCT, ShopUi.PASS, ShopUi.EFFECT, ShopUi.ITEM = PRODUCT, PASS, EFFECT, Items.BY

function ShopUi.time(s) s = math.ceil(s) return string.format("%d:%02d", s // 60, s % 60) end
-- the prices Roblox will really ask, once per visit
function ShopUi.fetch(done)
	local function ask(item, kind)
		if item.id == 0 then return end
		task.spawn(function()
			for i = 1, 3 do
				local ok, info = pcall(function() return Market:GetProductInfoAsync(item.id, kind) end)
				if ok and info and info.PriceInRobux then
					ShopUi.price[item] = info.PriceInRobux
					done()
					return
				end
				task.wait(i * 3)
			end
		end)
	end
	for _, p in Shop.PRODUCTS do ask(p, Enum.InfoType.Product) end
	for _, p in Shop.PASSES do ask(p, Enum.InfoType.GamePass) end
	for _, e in FxC.EFFECTS do ask(e, Enum.InfoType.Product) end
	for _, e in Items.ITEMS do if e.id then ask(e, Enum.InfoType.Product) end end
	for _, e in Season.SEASONS do ask(e.pass, Enum.InfoType.Product) end
end
function ShopUi.cost(item) return (ShopUi.price[item] or item.robux or FxC.RARITY[item.rarity].robux) .. " Robux" end

function ShopUi.owns(v, key) return if key == "royal" then v.pass.vip == true else table.find(v.fx, key) ~= nil end
-- what is wrong with the save, in plain words
function ShopUi.trouble(v)
	return if v.why == "studio" then "TEST MODE: everything works, but nothing is saved. To save in Studio, publish the game and switch on Game Settings, Security, Enable Studio Access to API Services."
		elseif v.why == "loading" then "Your save is still loading. The shop opens by itself in a moment. What you do until then does not count."
		else "Your save is open on another server. Leave and join again to go on."
end
local function hex(c) return "#" .. c:ToHex() end

-- k: the menu's own building blocks (Ui). page: where it goes. v: what the server says you have
function ShopUi.draw(k, page, v, wide)
	local s, mk, text, button, row = k.s, k.mk, k.text, k.button, k.row
	local top = row(1, 42, 8)
	text({LayoutOrder = 1, Size = UDim2.new(.5, 0, 1, 0), TextSize = 32 * s, Text = "SHOP", Parent = top})
	text({Name = "Coins", LayoutOrder = 2, Size = UDim2.new(.48, 0, 1, 0), TextSize = 20 * s, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Text = "💰 " .. v.coins, Parent = top})
	local tabs = row(2, 36, 6)
	for i, q in {{"boosts", "BOOSTS"}, {"forever", "FOREVER"}, {"effects", "EFFECTS"}, {"tag", "TAG"}} do
		button(tabs, "tab", q[1], q[2], nil, {w = UDim2.new(1 / 4, -6 * s, 1, 0), on = ShopUi.tab == q[1], order = i, size = 13})
	end
	if v.why then k.label(3, ShopUi.trouble(v), 12, RGB(255, 170, 120), 48).Name = "Trouble" end
	if ShopUi.note ~= "" then k.label(4, ShopUi.note, 14, GREEN, 22) end

	if ShopUi.tab == "tag" then k.tag(k, page, v)
	elseif ShopUi.tab ~= "effects" then
		local list, n = if ShopUi.tab == "boosts" then Shop.PRODUCTS else Shop.PASSES, if wide then (if ShopUi.tab == "boosts" then 4 else 3) else 2
		local grid = row(5, 0, 6, UDim2.new(1 / n, -7 * s, 0, 172 * s))
		for i, p in list do
			if p.place then continue end             -- sold where it is used
			local c = mk("Frame", {Name = "Card", LayoutOrder = i, BackgroundColor3 = INK, BackgroundTransparency = .2, BorderSizePixel = 0, Parent = grid}, {mk("UICorner", {CornerRadius = UDim.new(0, 8 * s)})})
			text({Size = UDim2.new(1, 0, 0, 46 * s), Position = UDim2.fromOffset(0, 4 * s), TextSize = 36 * s, Text = p.icon, TextXAlignment = MID, Parent = c})
			text({Size = UDim2.new(1, -8 * s, 0, 18 * s), Position = UDim2.fromOffset(4 * s, 50 * s), TextSize = 14 * s, Text = p.name, TextXAlignment = MID, Parent = c})
			local desc, act, val, label, off, on = p.desc, "robux", nil, nil, false, false
			if ShopUi.tab == "boosts" then
				val = "product:" .. p.key
				local left = v.boosts[p.key]
				local n2 = if p.key == "shield" then v.shields elseif p.key == "flag" then v.flags elseif p.key == "skip" then v.skips else 0
				if (p.key == "speed" or p.key == "coins") and v.pass[p.key] then label, off = "YOU HAVE IT FOREVER", true
				elseif n2 > 0 and p.key ~= "shield" then act, val, label, on = "use", p.key, "USE  (" .. n2 .. " left)", true
				elseif left and left > 0 then desc = ShopUi.time(left) .. " left. Buying again adds more."
				elseif n2 > 0 then desc = n2 .. " left. Buying again adds 3 more." end
			else
				val = "pass:" .. p.key
				if v.pass[p.key] then
					if p.key == "speed" then act, val, label, on = "speed", "switch", if v.speedOn then "ON" else "OFF", v.speedOn else label, off = "OWNED", true end
				end
			end
			if not label then label = if p.id == 0 then "COMING SOON" else ShopUi.cost(p) off = p.id == 0 or not v.safe end
			text({Size = UDim2.new(1, -12 * s, 0, 58 * s), Position = UDim2.fromOffset(6 * s, 69 * s), TextSize = 11.5 * s, Text = desc, TextColor3 = SOFT, TextWrapped = true, TextXAlignment = MID, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.GothamMedium, Parent = c})
			local b = button(c, act, val, label, nil, {w = UDim2.new(1, -16 * s, 0, 34 * s), size = 13, off = off, on = on or not off, color = if on then RGB(30, 140, 165) else RGB(24, 150, 84)})
			b.Position = UDim2.new(0, 8 * s, 1, -42 * s)
		end
	else
		local e = EFFECT[ShopUi.pick]
		local R, own, on = FxC.RARITY[e.rarity], ShopUi.owns(v, e.key), v.fxOn == e.key
		k.label(5, string.format('<font color="%s">%s</font>  %s', hex(R.color), R.name, e.name), 20)
		k.label(6, e.desc, 13, SOFT, 34).Font = Enum.Font.GothamMedium
		local buy = row(7, 40, 6)
		if own then
			button(buy, "equip", if on then "" else e.key, if on then "UNEQUIP" else "EQUIP", nil, {w = UDim2.new(.62, -3 * s, 1, 0), order = 1, on = true, color = if on then RGB(120, 60, 90) else RGB(30, 140, 165), size = 14})
		elseif e.rarity == "vip" then
			local p = PASS.vip
			button(buy, "robux", "pass:vip", if p.id == 0 then "COMES WITH VIP" else "GET VIP", if p.id == 0 then "coming soon" else ShopUi.cost(p), {w = UDim2.new(.62, -3 * s, 1, 0), order = 1, on = p.id ~= 0, off = p.id == 0 or not v.safe, color = GOLD:Lerp(INK, .45), size = 14})
		elseif e.rarity == "season" then
			button(buy, "season", nil, "SEE THE SEASON", "a reward of the season track", {w = UDim2.new(.62, -3 * s, 1, 0), order = 1, color = RGB(255, 77, 154), size = 13})
		else
			local short, two = R.coins - v.coins, e.id ~= 0
			button(buy, "coins", e.key, "BUY WITH COINS", if short > 0 then "you need " .. short .. " more" else R.coins .. " coins",
				{w = UDim2.new(if two then .36 else .62, -3 * s, 1, 0), order = 1, on = short <= 0, off = short > 0 or not v.safe, color = GOLD:Lerp(INK, .45), size = 13, tone = if short > 0 then hex(RGB(255, 150, 120)) else nil})
			if two then button(buy, "robux", "fx:" .. e.key, "BUY WITH ROBUX", ShopUi.cost(e), {w = UDim2.new(.36, -3 * s, 1, 0), order = 2, on = true, off = not v.safe, color = RGB(24, 150, 84), size = 13}) end
		end
		button(buy, "try", e.key, "TRY IT", "free, " .. FxC.TRY_SECONDS .. " seconds", {w = UDim2.new(if own or e.id == 0 or e.rarity == "vip" or e.rarity == "season" then .36 else .26, -3 * s, 1, 0), order = 3, size = 13})
		local grid = row(8, 0, 6, UDim2.new(1 / (if wide then 3 else 2), -7 * s, 0, 46 * s))
		for i, q in FxC.EFFECTS do
			local r = FxC.RARITY[q.rarity]
			local has = ShopUi.owns(v, q.key)
			if q.rarity == "season" and not has and not (v.season and v.season.on) then continue end
			local b = button(grid, "pick", q.key, q.name, if v.fxOn == q.key then "equipped" elseif has then "owned" elseif q.rarity == "vip" then "with VIP" elseif q.rarity == "season" then "season reward" else r.coins .. " coins", {order = i, size = 13, color = r.color, tone = hex(r.color)})
			if q.key == e.key then b.BackgroundColor3, b.BackgroundTransparency = r.color:Lerp(INK, .55), .05 end
		end
	end
	k.foot({{"back", nil, "BACK", {w = 130, color = RGB(255, 77, 154)}}})
end

-- ------------------------------------------------------------------ beside the course
local H = {}
local CHIPS = {{"speed", "⚡"}, {"jump", "🦘"}, {"air", "☁️"}, {"coins", "💰"}, {"shield", "🛡️"}, {"try", "✨"}}
function ShopUi.build(k, root, press)
	local mk, text = k.mk, k.text
	H.chips = mk("Frame", {Name = "Boosts", Position = UDim2.fromOffset(16, 78), Size = UDim2.fromOffset(176, 72), BackgroundTransparency = 1, Parent = root},
		{mk("UIGridLayout", {CellSize = UDim2.fromOffset(84, 21), CellPadding = UDim2.fromOffset(5, 4), SortOrder = Enum.SortOrder.LayoutOrder})})
	for i, q in CHIPS do
		H[q[1]] = text({Name = q[1], LayoutOrder = i, TextSize = 13, TextXAlignment = MID, BackgroundColor3 = INK, BackgroundTransparency = .35, Visible = false, Parent = H.chips})
		mk("UICorner", {CornerRadius = UDim.new(0, 6), Parent = H[q[1]]})
	end
	-- left edge, half way up: clear of the stick below and of every button on the right
	H.side = mk("Frame", {Name = "Side", Position = UDim2.fromOffset(12, 156), Size = UDim2.fromOffset(58, 236), BackgroundTransparency = 1, Parent = root},
		{mk("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})})
	for i, q in {{"skip", "⏭️", RGB(89, 242, 255)}, {"boost", "⚡", GOLD}, {"flag", "🚩", GREEN}, {"shop", "🛒", RGB(255, 77, 154)}} do
		local b = mk("TextButton", {Name = "side_" .. q[1], LayoutOrder = i, Size = UDim2.fromOffset(54, 46), BackgroundColor3 = INK, BackgroundTransparency = .35, BorderSizePixel = 0, AutoButtonColor = true, Selectable = false,
			RichText = true, Font = Enum.Font.GothamBold, TextSize = 19, TextColor3 = Color3.new(1, 1, 1), Text = q[2], Parent = H.side})
		mk("UICorner", {CornerRadius = UDim.new(0, 10), Parent = b})
		H["line_" .. q[1]] = mk("UIStroke", {Color = q[3], Thickness = 1.5, Transparency = .4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b})
		H["b_" .. q[1]] = b
		b.Activated:Connect(function() press("side", q[1]) end)
	end
	H.home = mk("TextButton", {Name = "side_lobby", Position = UDim2.fromOffset(74, 156), Size = UDim2.fromOffset(54, 46), BackgroundColor3 = INK, BackgroundTransparency = .35, BorderSizePixel = 0, Selectable = false,
		RichText = true, Font = Enum.Font.GothamBold, TextSize = 19, TextColor3 = Color3.new(1, 1, 1), Text = '🏠\n<font size="9">LOBBY</font>', Parent = root}, {mk("UICorner", {CornerRadius = UDim.new(0, 10)}), mk("UIStroke", {Color = RGB(255, 77, 154), Thickness = 1.5, Transparency = .4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})})
	H.home.Activated:Connect(function() press("side", "lobby") end)
	H.wait = mk("TextButton", {Name = "Hold", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = .45, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 20,
		TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false, ZIndex = 5, Parent = root})
	H.wait.Activated:Connect(function() press("unhold") end)
end
local function set(o, p, x) if o[p] ~= x then o[p] = x end end
-- g: the game. device: keys, touch or pad
function ShopUi.hud(g, device)
	local v, n = g.shop, g.lv.n
	local function chip(key, on, t)
		set(H[key], "Visible", on)
		if on then
			for _, q in CHIPS do if q[1] == key then set(H[key], "Text", q[2] .. " " .. t) end end
		end
	end
	for _, k in {"speed", "jump", "air", "coins"} do
		local left, always = v.boosts[k], k == "speed" and v.pass.speed and v.speedOn or k == "coins" and v.pass.coins
		chip(k, left > 0 or always == true, if always then "ON" else ShopUi.time(left))
	end
	chip("shield", v.shields > 0, "x" .. v.shields)
	chip("try", g.try ~= nil, if g.try then ShopUi.time(g.try.left) else "")
	local function side(key, on, t, hint)
		local b = H["b_" .. key]
		set(b, "Visible", on)
		if on then set(b, "Text", t .. string.format('\n<font size="9">%s</font>', hint)) end
	end
	local pad, keys = device == "pad", device == "keys"
	local free = v.skips > 0
	side("skip", n < 100 and not pad and (free or PRODUCT.skip.id ~= 0), "⏭️", if free then "FREE SKIP" else "SKIP" .. (if keys then " [N]" else ""))
	side("boost", not pad and PRODUCT.speed.id ~= 0 and not v.pass.speed, "⚡", "BOOST" .. (if keys then " [B]" else ""))
	side("flag", v.flags > 0 and not pad, "🚩", "PLACE" .. (if keys then " [V]" else ""))
	side("shop", true, "🛒", if pad then "PRESS L3" elseif keys then "SHOP [M]" else "SHOP")
	-- stuck at one checkpoint: a soft, slow glow and nothing more
	local glow = g.fails >= Shop.GLOW_AFTER
	local a = if glow then .5 + .5 * math.sin(g.t * 2.2) else 0
	H.line_skip.Thickness, H.line_skip.Transparency = 1.5 + 2.5 * a, .4 * (1 - a)
	H.b_skip.BackgroundColor3 = INK:Lerp(RGB(30, 110, 130), a * .8)
	set(H.wait, "Visible", g.hold ~= nil)
	if g.hold then set(H.wait, "Text", "PAUSED FOR THE PURCHASE WINDOW\n" .. (if device == "touch" then "Tap" elseif pad then "Press B" else "Click or press P") .. " to keep running") end
end
ShopUi.H = H
return ShopUi
