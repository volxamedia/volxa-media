--!nocheck
-- The lobby: one big indoor sky arena. The server uses the same data for the join pads and the hidden coins.
local Arena, T, Index = require(script.Parent.Arena), require(script.Parent.TagConfig), require(script.Parent.Index)
local Parts = require(script.Parent.Parts)
local V, CF, RGB, M = Vector3.new, CFrame.new, Color3.fromRGB, Enum.Material
local N, pi, sin, cos = M.Neon, math.pi, math.sin, math.cos
local HX, HY, HZ, UP = 62, 46, 24, 7.4            -- half length, half width, height; the balcony floor
local Lobby = {UP = UP, SPAWN = {pos = {0, -37, 0}, yaw = pi / 2, r = 0}}
local CY, PK, GO, GR, VI, WH = RGB(89, 242, 255), RGB(255, 77, 170), RGB(255, 207, 64), RGB(77, 255, 154), RGB(190, 120, 255), RGB(240, 244, 255)

Lobby.PADS = {}
for i, p in T.PADS do                            -- in a ring, the two smallest at the front
	local a = -pi / 2 + (i - 1.5) * pi / 5
	Lobby.PADS[i] = {x = 11.5 * cos(a), y = 11.5 * sin(a), a = a, size = p.size}
end
Lobby.ZONES = {
	{key = "levels", x = -46, y = -8, z = 0, r = 3.4, label = "LEVELS 1 TO 100"}, {key = "shop", x = 46, y = -10, z = 0, r = 3.2, label = "SHOP"}, {key = "tryon", x = 46, y = 3, z = 0, r = 3, label = "TRY EFFECTS"},
	{key = "bot", x = 7.5, y = 26.5, z = 0, r = 2.4, label = "PRACTICE VS BOT"},
	{key = "char", x = 0, y = 25.5, z = 0, r = 3, label = "UPGRADES"}, {key = "watch", x = 0, y = 42.6, z = UP, r = 3, label = "WATCH LIVE"}, {key = "watch", x = -57, y = 0, z = UP, r = 3, label = "WATCH LIVE"}, {key = "watch", x = 57, y = 0, z = UP, r = 3, label = "WATCH LIVE"},
}
-- {x, y, height of the floor below}
Lobby.COINS = {{0, 0, 7}, {-60, 38, UP}, {60, 38, UP}, {-60, -36, UP}, {60, -36, UP}, {-46, -41, 1.2}, {46, -41, 1.2}, {-33.1, 35.4, 3.4}, {0, 45, 0}, {35.3, 36, 6.8}, {-24, -37, 0}, {28, -40, 6.8}}
Lobby.COIN_VALUE = 10
Lobby.PATH = {{-1.6, -36}, {-13, -26.5}, {-27, -14}, {-42.4, -8}}      -- the glowing way from the entrance to the levels portal

local PAL = {body = {RGB(74, 80, 122), M.SmoothPlastic}, top = {RGB(104, 112, 158), M.SmoothPlastic}, trim = {CY, N}, accent = {PK, N}, prop = {RGB(92, 100, 150), M.SmoothPlastic}, prop2 = {RGB(96, 104, 140), M.Metal}, floor = {RGB(66, 72, 108), M.SmoothPlastic, 0, .12},
	dark = {RGB(46, 50, 80), M.Metal}, stripe = {RGB(225, 235, 255), M.SmoothPlastic}, window = {RGB(120, 200, 255), N}, hazard = {RGB(255, 60, 40), N}, glass = {RGB(150, 200, 255), M.Glass, .82}, phase = {RGB(190, 110, 255), N, .45}, short = {GO, N}, cp = {GO, N},
	gem = {GO, N}, warn = {GO, N}, white = {WH, M.SmoothPlastic}, gold = {RGB(255, 200, 60), M.Metal, 0, .3}, silver = {RGB(205, 214, 228), M.Metal, 0, .3}, bronze = {RGB(205, 127, 70), M.Metal, 0, .3}, green = {GR, N}, violet = {VI, N},
	water = {RGB(90, 190, 255), M.Glass, .35}, foam = {RGB(210, 240, 255), N, .4}, rock = {RGB(74, 80, 104), M.Slate}, leaf = {RGB(60, 150, 92), M.Grass}, wood = {RGB(120, 86, 60), M.Wood}, tower = {RGB(44, 48, 82), M.SmoothPlastic}, tower2 = {RGB(58, 54, 98), M.SmoothPlastic}, ceil = {RGB(150, 200, 255), M.Glass, .86}, beam = {CY, N, .7}}
