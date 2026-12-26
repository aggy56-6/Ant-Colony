--!strict
-- How each keeper of the Market Log holds itself at a moment. Pure: time and what it notices go in, a pose comes out.
-- All lengths are in the keeper's own space, facing -Z, "L" being its -X side.
local Rig = require(script.Parent.Rig)

export type Senses = {
	yaw: number, -- towards the visitor it looks at; 0 is straight ahead
	hello: number?, -- 0..1 through a greeting
}
export type Flight = {
	fly: number, -- 0 = standing with folded wings, 1 = in the air
	stretch: number, -- wings held wide
	squash: number, -- pressed into the pad on landing; negative springs up
}

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local Poses = {}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
Poses.smooth = smooth

-- Up, held, and down again over 0..1.
local function hold(k: number, ramp: number): number
	return smooth(math.min(k, 1 - k) / ramp)
end
Poses.hold = hold

local function noise(n: number): number
	local x = sin(n * 12.9898) * 43758.5453
	return x - math.floor(x)
end

-- Every `period` seconds one of `count` small habits may come up: which one (0 = none), and how far through it is.
local function habit(t: number, period: number, count: number, seed: number): (number, number)
	local turn = math.floor(t / period)
	return math.floor(noise(turn + seed) * (count + 0.8)), t / period - turn
end
Poses.habit = habit

local function blinking(t: number, seed: number): boolean
	local turn = math.floor(t / 3.1)
	local k = t - turn * 3.1 - noise(turn + seed) * 2.4
	return (k > 0 and k < 0.13) or (noise(turn * 3 + seed) > 0.7 and k > 0.27 and k < 0.38)
end

-- The lids wait in the middle of the head; `eye` is where the right eye sits, seen from there.
local function lids(rig: Rig.Rig, t: number, seed: number, eye: Vector3, closed: boolean?)
	local shut = closed or blinking(t, seed)
	for _, x in { -1, 1 } do
		rig.turn[if x < 0 then "LidL" else "LidR"] = if shut
			then C((eye.X - 1.2) * x, eye.Y, eye.Z)
			else CFrame.identity
	end
end
Poses.lids = lids

