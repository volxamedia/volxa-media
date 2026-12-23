--!nocheck
-- Running, sliding and rolling. Angles in degrees per bone: {forward/back, side, twist}; _z drops the hips (metres).
local Moves = {}
local sin, cos, max, min = math.sin, math.cos, math.max, math.min

-- ph: stride phase in turns. s: speed, 1 = full sprint. flow: arms trail behind like wings
function Moves.run(ph, s, flow)
	local a = ph * 2 * math.pi
	local k = min(1, .35 + .65 * s)
	local lean = 5 + 17 * min(1.25, s)
	local w = sin(a)
	local d = {
		root = {-lean, 5 * w * k, 12 * w * k}, spine = {-4, -3 * w * k, -13 * w * k}, chest = {-3 * k, 0, -17 * w * k},
		head = {lean * .85 + 4, -2 * w * k, 17 * w * k},
		-- highest in mid-flight, lowest as the foot takes the weight
		_z = -.05 - .03 * k + .085 * k * math.abs(cos(a + .35)),
	}
	for side, g in {R = 1, L = -1} do
		local q, r = sin(a) * g, cos(a) * g            -- q: leg forward, r: leg travelling forward
		d["thigh." .. side] = {lean * .8 + 6 + (if q > 0 then 68 else 46) * k * q, -3 * g, 0}
		d["shin." .. side] = {-(12 + 104 * k * max(0, r) ^ 1.3 + 22 * k * max(0, q)), 0, 0}      -- heel whips up to the hip
		d["foot." .. side] = {if q > 0 then 14 * k * q else 34 * k * q, 0, 0}
		if flow then
			d["arm." .. side] = {-62 + 7 * sin(a * 2 + g), -20 * g, 0}
			d["fore." .. side] = {10, 0, 0}
		else
			d["arm." .. side] = {4 - 74 * k * q, -10 * g, 10 * g * k * max(0, -q)}
			d["fore." .. side] = {96 - 22 * q * k, 0, 20 * g * max(0, -q)}
		end
		d["hand." .. side] = {8, 0, 0}
	end
	return d
end

-- a new one every time: baseball slide, power slide with a hand on the floor, flat limbo slide, knee slide
local SLIDES = {
	{root = {56, 0, 20}, spine = {-14, 0, -8}, chest = {-16, 0, -10}, head = {-30, 0, 0}, ["arm.R"] = {-66, -34, 0}, ["fore.R"] = {12, 0, 0}, ["arm.L"] = {74, 34, 0}, ["fore.L"] = {30, 0, 0},
		["thigh.R"] = {36, 0, 0}, ["shin.R"] = {-3, 0, 0}, ["foot.R"] = {24, 0, 0}, ["thigh.L"] = {74, 14, 0}, ["shin.L"] = {-118, 0, 0}, ["foot.L"] = {-10, 0, 0}, _z = -.66},
	{root = {-10, -26, 74}, spine = {-16, -8, -14}, chest = {-12, -6, -18}, head = {8, 16, -44}, ["arm.L"] = {30, 62, 0}, ["fore.L"] = {14, 0, 0}, ["arm.R"] = {-18, -112, 0}, ["fore.R"] = {24, 0, 0},
		["thigh.R"] = {34, -58, 0}, ["shin.R"] = {-8, 0, 0}, ["foot.R"] = {4, 0, 0}, ["thigh.L"] = {104, 8, 0}, ["shin.L"] = {-126, 0, 0}, ["foot.L"] = {20, 0, 0}, _z = -.52},
	{root = {76, 0, -8}, spine = {-10, 0, 0}, chest = {-8, 0, 0}, head = {-46, 0, 0}, ["arm.R"] = {150, -24, 0}, ["fore.R"] = {20, 0, 0}, ["arm.L"] = {-30, 40, 0}, ["fore.L"] = {10, 0, 0},
		["thigh.R"] = {10, 0, 0}, ["shin.R"] = {-6, 0, 0}, ["foot.R"] = {-14, 0, 0}, ["thigh.L"] = {44, 6, 0}, ["shin.L"] = {-74, 0, 0}, ["foot.L"] = {10, 0, 0}, _z = -.76},
	{root = {34, 0, 0}, spine = {6, 0, 0}, chest = {10, 0, 0}, head = {-16, 0, 0}, ["arm.R"] = {-44, -58, 0}, ["fore.R"] = {16, 0, 0}, ["arm.L"] = {-44, 58, 0}, ["fore.L"] = {16, 0, 0},
		["thigh.R"] = {-6, -10, 0}, ["shin.R"] = {-116, 0, 0}, ["foot.R"] = {-40, 0, 0}, ["thigh.L"] = {-6, 10, 0}, ["shin.L"] = {-116, 0, 0}, ["foot.L"] = {-40, 0, 0}, _z = -.50},
}
Moves.SLIDES = #SLIDES
function Moves.slide(kind, t)                     -- the body rides the bumps
	local d = table.clone(SLIDES[kind])
	local j = sin(t * 31) * 1.6 + sin(t * 19) * 1.2
	d.chest = {d.chest[1] + j, d.chest[2], d.chest[3]}
	d.root = {d.root[1] - j * .6, d.root[2] + sin(t * 7) * 2.5, d.root[3]}
	d._z += .012 * sin(t * 37)
	return d
