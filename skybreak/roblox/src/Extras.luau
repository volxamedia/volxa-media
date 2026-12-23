--!nocheck
-- The newer screens: the TAG tab of the shop, the season and its pass, playing a bot, and the stat reset question.
-- Like the rest of the menus they only ask; the server decides.
local P = script.Parent
local Shop, FxC, Items, Season, T, C = require(P.ShopConfig), require(P.EffectsConfig), require(P.TagShopConfig), require(P.SeasonConfig), require(P.TagConfig), require(P.LevelConfig)
local ShopUi, Flair = require(P.ShopUi), require(P.Flair)
local RGB, V2 = Color3.fromRGB, Vector2.new
local INK, CY, PK, GO, GR, DIM, SOFT, WHITE, WARN = RGB(12, 14, 28), RGB(89, 242, 255), RGB(255, 77, 154), RGB(255, 207, 64), RGB(77, 255, 154), RGB(150, 160, 185), RGB(190, 200, 220), Color3.new(1, 1, 1), RGB(255, 170, 120)
local MID, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local E = {kind = "effect", pick = "freeze", reward = "p1", x = nil}
local LOOK = {}                                  -- the glowing parts of the open screen
local function hex(c) return "#" .. c:ToHex() end
local function center(l) l.TextXAlignment = MID return l end
E.SEASON = Season.SEASONS[Season.ID]
E.LIMITED = "Season " .. Season.ID .. " is limited time. End date will be announced."

-- a reward as {kind, key, name, desc, icon}
function E.what(r)
	if r.item then local i = Items.BY[r.item] return {kind = i.kind, key = i.key, name = i.name, desc = i.desc, icon = Items.KIND[i.kind].icon, of = Items.KIND[i.kind].name} end
	if r.fx then local e = ShopUi.EFFECT[r.fx] return {kind = "fx", key = r.fx, name = e.name, desc = e.desc, icon = "✨", of = "TRAILS"} end
	return {kind = "coins", key = "coins", name = r.name, desc = r.coins .. " coins", icon = "💰", of = "COINS"}
end
function E.name(key)                             -- "tag:x", "fx:x", "season:1" or a trail
	local kind, k = key:match("^(%a+):(.+)$")
	if kind == "tag" then return Items.BY[k].name elseif kind == "season" then return Season.SEASONS[tonumber(k)].pass.name end
	return ShopUi.EFFECT[k or key].name
end
function E.rewards(key)                           -- "p12" or "f10" -> the list
	local row, n = key:match("^([pf])(%d+)$")
	n = tonumber(n)
	return if row == "p" then {E.SEASON.PASS[n]} else E.SEASON.FREE[n] or {}, n, row
