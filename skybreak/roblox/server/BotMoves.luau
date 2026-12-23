--!nocheck
-- How a bot carries out one movement link, by pressing the same buttons a player has. The tool that makes the maps' links
-- (tools/botnav.luau) proves each one with this very code, so what is in the data really works.
-- Kinds: w walk or vault, j jump, d double jump, s slide, c climb, h swing along bars, g grind a rail, r wall run, b jump pad
local D = {R = 1.05}
D.LIMIT = {w = 2.2, j = 2.4, d = 3, s = 3, c = 5, h = 7, g = 6, r = 5, b = 5}
-- the thing a link uses: where to go first, and which way to move along it
function D.via(m, kind, i, dir)
	if kind == "h" or kind == "g" then
		local r = m.rails[i]
		local n = #r.pts
		local a, b, e = r.pts[if dir > 0 then 1 else n], r.pts[if dir > 0 then 2 else n - 1], r.pts[if dir > 0 then n else 1]
		return {x = a[1], y = a[2], z = a[3], ex = e[1], ey = e[2], rail = r, dir = dir, dx = b[1] - a[1], dy = b[2] - a[2]}
	end
	local b = m.boxes[i]
	if kind == "r" then                            -- dir: 1, -1 along the front side, 2, -2 along the back
		local s, side = if dir > 0 then 1 else -1, if math.abs(dir) == 1 then 1 else -1
		local ox, oy = -b.s * side * (b.hy + .75), b.c * side * (b.hy + .75)
		return {x = b.x - b.c * s * (b.hx - .4) + ox, y = b.y - b.s * s * (b.hx - .4) + oy, dx = b.c * s, dy = b.s * s, nx = -b.s * side, ny = b.c * side, len = b.hx * 2 - 1}
	elseif kind == "c" then return {x = b.x - b.c * (b.hx + .7), y = b.y - b.s * (b.hx + .7), dx = b.c, dy = b.s, top = b.z + b.hz}
	else return {x = b.x, y = b.y} end
end
-- o: the link's own memory {t, stage}. to: {x, y, z}. Fills inp in
function D.press(p, inp, kind, to, v, o)
	inp:clear()
	inp.sprint = true
	inp.held = true
	o.t += 1 / 60
	local gx, gy = to.x, to.y
	local foot = p.z - p.H
	if v and not o.on then                         -- first to the start of the bars, wall, pad...
		local d = math.sqrt((v.x - p.x) ^ 2 + (v.y - p.y) ^ 2)
		gx, gy = v.x, v.y
		if kind == "h" or kind == "g" then
			if p.state == "bars" or p.state == "rail" then o.on = true
			elseif p.state == "ground" and d < 1.7 then inp.jump = true o.up = o.t
			elseif p.state == "air" and o.up and o.t - o.up > .28 and p.djump > 0 and foot < v.z - 2.2 and not o.two then inp.jump = true o.two = true end
		elseif d < (if kind == "b" then .35 else .5) or kind == "b" and p.state == "air" and p.vu > 11 then
			o.on, o.at = true, o.t
			if kind == "r" then inp.jump = true end
		elseif kind == "c" and p.state == "scale" then o.on, o.at = true, o.t end
	end
	local dx, dy = gx - p.x, gy - p.y
	if v and o.on then
		dx, dy = to.x - p.x, to.y - p.y
		if kind == "h" or kind == "g" then
			if p.state == "bars" then
				local q = v.rail:nearest(p.x, p.y, p.z + 1.22)
				local at = v.rail:at(q[2])[2]
				dx, dy = at[1] * v.dir, at[2] * v.dir
				o.left = o.t
			elseif p.state == "rail" then o.left = o.t end
		elseif kind == "c" and foot < v.top - .05 then dx, dy = v.dx, v.dy
		elseif kind == "r" then
			local along = (p.x - v.x) * v.dx + (p.y - v.y) * v.dy
			if o.t - o.at < .1 then inp.jump = false end
			if along < v.len - .6 and not o.off then
				dx, dy = v.dx - v.nx * .45, v.dy - v.ny * .45
			else
				if p.state == "wall" and not o.off then inp.jump = true end
				o.off = true
			end
		end
	end
	local d = math.sqrt(dx * dx + dy * dy)
	if d > .02 then inp.wx, inp.wy = dx / d, dy / d end
	if kind ~= "w" and kind ~= "s" and p.state == "air" and d < .6 and o.t > .3 then inp.wx, inp.wy = dx, dy end      -- above the spot: come down on it
	if (kind == "j" or kind == "d") and not o.up then
		local sp = p:speed()
		if p.state == "ground" and (sp > 5 and (p.vx * dx + p.vy * dy) / math.max(.1, sp * d) > .85 or o.t > .3 or to.z > foot + .6 and o.t > .12) then inp.jump = true o.up = o.t end
	elseif kind == "d" and not o.two and p.state == "air" and p.vu < 1.5 then inp.jump = true o.two = true
	elseif kind == "s" then
		if p.sliding then inp.slide_held = true
		elseif p.state == "ground" and p:speed() > 6 and o.t > .1 and not o.slid then inp.slide = true inp.slide_held = true o.slid = true end
	end
end
function D.there(p, to)
	return p.state == "ground" and not p.sliding and (p.x - to.x) ^ 2 + (p.y - to.y) ^ 2 < D.R ^ 2 and math.abs(p.z - p.H - to.z) < .5
end
-- links are kept as short text: see tools/botnav.luau
local A64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VAL = {}
for i = 1, 64 do VAL[A64:byte(i)] = i - 1 end
function D.pack(n) return A64:sub(n // 64 + 1, n // 64 + 1) .. A64:sub(n % 64 + 1, n % 64 + 1) end
function D.read(text)                            -- -> nodes {x, y, z, out = {{to, kind, cost, feature, dir}}}
	local i, nodes = 1, {}
	local function n() local a, b = text:byte(i, i + 1) i += 2 return VAL[a] * 64 + VAL[b] end
	for k = 1, n() do nodes[k] = {x = n() / 50 - 40, y = n() / 50 - 40, z = n() / 100, out = {}} end
	for _, q in nodes do
		for _ = 1, n() do
			local kind = text:sub(i, i)
			i += 1
			local l = {n(), kind, VAL[text:byte(i)] / 10}
			i += 1
			if kind:find("[chgrb]") then l[4], l[5] = n(), VAL[text:byte(i)] - 2 i += 1 end
			table.insert(q.out, l)
		end
	end
	return nodes
end
return D