-- Dusts his produce, cranes his eyes about and draws them in to blink.
function Poses.Snail(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local turn = rig.turn
	local which, k = habit(t, 6.5, 3, 11)
	local hello = if senses.hello then hold(senses.hello, 0.18) else 0
	local crane = if which == 1 then hold(k, 0.2) else 0
	local rest = if which == 2 then hold(k, 0.12) else 0 -- puts the duster down for a moment
	turn.Shell = A(sin(t * 0.9) * 0.025, 0, sin(t * 0.55) * 0.04)
	turn.Tail = A(0, sin(t * 0.8) * 0.3, 0)
	turn.Head = C(0, sin(t * 1.3) * 0.15 + hello * 0.5, 0)
		* A(-0.1 * crane + 0.04 * sin(t * 1.3), senses.yaw * 0.7 + sin(t * 0.5) * 0.06, sin(t * 0.7) * 0.04)
	for i, side in { "L", "R" } do
		local x = i * 2 - 3
		-- he blinks by drawing in one eye after the other
		local blink = (t * 0.27 + i * 0.045) % 1
		local pulled = if blink < 0.09 then sin(blink / 0.09 * pi) else 0
		turn["Stalk" .. side] = C(0, -2 * pulled + 0.7 * hello, 0)
			* A(
				sin(t * 1.1 + i * 2) * 0.12 - crane * (if i == 1 then 0.5 else -0.1),
				0,
				sin(t * 0.8 + i) * 0.1 - x * (0.12 * hello + 0.2 * crane)
			)
	end
	turn.Hat = A(0.12 * sin(t * 1.3) * 0.3 + 0.55 * hello, 0, 0)
	local busy = 1 - math.max(rest, hello * 0.7)
	local sweep = t * 2.6
	Rig.reach(
		rig,
		"L",
		V(-3.6 + sin(sweep) * 2.3 * busy, 5.7 + busy * (1.7 + 0.35 * cos(sweep * 2)), -8.7),
		V(-1, -0.6, 0),
		A(-0.3 * busy, sin(sweep * 4) * 0.12 * busy, cos(sweep) * 0.4 * busy)
	)
	if hello > 0 then
		local wave = V(4.9 + sin(t * 9) * 0.5, 8.6, -6.6)
		Rig.reach(rig, "R", V(3.6, 5.6, -8.6):Lerp(wave, hello), V(1, -0.4, 0.2))
	else
		-- drums on the counter, or pats it dry
		local tap = math.abs(sin(t * (if which == 3 then 7 else 2.2))) * 0.6
		Rig.reach(rig, "R", V(3.6 + sin(t * 0.6) * 0.8, 5.5 + tap, -8.6), V(1, -0.6, 0))
	end
	return CFrame.identity
end

-- Polishes a coin, holds it up to his monocle, and lifts his hat to customers.
function Poses.Beetle(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local turn = rig.turn
	local which, k = habit(t, 7.5, 3, 5)
	local hello = if senses.hello then hold(senses.hello, 0.22) else 0
	local inspect = if which == 1 or which == 3 then hold(k, 0.14) * (1 - hello) else 0
	local down = (1 - inspect) * (1 - hello) * (1 - math.min(1, math.abs(senses.yaw) * 2))
	turn.Head = A(
		-0.2 * down - 0.26 * hello + 0.05 * sin(t * 1.7),
		senses.yaw * (1 - inspect * 0.8) - 0.12 * inspect,
		0.1 * inspect + 0.05 * sin(t * 0.6)
	)
	lids(rig, t, 5, V(2.32, 0.385, -1.82))
	local twitch = if which == 2 then sin(k * 60) * hold(k, 0.1) * 0.12 else 0
	turn.AntL = A(0.1 * sin(t * 1.4), 0, 0.08 * sin(t * 0.9) + twitch)
	turn.AntR = A(0.1 * sin(t * 1.4 + 1.3), 0, 0.08 * sin(t * 1.1 + 2) - twitch)
	local coin = V(1.5, 8.5 + sin(t * 1.7) * 0.1, -4.7):Lerp(V(2, 10.4, -6.2), inspect)
	Rig.reach(rig, "R", coin, V(1, -0.7, 0), A(0, inspect * sin(t * 2.4) * 0.9, 0))
	local rub = t * 7
	local cloth = V(-0.1 + cos(rub) * 0.6, 8.5 + sin(rub) * 0.6, -4.9)
	cloth = cloth:Lerp(V(-2.6, 7.9, -4.6), inspect)
	turn.Hat = CFrame.identity
	if hello > 0 then
		-- the hand is at the brim first, then the hat comes up with it
		local lift = smooth(hello * 2 - 1)
		turn.Hat = C(-0.3 * lift, 0.7 * lift, 0) * A(0.1 * lift, 0, -0.32 * lift)
		cloth = cloth:Lerp(V(-3.6, 13.6 + lift * 1.6, -1.6), smooth(hello * 2))
	end
	Rig.reach(rig, "L", cloth, V(-1, -0.7 + hello * 0.7, 0), A(0, 0, sin(rub) * 0.15 * (1 - hello)))
	return C(0, sin(t * 1.7) * 0.1, 0) * A(0, 0, sin(t * 0.6) * 0.02)
end

-- Slow and grand: fans herself, looks over her eggs, and gives a turn of the wrist to whoever comes to court.
function Poses.Queen(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local turn = rig.turn
	local which, k = habit(t, 8, 3, 23)
	local hello = if senses.hello then hold(senses.hello, 0.2) else 0
	local proud = if which == 1 then hold(k, 0.25) else 0
	local care = if which >= 2 then hold(k, 0.2) * (1 - hello) else 0
	local side = if which == 3 then -1 else 1 -- which egg
	turn.Tail = A(0.05 * sin(t * 0.9), 0.05 * sin(t * 0.45), 0)
	turn.Head = A(
		0.1 * proud - 0.3 * care - 0.14 * hello + 0.03 * sin(t * 0.9),
		(senses.yaw * 0.75 + 0.16 * sin(t * 0.35)) * (1 - care) - side * 0.75 * care,
		0.05 * sin(t * 0.5) - 0.06 * hello
	)
	lids(rig, t, 23, V(2.52, 0.416, -2.02), which == 1 and k > 0.4 and k < 0.6 and hello == 0)
	turn.AntL = A(0.16 * sin(t * 0.8), 0.18 * sin(t * 0.6), 0.1 * sin(t * 0.7))
	turn.AntR = A(0.16 * sin(t * 0.8 + 0.9), 0.18 * sin(t * 0.6 + 2.2), 0.1 * sin(t * 0.7 + 2))
	for _, x in { -1, 1 } do
		local rocking = if x == side then sin(t * 9) * 0.14 * care else 0
		turn[if x < 0 then "EggL" else "EggR"] = A(0, 0, rocking)
	end
	Rig.reach(
		rig,
		"L",
		V(-4.9, 8 + sin(t * 0.9) * 0.2, -6.6),
		V(-1, -0.3, 0.3),
		A(0.35 + 0.38 * sin(t * 3.4), -0.5, 0.35)
	)
	local rest = V(5.1, 4.1, -5.4):Lerp(V(6.9, 5.4, -3.6), if side > 0 then care else 0)
	Rig.reach(
		rig,
		"R",
		rest:Lerp(V(5.4, 12.2, -6.2), hello),
		V(1, 0.6 - hello, 0.3),
		A(0, sin(t * 4.2) * 0.8 * hello, 0)
	)
	return C(0, 0.06 * sin(t * 0.9), 0)
end

-- A showman: sways like a leaf in the wind, twirls the golden ticket, fans the others and lets his shades drop onto his
-- nose for whoever comes. The big ticket on the roof turns all the time.
local SHADES_UP = 0.8 -- how far they are pushed up on the forehead
function Poses.Mantis(rig: Rig.Rig, t: number, senses: Senses): CFrame
	local turn = rig.turn
	local which, k = habit(t, 6.8, 3, 31)
	local hello = if senses.hello then hold(senses.hello, 0.16) else 0
	local cool = if which == 1 then hold(k, 0.14) else 0 -- shades on for a moment, arms wide
	local peer = if which == 2 then hold(k, 0.2) * (1 - hello) else 0 -- holds the ticket up to the light
	local rub = if which == 3 then hold(k, 0.15) * (1 - hello) else 0 -- rubs his claws, as mantises do
	local sway = sin(t * 1.5) * (1 - 0.6 * hello)

	turn.Prize = C(0, 0.35 * sin(t * 1.2), 0) * A(0, t * 0.8, 0)
	turn.Tail = A(0.08 * sin(t * 1.5 + 1), 0.16 * sin(t * 1.5 - 0.6), 0)
	turn.Head = A(
		0.05 * sin(t * 1.9) + 0.16 * peer - 0.2 * hello * math.abs(sin(t * 4)),
		senses.yaw * (1 - 0.7 * peer) - 0.4 * peer,
		-0.1 * sway + 0.12 * cool * sin(t * 6)
	)
	local down = math.max(cool, hello)
	turn.Shades = A(SHADES_UP * (1 - down * (1 + 0.12 * sin(math.min(down, 1) * pi))), 0, 0)
	lids(rig, t, 31, V(3.28, 0.24, -1.38))
	for i, side in { "L", "R" } do
		turn["Ant" .. side] = A(0.14 * sin(t * 1.7 + i * 2), 0, 0.1 * sin(t * 1.3 + i) + 0.1 * sway)
	end

	local wide = math.max(cool, hello)
	local fan = V(-4.2, 8.6 + 0.25 * sin(t * 1.5), -5)
		:Lerp(V(-5.8, 9.6, -3.8), wide)
		:Lerp(V(-1.4, 8.2 + 0.5 * sin(t * 9), -5.4), rub)
	Rig.reach(
		rig,
		"L",
		fan,
		V(-1, -0.7, 0.2),
		A(0, 0.35 * sin(t * (if wide > 0.5 then 9 else 3)), 0.12 * sin(t * 3) + 0.25 * wide)
	)
	-- the golden ticket goes round between his fingers now and then
	local twirl = (t * 0.31) % 1
	local spin = if twirl < 0.22 then smooth(twirl / 0.22) * 2 * pi else 0
	local gold = V(4.2, 8.8 + 0.25 * sin(t * 1.5 + 1.4), -5)
		:Lerp(V(4.4, 13.8, -4.2), peer)
		:Lerp(V(1.4, 8.2 - 0.5 * sin(t * 9), -5.4), rub)
		:Lerp(V(6 + 0.6 * sin(t * 8), 12.4, -3.6), hello)
	Rig.reach(
		rig,
		"R",
		gold,
		V(1, -0.7, 0.2),
		A(0, spin * (1 - hello) * (1 - rub), 0.3 * hello * sin(t * 8) - 0.15)
	)
	return C(0.35 * sway, 0.08 * sin(t * 3), 0) * A(0, 0, -0.05 * sway)
end

local STANDING: Flight = { fly = 0, stretch = 0, squash = 0 }
local BEAT = 2 * pi * 4.2 -- wing beats in the air

-- Dreamy: wings that open and close like breath, antennae that never rest, a jar of glow-dust swinging from one hand.
function Poses.Moth(rig: Rig.Rig, t: number, senses: Senses, flight: Flight?): CFrame
	local f = flight or STANDING
	local turn = rig.turn
	local fly, stand = f.fly, 1 - f.fly
	local which, k = habit(t, 6, 4, 41)
	local hello = if senses.hello then hold(senses.hello, 0.2) * stand else 0
	local groom = if which == 1 then hold(k, 0.16) * stand * (1 - hello) else 0
	local shuffle = if which == 2 and stand == 1 then hold(k, 0.12) else 0
	local show = if which == 3 then hold(k, 0.3) * stand else 0 -- opens the wings to show them

	-- folded back at rest; in the air the hind pair follows a little late
	local folded = 0.95 + 0.13 * sin(t * 1.5) - 0.75 * show - 0.45 * hello + 0.16 * hello * sin(t * 16)
	folded += (-0.12 - folded) * f.stretch
	local beat = t * BEAT
	local front = folded + (0.35 + 0.85 * sin(beat) - folded) * fly
	local back = folded * 0.8 + (0.3 + 0.7 * sin(beat - 0.9) - folded * 0.8) * fly
	local up = 0.26 * f.stretch + 0.3 * math.max(0, f.squash)
	turn.WingR, turn.WingL = A(0, -front, up), A(0, front, -up)
	turn.HindR, turn.HindL = A(0, -back, -up * 0.5), A(0, back, up * 0.5)

	turn.Head = C(0, -0.45 * f.squash, 0)
		* A(
			0.55 * fly - 0.16 * groom - 0.1 * hello + 0.16 * f.stretch + 0.04 * sin(t * 1.5),
			senses.yaw * stand * (1 - 0.6 * groom) + 0.35 * groom,
			0.09 * sin(t * 0.55) + 0.14 * groom
		)
	lids(rig, t, 41, V(1.98, 0.352, -1.48), f.squash > 0.4)
	for i, side in { "L", "R" } do
		local x = i * 2 - 3
		local flick = noise(math.floor(t * 1.4) + i * 7)
		flick = if flick > 0.75 then sin((t * 1.4 % 1) * pi * 4) * 0.12 else 0
		turn["Ant" .. side] = A(
			0.8 * fly + 0.3 * f.stretch + 0.13 * sin(t * 1.2 + i * 1.9) + flick,
			0,
			x * (0.12 * sin(t * 0.9 + i * 1.4) - 0.25 * groom * (i - 1))
		)
	end

	-- the jar, swinging; held high to greet, trailing in flight
	local jar = V(-2.6, 5.8 + 0.12 * sin(t * 1.5), -4.6):Lerp(V(-5, 9.8, -4), hello)
	jar = jar:Lerp(V(-2.4, 4.3, -3.6), fly)
	local swing = 0.14 * sin(t * 2.1) + 0.3 * hello * sin(t * 8)
	Rig.reach(rig, "L", jar, V(-1, -0.6, 0.2), A(-0.5 * fly, 0, swing))
	-- the free hand combs an antenna
	local comb = V(4, 12.4 + sin(t * 5) * 0.7, -4)
	local free = V(2.4, 5.5 + 0.1 * sin(t * 1.5 + 1), -4.4):Lerp(comb, groom):Lerp(V(2.4, 3.6, -3.4), fly)
	Rig.reach(rig, "R", free, V(1, -0.6, 0.2))

	local step = t * 7
	return C(
		0.7 * shuffle * sin(t * 1.6),
		0.07 * sin(t * 1.5) + 0.22 * shuffle * math.abs(sin(step)) - 0.7 * f.squash + 0.35 * f.stretch,
		0
	) * A(0, 0.16 * shuffle * sin(t * 1.6 + 1), 0.05 * shuffle * sin(step))
end

---------------------------------------------------------------- the moth's way in and out

local TOP, ROUNDS, WIDE = 120, 2.25, 30 -- studs up, turns, studs across at the top
local FRONT = -13 -- the spiral stands this far in front of the pad, clear of its sign and lanterns

-- `s` runs from the pad (0) to the sky (1).
local SWEEP, START = ROUNDS * 2 * pi, -0.5

-- `s` runs from the pad (0) to the sky (1).
local function along(s: number): Vector3
	local a, r = START + SWEEP * s, WIDE * s
	return V(cos(a) * r, TOP * s, sin(a) * r + FRONT * smooth(s / 0.07))
end
Poses.along = along

-- Body on the way at `s`, heading for the pad (`down`) or for the sky.
function Poses.air(s: number, down: boolean): CFrame
	local free = smooth(s / 0.16) -- near the pad it turns to its visitors and stands up
	-- along the spiral, counted on past a full turn so that it never snaps round
	local heading = -(START + SWEEP * s + math.atan(SWEEP * s)) + (if down then pi / 2 else -pi / 2)
	local lean = (if down then 0.75 else 0.5) * free
	local bank = (if down then 0.3 else -0.3) * free
	return C(along(s)) * A(0, heading * free, 0) * C(0, 6, 0) * A(-lean, 0, bank) * C(0, -6, 0)
end

return Poses
