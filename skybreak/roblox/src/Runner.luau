--!nocheck
-- NOVA, the runner: parts on the same skeleton as the Blender rig. Every bone eases toward the target pose.
local Poses, Build = require(script.Parent.Poses), require(script.Parent.Build)
local V, CF, ang = Vector3.new, CFrame.new, CFrame.Angles
local BONES = Poses.BONES
local Runner = {}
Runner.__index = Runner

local id = {}
for i, b in BONES do id[b[1]] = i end
local SPEC = {}
local function put(bone, shape, c, s, slot, turn) table.insert(SPEC, {id[bone], shape, CF(c) * (turn or CF()), s, slot}) end
local function limb(bone, a, b, r, slot, r2)
	local d = b - a
	local x = d.Unit
	local y = V(0, 1, 0):Cross(x).Unit
	put(bone, "cyl", (a + b) / 2, V(d.Magnitude, 2 * r, 2 * r), slot, CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y)))
	put(bone, "ball", a, V(2 * r, 2 * r, 2 * r), slot)
	if r2 then put(bone, "ball", b, V(2 * r2, 2 * r2, 2 * r2), slot) end
end
local FLAT = ang(0, -math.pi / 2, 0)               -- cylinder standing up
put("root", "ball", V(0, 0, .93), V(.31, .23, .25), "suit")
put("root", "box", V(0, 0, 1.005), V(.33, .25, .035), "glow")
put("spine", "box", V(0, 0, 1.10), V(.30, .225, .19), "jacket")
put("chest", "box", V(0, 0, 1.29), V(.36, .245, .22), "jacket")
put("chest", "ball", V(0, 0, 1.39), V(.44, .25, .17), "jacket")
for s = -1, 1, 2 do put("chest", "box", V(s * .05, .125, 1.32), V(.13, .02, .04), "glow", ang(0, s * .65, 0)) end
put("chest", "box", V(0, -.125, 1.28), V(.035, .02, .24), "glow")
put("spine", "box", V(0, -.115, 1.10), V(.035, .02, .15), "glow")
put("chest", "cyl", V(0, 0, 1.485), V(.085, .27, .27), "scarf", FLAT)
put("head", "cyl", V(0, 0, 1.54), V(.10, .11, .11), "skin", FLAT)
put("head", "ball", V(0, .01, 1.665), V(.22, .245, .27), "skin")
put("head", "cyl", V(0, .012, 1.688), V(.055, .255, .255), "glow", FLAT)
put("head", "ball", V(0, -.022, 1.745), V(.25, .265, .18), "suit")
for i = -2, 2 do
	put("head", "box", V(i * .045, -.05, 1.835 - math.abs(i) * .012), V(.03, .23, .05), if i == 0 then "white" else "suit", ang(-.12, 0, i * .12))
end
for _, q in {{"L", -1}, {"R", 1}} do
	local sd, x = q[1], q[2]
	limb("arm." .. sd, V(.20 * x, 0, 1.40), V(.25 * x, 0, 1.16), .058, "jacket")
	limb("fore." .. sd, V(.25 * x, 0, 1.15), V(.266 * x, .018, .97), .048, "jacket")
	put("fore." .. sd, "cyl", V(.266 * x, .018, .95), V(.035, .10, .10), "glow", FLAT)
	put("hand." .. sd, "ball", V(.27 * x, .03, .87), V(.075, .07, .13), "suit")
	limb("thigh." .. sd, V(.10 * x, 0, .88), V(.11 * x, .01, .54), .080, "suit")
	limb("shin." .. sd, V(.11 * x, .01, .52), V(.11 * x, -.02, .14), .058, "suit")
	put("shin." .. sd, "ball", V(.11 * x, .055, .50), V(.09, .05, .13), "jacket")
	put("foot." .. sd, "ball", V(.11 * x, .02, .075), V(.115, .28, .13), "white")
	put("foot." .. sd, "box", V(.11 * x, .03, .02), V(.11, .26, .03), "glow")
end
for _, t in {"a", "b"} do
	for k = 0, Poses.SCARF - 1 do
		local b = BONES[id["scarf_" .. t .. k]]
		put(b[1], "box", b[2] + V(0, -.085, -.01), V(.10 + .018 * k, .185, .022), "scarf", ang(.12, 0, 0))
	end
end

