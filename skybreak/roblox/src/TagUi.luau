--!nocheck
-- Screens and heads-up display for the lobby, Parkour Tag and the character upgrades.
local Input, T, C, Fx, Flair, Season = require(script.Parent.Input), require(script.Parent.TagConfig), require(script.Parent.LevelConfig), require(script.Parent.EffectsConfig), require(script.Parent.Flair), require(script.Parent.SeasonConfig)
local Extras, ShopUi = require(script.Parent.Extras), require(script.Parent.ShopUi)
local TagUi = {plan = {0, 0, 0, 0, 0}, note = ""}
local RGB = Color3.fromRGB
local INK, CY, PK, GO, GR, RED, DIM, SOFT, WHITE = RGB(12, 14, 28), RGB(89, 242, 255), RGB(255, 77, 154), RGB(255, 207, 64), RGB(77, 255, 154), RGB(255, 80, 80), RGB(150, 160, 185), RGB(190, 200, 220), Color3.new(1, 1, 1)
local MID, LEFT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Left
local VS = {[2] = "1 V 1", [3] = "1 V 2", [4] = "1 V 3", [5] = "1 V 4", [6] = "1 V 5"}
TagUi.VS = VS
function TagUi.gifts(v) return Extras.free(v) end
function TagUi.cost() local p = ShopUi.PRODUCT.reset return if p.id == 0 then "coming soon" else ShopUi.cost(p) end
local function hex(c) return "#" .. c:ToHex() end
local function now() return workspace:GetServerTimeNow() end
local function secs(t) return math.max(0, math.ceil(t - now())) end
local function safe(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
TagUi.safe = safe
local function set(o, p, x) if o[p] ~= x then o[p] = x end end
local H = {}
TagUi.H = H

-- ------------------------------------------------------------------ the heads-up display
function TagUi.build(k, root, press)
	local mk, text = k.mk, k.text
	local f = mk("Frame", {Name = "Tag", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = root})
	H.root = f
	local function round(o, r) mk("UICorner", {CornerRadius = UDim.new(0, r or 8), Parent = o}) return o end
	local function button(name, props, act, v)
		local b = mk("TextButton", {Name = name, BackgroundColor3 = INK, BackgroundTransparency = .25, BorderSizePixel = 0, Selectable = false, RichText = true, Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = WHITE, Text = "", Parent = f})
		for p, x in props do b[p] = x end
		b.Activated:Connect(function() press(act, v) end)
		return round(b, 10)
	end
	-- the match
	H.role = round(text({Name = "Role", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 6), Size = UDim2.fromOffset(250, 52), BackgroundColor3 = INK, BackgroundTransparency = .3, TextXAlignment = MID, TextSize = 26, Parent = f}))
	H.left = text({Name = "Left", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 60), Size = UDim2.fromOffset(280, 20), TextXAlignment = MID, TextSize = 14, Parent = f})
	H.warn = round(text({Name = "Warn", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 84), Size = UDim2.fromOffset(230, 26), BackgroundColor3 = RGB(120, 70, 0), BackgroundTransparency = .2, TextXAlignment = MID, TextSize = 15, Visible = false, Parent = f}))
	H.score = round(text({Name = "Scores", Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(176, 20), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = INK, BackgroundTransparency = .4, TextSize = 13, TextYAlignment = Enum.TextYAlignment.Top, Parent = f}))
	mk("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), PaddingRight = UDim.new(0, 6), Parent = H.score})
	H.stamBox = round(mk("Frame", {Name = "Stamina", AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -44), Size = UDim2.fromOffset(220, 9), BackgroundColor3 = INK, BackgroundTransparency = .35, BorderSizePixel = 0, Parent = f}), 5)
	H.stam = round(mk("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = GR, BorderSizePixel = 0, Parent = H.stamBox}), 5)
	H.act = round(text({Name = "Move", AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -58), Size = UDim2.fromOffset(170, 26), BackgroundColor3 = INK, BackgroundTransparency = .35, TextXAlignment = MID, TextSize = 14, Parent = f}))
	-- the arrow and distance to whoever matters: the tagger if you run, the nearest runner if you chase
	H.point = text({Name = "Point", AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -88), Size = UDim2.fromOffset(200, 20), TextXAlignment = MID, TextSize = 14, Parent = f})
	H.spec = round(text({Name = "Watching", AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -30), Size = UDim2.fromOffset(250, 44), BackgroundColor3 = INK, BackgroundTransparency = .3, TextXAlignment = MID, TextSize = 16, Visible = false, Parent = f}))
	H.prev = button("prev", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(.5, -131, 1, -30), Size = UDim2.fromOffset(44, 44), Text = "◀"}, "follow", -1)
	H.next = button("next", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(.5, 131, 1, -30), Size = UDim2.fromOffset(44, 44), Text = "▶"}, "follow", 1)
	H.stop = button("stop", {AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -80), Size = UDim2.fromOffset(150, 32), Text = "BACK TO LOBBY", TextSize = 13}, "leavematch")
	-- the lobby
	H.quick = button("quick", {Position = UDim2.fromOffset(12, 60), Size = UDim2.fromOffset(150, 50), BackgroundColor3 = RGB(190, 40, 110), BackgroundTransparency = .05, TextSize = 19}, "quick")
	H.char = button("char", {Position = UDim2.fromOffset(12, 116), Size = UDim2.fromOffset(150, 40), TextSize = 14}, "char")
	H.badge = round(text({Name = "Badge", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = RED, BackgroundTransparency = 0, TextXAlignment = MID, TextSize = 13, Visible = false, Parent = H.char}), 12)
	H.shop = button("shop", {Position = UDim2.fromOffset(12, 162), Size = UDim2.fromOffset(150, 34), TextSize = 14}, "lobbyshop")
	-- beside them: the season, and the way into the levels
	local function side(name, y, h, color, act) return button(name, {Position = UDim2.fromOffset(168, y), Size = UDim2.fromOffset(92, h), BackgroundColor3 = color, BackgroundTransparency = .1, TextSize = 14}, act or name) end
	H.season = side("season", 60, 50, RGB(110, 30, 120))
	H.seasonLine = mk("UIStroke", {Color = PK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = H.season})
	H.gifts = round(text({Name = "Gifts", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = RED, BackgroundTransparency = 0, TextXAlignment = MID, TextSize = 13, Visible = false, Parent = H.season}), 12)
	H.levels = side("levels", 116, 40, RGB(30, 140, 165))
	H.cont = side("continue", 162, 34, RGB(24, 110, 130))
	H.emote = button("emote", {Position = UDim2.fromOffset(12, 202), Size = UDim2.fromOffset(92, 34), TextSize = 13}, "emote")
	-- alone on a 1v1 pad: a bot, or keep waiting
	H.botA = button("bot", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(.5, -5, .74, 0), Size = UDim2.fromOffset(170, 48), BackgroundColor3 = RGB(30, 140, 165), BackgroundTransparency = .1, TextSize = 16, Visible = false}, "bot")
	H.botB = button("botwait", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(.5, 5, .74, 0), Size = UDim2.fromOffset(170, 48), TextSize = 16, Visible = false}, "botwait")
	H.rival = button("switch", {AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 114), Size = UDim2.fromOffset(300, 42), BackgroundColor3 = RGB(24, 110, 70), BackgroundTransparency = .1, TextSize = 14, Visible = false}, "switch")
	H.me = round(text({Name = "Me", Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(230, 46), BackgroundColor3 = INK, BackgroundTransparency = .4, TextSize = 14, Parent = f}))
	mk("UIPadding", {PaddingLeft = UDim.new(0, 10), Parent = H.me})
	H.xpBox = mk("Frame", {Position = UDim2.new(0, 0, 1, -7), Size = UDim2.new(1, -10, 0, 4), BackgroundColor3 = RGB(50, 56, 80), BorderSizePixel = 0, Parent = H.me})
	H.xp = mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = GO, BorderSizePixel = 0, Parent = H.xpBox})
	H.pad = round(text({Name = "Pad", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 8), Size = UDim2.fromOffset(300, 74), BackgroundColor3 = INK, BackgroundTransparency = .25, TextXAlignment = MID, TextSize = 20, Visible = false, Parent = f}))
	H.use = button("use", {AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, .74, 0), Size = UDim2.fromOffset(250, 48), BackgroundColor3 = RGB(30, 140, 165), BackgroundTransparency = .1, TextSize = 17, Visible = false}, "use")