end

local function both(d)
	local o = {}
	for k, v in d do
		if k == "arm" or k == "fore" or k == "hand" or k == "thigh" or k == "shin" or k == "foot" then
			o[k .. ".R"], o[k .. ".L"] = v, {v[1], -v[2], -v[3]}
		else o[k] = v end
	end
	return o
end
-- shoulder roll: reach for the ground, curl up tight, unfold into the first stride
local REACH = {root = {-58, 0, -14}, spine = {-26, 0, 0}, chest = {-20, 0, 0}, head = {-24, 0, 0}, ["arm.R"] = {112, 10, 0}, ["fore.R"] = {40, 0, 0}, ["arm.L"] = {84, 24, 0}, ["fore.L"] = {30, 0, 0},
	["thigh.R"] = {74, 0, 0}, ["shin.R"] = {-84, 0, 0}, ["thigh.L"] = {26, 0, 0}, ["shin.L"] = {-58, 0, 0}, ["foot.R"] = {10, 0, 0}, ["foot.L"] = {-26, 0, 0}, _z = -.36}
local CURL = both({root = {0, 0, 0}, spine = {-40, 0, 0}, chest = {-34, 0, 0}, head = {-44, 0, 0}, arm = {62, -10, 0}, fore = {96, 0, 0}, thigh = {126, -6, 0}, shin = {-134, 0, 0}, foot = {-8, 0, 0}, _z = -.50})
local RISE = {root = {-30, 0, 8}, spine = {-14, 0, 0}, chest = {-8, 0, 0}, head = {26, 0, 0}, ["arm.R"] = {-50, -14, 0}, ["fore.R"] = {80, 0, 0}, ["arm.L"] = {60, 10, 0}, ["fore.L"] = {84, 0, 0},
	["thigh.R"] = {92, 0, 0}, ["shin.R"] = {-98, 0, 0}, ["thigh.L"] = {-8, 0, 0}, ["shin.L"] = {-60, 0, 0}, ["foot.R"] = {12, 0, 0}, ["foot.L"] = {-30, 0, 0}, _z = -.30}
function Moves.roll(u) return if u < .16 then REACH elseif u < .74 then CURL else RISE end
-- which way round the body goes: over the right shoulder, over the left, or a low spin out of a slide
local AXIS = {Vector3.new(1, .42, .1).Unit, Vector3.new(1, -.42, -.1).Unit, Vector3.new(1, 0, 0)}
Moves.ROLLS = 3
function Moves.turn(kind, u)
	local v = math.clamp((u - .06) / .84, 0, 1)
	return CFrame.fromAxisAngle(AXIS[kind], -2 * math.pi * (v * .55 + .45 * v * v * (3 - 2 * v)))
end
return Moves
