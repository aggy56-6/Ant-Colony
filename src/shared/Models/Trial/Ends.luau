--!strict
-- How the fighters of "Last Ant Standing" go down: quickly, and never sadly. Each returns where the creature is,
-- relative to the spot where it fell, and sets what the legs and belly do. k = 0..1, `side` = -1 or 1.
local Ants = script.Parent.Parent.Ants
local Curves = require(Ants.Curves)
local Falls = require(Ants.Falls)
local Pose = require(Ants.Pose)
local bump, smooth = Curves.bump, Curves.smooth
local at, turn = CFrame.new, CFrame.Angles
local sin, cos, min, max, pi = math.sin, math.cos, math.min, math.max, math.pi

export type End = (k: number, rig: Pose.Rig, state: Pose.State, side: number) -> CFrame

local SINK = 0.8 -- share of the time after which it goes into the sand
local function sink(k: number, height: number): number
	local s = max(0, (k - SINK) / (1 - SINK))
	return s * s * (height + 0.6)
end

-- Popped off the floor like corn in a pan, spinning, down on its back, legs in a knot.
local function popcorn(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	local air = min(1, k / 0.5)
	local bounce = bump(k, 0.5, 0.68)
	state.limp = smooth(k / 0.2)
	local mid = 0.42 * rig.height
	local up = 4 * air * (1 - air) * 4.2 * rig.size + bounce * 0.8 * rig.size
	local back = 2.6 * rig.size * smooth(k / 0.6)
	return at(0, up + mid * air - sink(k, rig.height), back)
		* turn(air * 3 * pi, side * air * 5, side * 0.25 * bounce)
		* at(0, -mid * air, 0)
end

-- A balloon let go: whizzes round in a curl, emptying, and flops flat.
local function balloon(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	local go = min(1, k / 0.62)
	local a = go * go * 4 * pi * side
	local r = sin(go * pi) * 3 * rig.size
	state.limp = smooth(k / 0.12) * (1 - smooth((k - 0.6) / 0.08))
	state.splay = smooth((k - 0.6) / 0.1)
	return at(
		sin(a) * r,
		sin(go * pi) * 2.6 * rig.size + 0.4 * sin(k * 60) * (1 - go) - sink(k, rig.height),
		(1 - cos(a)) * r * 0.7
	) * turn(0.5 * sin(go * pi) + sin(k * 44) * 0.25 * (1 - go), a * 1.3, side * sin(go * pi) * 0.7)
end

-- Sees stars, turns once on the spot, and goes over sideways like a cupboard.
local function cupboard(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	local dizzy = min(1, k / 0.42)
	local fall = max(0, min(1, (k - 0.4) / 0.14))
	local bounce = bump(k, 0.54, 0.66)
	state.limp = smooth((k - 0.5) / 0.12) * 0.8
	local lying = max(0.2 * rig.height, rig.wide - 0.1 * rig.size)
	local reel = sin(dizzy * 3 * pi) * 0.16 * (1 - fall)
	return at(
		-side * 0.6 * rig.size * fall,
		lying * fall * fall + 0.35 * rig.size * bounce - sink(k, rig.height),
		0
	) * turn(reel * 0.5, side * 2.4 * smooth(dizzy), reel + side * (1.5 * fall * fall - 0.14 * bounce)) * at(
		0,
		-0.42 * rig.height * fall * fall,
		0
	)
end

-- All the air goes out at once: spreads like a pancake and shivers.
local function pancake(k: number, rig: Pose.Rig, state: Pose.State): CFrame
	local flat = smooth(k / 0.16)
	state.splay = flat * (1 + 0.12 * sin(k * 40) * (1 - k))
	return at(0, 1.2 * rig.size * bump(k, 0, 0.18) - sink(k, rig.height), 0)
		* turn(0.06 * sin(k * 30) * (1 - k), 0, 0.1 * sin(k * 34) * (1 - k))
end

-- The champion does it properly: a hop of surprise, a pirouette, a hand to the brow, flat on the back.
local function finale(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	local whirl = smooth(k / 0.4)
	local fall = max(0, min(1, (k - 0.42) / 0.16))
	fall *= fall
	local bounce = bump(k, 0.58, 0.72)
	state.limp = smooth((k - 0.5) / 0.14)
	local mid = 0.4 * rig.height
	local twitch = sin(k * 70) * 0.06 * bump(k, 0.74, 0.9)
	return at(
		0,
		0.9 * rig.size * bump(k, 0, 0.16)
			+ 0.5 * rig.size * bump(k, 0.36, 0.56)
			+ mid * fall
			+ 0.4 * rig.size * bounce,
		0
	) * turn(
		0.3 * bump(k, 0.3, 0.56),
		side * 4 * pi * whirl,
		side * (0.95 * pi * fall + 0.1 * sin(k * 26) * (1 - fall) + twitch)
	) * at(0, -mid * fall, 0)
end

-- A queen makes a scene of it: one hand to the brow, a slow turn, and down into a heap of finery.
local function swoon(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	local reel = smooth(k / 0.12) * (1 - smooth((k - 0.42) / 0.1))
	local fall = max(0, min(1, (k - 0.4) / 0.18))
	fall *= fall
	local bounce = bump(k, 0.58, 0.74)
	state.limp = 0.85 * smooth((k - 0.46) / 0.14)
	local lying = max(0.2 * rig.height, 0.9 * rig.wide)
	return at(-side * 1.4 * rig.size * fall, lying * fall + 0.45 * rig.size * bounce, 0)
		* turn(
			0.16 * reel,
			side * 1.5 * pi * smooth(k / 0.5),
			side * (1.42 * fall - 0.16 * bounce + 0.13 * sin(k * 24) * reel)
		)
		* at(0, -0.2 * rig.height * fall, 0)
end

local function tower(k: number, rig: Pose.Rig, state: Pose.State, side: number): CFrame
	return Falls.die("tower", k, rig, side, 0, state)
end

return {
	champion = finale,
	queen = swoon,
	nipper = popcorn,
	spitter = balloon,
	brute = cupboard,
	burster = pancake,
	matriarch = tower,
	host = finale,
} :: { [string]: End }