end
local MATCH = {"role", "left", "score", "stamBox", "act", "point"}
local LOBBY = {"quick", "char", "shop", "me", "season", "levels", "cont"}
-- phones keep the thumbs' corners free
function TagUi.corner(touch, h)
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
	-- the pad's panel goes under the lobby buttons where the screen is narrow
	if v then H.pad.Position = UDim2.new(.5, 0, 0, if v.X / math.clamp(math.min(v.X / 640, v.Y / 460), .6, 1.6) < 860 then 242 else 8) end
	if touch and v and v.X < v.Y then            -- a phone held upright: the bottom belongs to the buttons
		H.act.Position, H.stamBox.Position, H.point.Position = UDim2.new(.5, 0, 0, 142), UDim2.new(.5, 0, 0, 154), UDim2.new(.5, 0, 0, 178)
		H.spec.Position, H.spec.Size = UDim2.new(.5, 0, .62, 0), UDim2.fromOffset(190, 44)
		H.prev.Position, H.next.Position, H.stop.Position = UDim2.new(.5, -101, .62, 0), UDim2.new(.5, 101, .62, 0), UDim2.new(.5, 0, .62, -50)
		return
	end
	H.spec.Position, H.stop.Position = UDim2.new(.5, 0, 1, -30), UDim2.new(.5, 0, 1, -80)
	H.stamBox.Position = UDim2.new(.5, 0, 1, if touch then -18 else -44)
	H.act.Position = UDim2.new(.5, 0, 1, if touch then -32 else -58)
	H.point.Position = UDim2.new(.5, 0, 1, if touch then -60 else -88)
	H.spec.Size = UDim2.fromOffset(if touch then 190 else 250, 44)
	H.prev.Position, H.next.Position = UDim2.new(.5, if touch then -101 else -131, 1, -30), UDim2.new(.5, if touch then 101 else 131, 1, -30)
