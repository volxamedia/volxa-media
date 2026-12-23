--!nocheck
-- The kit that tag maps and the lobby are built from, and the ten tag maps. A map is plain data, so the server builds
-- the same one to check tags and sight lines. Metres, Z up. Three heights: the floor, 3.4 and 6.8.
local Sim, Parts = require(script.Parent.Sim), require(script.Parent.Parts)
local Box, Rail = Sim.Box, Sim.Rail
local V, CF, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local M, pi, sin, cos = Enum.Material, math.pi, math.sin, math.cos
local Arena = {H1 = 3.4, H2 = 6.8, CELL = 9}
local H1, H2, P = Arena.H1, Arena.H2, Arena.CELL
local A = {}
A.__index = A
Arena.Kit = A
local function rz(a) return CFrame.fromAxisAngle(V(0, 0, 1), a) end

function A.new(hx, hy, hz)
	return setmetatable({hx = hx, hy = hy, hz = hz, n = 1000, boxes = {}, rails = {}, anchors = {}, art = Parts.new(), signs = {}, anims = {}, shortcuts = {}, tops = {}, shove = {}, lamps = {}, coins = {}}, A)
end
function A:box(kind, x, y, z, hx, hy, hz, yaw, role, sl)
	local b = Box.new(kind, x, y, z, hx, hy, hz, yaw or 0, sl or 0, role)
	self.boxes[#self.boxes + 1] = b
	return b
end
-- a solid block from height lo to height hi
function A:block(x, y, lo, hi, hx, hy, yaw, look)
	local b = self:box("solid", x, y, (lo + hi) / 2, hx, hy, (hi - lo) / 2, yaw, "pad")
	b.look = look
	return b
end
function A:plat(x, y, top, hx, hy, yaw, look) return self:block(x, y, top - .3, top, hx, hy, yaw, look) end
function A:ramp(x, y, lo, hi, len, w, yaw) return self:box("solid", x, y, (lo + hi) / 2 - .15, len / 2, w, .15, yaw, "ramp", (hi - lo) / len) end
function A:vault(x, y, yaw, w, h, z) z = z or 0 return self:box("solid", x, y, z + (h or 1) / 2, .3, w or 1.5, (h or 1) / 2, yaw, "vault") end
function A:wall(x, y, lo, hi, len, yaw, thick) return self:box("wall", x, y, (lo + hi) / 2, len / 2, thick or .18, (hi - lo) / 2, yaw, "wall") end
-- yaw: the way out from the panel, towards the climber
function A:climb(x, y, lo, hi, yaw, w) return self:box("climb", x, y, (lo + hi) / 2, .2, w or 1.1, (hi - lo) / 2, yaw + pi, "climb") end
-- a beam to slide under: 1.15 of room below it
function A:gate(x, y, yaw, w, hi) return self:box("solid", x, y, (1.15 + (hi or 2.5)) / 2, .4, w, ((hi or 2.5) - 1.15) / 2, yaw, "bar") end
function A:bounce(x, y, z, power, r) local b = self:box("bounce", x, y, z + .15, r or .9, r or .9, .15, 0, "bounce") b.power = power return b end
function A:flip(x, y, z, hx, hy) return self:box("flip", x, y, z, hx or 1.5, hy or 1.5, .12, 0, "flip") end
function A:hang(pts) self.rails[#self.rails + 1] = Rail.new(pts, -1, true) end
function A:rail(pts) self.rails[#self.rails + 1] = Rail.new(pts, -1, false) end
function A:anchor(x, y, z) self.anchors[#self.anchors + 1] = {x, y, z} end
function A:short(name, x, y) self.shortcuts[#self.shortcuts + 1] = {name = name, x = x, y = y} end
-- f(t) gives dx, dy, dz, turn. reach: the furthest it gets sideways. on(t): solid now? warn(t): about to change
function A:move(b, f, reach, on, warn)
	b.motion, b.ext, b.warn = {"arena"}, reach or .1, warn
	function b:pose(t)
		local dx, dy, dz, a = f(t)
		a = b.yaw + (a or 0)
		return {b.x + dx, b.y + dy, b.z + dz, cos(a), sin(a)}
	end
	if on then function b:active(t) return on(t) end end
	return b
end
function A:pushes(b) b.shove = true self.shove[#self.shove + 1] = b return b end      -- being hit by it throws you clear
function A:sign(x, y, z, yaw, w, h, text, color, o)
	o = o or {}
	o.x, o.y, o.z, o.yaw, o.w, o.h, o.text, o.color = x, y, z, yaw, w, h, text, color
	self.signs[#self.signs + 1] = o
	return o
end
function A:anim(f, draw) local p = Parts.new() draw(p) self.anims[#self.anims + 1] = {list = p.list, f = f} end
-- the special event of a map: 11 s of calm, 3 s of warning, 6 s of event
Arena.EVENT = {period = 20, warn = 11, on = 14}
function Arena.phase(t)                          -- "calm", "warn" or "on", and how far through it (0 to 1)
	local e, u = Arena.EVENT, t % Arena.EVENT.period
	if u < e.warn then return "calm", u / e.warn elseif u < e.on then return "warn", (u - e.warn) / (e.on - e.warn) end
	return "on", (u - e.on) / (e.period - e.on)
end
local function during(t) local s, u = Arena.phase(t) return s == "on", u end
local function warning(t) return (Arena.phase(t)) == "warn" end
local function hump(u) return math.clamp(math.min(u, 1 - u) * 5, 0, 1) end      -- quickly up, hold, down again

-- a closed room: no way out, no edge to fall from
function A:room(look, wallH)
	local x, y, z = self.hx, self.hy, self.hz
	local f = self:box("solid", 0, 0, -.5, x + 1, y + 1, .5, 0, "pad")
	f.look, f.floor = look or {"floor", "floor", "trim"}, true
	local c = self:box("solid", 0, 0, z + .5, x + 1, y + 1, .5, 0, "ceil")
	c.look, c.roof = {"ceil", "ceil", "dark"}, true
	for s = -1, 1, 2 do
		self:wall(s * (x + 2), 0, 0, z, 2 * y + 8, pi / 2, 2).edge = true
		self:wall(0, s * (y + 2), 0, z, 2 * x + 8, 0, 2).edge = true
	end
	self.path = {{-x, 0, 0}, {x, 0, 0}, {x, 1, 0}}
	self.finish = {1e5, 1e5, 0}
	self.wind, self.wind_dir, self.chase, self.gem = 0, {1, 0}, false, false
	self.cps = {{pos = {0, 0, 0}, yaw = 0, r = 0}}
end

-- ------------------------------------------------------------------ what a 9 metre cell can hold
local CELL = {}
function CELL.V(m, x, y, k)                      -- blocks to vault, never in a straight line
	local q = if k % 2 == 0 then 0 else pi / 2
	m:vault(x - 2.2, y + 1.6, q, 1.6)
	m:vault(x + 1.8, y - 1.8, q + pi / 2, 1.5, .8)
	m:block(x + 1.9, y + 2.1, 0, 1.1, .9, .9, .4 * (k % 3), {"prop", "top", "accent"})
end
function CELL.B(m, x, y, k)                      -- boxes that step up to the first height
	local s = if k % 2 == 0 then 1 else -1
	m:block(x - 2.5 * s, y - 1.9, 0, 1.1, .9, 1.2, 0, {"prop", "top", "accent"})
	m:block(x - .5 * s, y - 2, 0, 2.2, 1.05, 1.3, 0, {"prop2", "top", "trim"})
	m:block(x + 1.9 * s, y - .6, 0, H1, 1.3, 2.6, 0)
	m:vault(x - 1.6 * s, y + 2.2, 0, 1.2)
	m.tops[#m.tops + 1] = {x + 1.9 * s, y - .6, H1, 1.3, 2.6}
end
function CELL.T(m, x, y)                         -- a tower with a crawl way straight through it
	for s = -1, 1, 2 do m:block(x, y + s * 1.8, 0, H1, 2.6, .9) end
	m:block(x, y, 1.15, H1, 2.6, .9, 0, {"prop", "top", "short"})
	m:plat(x + 1.1, y, H2, 1.5, 2.4)
	m:block(x + 1.1, y, H1, H2 - .3, .3, .3, 0, {"dark", "dark", "dark"})
	m:climb(x + 2.8, y, 0, H2, 0, 1.2)
	m:short("Slide through the tower", x, y)
	m.tops[#m.tops + 1] = {x + 1.1, y, H2, 1.5, 2.4}
	m.tops[#m.tops + 1] = {x, y, H1, 2.6, 2.7}
end
function CELL.W(m, x, y, k)                      -- a wall to run along, with a ledge at the end
	local up = k % 2 == 0
	m:wall(x, y, 0, 4.8, 7, if up then pi / 2 else 0)
	local a, b = if up then 1.3 else 2.5, if up then 2.5 else 1.3
	m:plat(x + a, y + b, H1, 1, 1)
	m:block(x + a, y + b, 0, H1 - .3, .2, .2, 0, {"dark", "dark", "dark"})
	m:vault(x - (if up then 2 else 1.5), y - (if up then 1.5 else 2), if up then pi / 2 else 0, 1.2, .9)
	m.tops[#m.tops + 1] = {x + a, y + b, H1, 1, 1}
end
function CELL.R(m, x, y, k)                      -- a ramp up to a deck you can also run under
	local s = if k % 2 == 0 then 1 else -1
	local r = m:ramp(x - .9 * s, y - 1.6, 0, H1, 5.4, 1.2, if s > 0 then 0 else pi)
	r.ice = m.ice
	m:plat(x + 2.55 * s, y, H1, .95, 3)
	for q = -1, 1, 2 do m:block(x + 2.55 * s, y + q * 2.5, 0, H1 - .3, .2, .2, 0, {"dark", "dark", "dark"}) end
	m:vault(x - 1.4 * s, y + 2.1, 0, 1.3)
	m.tops[#m.tops + 1] = {x + 2.55 * s, y, H1, .95, 3}
end
function CELL.S(m, x, y, k)                      -- gates to slide under, or to run over
	local q = if k % 2 == 0 then 0 else pi / 2
	local c, s = cos(q), sin(q)
	for i = -1, 1, 2 do m:gate(x + i * 2 * c, y + i * 2 * s, q, 3) end
	m:plat(x, y, 2.5, 1.62, .6, q)
	for i = -1, 1, 2 do m:block(x - i * 3.2 * s + 2 * i * c, y + i * 3.2 * c + 2 * i * s, 0, 2.5, .4, .2, q, {"dark", "dark", "accent"}) end
end
function CELL.M(m, x, y, k)                      -- monkey bars from a deck out over the lane
	local up = k % 2 == 1
	local function at(a, b) return if up then x + b else x + a, if up then y + a else y + b end
	local px, py = at(-2.8, 0)
	m:plat(px, py, H1, if up then 1.6 else .8, if up then .8 else 1.6)
	m:block(px, py, 0, H1 - .3, .25, .25, 0, {"dark", "dark", "dark"})
	local ax, ay = at(-1.7, 0)
	local bx, by = at(3.4, 0)
	m:hang({{ax, ay, 4.7}, {(ax + bx) / 2, (ay + by) / 2, 4.6}, {bx, by, 4.7}})
	local sx, sy = at(2.7, 2)
	m:block(sx, sy, 0, 1.2, .8, .8, 0, {"prop", "top", "accent"})
	m.tops[#m.tops + 1] = {px, py, H1, if up then 1.6 else .8, if up then .8 else 1.6}
end
function CELL.G(m, x, y, k)                      -- a grind rail curling down from a deck
	local s = if k % 2 == 0 then 1 else -1
	m:plat(x - 2.6 * s, y + 2.4, H1, 1, 1.1)
	m:block(x - 2.6 * s, y + 2.4, 0, H1 - .3, .2, .2, 0, {"dark", "dark", "dark"})
	local pts = {}
	for i = 0, 12 do
		local u = i / 12
		local a = pi / 2 - u * pi * .95
		pts[i + 1] = {x + (-1.4 + 4.1 * cos(a) + .2) * s, y + 2.5 * sin(a), 3.75 - 3 * u}
	end
	m:rail(pts)
	m:vault(x - 1.6 * s, y - 1.6, .6, 1.2, .9)
	m.tops[#m.tops + 1] = {x - 2.6 * s, y + 2.4, H1, 1, 1.1}
end
function CELL.P(m, x, y, k)                      -- a jump pad up to a high deck
	local s = if k % 2 == 0 then 1 else -1
	m:plat(x - 1.3 * s, y, H2, 1.7, 2.4)
	m:block(x - 1.3 * s, y, 0, H2 - .3, .35, .35, 0, {"dark", "dark", "dark"})
	m:plat(x - 1.3 * s, y - 1.7, H1, 1.5, 1)
	m:block(x - 1.3 * s, y - 1.7, 0, H1 - .3, .2, .2, 0, {"dark", "dark", "dark"})
	m:bounce(x + 2.2 * s, y + .6, 0, 7.4)
	m.tops[#m.tops + 1] = {x - 1.3 * s, y, H2, 1.7, 2.4}
end
function CELL.D(m, x, y, k)                      -- a glowing door in a wall: dash through, or run around
	local q = if k % 2 == 0 then 0 else pi / 2
	local c, s = cos(q), sin(q)
	for i = -1, 1, 2 do m:block(x - i * 2.3 * s, y + i * 2.3 * c, 0, H1, .35, 1.3, q, {"body", "top", "short"}) end
	m:block(x, y, 2.7, H1, .35, 1.02, q, {"body", "top", "short"})
	m:box("phase", x, y, 1.35, .25, 1, 1.35, q, "phase")
	m:vault(x + 2 * c, y + 2 * s, q, 1.1, .8)
	m:block(x - 2.3 * c, y - 2.3 * s, 0, 1.1, .8, 1.2, q, {"prop", "top", "accent"})
	m:short("Dash through the glowing door", x, y)
end

-- which cell goes where. Small matches use the top left part of the plan, so each 4 x 4 corner has everything
local PLAN = {
	cage = {"BMWGVT", "TVSRXP", "PDGVMB", "RXTSWV", "VWBPDG", "GTVMRS"},
	roof = {"TVMPBW", "RDSTVG", "GWVXPB", "PBRTSV", "XVTWMD", "SGPBVR"},
	yard = {"WGWBTV", "MTDWRP", "SVRPGW", "WPWVTM", "BRVWSD", "TMGWVP"},
	gravity = {"XTVWXP", "DPXSBM", "RVMGTX", "XWBXVS", "TGPVRW", "VXDTXB"},
	jungle = {"TXMVPG", "WPRXSB", "DGVTMX", "SVXBRT", "XMWPVD", "BTGVXW"},
	toys = {"BXRTGV", "GTVBMX", "SPWXBD", "VMDXTR", "XBGVPW", "RWTSXB"},
	ice = {"RVTPRB", "SGRDVW", "WRMVTG", "BPVRXS", "TRWGPM", "VDRBVT"},
	lava = {"XTWXBP", "PXGVXT", "DRXMSV", "SWBXRG", "TXMPVD", "VBVTXR"},
	ship = {"PVTMWB", "XRGVDT", "WSMXPV", "TDVBRG", "VPXTSM", "BGWRVP"},
	arcade = {"TXDVMB", "XWPXRG", "SVXTBP", "MGBRXW", "XTVDPS", "PRSXVT"},
}
local SPAN = {[2] = {4, 4}, [3] = {5, 4}, [4] = {5, 5}, [5] = {6, 5}, [6] = {6, 6}}      -- cells, by number of players
Arena.SPAN, Arena.CELLS = SPAN, CELL

-- a walkway between neighbouring decks of the same height closes the loops upstairs
local function link(m)
	for i, a in m.tops do
		for j = i + 1, #m.tops do
			local b = m.tops[j]
			local dx, dy = b[1] - a[1], b[2] - a[2]
			if a[3] == b[3] and a[3] == H2 and math.sqrt(dx * dx + dy * dy) < 14 then
				local along = math.abs(dx) > math.abs(dy)
				local x0, x1 = math.max(a[1] - a[4], b[1] - b[4]), math.min(a[1] + a[4], b[1] + b[4])
				local y0, y1 = math.max(a[2] - a[5], b[2] - b[5]), math.min(a[2] + a[5], b[2] + b[5])
				if along and y1 - y0 > .8 and x0 - x1 > .4 then m:plat((x0 + x1) / 2, (y0 + y1) / 2, H2, (x0 - x1) / 2, .4, 0, {"prop2", "prop2", "accent"})
				elseif not along and x1 - x0 > .8 and y0 - y1 > .4 then m:plat((x0 + x1) / 2, (y0 + y1) / 2, H2, .4, (y0 - y1) / 2, 0, {"prop2", "prop2", "accent"}) end
			end
		end
	end
end
-- lanes between the cells are always open: places to spawn, and room for whatever drives through
local function lane(m, i) return -m.hx + i * P end
local function laneY(m, j) return -m.hy + j * P end

-- ------------------------------------------------------------------ the ten maps
local MAP = {}
local N = M.Neon
local function pal(t)
	local d = {phase = {RGB(190, 110, 255), N, .45}, short = {RGB(255, 150, 40), N}, stripe = {RGB(235, 240, 255), M.SmoothPlastic}, window = {RGB(60, 90, 120), M.Glass, 0, .2}, hazard = {RGB(255, 60, 40), N},
		dark = {RGB(40, 44, 54), M.Metal}, glass = {RGB(200, 230, 255), M.Glass, .7}, cp = {RGB(255, 150, 40), N}, gem = {RGB(255, 220, 80), N}, warn = {RGB(255, 190, 40), N}, white = {RGB(240, 240, 240), M.SmoothPlastic},
		leaf = {RGB(74, 122, 52), M.Grass}, wood = {RGB(140, 98, 62), M.WoodPlanks}}
	for k, v in t do d[k] = v end
	d.floor, d.ceil = d.floor or d.top, d.ceil or d.dark
	return d
end
local function lamp(m, x, y, z, r) m.lamps[#m.lamps + 1] = {shape = "ball", cf = CF(x, y, z), size = V(r or .5, r or .5, r or .5), slot = "warn"} end
local function strip(m, x, y, hx, hy, z) m.lamps[#m.lamps + 1] = {shape = "box", cf = CF(x, y, z or .02), size = V(2 * hx, 2 * hy, .04), slot = "warn"} end

MAP.cage = {hz = 11, pal = pal({body = {RGB(70, 62, 124), M.Metal}, top = {RGB(98, 90, 164), M.SmoothPlastic}, trim = {RGB(0, 235, 255), N}, accent = {RGB(255, 40, 170), N}, prop = {RGB(72, 44, 120), M.SmoothPlastic}, prop2 = {RGB(30, 74, 120), M.SmoothPlastic},
	floor = {RGB(62, 60, 104), M.SmoothPlastic}}), light = {0, 2.6, RGB(170, 160, 210), RGB(18, 10, 40), .2}}
function MAP.cage.X(m, x, y, k)                  -- an open cage: bars overhead, a jump pad inside, a roof to stand on
	for i = -1, 1, 2 do for j = -1, 1, 2 do m:block(x + i * 2.6, y + j * 2.6, 0, H2 - .3, .25, .25, 0, {"trim", "trim", "trim"}) end end
	for i = -1, 1, 2 do m:plat(x, y + i * 2.6, H2, 2.9, .7) end
	m:plat(x + 2.2, y, H2, .7, 1.9)
	m:hang({{x - 2.4, y - 2.2, 4.7}, {x - 2.4, y + 2.2, 4.7}})
	m:hang({{x + 2.4, y + 2.2, 4.7}, {x + 2.4, y - 2.2, 4.7}})
	m:bounce(x - .8, y, 0, 7.6)
	m.tops[#m.tops + 1] = {x, y - 2.6, H2, 2.9, .7}
	m.tops[#m.tops + 1] = {x, y + 2.6, H2, 2.9, .7}
	for h = 4, 6, 1 do m.art:box({x + 2.6, y, h}, {.05, 2.4, .05}, if h > 3 then "accent" else "trim") end
end
function MAP.cage.after(m)                                              -- barred walls slam down along two lanes, with a doorway at every cell
	for k, j in {1, m.cy - 1} do
		for i = 0, m.cx - 2 do
			local b = m:wall(lane(m, i + 1), laneY(m, j), 0, 4.4, 6, 0, .12)
			m:move(b, function() return 0, 0, 0 end, .1, during, warning)
			strip(m, lane(m, i + 1), laneY(m, j), 3, .2)
		end
	end
	for i = 0, m.cx do for j = 0, m.cy, m.cy do m.art:box({lane(m, i), laneY(m, j) * .995, 5.5}, {.1, .1, 5.5}, if i % 2 == 0 then "trim" else "accent") end end
	for i = 1, m.cx - 1 do m.art:ring({lane(m, i), 0, 10.4}, 2.2, .1, if i % 2 == 0 then "trim" else "accent", 0, 16, true) end
end

MAP.roof = {hz = 13, pal = pal({body = {RGB(118, 84, 72), M.Brick}, top = {RGB(120, 118, 116), M.Concrete}, trim = {RGB(214, 206, 190), M.Limestone}, accent = {RGB(255, 120, 60), N}, prop = {RGB(150, 156, 160), M.DiamondPlate}, prop2 = {RGB(90, 110, 124), M.Metal},
	floor = {RGB(92, 90, 88), M.Concrete}, ceil = {RGB(150, 190, 235), M.Glass, .85}, sky = {RGB(46, 58, 92), M.Glass, .55}, sign1 = {RGB(255, 80, 120), N}, sign2 = {RGB(80, 220, 255), N}}), light = {18.4, 2.6, RGB(140, 124, 130), RGB(120, 90, 110), .24}, open = true}
function MAP.roof.X(m, x, y)                     -- a crane whose load sweeps right round when the horn sounds
	m:block(x, y, 0, 9, .45, .45, 0, {"warn", "warn", "warn"})
	m:block(x - 2.4, y - 2.2, 0, 1.1, 1, .8, 0, {"prop", "top", "accent"})
	m:climb(x + .65, y, 0, 9.3, 0, .5)
	m:plat(x - .85, y, 9.3, 1.3, 1.3)
	local function turn(t) local on, u = during(t) return if on then 2 * pi * u * u * (3 - 2 * u) else 0 end
	local b = m:box("solid", x, y, 4.6, 5.6, .5, .6, pi / 2, "pad")
	b.look = {"accent", "prop", "warn"}
	b.ext = 0
	m:move(b, function(t) return 0, 0, 0, turn(t) end, 6)
	m:pushes(b)
	for i = 0, 11 do local a = i * pi / 6 lamp(m, x + 5.6 * cos(a), y + 5.6 * sin(a), .1, .4) end
end
function MAP.roof.after(m)
	for i = 0, m.cx - 1 do for s = -1, 1, 2 do
		m.art:box({lane(m, i) + 4.5, s * (m.hy - .1), 8.2 + (i % 2)}, {2.6, .06, .9}, if (i + s) % 2 == 0 then "sign1" else "sign2")
		m.art:box({lane(m, i) + 4.5, s * (m.hy - .05), 8.2 + (i % 2)}, {2.8, .04, 1.1}, "dark")
	end end
end

MAP.yard = {hz = 11, pal = pal({body = {RGB(150, 60, 46), M.CorrodedMetal}, top = {RGB(128, 126, 122), M.DiamondPlate}, trim = {RGB(240, 192, 48), M.SmoothPlastic}, accent = {RGB(255, 170, 50), N}, prop = {RGB(44, 92, 128), M.CorrodedMetal}, prop2 = {RGB(110, 116, 120), M.Metal},
	floor = {RGB(104, 98, 92), M.Pebble}, rail = {RGB(160, 150, 140), M.Metal, 0, .2}}), light = {19, 2.2, RGB(130, 120, 116), RGB(90, 80, 86), .3}}
function MAP.yard.W(m, x, y)                     -- a parked freight car: run along it, slide under it, cross the roof
	m:box("wall", x, y, 2.3, 3.5, 1.3, 1.1, 0, "train")
	for s = -1, 1, 2 do m:block(x + s * 2.9, y, 0, 1.2, .3, 1.2, 0, {"dark", "dark", "dark"}) end
	m:climb(x + 3.7, y, 0, H1, 0, .8)
	m:vault(x - 1, y + 2.6, 0, .8, .9)
	m.tops[#m.tops + 1] = {x, y, H1, 3.5, 1.3}
end
function MAP.yard.after(m)
	for k, j in {1, m.cy - 1} do
		local dir, y = if k == 1 then 1 else -1, laneY(m, j)
		local far = m.hx + 14
		for c = 0, 2 do
			local b = m:box("wall", 0, y, 1.35, 2.6, .72, 1.05, 0, "train")
			m:move(b, function(t)
				local on, u = during(t)
				return if on then dir * (-far + 2 * far * u - c * 5.5) else dir * -(far + 40), 0, 0
			end, far + 20)
			m:pushes(b)
		end
		for s = -1, 1, 2 do m.art:box({0, y + s * .55, .06}, {m.hx, .06, .06}, "rail") end
		for i = -m.hx + 1, m.hx - 1, 1.6 do m.art:box({i, y, .02}, {.16, .85, .03}, "wood") end
		for s = -1, 1, 2 do
			m.art:box({s * (m.hx - .02), y, 1.6}, {.06, 1.1, 1.6}, "dark")
			lamp(m, s * (m.hx - .4), y + 1.25, 3.4, .6)
		end
		strip(m, 0, y, m.hx, .3)
	end
end

MAP.gravity = {hz = 12, pal = pal({body = {RGB(214, 220, 228), M.SmoothPlastic}, top = {RGB(168, 178, 192), M.SmoothPlastic}, trim = {RGB(90, 200, 255), N}, accent = {RGB(170, 90, 255), N}, prop = {RGB(120, 134, 156), M.Metal}, prop2 = {RGB(236, 240, 246), M.SmoothPlastic},
	floor = {RGB(148, 158, 172), M.Metal}, ceil = {RGB(148, 158, 172), M.Metal}}), light = {0, 2.4, RGB(150, 156, 176), RGB(26, 30, 60), .15}}
function MAP.gravity.X(m, x, y, k)               -- pads that turn you over, on the floor and on the ceiling
	m:flip(x, y, .12)
	m:flip(x + 2.4, y + 2.4, m.hz - .12, 1.1, 1.1)
	m:block(x - 2.6, y - 2.2, 0, 1, .8, 1, 0, {"prop", "top", "accent"})
	m:block(x - 2.4, y + 1.8, m.hz - 1, m.hz, .4, 1.6, 0, {"prop", "top", "accent"})
	m:block(x + 1.6, y - 2.2, m.hz - 1.1, m.hz, 1.4, .4, 0, {"prop", "top", "accent"})
end
function MAP.gravity.after(m)                    -- the ceiling is a running track of its own
	for i = 1, m.cx - 1 do for j = 1, m.cy - 1 do
		if (i + j) % 2 == 0 then m:block(lane(m, i), laneY(m, j), m.hz - 2.2, m.hz, .5, .5, .78, {"prop2", "accent", "accent"}) end
	end end
	for i = 0, m.cx do strip(m, lane(m, i), 0, .06, m.hy) end
	for i = 0, m.cx - 1 do lamp(m, lane(m, i) + 4.5, m.hy - .5, 11.4, .5) lamp(m, lane(m, i) + 4.5, .5 - m.hy, 11.4, .5) end
end

MAP.jungle = {hz = 13, pal = pal({body = {RGB(136, 132, 108), M.Cobblestone}, top = {RGB(108, 134, 74), M.Grass}, trim = {RGB(176, 168, 138), M.Slate}, accent = {RGB(255, 176, 66), N}, prop = {RGB(124, 118, 98), M.Cobblestone}, prop2 = {RGB(128, 96, 62), M.WoodPlanks},
	floor = {RGB(92, 120, 64), M.Grass}, ceil = {RGB(60, 96, 58), M.LeafyGrass}, vine = {RGB(70, 128, 52), M.Grass}, log = {RGB(110, 78, 50), M.Wood}}), light = {13.6, 2.6, RGB(118, 132, 104), RGB(110, 130, 100), .34}}
function MAP.jungle.X(m, x, y, k)                -- a hanging log that swings hard once it is let go
	local up = k % 2 == 0
	for s = -1, 1, 2 do m:block(if up then x else x + s * 3.2, if up then y + s * 3.2 else y, 0, 8.4, .3, .3, 0, {"prop", "prop", "trim"}) end
	m:plat(x, y, 8.6, if up then .5 else 3.6, if up then 3.6 else .5)
	m:climb(if up then x else x + 3.7, if up then y + 3.7 else y, 0, 8.6, if up then pi / 2 else 0, .6)
	local L = 6.4
	local function a(t) local on, u = during(t) return if on then 1.02 * sin(2 * pi * 2 * u) * hump(u) else 0 end
	local b = m:box("solid", x, y, 8.6, if up then .5 else 1.7, if up then 1.7 else .5, .5, 0, "log")
	b.look = {"log", "log", "vine"}
	m:move(b, function(t) local q = a(t) return if up then L * sin(q) else 0, if up then 0 else L * sin(q), -L * cos(q) end, L)
	m:pushes(b)
	b.ropes = {x, y, 8.4}
	strip(m, x, y, if up then 4.4 else 1.7, if up then 1.7 else 4.4)
	m:anchor(x, y, 10.6)
end
function MAP.jungle.after(m)
	for i = 0, m.cx * 2 - 1 do for s = -1, 1, 2 do
		local x = -m.hx + (i + .5) * 4.5
		m.art:cyl({x, s * (m.hy - .15), 9.4 - i % 3}, .09, 3.4 + i % 3, "vine", 6 + 1)
		m.art:ball({x + 1, s * (m.hy - .4), 12.2}, 1.5, "leaf", 6, 4, .6)
		if i % 3 == 0 then m.art:ball({x, s * (m.hy - .7), .3}, .8, "leaf") end
	end end
end

MAP.toys = {hz = 12, pal = pal({body = {RGB(232, 72, 62), M.SmoothPlastic}, top = {RGB(255, 206, 60), M.SmoothPlastic}, trim = {RGB(250, 250, 250), M.SmoothPlastic}, accent = {RGB(60, 150, 240), M.SmoothPlastic}, prop = {RGB(64, 172, 92), M.SmoothPlastic}, prop2 = {RGB(74, 132, 226), M.SmoothPlastic},
	floor = {RGB(196, 154, 108), M.WoodPlanks}, ceil = {RGB(150, 200, 236), M.SmoothPlastic}, dark = {RGB(240, 140, 50), M.SmoothPlastic}, wallA = {RGB(120, 184, 226), M.SmoothPlastic}}), light = {13, 2.6, RGB(150, 146, 142), RGB(150, 150, 156), .12}}
function MAP.toys.X(m, x, y, k)                  -- giant blocks that rise out of the floor
	for i, q in {{-1.9, -1.7, H1}, {1.7, 1.6, 2.3}, {-1.8, 1.8, 1.2}} do
		local h = q[3]
		local b = m:block(x + q[1], y + q[2], 0, h, 1.3, 1.3, 0, ({{"prop", "top", "trim"}, {"accent", "trim", "top"}, {"body", "top", "trim"}})[(i + k) % 3 + 1])
		m:move(b, function(t) local on, u = during(t) return 0, 0, (if on then hump(u) else 0) * h - h + .02 end)
		strip(m, x + q[1], y + q[2], 1.35, 1.35, .05)
	end
	m:vault(x + 2.4, y - 2.2, .5, 1)
end
function MAP.toys.after(m)                       -- a toy train that never stops, on its track along the wall
	local rx, ry = m.hx - 1, m.hy - 1
	local L = 4 * (rx + ry)
	local function at(s)
		s %= L
		if s < 2 * rx then return -rx + s, -ry, 0 elseif s < 2 * rx + 2 * ry then return rx, -ry + s - 2 * rx, pi / 2
		elseif s < 4 * rx + 2 * ry then return rx - (s - 2 * rx - 2 * ry), ry, pi end
		return -rx, ry - (s - 4 * rx - 2 * ry), -pi / 2
	end
	for c = 0, 2 do
		local b = m:box("solid", 0, 0, .75, 1.1, .75, .55, 0, "pad")
		b.look = {({"body", "accent", "prop"})[c + 1], "top", "trim"}
		m:move(b, function(t) local x, y, a = at(5 * t + 400 - c * 2.6) return x, y, 0, a end, m.hx + m.hy)
	end
	for s = -1, 1, 2 do
		m.art:box({0, s * ry, .04}, {rx, .5, .04}, "dark")
		m.art:box({s * rx, 0, .04}, {.5, ry, .04}, "dark")
		m.art:ball({s * (m.hx - 1.5), m.hy - 1.5, 10.4}, 1.1, "body")
		m.art:ball({s * (m.hx - 1.5), 1.5 - m.hy, 10.4}, 1.1, "accent")
	end
end

MAP.ice = {hz = 11, pal = pal({body = {RGB(150, 200, 232), M.Ice, 0, .15}, top = {RGB(206, 234, 248), M.Ice, 0, .1}, trim = {RGB(236, 250, 255), M.Glacier}, accent = {RGB(110, 220, 255), N}, prop = {RGB(120, 176, 220), M.Ice, .1, .2}, prop2 = {RGB(170, 214, 240), M.Glacier},
	floor = {RGB(222, 236, 246), M.Snow}, dark = {RGB(92, 142, 190), M.Ice, 0, .2}, ice = {RGB(140, 214, 250), M.Ice, .1, .3}}), light = {15, 2.6, RGB(140, 156, 176), RGB(150, 176, 200), .28}, ice = true}
function MAP.ice.X(m, x, y, k)                   -- a frozen pond between two slides
	MAP.ice.pond(m, x, y, 3.4, 1.4)
	for s = -1, 1, 2 do
		m:ramp(x + s * .6, y + s * 2.4, 0, H1, 5, .9, if s > 0 then 0 else pi).ice = true
		m:plat(x + s * 3.3, y + s * 2.4, H1, .5, .9)
	end
end
function MAP.ice.pond(m, x, y, hx, hy) local b = m:box("solid", x, y, .03, hx, hy, .03, 0, "pad") b.look, b.ice = {"ice", "ice", "trim"}, true end
function MAP.ice.after(m)
	for i = 1, m.cx - 1 do MAP.ice.pond(m, lane(m, i), 0, .85, m.hy) end
	for i = 0, m.cx * 3 - 1 do
		local x = -m.hx + (i + .5) * 3
		for s = -1, 1, 2 do m.art:box({x, s * (m.hy - .5), 10.2 - (i * 7 % 3) * .3}, {.3, .3, .8 + (i * 5 % 4) * .3}, "trim", i, nil, nil, 9) end
	end
	for i = 0, m.cx - 1 do for s = -1, 1, 2 do lamp(m, lane(m, i) + 4.5, s * (m.hy - .4), 7.6, .7) end end
end

MAP.lava = {hz = 12, pal = pal({body = {RGB(86, 78, 76), M.CorrodedMetal}, top = {RGB(120, 114, 110), M.DiamondPlate}, trim = {RGB(255, 140, 40), N}, accent = {RGB(255, 90, 30), N}, prop = {RGB(112, 82, 66), M.CorrodedMetal}, prop2 = {RGB(74, 74, 80), M.Metal},
	floor = {RGB(88, 78, 76), M.Basalt}, lava = {RGB(255, 110, 30), M.CrackedLava}}), light = {0, 2.5, RGB(180, 140, 120), RGB(60, 26, 16), .3}}
function MAP.lava.X(m, x, y, k)                  -- lifts between all three heights
	for s = -1, 1, 2 do
		local b = m:plat(x + s * 1.9, y + s * 1.5, 0, 1.3, 1.3, 0, {"prop", "top", "trim"})
		m:move(b, function(t) return 0, 0, 3.6 + 3.2 * sin(2 * pi * (t / 9 + k * .23 + s * .25)) end)
		for q = -1, 1, 2 do m.art:box({x + s * 1.9 + q * 1.5, y + s * 1.5, 3.6}, {.07, .07, 3.6}, "dark") end
	end
	m:block(x + 2, y - 2.2, 0, 1.1, .9, .7, 0, {"prop", "top", "accent"})
end
function MAP.lava.after(m)
	local b = m:box("bounce", 0, 0, -.35, m.hx, m.hy, .3, 0, "lava")
	b.look, b.power, b.lava = {"lava", "lava", "lava"}, 4.6, true
	m:move(b, function(t) local on, u = during(t) return 0, 0, if on then 1.7 * hump(u) else 0 end)
	for i = 1, m.cx - 1 do strip(m, lane(m, i), 0, .12, m.hy) end
	for i = 0, m.cx - 1 do for s = -1, 1, 2 do
		m.art:cyl({lane(m, i) + 4.5, s * (m.hy - .3), 7}, .35, 5, "prop", 8)
		m.art:box({lane(m, i) + 2, s * (m.hy - .06), 6}, {.5, .05, 5}, "lava")
	end end
end

MAP.ship = {hz = 14, pal = pal({body = {RGB(124, 82, 50), M.WoodPlanks}, top = {RGB(166, 118, 74), M.WoodPlanks}, trim = {RGB(214, 176, 88), M.Metal, 0, .1}, accent = {RGB(255, 190, 80), N}, prop = {RGB(138, 92, 56), M.WoodPlanks}, prop2 = {RGB(98, 66, 42), M.Wood},
	floor = {RGB(150, 106, 66), M.WoodPlanks}, dark = {RGB(74, 50, 34), M.Wood}, sail = {RGB(236, 228, 206), M.Fabric}, ceil = {RGB(96, 150, 200), M.Glass, .8}, rope = {RGB(196, 168, 118), M.Fabric}}), light = {17.6, 2.6, RGB(138, 128, 120), RGB(140, 130, 130), .22}, open = true}
function MAP.ship.X(m, x, y, k)                  -- a mast: climb it, or duck when the boom comes round
	m:block(x, y, 0, 12, .4, .4, 0, {"prop2", "prop2", "trim"})
	m:climb(x - .6, y, 0, 9.3, pi, .5)
	m:plat(x + 1.2, y, 9.3, 1.6, 1.6)
	m:anchor(x + 1.2, y, 11.4)
	local b = m:box("solid", x, y, 1.75, 4.1, .28, .5, 0, "log")
	b.look = {"prop2", "prop2", "trim"}
	m:move(b, function(t) local on, u = during(t) return 0, 0, 0, pi / 4 + (if on then 4 * pi * u * u * (3 - 2 * u) else 0) end, 4.4)
	m:pushes(b)
	m.art:box({x, y + .5, 10.8}, {2.6, .05, 1.1}, "sail")
	for i = 0, 9 do local a = i * pi / 5 lamp(m, x + 4 * cos(a), y + 4 * sin(a), .06, .3) end
end
function MAP.ship.after(m)
	for i = 0, m.cx - 1 do for s = -1, 1, 2 do
		m.art:cyl({lane(m, i) + 4.5, s * (m.hy - .25), 1.4}, .35, .6, "dark", 8, nil, "y")
		m.art:box({lane(m, i) + 4.5, s * (m.hy - .1), 9.5}, {3, .06, 2.4}, "sail")
		lamp(m, lane(m, i), s * (m.hy - .4), 6, .5)
	end end
	for i = 1, m.cx - 1 do m.art:tube({{lane(m, i), -m.hy, 12}, {lane(m, i), 0, 10.6}, {lane(m, i), m.hy, 12}}, .06, "rope") end
end

MAP.arcade = {hz = 11, pal = pal({body = {RGB(72, 76, 116), M.SmoothPlastic}, top = {RGB(100, 104, 150), M.SmoothPlastic}, trim = {RGB(80, 255, 170), N}, accent = {RGB(255, 60, 200), N}, prop = {RGB(48, 60, 130), M.SmoothPlastic}, prop2 = {RGB(110, 40, 120), M.SmoothPlastic},
	floor = {RGB(62, 62, 96), M.Carpet}, px1 = {RGB(255, 220, 60), N}, px2 = {RGB(80, 180, 255), N}, px3 = {RGB(255, 80, 90), N}}), light = {0, 2.6, RGB(164, 168, 205), RGB(12, 24, 34), .2}}
function MAP.arcade.X(m, x, y, k)                -- one set of walls goes, the other comes
	local function not_on(t) return not during(t) end
	for i, q in {{-1.9, 0, pi / 2, during}, {1.9, 0, pi / 2, not_on}, {0, 2.4, 0, during}, {0, -2.4, 0, not_on}} do
		m:move(m:wall(x + q[1], y + q[2], 0, 4.2, 4, q[3], .2), function() return 0, 0, 0 end, .1, q[4], warning)
	end
	m:move(m:plat(x, y, H1, 1.5, 1.5, 0, {"prop2", "top", "trim"}), function() return 0, 0, 0 end, .1, if k % 2 == 0 then during else not_on, warning)
	strip(m, x, y, 2.2, .1) strip(m, x, y, .1, 2.2)
end
function MAP.arcade.after(m)
	local pic = {"0011100", "0101010", "1111111", "1011101", "0100010"}      -- a little invader of our own
	for i = 0, m.cx - 1 do for s = -1, 1, 2 do
		local c = "px" .. (i + (if s > 0 then 1 else 0)) % 3 + 1
		for r, row in pic do for q = 1, 7 do if row:sub(q, q) == "1" then m.art:box({lane(m, i) + 4.5 + (q - 4) * .5, s * (m.hy - .06), 8.6 - r * .5}, {.22, .05, .22}, c) end end end
	end end
	for i = 1, m.cx - 1 do for j = 1, m.cy - 1 do m.art:box({lane(m, i), laneY(m, j), .02}, {.5, .5, .03}, "px" .. (i + j) % 3 + 1) end end
end
Arena.MAPS = MAP

function Arena.build(key, players)
	local def, span = MAP[key], SPAN[math.clamp(players, 2, 6)]
	local cx, cy = span[1], span[2]
	local m = A.new(cx * P / 2, cy * P / 2, def.hz)
	m.key, m.cx, m.cy, m.pal, m.light, m.ice, m.open, m.players = key, cx, cy, def.pal, def.light, def.ice, def.open, players
	m:room(nil)
	for j = 0, cy - 1 do
		for i = 0, cx - 1 do
			local c = PLAN[key][j + 1]:sub(i + 1, i + 1)
			local f = def[c] or CELL[c]
			f(m, lane(m, i) + P / 2, laneY(m, j) + P / 2, i + j)
		end
	end
	if def.after then def.after(m) end
	link(m)
	-- where rounds start: the tagger in the middle, the runners as far off as the lanes allow
	local mid = {lane(m, cx // 2), laneY(m, cy // 2)}
	local all = {}
	for i = 0, cx do for j = 0, cy do
		local x, y = math.clamp(lane(m, i), -m.hx + 1.6, m.hx - 1.6), math.clamp(laneY(m, j), -m.hy + 1.6, m.hy - 1.6)
		all[#all + 1] = {x, y, (x - mid[1]) ^ 2 + (y - mid[2]) ^ 2}
	end end
	m.start = {pos = {mid[1], mid[2], 0}, yaw = 0, r = 0}
	m.spawns = {}
	for k = 1, 5 do                                -- furthest first, and away from each other
		local best, score
		for _, q in all do
			local near = 1e9
			for _, s in m.spawns do near = math.min(near, (q[1] - s.pos[1]) ^ 2 + (q[2] - s.pos[2]) ^ 2) end
			local v = math.min(q[3], near * 1.4)
			if not score or v > score then best, score = q, v end
		end
		m.spawns[k] = {pos = {best[1], best[2], 0}, yaw = math.atan2(-best[2], -best[1]), r = 0}
	end
	m.cps = {m.start}
	return m
end
return Arena