Lobby.PAL = PAL
local LEG = {"dark", "dark", "dark"}

function Lobby.build(rich)                       -- rich: how much decoration, 0 to 1
	local m, art = Arena.Kit.new(HX, HY, HZ), nil
	art = m.art
	m.key, m.pal, m.light, m.lobby, m.open = "lobby", PAL, {0, 2.6, RGB(170, 170, 205), RGB(30, 22, 66), .16}, true, true
	m:room({"floor", "floor", "trim"})
	m.start, m.cps, m.spawns = Lobby.SPAWN, {Lobby.SPAWN}, {}
	local C = Arena.CELLS
	local function sign(...) return m:sign(...) end
	local function legs(x, y, z) m:block(x, y, 0, z - .3, .3, .3, 0, LEG) end

	-- ---------------------------------------------------------------- the middle: Parkour Tag
	for i, q in {{16.4, "accent"}, {15.8, "trim"}, {7, "accent"}} do art:ring({0, 0, .05}, q[1], .16 - .03 * i, q[2], 0, 48, true) end
	m:block(0, 0, 0, 7, 2, 2, 0, {"dark", "top", "accent"})
	for i = 0, 3 do m:climb(2.2 * cos(i * pi / 2), 2.2 * sin(i * pi / 2), 0, 7, i * pi / 2, 1.1) end
	for z = 8.5, 14.5, 1.5 do art:ring({0, 0, z}, 3.2 + (z - 8.5) * .35, .1, if z % 3 < 1.5 then "accent" else "trim", 0, 28, true) end
	art:cyl({0, 0, 15.5}, .35, 8.4, "dark", 8)
	for i = 0, 3 do
		local a = i * pi / 2 - pi / 2
		sign(4.4 * cos(a), 4.4 * sin(a), 11.4, a, 9.6, 3.4, "PARKOUR\nTAG", PK, {big = true, back = "dark"})
	end
	for i, p in Lobby.PADS do
		local c = ({[2] = "trim", [3] = "green", [4] = "short", [5] = "accent", [6] = "violet"})[p.size]
		art:cyl({p.x, p.y, .03}, T.PAD_R, .03, "dark", 20)
		art:ring({p.x, p.y, .06}, T.PAD_R, .12, c, 0, 24, true)
		art:ring({p.x, p.y, .06}, T.PAD_R * .55, .07, c, 0, 16, true)
		sign(p.x + 1.1 * cos(p.a), p.y + 1.1 * sin(p.a), 3.7, p.a, 3.5, 1.9, "", PAL[c][1], {key = "pad" .. i, back = "dark", face = true})
	end
	-- a grind rail most of the way round, and four hooks above
	local arc = {}
	for i = 0, 40 do local a = -pi / 2 + .35 + (2 * pi - .7) * i / 40 arc[i + 1] = {20.5 * cos(a), 20.5 * sin(a), 2.2 + 2.6 * sin(pi * i / 40)} end
	m:rail(arc)
	for sx = -1, 1, 2 do for sy = -1, 1, 2 do m:anchor(sx * 24, sy * 15, 12) end end

	-- ---------------------------------------------------------------- left: Levels 1 to 100
	for i = 0, 2 do art:ring({-49.6 - i * .5, -8, 3}, 3 - i * .35, .16, if i % 2 == 0 then "trim" else "violet", 0, 32) end
	m:box("solid", -51.6, -8, 3.2, .3, 4.2, 3.2, 0, "pad").look = LEG
	sign(-48.8, -8, 8.4, 0, 15, 3.6, "LEVELS 1-100", CY, {back = "dark", big = true})
	-- a light beam to the roof, and a glowing path from the entrance: the levels can be found from the first second
	art:cyl({-49.6, -8, (HZ + 10.4) / 2}, 1.1, (HZ - 10.4) / 2, "beam", 20)
	art:cyl({-49.6, -8, (HZ + 10.4) / 2}, .4, (HZ - 10.4) / 2, "trim", 12)
	for i = 0, 2 do art:ring({-49.6, -8, 12 + i * 4}, 1.9 - i * .3, .12, "accent", 0, 24, true) end
	-- seen from the entrance: which way the glowing path goes
	sign(-3.6, -22, 2.2, -pi / 2 + .15, 6, 1.3, "‹‹  LEVELS 1-100", CY, {back = "dark", post = true})
	for i = 1, #Lobby.PATH - 1 do
		local a, b = Lobby.PATH[i], Lobby.PATH[i + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local d, w = math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx)
		for s = -1, 1, 2 do art:box({(a[1] + b[1]) / 2 - s * .8 * sin(w), (a[2] + b[2]) / 2 + s * .8 * cos(w), .035}, {d / 2 + .1, .09, .02}, "trim", w) end
		for k = 1, math.floor(d / 3.2) do          -- arrow heads along the way
			local u = (k - .5) / math.floor(d / 3.2)
			for s = -1, 1, 2 do art:box({a[1] + dx * u - s * .27 * sin(w), a[2] + dy * u + s * .27 * cos(w), .04}, {.42, .1, .02}, "accent", w - s * .75) end
		end
	end
	art:ring({-46, -8, .05}, 3.4, .1, "trim", 0, 28, true)
	local worlds = game:GetService("HttpService"):JSONDecode(Index).worlds
	for i = 1, 10 do                              -- one poster for each world
		local y = -34 + (i - 1) % 5 * 5 + (if i > 5 then 33 else 0)
		sign(-52.3, y, if i > 5 then 4 else 4, 0, 4.4, 2.6, string.format('<font size="16">WORLD %d</font>\n%s', i, worlds[i][1]), ({CY, GO, VI, WH, GR, PK, RGB(255, 120, 60), VI, CY, PK})[i], {back = "body"})
	end

	-- ---------------------------------------------------------------- right: shop and effects
	m:block(50.4, -10, 0, 1.1, .7, 4.4, 0, {"prop", "white", "short"})
	m:block(52, -10, 0, 5, .3, 5, 0, {"dark", "dark", "short"})
	for i = 0, 5 do art:box({51.6, -14 + i * 1.6, 2.4 + (i % 2) * 1.4}, {.12, .5, .5}, ({"trim", "accent", "short", "green", "violet", "window"})[i + 1]) end
	sign(51.4, -10, 6, pi, 8, 1.5, "SHOP", GO, {back = "dark"})
	art:ring({46, -10, .05}, 3.2, .1, "short", 0, 28, true)
	art:cyl({46, 3, .08}, 2.6, .08, "prop", 24)
	art:ring({46, 3, .18}, 2.6, .1, "accent", 0, 28, true)
	sign(51.6, 3, 5, pi, 7, 1.5, "TRY EFFECTS", PK, {back = "dark"})
	for i = 0, 3 do                                -- a crystal for each rarity
		local x, y, c = 50.6, -2 + i * 3.4, ({"white", "trim", "violet", "short"})[i + 1]
		m:block(x, y, 0, 1, .5, .5, 0, {"prop", "white", "trim"})
		m:anim(function(t) return CF(x, y, 1.9 + .12 * sin(t * 2 + i)) * CFrame.Angles(0, 0, t + i) end, function(p) p:ball({0, 0, 0}, .42, c, 6, 3, 1.35) end)
	end

	-- ---------------------------------------------------------------- back: the Training Zone
	sign(0, 30.8, 8.2, -pi / 2, 14, 2, "TRAINING ZONE", GR, {back = "dark"})
	art:ring({0, 25.5, .05}, 3, .12, "green", 0, 28, true)
	for s = -1, 1, 2 do art:cyl({s * 3.6, 28, 2}, .16, 2, "green", 8) end
	sign(0, 28.4, 3.4, -pi / 2, 5.6, 1.5, "UPGRADES", GR, {back = "dark"})
	art:ring({7.5, 26.5, .05}, 2.4, .12, "accent", 0, 28, true)
	sign(7.5, 28.8, 3.4, -pi / 2, 5.6, 1.5, "PRACTICE VS BOT", PK, {back = "dark"})
	for i, q in {{"W", -45}, {"B", -34}, {"R", -23.5}, {"S", -13.5}, {"M", 13.5}, {"G", 23.5}, {"P", 34}, {"T", 45}} do C[q[1]](m, q[2], 35.4, i) end
	for i, q in {{"WALL RUN", -45}, {"BOX JUMPS", -34}, {"RAMPS", -23.5}, {"SLIDE GATES", -13.5}, {"MONKEY BARS", 13.5}, {"RAILS", 23.5}, {"JUMP PADS", 34}, {"CLIMB AND CRAWL", 45}} do
		sign(q[2], 29.6, 3, -pi / 2, 4.6, .8, q[1], WH, {back = "prop", post = true})
	end

	-- ---------------------------------------------------------------- upstairs: the balcony
	local deck = {"prop", "top", "trim"}
	for s = -1, 1, 2 do
		m:plat(s * 57.3, 0, UP, 4.7, HY, 0, deck)
		m:ramp(s * 50.9, 14.6, 0, UP, 14.6, 1.5, pi / 2)
		m:plat(s * 50.9, 23.6, UP, 1.7, 1.8, 0, deck)
		m:bounce(s * 50.6, -22, 0, 9)
		m:climb(s * 52.4, -27, 0, UP, if s > 0 then pi else 0, 1.4)
		for y = -40, 40, 16 do legs(s * 54, y, UP) end
		for y = -44, 44, 8 do if math.abs(y - 24) > 5 and math.abs(y + 20) > 5 then m:block(s * 52.8, y, UP, UP + 1, .08, 2.6, 0, {"glass", "trim", "trim"}) end end
		-- overhead bars from the balcony to the tag tower
		m:hang({{s * 51.8, 0, UP + 1.45}, {s * 28, 0, UP + 1.3}, {s * 4, 0, UP + 1.3}})
		m:vault(s * 57.3, 14, pi / 2, 1.6, 1, UP)
		m:vault(s * 57.3, -14, pi / 2, 1.6, 1, UP)
		m:wall(s * 60.8, 24, UP + .2, UP + 5, 14, pi / 2)
	end
	m:plat(0, 43.2, UP, 52.6, 2.8, 0, deck)
	for x = -48, 48, 16 do legs(x, 41, UP) end
	for x = -48, 48, 8 do if math.abs(x) > 5 then m:block(x, 40.5, UP, UP + 1, 2.6, .08, 0, {"glass", "trim", "trim"}) end end
	for _, z in Lobby.ZONES do
		if z.key == "watch" then
			art:ring({z.x, z.y, z.z + .05}, 2, .1, "accent", 0, 24, true)
			sign(z.x, z.y, z.z + 3.4, if z.x == 0 then -pi / 2 else (if z.x > 0 then pi else 0), 4.4, 1, "WATCH LIVE", PK, {back = "dark"})
		end
	end

	-- ---------------------------------------------------------------- screens, boards and the podium
	for i, x in {-26, 0, 26} do sign(x, 45.6, 17, -pi / 2, 18, 8, "", ({CY, PK, CY})[i], {key = "live" .. i, back = "dark"}) end
	for i, q in {{"wins", -34, "TAG WINS"}, {"chars", -24, "CHARACTER LEVEL"}, {"levels", -14, "LEVELS BEATEN"}} do sign(q[2], -45.6, 5, pi / 2, 8.6, 7.4, q[3], ({PK, GR, CY})[i], {key = "board_" .. q[1], back = "dark"}) end
	for i, q in {{0, 1.5, "gold"}, {-2.7, 1.05, "silver"}, {2.7, .7, "bronze"}} do
		m:block(-24 + q[1], -31, 0, q[2], 1.25, 1.25, 0, {q[3], q[3], "trim"})
		sign(-24 + q[1], -31, q[2] + 2.75, pi / 2, 3.4, .55, "", PAL[q[3]][1], {key = "top" .. i, face = true})
	end
	m.podium = {{-24, -31, 1.5}, {-26.7, -31, 1.05}, {-21.3, -31, .7}}
	sign(-24, -33.6, 5.6, pi / 2, 7, 1.1, "TOP 3 TAGGERS", GO, {back = "dark"})
	sign(24, -45.6, 6, pi / 2, 24, 6, "", GO, {key = "help", back = "dark"})

	-- ---------------------------------------------------------------- the front half: a running loop on both sides
	C.D(m, 27, -30, 1) C.R(m, 36, -30, 2) C.W(m, 38, -19, 1)
	C.S(m, -36, -20, 1) C.V(m, -36, -31, 1) C.G(m, -34, 4, 1) C.V(m, 34, 5, 2) C.B(m, 34, 17, 2) C.P(m, -34, 17, 1)
	m:plat(28, -39.4, 6.8, 2.6, 1.6, 0, deck) legs(28, -39.4, 6.8)
	m:climb(28, -37.6, 0, 6.8, pi / 2, 1.1)
	m:rail({{30.8, -39.4, 7}, {38, -39.4, 6}, {44, -37, 4.2}, {47, -31, 2.4}, {47, -25, 1.4}})
	m:bounce(-20, -24, 0, 5.5) m:bounce(20, -24, 0, 5.5)
	-- slow turning platforms over the way in
	for s = -1, 1, 2 do
		local b = m:plat(s * 20, -15, 4.9, 3.4, .8, 0, {"accent", "top", "trim"})
		m:move(b, function(t) return 0, 0, 0, s * t * .35 end, 3.6)
		b.spinner = true
		art:cyl({s * 20, -15, 2.3}, .22, 2.3, "dark", 8)
	end

	-- ---------------------------------------------------------------- waterfalls, trees and light
	m.falls = {}
	for _, q in {{-46, -43.4, 20, 0}, {46, -43.4, 20, 0}, {-36, 45.4, 22, UP}, {36, 45.4, 22, UP}} do
		table.insert(m.falls, {x = q[1], y = q[2], top = q[3], low = q[4], w = 3})
		local s = if q[2] > 0 then 1 else -1
		art:box({q[1], q[2] + s * 1.2, (q[3] + q[4]) / 2}, {3.6, .9, (q[3] - q[4]) / 2}, "rock")
		art:box({q[1], q[2] + s * .4, q[3] + .3}, {3.6, 1.6, .4}, "rock")
		for i = 0, 3 do art:ball({q[1] - 3.2 + i * 2.1, q[2] + s * .3, q[4] + 1 + (i * 7 % 5) * 2.4}, .8, "leaf", 6, 4, .8) end
		if q[4] == 0 then
			art:cyl({q[1], q[2] + 2, .12}, 4.4, .12, "water", 24)
			for i = 0, 11 do local a = i * pi / 6 art:ball({q[1] + 4.5 * cos(a), q[2] + 2 + 4.5 * sin(a), .2}, .55 + i % 3 * .12, "rock", 6, 4, .7) end
			m:block(q[1], q[2] + 2.2, 0, 1.2, .9, .9, .4, {"rock", "rock", "foam"})
		end
	end
	for i, q in {{-14, -30}, {14, -30}, {-30, -10}, {30, -10}, {-26, 24}, {26, 24}, {-43, 6}, {42, 18}, {-43, 26}, {8, -42}, {-8, -42}} do
		m:block(q[1], q[2], 0, .8, 1, 1, 0, {"white", "leaf", "trim"})
		art:cyl({q[1], q[2], 1.9}, .13, 1.2, "wood", 7)
		for k = 0, 2 do art:ball({q[1] + .5 * cos(k * 2.1 + i), q[2] + .5 * sin(k * 2.1 + i), 3.2 + k * .5}, 1.05 - k * .15, "leaf", 7, 5, .85) end
	end
	-- glowing lanes on the floor lead from the entrance to every corner
	for _, q in {{0, -28, .16, 11}, {-26, -8, 16, .16}, {26, -8, 16, .16}, {0, 20, .16, 3.4}} do art:box({q[1], q[2], .02}, {q[3], q[4], .02}, "trim") end
	for i = 0, 5 do                               -- arrows on the way in
		for s = -1, 1, 2 do art:box({s * .55, -34 + i * 3, .03}, {.6, .12, .02}, "accent", -s * .7) end
	end
	-- the glass roof, its ribs and rings of light
	for x = -HX, HX, 12.4 do art:box({x, 0, HZ - .15}, {.16, HY, .2}, "prop2") art:box({x, 0, HZ - .4}, {.05, HY, .05}, if (x + HX) % 24.8 < 1 then "accent" else "trim") end
	for y = -HY, HY, 15.3 do art:box({0, y, HZ - .15}, {HX, .14, .16}, "prop2") end
	for s = -1, 1, 2 do
		for x = -HX, HX, 12.4 do art:box({x, s * (HY - .15), HZ / 2}, {.22, .16, HZ / 2}, "prop2") end
		for y = -HY, HY, 15.3 do art:box({s * (HX - .15), y, HZ / 2}, {.16, .22, HZ / 2}, "prop2") end
		art:box({0, s * (HY - .2), .12}, {HX, .06, .06}, "accent")
		art:box({s * (HX - .2), 0, .12}, {.06, HY, .06}, "accent")
	end
	for i = 0, 5 do m:anim(function(t) return CF((i - 2.5) * 19, 0, 20.4 + .5 * sin(t * .7 + i)) * CFrame.Angles(.25 * sin(t * .4 + i), .25 * cos(t * .5 + i), t * .3) end,
		function(p) p:ring({0, 0, 0}, 3.4 - i % 2, .13, ({"trim", "accent", "violet"})[i % 3 + 1], 0, 20, true) end) end

	-- ---------------------------------------------------------------- outside: a night city and trains that never stop
	for i = 0, math.floor(40 * rich) - 1 do
		local a = i * 2.399
		local r = 108 + (i * 37 % 60)
		local h, w = 26 + (i * 53 % 46), 6 + i % 5
		local x, y = r * 1.15 * cos(a), r * sin(a)
		art:box({x, y, h - 40}, {w, w, h}, if i % 2 == 0 then "tower" else "tower2", a)
		for k = 0, 4 do art:box({x, y, h * 2 - 44 - k * 9}, {w + .06, w * .9, .35}, ({"window", "accent", "trim", "short"})[(i + k) % 4 + 1], a) end
	end
	for s = -1, 1, 2 do
		art:box({0, s * 55, 4}, {160, 1.5, .4}, "prop2")
		art:box({0, s * 55, 4.45}, {160, .1, .06}, "trim")
		for x = -150, 150, 30 do art:cyl({x, s * 55, -16}, .8, 20, "prop2", 8) end
		for c = 0, 4 do
			m:anim(function(t) return CF(s * ((t * 26 + 90) % 330 - 165 - c * 12.6), s * 55, 6.6) end, function(p)
				p:box({0, 0, 0}, {6, 1.5, 1.7}, if s > 0 then "white" else "prop", 0, "top")
				p:box({0, 0, .4}, {5.6, 1.54, .5}, "window")
				p:box({0, 0, -.8}, {6.02, 1.55, .12}, if s > 0 then "accent" else "trim")
			end)
		end
	end
	return m
end
return Lobby