end
function TagUi.chart(g)                           -- the live scores
	local m, list = g.match, {}
	for _, q in m.players do if not q.gone then list[#list + 1] = q end end
	table.sort(list, function(a, b) if a.tags ~= b.tags then return a.tags > b.tags end return a.alive > b.alive end)
	local t = {}
	for i, q in list do
		local n = safe(g.nameOf(q.id))
		if #n > 14 then n = n:sub(1, 13) .. "…" end
		local role = if m.tagger == q.id then RED elseif q.out then DIM else CY
		t[i] = string.format('<font color="%s">%s%s</font>  %d', hex(role), if q.id == g.me then "▸ " else "", n, q.tags)
	end
	return string.format('<font size="11" color="%s">TAGS   ROUND %d/%d</font>\n', hex(SOFT), m.round, m.rounds) .. table.concat(t, "\n")
end
function TagUi.hud(g, dt)
	local mode, touch = g.mode, Input.device == "touch"
	H.root.Visible = mode ~= "level"
	if mode == "level" then return end
	local m, tag = g.match, mode == "tag" and g.match ~= nil
	local body = tag and g:fielded()
	for _, k in MATCH do set(H[k], "Visible", tag) end
	for _, k in LOBBY do set(H[k], "Visible", mode == "lobby") end
	set(H.stamBox, "Visible", body) set(H.act, "Visible", body) set(H.point, "Visible", body)
	local watch = tag and not body and m.state ~= "finale"
	set(H.spec, "Visible", watch) set(H.prev, "Visible", watch) set(H.next, "Visible", watch) set(H.stop, "Visible", watch and g.watching)
	set(H.warn, "Visible", false)
	set(H.pad, "Visible", mode == "lobby" and g.onPad ~= nil)
	set(H.use, "Visible", false)
	set(H.botA, "Visible", false) set(H.botB, "Visible", false) set(H.emote, "Visible", mode == "lobby" and g.shop.on.emote ~= nil)
	set(H.rival, "Visible", tag and g.rival ~= nil and m.bot ~= nil)
	local keys = Input.keys()
	if tag then
		if g.rival and m.bot then set(H.rival, "Text", if g.switching then "Switching after this round" else safe(g.rival) .. ' wants to play!\n<font size="12">' .. (if touch then "Tap" else Input.label("skip")) .. ": switch after this round</font>") end
		local mineTurn = m.tagger == g.me
		local col = if mineTurn then RED else CY
		local s = m.state
		local left = if s == "head" then secs(m.play) elseif s == "play" or s == "break" or s == "load" then secs(m.ends) else 0
		local word = if g.watching then "WATCHING" elseif s == "load" then "GET READY" elseif s == "break" then "NEXT ROUND" elseif s == "finale" then "FINAL TAG" elseif mineTurn then "TAGGER" elseif g:fielded() then "RUNNER" else "TAGGED"
		set(H.role, "Text", string.format('<font color="%s">%s</font>   %d:%02d', hex(col), word, left // 60, left % 60))
		H.role.TextColor3 = if s == "play" and left <= 10 then RED else WHITE
		local n = 0
		for _, q in m.players do if not q.gone and not q.out and q.id ~= m.tagger then n += 1 end end
		set(H.left, "Text", if s == "head" then (if mineTurn then "They get a head start" else "Go! The tagger waits") elseif s == "play" then n .. (if n == 1 then " runner left" else " runners left") else T.MAPS[m.map].name)
		set(H.score, "Text", TagUi.chart(g))
		-- what the map is about to do
		if s == "play" or s == "head" then
			local w, u = g.eventAt(g:mapTime())
			if w ~= "calm" then
				set(H.warn, "Visible", true)
				set(H.warn, "Text", "⚠ " .. T.MAPS[m.map].event .. (if w == "warn" then "  " .. math.ceil(3 * (1 - u)) else ""))
				H.warn.BackgroundColor3 = if w == "warn" then RGB(140, 90, 0) else RGB(150, 30, 20)
			end
		end
		if body then
			H.stam.Size = UDim2.fromScale(math.clamp(g.stam / g.stamMax, 0, 1), 1)
			H.stam.BackgroundColor3 = if g.tired then RED elseif g.stam < 25 then GO else GR
			local at, cd = if mineTurn then g.lunge else g.juke, if mineTurn then T.LUNGE_CD else T.JUKE_CD
			local wait = math.max(0, cd - (now() - (at or -99)))
			local what = if mineTurn then "LUNGE" else "JUKE"
			set(H.act, "Text", if g.missT > 0 then "MISSED: SLOWED" elseif wait > 0 then string.format("%s  %.1f", what, wait) else (if touch then "" else Input.label("slow") .. "  ") .. what)
			H.act.TextTransparency = if wait > 0 then .5 else 0
			set(keys.slow, "Text", what)
			keys.slow.TextTransparency = if wait > 0 then .6 else 0
			-- how far away the danger or the prey is, and which way
			local best, dist, dx, dy
			for id, q in g.list() do
				if q.pos and (mineTurn or id == m.tagger) then
					local x, y = q.pos.X - g.p.x, q.pos.Y - g.p.y
					local d = math.sqrt(x * x + y * y)
					if not dist or d < dist then best, dist, dx, dy = id, d, x, y end
				end
			end
			if best then
				local a = (math.atan2(dy, dx) - g.yaw + math.pi) % (2 * math.pi) - math.pi
				local arrow = ({"▲", "◀", "▼", "▶"})[math.floor(a / (math.pi / 2) + .5) % 4 + 1]
				set(H.point, "Text", string.format('%s <font color="%s">%s</font>  %dm', arrow, hex(if mineTurn then CY else RED), if mineTurn then safe(g.nameOf(best)) else "TAGGER", dist))
			else set(H.point, "Text", "") end
		end
		if watch then
			set(H.spec, "Text", if g.spec then '<font size="11">WATCHING</font>\n' .. safe(g.nameOf(g.spec)) else (if s == "break" or s == "load" then "The next round is about to start" else "Nobody left to watch"))
		end
		return
	end
	-- the lobby
	set(keys.slow, "Text", "SLOW")
	local c = g.shop.char
	local free = c.level - C.spent(c.stats)
	set(H.me, "Text", string.format('LEVEL %d   <font color="%s">💰 %d</font>   🏆 %d\n ', c.level, hex(GO), g.shop.coins, g.shop.wins))
	H.xp.Size = UDim2.fromScale(if c.level >= C.MAX then 1 else c.xp / C.need(c.level), 1)
	local pad, key = Input.device == "pad", Input.device == "keys"
	set(H.quick, "Text", "QUICK PLAY" .. (if key then ' <font size="11">[T]</font>' elseif pad then '\n<font size="11">' .. Input.label("restart") .. "</font>" else ""))
	set(H.char, "Text", "CHARACTER" .. (if key then ' <font size="11">[K]</font>' else ""))
	set(H.shop, "Text", "SHOP" .. (if key then ' <font size="11">[M]</font>' elseif pad then ' <font size="11">L3</font>' else ""))
	local z = g.shop.season
	set(H.season, "Text", "SEASON" .. (if key then ' <font size="10">[J]</font>' else "") .. string.format('\n<font size="10" color="#ffecaa">%s</font>', if not z.on then "OVER" elseif z.ends then Season.left(z.ends, now()):upper() .. " LEFT" else "LIMITED TIME"))
	do                                             -- a soft glow, and how many rewards wait
		local a, n = .5 + .5 * math.sin(g.t * 2.6), TagUi.gifts(g.shop)
		H.seasonLine.Color, H.seasonLine.Thickness, H.seasonLine.Transparency = PK:Lerp(GO, a), 1.5 + 2 * a, if z.on then .5 - .5 * a else .7
		set(H.gifts, "Visible", n > 0)
		set(H.gifts, "Text", tostring(n))
	end
	set(H.levels, "Text", "LEVELS" .. (if key then ' <font size="11">[L]</font>' else ""))
	set(H.cont, "Text", 'CONTINUE\n<font size="10">level ' .. math.min(100, g.save.unlocked) .. (if key then " [Y]" else "") .. "</font>")
	set(H.emote, "Text", "EMOTE" .. (if key then ' <font size="11">[G]</font>' else ""))
	set(H.badge, "Visible", free > 0)
	set(H.badge, "Text", tostring(free))
	local v = g.onPad and g.padV[g.onPad]
	if v then
		local size = T.PADS[g.onPad].size
		local a = string.format('<font color="%s">%s</font>  %d of %d players', hex(PK), VS[size], v.n, size)
		local b = if v.go then "Starting in " .. secs(v.go) elseif v.offer then "Start now with " .. v.n .. "?  " .. v.yes .. " ready" elseif v.bot then "Nobody here yet. Play a bot?" elseif v.n < 2 then "Waiting for players" else "Waiting for more, " .. math.max(0, math.ceil(T.OFFER - (now() - (v.since or now())))) .. " s"
		set(H.pad, "Text", a .. '\n<font size="15">' .. b .. "</font>")
	end
	if v and v.bot and not v.go then
		set(H.botA, "Visible", true) set(H.botB, "Visible", true)
		set(H.botA, "Text", (if touch then "" else '<font color="#59f2ff">' .. Input.label("grapple") .. "</font>   ") .. "PLAY A BOT")
		set(H.botB, "Text", (if touch then "" else '<font color="#59f2ff">' .. Input.label("skip") .. "</font>   ") .. "KEEP WAITING")
		return
	end
	local use = if v and v.offer and not v.go then "START WITH " .. v.n .. " PLAYERS" elseif g.near then g.near.label else nil
	set(H.use, "Visible", use ~= nil)
	if use then set(H.use, "Text", (if touch then "" else '<font color="#59f2ff">' .. Input.label("grapple") .. "</font>   ") .. use) end
end

-- ------------------------------------------------------------------ full screens. k: the menu's building blocks
local S = {}
TagUi.screens = S
local function center(l) l.TextXAlignment = MID return l end
function S.vote(k, page, st)
	local g, s, m = st.g, k.s, st.g.match
	center(k.label(1, "VOTE FOR A MAP", 32, WHITE, 40))
	H.voteT = center(k.label(2, "", 16, CY, 22))
	local grid = k.row(3, 0, 8, UDim2.new(if k.wide then 1 / 3 else 1, if k.wide then -8 * s else 0, 0, (if k.wide then 170 else 84) * s))
	local mineV = m.byId[g.me] and m.byId[g.me].vote
	for i, id in m.options do
		local d, n = T.MAPS[id], {}
		for _, q in m.players do if q.vote == i then n[#n + 1] = safe(g.nameOf(q.id)) end end
		k.button(grid, "vote", i, string.format('<font size="%d">%s</font>', math.floor(20 * s), d.name), d.text .. "\n" .. (if #n > 0 then '<font color="#4dff9a">' .. #n .. (if #n == 1 then " vote: " else " votes: ") .. table.concat(n, ", ") .. "</font>" else "no votes yet"),
			{order = i, on = mineV == i, color = ({CY, PK, GO})[i]}).TextWrapped = true
	end
	center(k.label(4, string.format("%d players. Everyone is the tagger once. %d second rounds. Most tags wins.", m.size, T.SECONDS[m.size]), 14, SOFT, 36))
	k.vote(k, page, st)
	k.foot({{"leavematch", nil, "LEAVE", {w = 150, color = PK}}}, true)
end
function S.podium(k, page, st)
	local g, s, m = st.g, k.s, st.g.match
	local r = m.result
	if not r then return end
	local won = table.find(r.winners, g.me) ~= nil
	local first = safe(g.nameOf(r.winners[1]))
	k.label(1, if won then (if #r.winners > 1 then "YOU SHARE THE WIN!" else "YOU WIN!") else (if #r.winners > 1 then "A SHARED WIN" else first .. " WINS"), 30, if won then GO else WHITE, 36)
	k.label(2, string.format('MVP  <font color="%s">%s</font>', hex(PK), safe(g.nameOf(r.mvp))), 16, SOFT, 22)
	for i, q in r.places do
		local f = k.row(2 + i, 30, 6)
		f.BackgroundColor3, f.BackgroundTransparency = if q.id == g.me then RGB(30, 90, 120) else INK, .35
		local wear = g.wearOf(q.id)               -- their name card and title
		Flair.card(f, wear.card)
		local title = Flair.title(wear)
		k.text({LayoutOrder = 1, Size = UDim2.new(.12, 0, 1, 0), TextSize = 17 * s, TextXAlignment = MID, TextColor3 = ({GO, RGB(205, 214, 228), RGB(215, 137, 80)})[q.place] or DIM, Text = tostring(q.place), Parent = f})
		k.text({LayoutOrder = 2, Size = UDim2.new(.4, 0, 1, 0), TextSize = 15 * s, Text = safe(g.nameOf(q.id)) .. (if title then string.format('\n<font size="%d" color="%s">%s</font>', math.floor(10 * s), hex(GO), title) else ""), TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = .6, Parent = f})
		k.text({LayoutOrder = 3, Size = UDim2.new(.18, 0, 1, 0), TextSize = 14 * s, Text = q.tags .. (if q.tags == 1 then " tag" else " tags"), Parent = f})
		k.text({LayoutOrder = 4, Size = UDim2.new(.24, 0, 1, 0), TextSize = 11 * s, TextColor3 = SOFT, Text = (if q.last then string.format("last tag %.1fs", q.last) else "no tags") .. string.format("\nsurvived %.0fs", q.alive), Parent = f})
	end
	local x = g.xp
	H.xpLine = if x then k.label(10, "", 22, GO, 28) else nil
	if x then
		local w = {}
		for _, q in {{"match", "finished"}, {"tags", "tags"}, {"survive", "survived"}, {"escapes", "close escapes"}, {"win", "win"}} do if x[q[1]] > 0 then w[#w + 1] = q[2] .. " +" .. x[q[1]] end end
		if x.first then w[#w + 1] = "first win today x" .. C.XP.firstWin end
		if x.again < 1 then w[#w + 1] = "same players again x" .. x.again end
		if x.bot then w[#w + 1] = "practice pays " .. C.BOT * 100 .. "%" end
		k.label(11, table.concat(w, "    "), 12, SOFT, 32)
		k.label(11, "💰 +" .. x.coins .. " coins" .. (if x.stars > 0 then "     ⭐ +" .. x.stars .. " season stars" else ""), 14, GO, 20)
		for _, t in x.quests do k.label(11, "⭐ QUEST DONE: " .. safe(t), 12, GO, 18) end
		H.upLine = k.label(12, "", 20, GR, 26)
	end
	local n, all = 0, 0
	for _, q in m.players do if not q.gone then all += 1 if q.again then n += 1 end end end
	if g.shop.on.emote and not g.watching then k.button(k.row(13, 34, 0), "emote", nil, "EMOTE", nil, {w = 130, h = 32, size = 13}) end
	if g.rival and m.bot then k.button(k.row(12, 42, 0), "switch", nil, "PLAY " .. safe(g.rival):upper(), "a real player is waiting", {w = UDim2.new(1, 0, 1, 0), on = true, color = RGB(24, 110, 70)}) end
	local f = k.row(14, 46, 8)
	if not g.watching and all > 1 then
		local mineA = m.byId[g.me] and m.byId[g.me].again
		k.button(f, "rematch", nil, if mineA then "WAITING..." else "REMATCH", n .. " of " .. all .. " ready", {w = UDim2.new(.5, -4 * s, 1, 0), order = 1, on = not mineA, color = RGB(24, 150, 84)})
	end
	k.button(f, "leavematch", nil, "LOBBY", nil, {w = UDim2.new(.45, -4 * s, 1, 0), order = 2, color = PK})
	H.endT = k.label(15, "", 12, DIM, 18)
end
function S.tagpause(k, page, st)
	center(k.label(1, "THE MATCH GOES ON", 26, WHITE, 34))
	if st.g.rival and st.g.match and st.g.match.bot then k.button(page, "switch", nil, "PLAY " .. safe(st.g.rival):upper(), "switch after this round", {order = 1, h = 46, on = true, color = RGB(24, 110, 70)}) end
	for i, q in {{"resume", "BACK TO THE MATCH"}, {"settings", "SETTINGS"}, {"controls", "CONTROLS"}, {"leavematch", "LEAVE MATCH"}} do k.button(page, q[1], nil, q[2], nil, {order = 1 + i, h = 42, color = if i == 4 then PK else CY}) end
end
-- what a stat is worth with n points, in words
function TagUi.worth(key, n)
	local s = C.STAT[key]
	if key == "skills" then return if n == 0 then "no moves yet" else C.SKILLS[n].name end
	local t = string.format("+%d%% %s", math.floor(n * s.per * 100 + .5), s.unit)
	if s.jump then t ..= string.format(", +%d%% jump", math.floor(n * s.jump * 100 + .5)) end
	return t
end
function S.char(k, page, st)
	local g, s = st.g, k.s
	local c, plan = g.shop.char, TagUi.plan
	local used = 0
	for _, n in plan do used += n end
	local free = c.level - C.spent(c.stats) - used
	local top = k.row(1, 40, 8)
	k.text({LayoutOrder = 1, Size = UDim2.new(.56, 0, 1, 0), TextSize = 28 * s, Text = "LEVEL " .. c.level, Parent = top})
	k.text({Name = "Points", LayoutOrder = 2, Size = UDim2.new(.42, 0, 1, 0), TextSize = 17 * s, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if free > 0 then GO else DIM, Text = free .. (if free == 1 then " POINT" else " POINTS") .. " TO SPEND", Parent = top})
	local bar = k.row(2, 14, 0)
	bar.BackgroundColor3, bar.BackgroundTransparency = RGB(40, 46, 70), .2
	k.mk("Frame", {Size = UDim2.fromScale(if c.level >= C.MAX then 1 else math.max(.005, c.xp / C.need(c.level)), 1), BackgroundColor3 = GO, BorderSizePixel = 0, Parent = bar})
	k.label(3, if c.level >= C.MAX then "Highest level reached" else string.format("%d / %d XP to level %d", c.xp, C.need(c.level), c.level + 1), 12, SOFT, 17)
	if TagUi.note ~= "" then k.label(4, TagUi.note, 14, GR, 20) end
	for i, q in C.STATS do
		local have, add = c.stats[q.key], plan[i]
		local n = have + add
		local f = k.mk("Frame", {Name = "Stat_" .. q.key, LayoutOrder = 4 + i, Size = UDim2.new(1, 0, 0, 64 * s), BackgroundColor3 = INK, BackgroundTransparency = .3, BorderSizePixel = 0, Parent = page})
		k.text({Position = UDim2.fromOffset(8 * s, 2 * s), Size = UDim2.new(.5, 0, 0, 20 * s), TextSize = 15 * s, Text = string.format('%s <font color="%s">%s</font>  %d', q.icon, hex(q.color), q.name, n), Parent = f})
		-- now, and after one more point
		local nxt = if n < C.STAT_MAX then (if q.key == "skills" then "next: " .. C.SKILLS[n + 1].name else "next: " .. TagUi.worth(q.key, n + 1)) else "MAX"
		k.text({Position = UDim2.new(.42, 0, 0, 2 * s), Size = UDim2.new(.58, -58 * s, 0, 20 * s), TextSize = 11 * s, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if n >= C.STAT_MAX then q.color else SOFT, Text = nxt, TextWrapped = true, Parent = f})
		for b = 1, C.STAT_MAX do
			k.mk("Frame", {Name = "Block", Position = UDim2.new((b - 1) / 10 * .84, 8 * s, 0, 25 * s), Size = UDim2.new(.084, -4 * s, 0, 15 * s), BorderSizePixel = 0, BackgroundColor3 = if b <= have then q.color elseif b <= n then WHITE else RGB(48, 54, 80), BackgroundTransparency = if b <= n then 0 else .3, Parent = f})
		end
		k.text({Position = UDim2.fromOffset(8 * s, 42 * s), Size = UDim2.new(.84, 0, 0, 19 * s), TextSize = 11 * s, TextColor3 = SOFT, Font = Enum.Font.GothamMedium, TextWrapped = true,
			Text = if q.key == "skills" then C.SKILLS[math.min(C.STAT_MAX, n + 1)].text else q.text .. ". Now " .. TagUi.worth(q.key, n), Parent = f})
		local ok = free > 0 and n < C.STAT_MAX
		local b = k.button(f, "plus", i, "+", nil, {w = UDim2.fromOffset(44 * s, 44 * s), size = 24, off = not ok, on = ok, color = q.color:Lerp(INK, .35)})
		b.AnchorPoint, b.Position = Vector2.new(1, .5), UDim2.new(1, -6 * s, .5, 0)
	end
	local spent = C.spent(c.stats)
	k.foot({{"confirm", nil, "CONFIRM", {w = UDim2.new(.3, -7 * s, 0, 40 * s), off = used == 0, on = used > 0, color = RGB(24, 150, 84), size = 14}}, {"undo", nil, "UNDO", {w = UDim2.new(.19, -7 * s, 0, 40 * s), off = used == 0, size = 14}},
		{"askreset", nil, "RESET", {w = UDim2.new(.3, -7 * s, 0, 40 * s), off = spent == 0, color = PK, size = 14}, if g.shop.resets > 0 then g.shop.resets .. " free" else TagUi.cost()}, {"back", nil, "BACK", {w = UDim2.new(.21, -7 * s, 0, 40 * s), color = PK, size = 14}}})
	k.label(13, "In Parkour Tag every stat counts for at most 10%, so skill wins. In Levels 1 to 100, moves that could skip a checkpoint stay off.", 11, DIM, 32)
end
-- the parts of a screen that move on their own
function TagUi.tick(g, dt)
	Extras.tick(g)
	if g.screen == "vote" and H.voteT and g.match then set(H.voteT, "Text", secs(g.match.ends) .. " seconds left") end
	if g.screen == "podium" and g.match then
		if H.endT then set(H.endT, "Text", "Back to the lobby in " .. secs(g.match.ends) .. " s") end
		if g.xp and H.xpLine then
			g.xpShown = math.min(1, (g.xpShown or 0) + dt / 1.6)
			set(H.xpLine, "Text", "+" .. math.floor(g.xp.xp * g.xpShown) .. " XP")
			if g.xpShown >= 1 and g.xp.ups > 0 and H.upLine.Text == "" then
				H.upLine.Text = "LEVEL UP!  +" .. g.xp.ups .. (if g.xp.ups == 1 then " POINT" else " POINTS")
				if not g.xp.rang then g.xp.rang = true g:levelUp() end
			end
		end
	end
end

-- ------------------------------------------------------------------ words on the lobby's walls
function TagUi.signs(g, v, Lobby)
	for i, p in Lobby.PADS do
		local q = g.padV[i]
		if q then
			local a = if q.go then '<font color="#ffcf40">STARTS IN ' .. secs(q.go) .. "</font>" elseif q.n == 0 then "OPEN" elseif q.offer then "START WITH " .. q.n .. "?" elseif q.n < 2 then "WAITING" else "WAITING " .. math.max(0, math.ceil(T.OFFER - (now() - (q.since or now())))) .. "s"
			v:write("pad" .. i, string.format("%s\n%d/%d PLAYERS\n%s", VS[p.size], q.n, p.size, a))
		end
	end
	for i = 1, 3 do
		local m = g.liveV[i]
		if m then
			local t = {}
			for k = 1, math.min(4, #m.list) do t[k] = safe(m.list[k][1]) .. "  " .. m.list[k][2] end
			v:write("live" .. i, string.format('<font color="#ff4d9a">LIVE</font>  %s\nROUND %d/%d\n%s', T.MAPS[m.map].name:upper(), m.round, m.size, table.concat(t, "\n")))
		else
			v:write("live" .. i, ({"PARKOUR TAG\nstep on a pad\nto play", "SKYBREAK", "WATCH MATCHES\nfrom the balcony"})[i])
		end
	end
	-- an end date, once there is one, is on the wall for everyone from that moment on
	local z = g.shop.season
	local news = if z.on and z.ends then '\n<font color="#ff4d9a">SEASON ' .. z.id .. " ENDS " .. Season.date(z.ends):upper() .. "</font>" elseif z.on then "\nSEASON " .. z.id .. ": LIMITED TIME" else ""
	v:write("help", (if Input.device == "touch" then "Stand on a glowing pad to play tag\nQUICK PLAY finds one for you\nFind 12 hidden coins every day"
		else "Stand on a glowing pad to play tag\nQUICK PLAY: " .. Input.label(if Input.device == "pad" then "restart" else "quick") .. "\nFind 12 hidden coins every day") .. news)
end
local TITLE = {wins = "TAG WINS", chars = "CHARACTER LEVEL", levels = "LEVELS BEATEN"}
function TagUi.boards(v, b)
	for k, title in TITLE do
		local t = {title}
		for i, q in b[k] or {} do t[#t + 1] = i .. "  " .. safe(q[1]) .. "  " .. q[2] end
		if #t == 1 then t[2] = "be the first" end
		v:write("board_" .. k, table.concat(t, "\n"))
	end
	for i = 1, 3 do local q = b.wins and b.wins[i] v:write("top" .. i, if q then safe(q[1]) else "—") end
end
return TagUi