function Runner.new(parent, ghost)
	local r = setmetatable({parts = {}, cur = {}, out = {}, z = 0, w = {}}, Runner)
	local M = Enum.Material
	local C = Color3.new
	local G = C(.6, .85, 1)
	local pal = if ghost then {suit = {G, M.ForceField, .55}, jacket = {G, M.ForceField, .55}, glow = {G, M.Neon, .75}, skin = {G, M.ForceField, .55},
		white = {G, M.ForceField, .55}, scarf = {G, M.Neon, .75}}
		else {suit = {C(.21, .23, .28), M.SmoothPlastic}, jacket = {C(1, .4, .3), M.SmoothPlastic}, glow = {C(0, 1, 1), M.Neon},
			skin = {C(.67, .52, .43), M.SmoothPlastic}, white = {C(.93, .94, .96), M.SmoothPlastic}, scarf = {C(0, 1, 1), M.Neon}}
	r.model = Instance.new("Model")
	r.model.Name = if ghost then "Ghost" else "Nova"
	for i, q in SPEC do
		r.parts[i] = Build.part({shape = q[2], cf = q[3], size = q[4], slot = q[5]}, pal, r.model, false)
		r.parts[i].CastShadow = not ghost
	end
	for i in BONES do r.cur[i] = CF() end
	r.cfs = table.create(#SPEC)
	r.model.Parent = parent
	return r
end

function Runner:paint(jacket, glow)
	if self.jc == jacket and self.gc == glow then return end
	self.jc, self.gc = jacket, glow
	for i, q in SPEC do
		if q[5] == "jacket" then self.parts[i].Color = jacket elseif q[5] == "glow" or q[5] == "scarf" then self.parts[i].Color = glow end
	end
end

local rad = math.rad
function Runner:pose(pose, scarf, dt, rate, flip)
	local k, ks = 1 - math.exp(-rate * dt), 1 - math.exp(-11 * dt)
	self.z += ((pose._z or 0) - self.z) * k
	local w = self.w
	for i, b in BONES do
		local e = pose[b[1]] or scarf[b[1]]
		local q = if e then ang(0, 0, rad(e[3])) * ang(0, rad(e[2]), 0) * ang(rad(e[1]), 0, 0) else CF()
		q = self.cur[i]:Lerp(q, if i > #BONES - 2 * Poses.SCARF then ks else k)
		self.cur[i] = q
		if i == 1 and flip then q = flip * q end
		self.out[i] = q
		local h = b[2]
		local l = CF(h) * q * CF(-h)
		if i == 1 then l += V(0, 0, self.z) end
		w[i] = if b[3] > 0 then w[b[3]] * l else l
	end
end

-- model: where the feet are. squash: >1 stretched, <1 squashed
function Runner:wear(avatar)                     -- swap NOVA's parts for the player's avatar, or back (nil)
	if self.avatar and self.avatar ~= avatar then self.avatar:hide() end
	self.avatar, self.a = avatar, nil
	if avatar then
		for i in SPEC do self.cfs[i] = CF(0, 60000, 0) end
		workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
-- ground: "touch" keeps the body exactly on the floor (slides, rolls), "above" only stops it sinking in
function Runner:place(model, squash, hanging, ground)
	self.at = model
	if self.avatar then
		local reach
		if hanging then for _, b in {"hand.L", "hand.R"} do reach = math.max(reach or -9, (self.w[id[b]] * V(.27 * (if b == "hand.R" then 1 else -1), .03, .84)).Z) end end
		return self.avatar:place(model, self.out, self.z, reach and reach * Build.K, ground)
	end
	local wide = 1 / math.sqrt(squash)
	local k = V(wide, wide, squash)
	for i, q in SPEC do
		local c = self.w[q[1]] * q[3]
		self.cfs[i] = Build.cf(model * (c.Rotation + c.Position * k))
	end
	workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- in studs
function Runner:hand() return if self.avatar then self.avatar:hand() else Build.pos(self.at * self.w[id["hand.R"]] * V(.27, .04, .8)) end

function Runner:hide()
	if self.avatar then return self.avatar:hide() end
	for i in SPEC do self.cfs[i] = CF(0, 60000, 0) end
	workspace:BulkMoveTo(self.parts, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- see-through while a wall pushes the camera up close
function Runner:fade(a)
	if self.a == a then return end
	self.a = a
	for _, p in if self.avatar then self.avatar.parts else self.parts do p.LocalTransparencyModifier = a end
end

-- the big shapes of the body as it stands now, for the Shadow Clones effect: {CFrame, size} in studs
local BIG = {}
for i, q in SPEC do if q[4].X * q[4].Y * q[4].Z > .0014 and q[5] ~= "scarf" and #BIG < 15 then table.insert(BIG, i) end end
function Runner:body()
	local o, a = {}, self.avatar
	if a then for i in a.joints do o[i] = {a.cfs[i], a.parts[i].Size} end
	else for k, i in BIG do o[k] = {self.cfs[i], self.parts[i].Size} end end
	return o
end

-- the middle of the head and of the upper body in studs, upright, looking along -Z: hats and coats hang on these
local BACK = CFrame.fromMatrix(Vector3.zero, V(1, 0, 0), V(0, 0, -1), V(0, 1, 0)):Inverse()
function Runner:frames()
	local a = self.avatar
	if a then return a.cfs[3], a.cfs[2] end
	local function f(b, up) return Build.cf(self.at * self.w[id[b]] * CF(BONES[id[b]][2] + V(0, 0, up))) * BACK end
	return f("head", .17), f("chest", .12)
end
function Runner:base() return Build.cf(self.at) * BACK end      -- the feet, upright, looking along -Z
function Runner:part(bone)
	if self.avatar then return self.avatar.chest end
	for i, q in SPEC do if q[1] == id[bone] then return self.parts[i] end end
end

return Runner