end
-- what the live preview beside the page shows: {kind, key} or nil
function E.show(screen)
	if screen == "shop" then
		if ShopUi.tab == "effects" then return "fx", ShopUi.pick elseif ShopUi.tab == "tag" then return E.kind, E.pick end
	elseif screen == "season" or screen == "pass" then
		local list = E.rewards(E.reward)
		local q = E.what(list[#list])            -- a tier with two rewards shows the moving one
		return q.kind, q.key
	end
	return nil
end
function E.split(screen) return E.show(screen) ~= nil end

-- ------------------------------------------------------------------ season words
function E.running(v) return v.season ~= nil and v.season.on == true end
function E.when(v, now)                          -- the real end, or that there is none yet
	local s = v.season
	if not s.on then return "THE SEASON IS OVER" end
	return if s.ends then "ENDS " .. Season.date(s.ends):upper() .. "   " .. Season.left(s.ends, now) else "LIMITED TIME"
end
local function limited(k, parent, o)             -- the glowing tag
	local t = k.text({Name = "Limited", TextSize = (o.size or 13) * k.s, TextXAlignment = MID, Text = "LIMITED TIME", BackgroundColor3 = RGB(150, 30, 90), BackgroundTransparency = .1, TextColor3 = RGB(255, 236, 170), Parent = parent})
	for p, x in o do if p ~= "size" then t[p] = x end end
	k.mk("UICorner", {CornerRadius = UDim.new(0, 6 * k.s), Parent = t})
	table.insert(LOOK, {t, k.mk("UIStroke", {Color = PK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = t})})
	return t
end
function E.glow(o, stroke, t)                    -- a slow, soft pulse
	local a = .5 + .5 * math.sin(t * 2.6)
	stroke.Color, stroke.Thickness, stroke.Transparency = PK:Lerp(GO, a), 1.5 + 2 * a, .5 - .5 * a
	if o then o.TextColor3 = RGB(255, 236, 170):Lerp(WHITE, a) end
end
function E.reset() table.clear(LOOK) E.track, E.clockT = nil, nil end
function E.tick(g)
	for _, q in LOOK do E.glow(q[1], q[2], g.t) end
	if E.track then E.x = E.track.CanvasPosition.X end
	if E.clockT and g.shop.season.ends then
		local s = E.when(g.shop, workspace:GetServerTimeNow())
		if E.clockT.Text ~= s then E.clockT.Text = s end
	end
end
function E.free(v)                                -- rewards that can be claimed right now
	local s, n = v.season, 0
	for i = 1, math.min(Season.TIERS, s.stars // Season.STARS) do
		if E.SEASON.FREE[i] and not s.got["f" .. i] then n += 1 end
		if s.pass and not s.got["p" .. i] then n += 1 end
	end
	return n
end

-- ------------------------------------------------------------------ the TAG tab
local function buyRow(k, v, item, key, own, order)      -- the two ways to pay for a tag cosmetic
	local s, R = k.s, FxC.RARITY[item.rarity]
	local f = k.row(order, 40, 6)
	if own then
		local on = v.on[item.kind] == item.key
		k.button(f, "wear", item.kind .. ":" .. (if on then "" else item.key), if on then "UNEQUIP" else "EQUIP", nil, {w = UDim2.new(.62, -3 * s, 1, 0), order = 1, on = true, color = if on then RGB(120, 60, 90) else RGB(30, 140, 165), size = 14})
		if item.kind == "emote" then k.button(f, "emote", item.key, "DO IT", "in the lobby", {w = UDim2.new(.36, -3 * s, 1, 0), order = 2, size = 13}) end
		return
	end
	if item.season then k.button(f, "season", nil, "SEE THE SEASON", "a reward of the season track", {w = UDim2.new(.8, 0, 1, 0), order = 1, color = PK, size = 13}) return end
	local short, two = R.coins - v.coins, item.id ~= 0
	k.button(f, "coins", "tag:" .. key, "BUY WITH COINS", if short > 0 then "you need " .. short .. " more" else R.coins .. " coins",
		{w = UDim2.new(if two then .49 else .8, -3 * s, 1, 0), order = 1, on = short <= 0, off = short > 0 or not v.safe, color = GO:Lerp(INK, .45), size = 13, tone = if short > 0 then hex(RGB(255, 150, 120)) else nil})
	if two then k.button(f, "robux", "tag:" .. key, "BUY WITH ROBUX", ShopUi.cost(item), {w = UDim2.new(.49, -3 * s, 1, 0), order = 2, on = true, off = not v.safe, color = RGB(24, 150, 84), size = 13}) end
end
function E.tab(k, page, v)
	local s = k.s
	local map = ShopUi.PRODUCT.map
	local top = k.row(5, 44, 6)
	k.text({LayoutOrder = 1, Size = UDim2.new(.6, -6 * s, 1, 0), TextSize = 14 * s, TextWrapped = true, Text = string.format('%s Pick the Map\n<font size="%d" color="%s">%s</font>', map.icon, math.floor(11 * s), hex(SOFT),
		if v.picks > 0 then v.picks .. " saved: use it at the next map vote" else "Choose the next map in your tag lobby. One per match"), Parent = top})
	k.button(top, "robux", "product:map", if map.id == 0 then "COMING SOON" else ShopUi.cost(map), nil, {w = UDim2.new(.4, 0, 1, 0), order = 2, off = map.id == 0 or not v.safe, on = map.id ~= 0, color = RGB(24, 150, 84), size = 13})
	local kinds = k.row(6, 0, 6, UDim2.new(1 / 3, -7 * s, 0, 28 * s))
	for i, q in Items.KINDS do k.button(kinds, "tagkind", q.key, q.icon .. " " .. q.name, nil, {order = i, size = 10.5, on = E.kind == q.key, color = if q.season then RGB(150, 60, 190) else RGB(30, 140, 165)}).TextWrapped = true end
	local item, kind = Items.BY[E.pick], Items.KIND[E.kind]
	local R = FxC.RARITY[item.rarity or "season"]
	k.label(7, string.format('<font color="%s">%s</font>  %s', hex(R.color), R.name, item.name), 20)
	k.label(8, item.desc .. "  " .. kind.text .. ".", 12, SOFT, 32).Font = Enum.Font.GothamMedium
	buyRow(k, v, item, item.key, v.own[item.key] == true, 9)
	local grid = k.row(10, 0, 6, UDim2.new(1 / 2, -7 * s, 0, 44 * s))
	for i, q in Items.ITEMS do
		if q.kind ~= E.kind then continue end
		local r = FxC.RARITY[q.rarity or "season"]
		local b = k.button(grid, "tagpick", q.key, q.name, if v.on[q.kind] == q.key then "equipped" elseif v.own[q.key] then "owned" elseif q.season then "season reward" else r.coins .. " coins", {order = i, size = 13, color = r.color, tone = hex(r.color)})
		if q.key == item.key then b.BackgroundColor3, b.BackgroundTransparency = r.color:Lerp(INK, .55), .05 end
	end
end
function E.choose(kind)                           -- opens a kind on what is worn, or on its first item
	E.kind = kind
	for _, q in Items.ITEMS do if q.kind == kind then E.pick = q.key return end end
end

-- ------------------------------------------------------------------ full screens
local S = {}
E.screens = S
local function card(k, page, order, w)           -- a name card or title cannot be seen on the runner: shown large on the page
	if w.kind ~= "card" and w.kind ~= "title" then return end
	local f = k.row(order, 40, 0)
	f.BackgroundColor3, f.BackgroundTransparency = INK, .1
	if w.kind == "card" then Flair.card(f, w.key) end
	center(k.text({Size = UDim2.fromScale(1, 1), TextSize = 16 * k.s, Text = "YOUR NAME" .. (if w.kind == "title" then string.format('\n<font size="%d" color="%s">%s</font>', math.floor(12 * k.s), hex(GO), w.name) else ""), TextStrokeTransparency = .5, Parent = f}))
end
function S.season(k, page, st)
	local g, s = st.g, k.s
	local v, z = g.shop, g.shop.season
	local tier, on = math.min(Season.TIERS, z.stars // Season.STARS), z.on
	local top = k.row(1, 40, 8)
	k.text({LayoutOrder = 1, Size = UDim2.new(.62, 0, 1, 0), TextSize = 21 * s, Text = "SEASON " .. Season.ID .. "  " .. E.SEASON.name, TextScaled = false, TextWrapped = true, Parent = top})
	if on then limited(k, top, {LayoutOrder = 2, Size = UDim2.new(.36, -8 * s, 0, 26 * s)}) end
	if z.ends or not on then E.clockT = k.label(2, E.when(v, workspace:GetServerTimeNow()), 14, if on then GO else WARN, 20) end
	k.label(3, string.format('TIER %d of %d     <font color="%s">⭐ %s</font>', tier, Season.TIERS, hex(GO), if tier >= Season.TIERS then z.stars .. " stars" else z.stars % Season.STARS .. " / " .. Season.STARS .. " to tier " .. tier + 1), 15, WHITE, 20)
	local bar = k.row(4, 9, 0)
	bar.BackgroundColor3, bar.BackgroundTransparency = RGB(40, 46, 70), .2
	k.mk("Frame", {Size = UDim2.fromScale(if tier >= Season.TIERS then 1 else math.max(.005, z.stars % Season.STARS / Season.STARS), 1), BackgroundColor3 = GO, BorderSizePixel = 0, Parent = bar})
	if ShopUi.note ~= "" then k.label(5, ShopUi.note, 14, GR, 22) end
	-- the track: tiers from left to right, free rewards above, pass rewards below
	local W, H1, H2 = 96 * s, 58 * s, 66 * s
	local track = k.mk("ScrollingFrame", {Name = "Track", LayoutOrder = 6, Size = UDim2.new(1, 0, 0, H1 + H2 + 40 * s), CanvasSize = UDim2.fromOffset(W * Season.TIERS + 60 * s, 0), ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = math.floor(6 * s),
		BackgroundColor3 = INK, BackgroundTransparency = .5, BorderSizePixel = 0, Selectable = false, Parent = page})
	E.track = track
	for i, q in {{"FREE", CY, H1, 22 * s}, {"PASS", GO, H2, 26 * s + H1}} do
		k.text({Position = UDim2.fromOffset(6 * s, q[4]), Size = UDim2.fromOffset(50 * s, q[3]), TextSize = 13 * s, TextColor3 = q[2], Text = q[1] .. (if i == 2 and not z.pass then "\n🔒" else ""), Parent = track})
	end
	for i = 1, Season.TIERS do
		local x = 60 * s + (i - 1) * W
		center(k.text({Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(W - 4 * s, 20 * s), TextSize = 13 * s, TextColor3 = if i <= tier then GO else DIM, Text = tostring(i), Parent = track}))
		for _, q in {{"f", H1, 22 * s}, {"p", H2, 26 * s + H1}} do
			local key = q[1] .. i
			local list = E.rewards(key)
			if not list[1] then
				center(k.text({Position = UDim2.fromOffset(x, q[3]), Size = UDim2.fromOffset(W - 4 * s, q[2]), TextSize = 16 * s, TextColor3 = DIM, TextTransparency = .5, Text = "·", Parent = track}))
				continue
			end
			local w = E.what(list[1])
			local got, may = z.got[key], i <= tier and (q[1] == "f" or z.pass)
			local mark = if got then "✔" elseif may then "CLAIM" elseif q[1] == "p" and not z.pass then "🔒" else "tier " .. i
			local b = k.button(track, "reward", key, string.format('<font size="%d">%s</font> %s', math.floor(15 * s), w.icon, w.name .. (if list[2] then " + " .. E.what(list[2]).name else "")), mark,
				{w = UDim2.fromOffset(W - 4 * s, q[2]), size = 10.5, color = if got then GR elseif may then GO elseif q[1] == "p" then PK else CY, tone = hex(if got then GR elseif may then GO else DIM)})
			b.Position, b.TextWrapped = UDim2.fromOffset(x, q[3]), true
			if key == E.reward then b.BackgroundColor3, b.BackgroundTransparency = RGB(80, 40, 110), 0 elseif may and not got then b.BackgroundColor3 = RGB(90, 70, 20) end
		end
	end
	local x = E.x or math.max(0, (tier - 1) * W)
	task.defer(function() if track.Parent then track.CanvasPosition = V2(x, 0) end end)
	-- the chosen reward, live beside the page
	local list, n, row = E.rewards(E.reward)
	for i, r in list do
		local w = E.what(r)
		k.label(6 + i, string.format('%s %s   <font size="%d" color="%s">%s, tier %d%s</font>', w.icon, w.name, math.floor(11 * s), hex(SOFT), w.of, n, if row == "f" then ", free" else ", pass"), 17, WHITE, 24)
		k.label(6 + i, w.desc, 12, SOFT, 18).Font = Enum.Font.GothamMedium
		card(k, page, 9, w)
	end
	local f = k.row(10, 42, 6)
	local got, may = z.got[E.reward], n <= tier and (row == "f" or z.pass)
	k.button(f, "claim", E.reward, if got then "CLAIMED" elseif may then "CLAIM" elseif row == "p" and not z.pass then "NEEDS THE PASS" else "REACH TIER " .. n, nil, {w = UDim2.new(.36, -4 * s, 1, 0), order = 1, off = got == true or not may, on = may and not got, color = RGB(24, 150, 84), size = 13})
	local count = E.free(v)
	k.button(f, "claim", "all", "CLAIM ALL", count .. " ready", {w = UDim2.new(.26, -4 * s, 1, 0), order = 2, off = count == 0, size = 13})
	if z.pass then center(k.text({LayoutOrder = 3, Size = UDim2.new(.36, 0, 1, 0), TextSize = 14 * s, TextColor3 = GO, Text = "✔ PASS ACTIVE", Parent = f}))
	elseif on then k.button(f, "pass", nil, "GET THE PASS", ShopUi.cost(E.SEASON.pass), {w = UDim2.new(.36, 0, 1, 0), order = 3, on = true, color = RGB(150, 30, 90), size = 13}) end
	-- quests
	if on then
		local now = os.time()
		for i, q in {{"daily", "day", "DAILY QUESTS", Season.DAILY, 86400 - now % 86400}, {"weekly", "week", "WEEKLY QUESTS", Season.WEEKLY, 7 * 86400 - (now + 3 * 86400) % (7 * 86400)}} do
			k.label(10 + i * 10, string.format('%s   <font size="%d" color="%s">%d stars each, new ones in %s</font>', q[3], math.floor(11 * s), hex(SOFT), q[4], Season.left(now + q[5], now)), 15, CY, 26)
			for j, t in Season.quests(q[1], z[q[2]].n) do
				local did = math.min(t.n, z[q[2]].did[t.key] or 0)
				local r = k.row(10 + i * 10 + j, 26, 0)
				r.Name, r.BackgroundColor3, r.BackgroundTransparency = "Quest", INK, .4
				k.mk("Frame", {LayoutOrder = 0, Size = UDim2.new(0, 4 * s, 1, 0), BackgroundColor3 = if did >= t.n then GR else RGB(60, 66, 96), BorderSizePixel = 0, Parent = r})
				k.text({LayoutOrder = 1, Size = UDim2.new(.76, 0, 1, 0), TextSize = 12.5 * s, Text = "  " .. t.text, TextColor3 = if did >= t.n then GR else WHITE, TextWrapped = true, Parent = r})
				k.text({LayoutOrder = 2, Size = UDim2.new(.2, 0, 1, 0), TextSize = 13 * s, TextXAlignment = RIGHT, TextColor3 = if did >= t.n then GR else SOFT, Text = if did >= t.n then "DONE" else did .. " / " .. t.n, Parent = r})
			end
		end
		k.label(40, string.format("Finishing a tag match against real players: %d stars. Winning it: %d more. Every quest can be done for free.", Season.MATCH, Season.WIN), 11, DIM, 32)
	else k.label(20, "Everything you earned is in your locker: SHOP, then TAG. You keep all of it.", 13, SOFT, 34) end
	k.foot({{"back", nil, "BACK", {w = 130, color = PK}}})
end
-- before buying: the price, every reward, and that there is no end date yet
function S.pass(k, page, st)
	local g, s = st.g, k.s
	local v, z, p = g.shop, g.shop.season, E.SEASON.pass
	local top = k.row(1, 40, 8)
	k.text({LayoutOrder = 1, Size = UDim2.new(.62, 0, 1, 0), TextSize = 26 * s, Text = "SEASON " .. Season.ID .. " PASS", Parent = top})
	if z.on then limited(k, top, {LayoutOrder = 2, Size = UDim2.new(.36, -8 * s, 0, 26 * s)}) end
	k.label(2, if not z.on then "This season is over. The pass is no longer sold." elseif z.ends then "Season " .. Season.ID .. " ends on " .. Season.date(z.ends) .. "." else E.LIMITED, 14, GO, 22).Name = "Notice"
	E.clockT = if z.on and z.ends then k.label(3, E.when(v, workspace:GetServerTimeNow()), 13, GO, 18) else nil
	k.label(4, "Unlocks every pass reward below, one for each tier, also for the tiers you have already reached. It counts for this season, and what you unlock is yours to keep. Only looks: no stats and no luck.", 12, SOFT, 48).Font = Enum.Font.GothamMedium
	if ShopUi.note ~= "" then k.label(5, ShopUi.note, 14, GR, 22) end
	local off = p.id == 0 or not v.safe or not z.on or z.pass
	k.button(k.row(6, 46, 0), "robux", "season:" .. Season.ID, if z.pass then "YOU HAVE THE PASS" elseif not z.on then "SEASON OVER" else "BUY THE PASS   " .. ShopUi.cost(p), if p.id == 0 and z.on and not z.pass then "coming soon" else nil, {w = UDim2.new(1, 0, 1, 0), on = not off, off = off, color = RGB(24, 150, 84), size = 17})
	k.label(7, "ALL " .. Season.TIERS .. " PASS REWARDS   <font size=\"" .. math.floor(11 * s) .. "\">tap one to see it</font>", 14, CY, 24)
	local grid = k.row(8, 0, 6, UDim2.new(1 / 2, -7 * s, 0, 40 * s))
	for i = 1, Season.TIERS do
		local w = E.what(E.SEASON.PASS[i])
		local b = k.button(grid, "reward", "p" .. i, i .. "  " .. w.icon .. " " .. w.name, w.of:lower(), {order = i, size = 12, color = if i % 10 == 0 or i == 1 then GO else PK})
		if E.reward == "p" .. i then b.BackgroundColor3, b.BackgroundTransparency = RGB(80, 40, 110), 0 end
	end
	k.foot({{"back", nil, "BACK", {w = 130, color = PK}}})
end
local TEXT = {easy = "Slow to react, makes mistakes", medium = "A fair game", hard = "Fast, and good at jumps", adaptive = "Gets better when you win"}
function S.bot(k, page, st)
	center(k.label(1, "PLAY A BOT", 32, WHITE, 40))
	center(k.label(2, "A 1v1 practice match. You are both the tagger once. The bot plays by the same rules as you.", 14, SOFT, 36))
	for i, q in {{"easy", "EASY", GR}, {"medium", "MEDIUM", CY}, {"hard", "HARD", RGB(255, 90, 70)}, {"adaptive", "ADAPTIVE", GO}} do k.button(page, "botgo", q[1], q[2], TEXT[q[1]], {order = 2 + i, h = 48, color = q[3]}) end
	center(k.label(8, string.format("Pays %d%% of the XP and coins. No wins on the boards, no daily bonus and no season stars.", C.BOT * 100), 12, DIM, 32))
	k.foot({{"back", nil, "BACK", {w = 130, color = PK}}}, true)
end
function S.askreset(k, page, st)
	local v, p = st.g.shop, ShopUi.PRODUCT.reset
	center(k.label(1, "RESET ALL STATS?", 30, WHITE, 40))
	center(k.label(2, "You get all " .. C.spent(v.char.stats) .. " points back to spend again.\nYour level and XP stay as they are.", 15, SOFT, 48))
	if E.note then center(k.label(3, E.note, 14, WARN, 24)) end
	if v.resets > 0 then k.button(page, "resetchar", nil, "YES, RESET", "uses your free reset (" .. v.resets .. ")", {order = 4, h = 50, on = true, color = RGB(24, 150, 84)})
	else k.button(page, "robux", "product:reset", "YES, RESET   " .. ShopUi.cost(p), if p.id == 0 then "coming soon" elseif not v.safe then "your save is still loading" else nil, {order = 4, h = 50, on = p.id ~= 0, off = p.id == 0 or not v.safe, color = RGB(24, 150, 84)}) end
	k.button(page, "back", nil, "NO, KEEP THEM", nil, {order = 5, h = 44, color = PK})
end
-- added to the map vote
function E.vote(k, page, st)
	local g, s = st.g, k.s
	local m, v, p = g.match, g.shop, ShopUi.PRODUCT.map
	if m.pick then
		center(k.label(6, "🗺️ " .. (if m.pick.id == g.me then "YOU" else g.nameOf(m.pick.id):gsub("[<>&]", "")) .. " PICKED " .. T.MAPS[m.pick.map].name:upper(), 16, GO, 24))
	elseif E.picking and v.picks > 0 then
		center(k.label(6, "PICK THE MAP", 16, GO, 24))
		local grid = k.row(7, 0, 6, UDim2.new(1 / (if k.wide then 5 else 2), -7 * s, 0, 36 * s))
		for i, d in T.MAPS do k.button(grid, "pickmap", i, d.name, nil, {order = i, size = 12, color = GO}) end
	else
		local f = k.row(6, 40, 6)
		f:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Center
		if v.picks > 0 then k.button(f, "picking", nil, "🗺️ PICK THE MAP", v.picks .. " saved", {w = 230, h = 38, on = true, color = RGB(120, 90, 20), size = 14})
		else k.button(f, "robux", "product:map", "🗺️ PICK THE MAP", if p.id == 0 then "coming soon" else ShopUi.cost(p), {w = 230, h = 38, off = p.id == 0 or not v.safe, size = 14, color = GO}) end
	end
end
return E
