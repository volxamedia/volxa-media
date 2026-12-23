--!nocheck
-- Collects simple shapes for the level art. The drawing code in Art is generated from the Blender game and calls
-- box, cyl, ball, ring... with the same arguments; here each becomes one or a few Roblox parts.
-- Everything is in the game's own units: metres, Z up. Build converts to studs.
local Parts = {}
Parts.__index = Parts
local TAU = math.pi * 2
local V, CF = Vector3.new, CFrame.new

function Parts.new()
	return setmetatable({list = {}}, Parts)
end

function Parts:put(shape, cf, size, slot)
	self.list[#self.list + 1] = {shape = shape, cf = cf, size = size, slot = slot}
end

local function rz(a) return CFrame.fromAxisAngle(V(0, 0, 1), a) end
local function ry(a) return CFrame.fromAxisAngle(V(0, 1, 0), a) end
local function rx(a) return CFrame.fromAxisAngle(V(1, 0, 0), a) end
local UP = ry(-math.pi / 2)                      -- a cylinder's length runs along its own X

-- two wedges back to back: a gable roof, or the chisel tip of a crystal
function Parts:roof(cf, hx, hy, hz, mat)
	local tip = CFrame.fromMatrix(Vector3.zero, V(1, 0, 0), V(0, 0, 1), V(0, -1, 0))      -- wedge Y is up here
	for s = -1, 1, 2 do
		self:put("wedge", cf * CF(0, s * hy / 2, 0) * rz(if s > 0 then 0 else math.pi) * tip, V(2 * hx, 2 * hz, hy), mat)
	end
end

function Parts:window(cf, hx, hy, hz)
	self:put("box", cf, V(2 * hx, 2 * hy, 2 * hz), "window")
	local floors, lit = math.floor(2 * hz / 2.6), 0
	for i = 1, floors do                           -- lit floors, then ribs that cut them into windows
		local r = math.sin(i * 12.9898 + cf.X * 3.7 + cf.Y * 1.3) * 43758.5453
		r -= math.floor(r)
		if r < .42 and lit < 9 then
			lit += 1
			self:put("box", cf * CF(0, 0, hz - i * 2.6 + 1), V(2 * hx + .1, 2 * hy + .1, .95), if r < .07 then "accent" else "trim")
		end
	end
	if lit > 0 then
		for a = -1, 1 do
			self:put("box", cf * CF(a * hx * .62, 0, 0), V(hx * .3, 2 * hy + .2, 2 * hz), "window")
			self:put("box", cf * CF(0, a * hy * .62, 0), V(2 * hx + .2, hy * .3, 2 * hz), "window")
		end
	end
end

function Parts:box(c, h, mat, yaw, top, sl, taper)
	local hx, hy, hz = math.abs(h[1]), math.abs(h[2]), math.abs(h[3])
	local cf = CF(c[1], c[2], c[3]) * rz(yaw or 0)
	if taper and (taper < .2 or taper > 5) then
		if taper > 5 then hx, hy, cf = hx * taper, hy * taper, cf * rx(math.pi) end
		return self:roof(cf, hx, hy, hz, mat)
	end
	if sl and sl ~= 0 then                         -- parts cannot shear, so a ramp is a tilted slab
		local a = math.atan(sl)
		cf, hx, hz = cf * ry(-a), hx / math.cos(a), hz * math.cos(a)
	end
	if mat == "window" then
		if hz < 1 then self:put("box", cf, V(2 * hx, 2 * hy, 2 * hz), "trim") else self:window(cf, hx, hy, hz) end
	else
		self:put("box", cf, V(2 * hx, 2 * hy, 2 * hz), mat)
	end
	if top then self:put("box", cf * CF(0, 0, hz), V(2 * hx, 2 * hy, .05), top) end
end

-- slab with a lit rim around the edge you can stand on
function Parts.platform(m, b, body, top, trim, edge)
	local a, under, e = math.atan(b.sl), b.role == "ceil", 2 * (edge or .07)
	local k, s = math.cos(a), if under then -1 else 1
	local cf = CF(b.x, b.y, b.z) * rz(b.yaw) * ry(-a)
	local lx, ly, lz = 2 * b.hx / k, 2 * b.hy, 2 * b.hz * k
	m:put("box", cf, V(lx, ly, lz - .08), body or "body")
	m:put("box", cf * CF(0, 0, s * (lz / 2 - .10)), V(lx + 2 * e, ly + 2 * e, .12), trim or "trim")
	m:put("box", cf * CF(0, 0, s * (lz / 2 - .03)), V(lx, ly, .06), top or "top")
end

function Parts:cyl(c, r, h, mat, n, r2, axis, yaw, cap, top)
	r2, n = r2 or r, n or 10
	local cf = CF(c[1], c[2], c[3])
	if n == 6 and (axis == nil or axis == "z") then      -- crystals: square prisms with a chisel tip
		cf *= rz(c[1] * 1.7 + c[2] * 2.3)
		if r2 < .1 then return self:roof(cf, r * .8, r * .8, h, mat) end
		if r2 == r then return self:put("box", cf, V(1.6 * r, 1.6 * r, 2 * h), mat) end
	end
	cf *= if axis == "x" then rz(yaw or 0) elseif axis == "y" then rz((yaw or 0) + math.pi / 2) else UP
	local steps = if math.abs(r2 - r) < .01 then 1 elseif math.max(r, r2) > 4 then 5 else 3
	for i = 1, steps do                            -- a cone is a few steps
		local u = (i - .5) / steps
		local d = 2 * (r + (r2 - r) * u)
		self:put("cyl", cf * CF(-h + 2 * h * u, 0, 0), V(2 * h / steps, d, d), mat)
	end
	if top then self:put("cyl", cf * CF(h, 0, 0), V(.05, 1.98 * r2, 1.98 * r2), top) end
end

function Parts:ball(c, r, mat, n, m, squash)
	self:put("ball", CF(c[1], c[2], c[3]), V(2 * r, 2 * r, 2 * r * (squash or 1)), mat)
end

local function rod(self, a, b, r, mat)
	local d = b - a
	if d.Magnitude < 1e-3 then return end
	local x = d.Unit
	local y = (if math.abs(x.Z) < .95 then V(0, 0, 1) else V(1, 0, 0)):Cross(x).Unit
	self:put("cyl", CFrame.fromMatrix((a + b) / 2, x, y, x:Cross(y)), V(d.Magnitude + r * .6, 2 * r, 2 * r), mat)
end

function Parts:tube(pts, r, mat, n, closed)
	local a = V(pts[1][1], pts[1][2], pts[1][3])
	local first, dir = a, nil
	for i = 2, #pts + (if closed then 1 else 0) do
		local q = pts[(i - 1) % #pts + 1]
		local b = V(q[1], q[2], q[3])
		local nx = pts[i % #pts + 1]
		local after = if i < #pts then V(nx[1], nx[2], nx[3]) - b else nil
		-- straight stretches become one long part
		if not after or after.Magnitude < 1e-3 or (b - a).Magnitude < 1e-3 or after.Unit:Dot((b - a).Unit) < .9995 then
			rod(self, a, b, r, mat)
			a = b
		end
	end
end

function Parts:ring(c, R, r, mat, yaw, n, flat, tilt)
	local pts = {}
	yaw, tilt = yaw or 0, tilt or 0
	n = math.min(n or 20, if R < 1.2 then 10 elseif R < 4 then 16 else 24)
	for i = 0, n - 1 do
		local a = TAU * i / n
		if flat then
			pts[i + 1] = {c[1] + R * math.cos(a), c[2] + R * math.sin(a), c[3]}
		else
			local l, z = R * math.cos(a), R * math.sin(a)
			local f = z * math.sin(tilt)
			z *= math.cos(tilt)
			pts[i + 1] = {c[1] - l * math.sin(yaw) + f * math.cos(yaw), c[2] + l * math.cos(yaw) + f * math.sin(yaw), c[3] + z}
		end
	end
	self:tube(pts, r, mat, 6, true)
end

function Parts:gear(c, R, h, mat, trim, teeth, yaw, upright)
	teeth = teeth or 12
	local cf = CF(c[1], c[2], c[3])
	cf *= if upright then rz(yaw or 0) else UP
	self:put("cyl", cf, V(2 * h, 1.72 * R, 1.72 * R), mat)
	self:put("cyl", cf, V(2 * h + .06, .5 * R, .5 * R), trim)
	local k = math.ceil(teeth / 2)
	for i = 0, k - 1 do
		self:put("box", cf * rx(math.pi * i / k), V(1.9 * h, 2 * R, TAU * R / teeth * .42), trim)
	end
end

-- loose polygons in the art are only ever flat sheets
function Parts:add(verts, faces, slot)
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, v in verts do
		local q = V(v[1], v[2], v[3])
		lo, hi = lo:Min(q), hi:Max(q)
	end
	local size, nx, ny = hi - lo, 1, 1
	nx, ny = math.ceil(size.X / 600), math.ceil(size.Y / 600)      -- one part may be 2048 studs at most
	nx, ny = math.max(1, nx), math.max(1, ny)
	for i = 1, nx do
		for j = 1, ny do
			self:put("box", CF(lo.X + size.X * (i - .5) / nx, lo.Y + size.Y * (j - .5) / ny, (lo.Z + hi.Z) / 2),
				(size / V(nx, ny, 1)):Max(V(.05, .05, .05)), slot)
		end
	end
end

return Parts
