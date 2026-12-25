--!strict
-- What creatures do with themselves while nothing happens. A gesture lasts a few seconds and is picked from the
-- species' list by time and unit id, so no two neighbours do the same thing at once.
-- c = the frame to add to, e = how far into the gesture (0..1..0), f = progress 0..1, t = time, s = scale.
local Curves = require(script.Parent.Curves)
local Frame = require(script.Parent.Frame)
type Frame = Frame.Frame
export type Gesture = (c: Frame, e: number, f: number, t: number, s: number) -> ()
local sin, max, min = math.sin, math.max, math.min
local bump = Curves.bump
local TAU = 2 * math.pi

local PERIOD = 5.2 -- seconds a unit spends on each gesture, pause included
local FROM, TO = 0.06, 0.74 -- the part of it that is movement

local Idles = {}

-- One look to each side, resting on both.
local function glance(f: number): number
	return min(1, max(-1, 1.7 * sin(f * TAU)))
end

function Idles.antenna(c: Frame, e: number, _: number, t: number)
	Frame.paws(c, 0, e, 0.24, 0.2 + 0.06 * sin(t * 9), -0.42)
	c.headPitch -= 0.24 * e
	c.headRoll += 0.2 * e
	c.headYaw += 0.12 * e
	c.feeler -= (0.4 + 0.16 * sin(t * 9)) * e
end
function Idles.rubFeet(c: Frame, e: number, _: number, t: number, s: number)
	local rub = sin(t * 12)
	Frame.paws(c, e * (0.9 + 0.1 * rub), e * (0.9 - 0.1 * rub), 0.02, -0.2, -0.56)
	c.headPitch -= 0.2 * e
	c.pitch += 0.06 * e
	c.z += 0.12 * s * e
end
function Idles.look(c: Frame, e: number, f: number, _: number, s: number)
	local g = glance(f) * e
	c.headYaw += 0.62 * g
	c.yaw += 0.1 * g
	c.headPitch += 0.14 * e
	c.y += 0.08 * s * e
	c.feeler += 0.18 * e
end
-- Bows with the front stretched out, then reaches back with one hind foot and shakes it.
function Idles.stretch(c: Frame, e: number, f: number, t: number, s: number)
	local bow, reach = bump(f, 0, 0.55) * e, bump(f, 0.48, 1) * e
	c.pitch += -0.17 * bow + 0.07 * reach
	c.z += s * (0.34 * bow - 0.16 * reach)
	c.y -= s * 0.12 * bow
	c.headPitch += 0.36 * bow
	c.jaw += 0.5 * bow
	c.tailPitch += -0.3 * bow + 0.05 * reach * sin(t * 26)
	c.kickRight = min(1, 1.3 * reach) * (0.93 + 0.07 * sin(t * 26))
end
function Idles.pulse(c: Frame, e: number, _: number, t: number, s: number)
	c.tailPitch += (0.13 * sin(t * 6.5) - 0.12) * e
	c.y -= 0.05 * s * e
end
function Idles.clack(c: Frame, e: number, f: number)
	local snap = max(0, sin(f * TAU * 4))
	c.jaw += 0.7 * snap * e
	c.headPitch += (0.16 - 0.14 * snap) * e
end
function Idles.sniff(c: Frame, e: number, f: number, t: number, s: number)
	c.headPitch -= 0.3 * e
	c.headYaw += 0.3 * sin(f * TAU * 1.5) * e
	c.pitch -= 0.06 * e
	c.y -= 0.1 * s * e
	c.feeler -= (0.22 - 0.16 * sin(t * 15)) * e
end
function Idles.shake(c: Frame, e: number, f: number, t: number, s: number)
	local on = bump(f, 0.2, 0.8) * e
	c.roll += 0.07 * sin(t * 27) * on
	c.headRoll -= 0.16 * sin(t * 27 - 0.9) * on
	c.tailYaw += 0.1 * sin(t * 27 - 1.6) * on
	c.y -= 0.08 * s * e
end
-- Scratches its flank with a hind foot.
function Idles.scratch(c: Frame, e: number, _: number, t: number)
	c.kickLeft = e * (0.86 + 0.14 * sin(t * 19))
	c.roll -= 0.07 * e
	c.headYaw += 0.3 * e
	c.tailYaw -= 0.12 * e
end
-- Heavy heads: a slow show of horns.
function Idles.brandish(c: Frame, e: number, f: number, _: number, s: number)
	c.headPitch += (0.3 * sin(f * TAU) - 0.05) * e
	c.headYaw += 0.26 * sin(f * TAU * 0.5 + 0.6) * e
	c.middle += 0.3 * sin(f * TAU) * e
	c.pitch += 0.07 * e
	c.jaw += 0.3 * e
	c.y += 0.08 * s * e
end

-- Species' own habits.
function Idles.wipeScythe(c: Frame, e: number, _: number, t: number)
	c.armLeft -= (0.62 + 0.09 * sin(t * 6)) * e
	c.headYaw += 0.32 * e
	c.headPitch -= (0.24 + 0.06 * sin(t * 6)) * e
	c.headRoll += 0.2 * e
end
function Idles.sway(c: Frame, e: number, f: number, _: number, s: number)
	local rock = sin(f * TAU * 3) * e
	c.x += 0.24 * s * rock
	c.roll -= 0.06 * rock
	c.headRoll += 0.12 * rock
end
function Idles.snapClaws(c: Frame, e: number, f: number, t: number)
	c.armYaw += 0.3 * e
	c.armRight -= 1.2 * e
	c.armLeft -= 1.2 * e
	c.jaw += 0.8 * max(0, sin(f * TAU * 3.5)) * e
	c.middle += (0.06 * sin(t * 3) - 0.16) * e
end
function Idles.feelAir(c: Frame, e: number, f: number, _: number, s: number)
	local turn = sin(f * TAU * 1.5)
	Frame.paws(c, max(0, turn) * e, max(0, -turn) * e, 0.5, 0.3, -0.52)
	c.pitch += 0.08 * e
	c.y += 0.12 * s * e
end
function Idles.uncoil(c: Frame, e: number, f: number)
	c.coil += 0.4 * e
	c.headPitch -= 0.22 * e
	c.headYaw += 0.5 * glance(f) * e
	c.jaw += 0.4 * e
end
function Idles.drumRoll(c: Frame, e: number, f: number, t: number)
	c.drum = e
	local roll = 0.55 * sin(t * 21)
	c.armRight, c.armLeft = roll, -roll
	c.mallet += 0.35 * e
	c.headPitch += 0.16 * sin(f * TAU * 4) * e
end
function Idles.minding(c: Frame, e: number, f: number, _: number, s: number)
	c.load += 0.22 * s * bump(f, 0.2, 0.8) * e
	c.headYaw += 0.55 * e
	c.headPitch += 0.18 * e
	c.headRoll += 0.16 * e
end

-- Bolas spider: lets the drop circle, faster and wider, to keep in practice.
function Idles.twirl(c: Frame, e: number, _: number, t: number)
	c.whirl += 0.95 * e
	c.armRight -= (0.25 + 0.06 * sin(t * 9)) * e
	c.yaw += 0.08 * e
	c.tailPitch += 0.06 * sin(t * 4.5) * e
end
-- Assassin bug: flat on its belly, only the head goes from side to side.
function Idles.lurk(c: Frame, e: number, f: number, t: number, s: number)
	c.y -= 0.4 * s * e
	c.armRight -= 0.45 * e
	c.armLeft -= 0.45 * e
	c.headYaw += 0.6 * glance(f) * e
	c.headPitch += 0.12 * e
	c.feeler -= (0.25 - 0.1 * sin(t * 13)) * e
end
-- and whets the dagger on its forelegs.
function Idles.whet(c: Frame, e: number, _: number, t: number)
	c.middle += (0.42 + 0.16 * sin(t * 8)) * e
	c.armRight += 0.3 * sin(t * 8) * e
	c.armLeft -= 0.3 * sin(t * 8) * e
	c.headPitch -= 0.16 * e
end
-- Whip scorpion: draws slow figures in the air with the lash.
function Idles.flourish(c: Frame, e: number, f: number, _: number, s: number)
	c.middle += 0.42 * sin(f * TAU * 2) * e
	c.tip += 0.9 * sin(f * TAU * 2 - 1.4) * e
	c.armYaw += 0.12 * e
	c.y += 0.05 * s * e
end
-- Moon roller: wipes a spot off the moon and rolls it to and fro.
function Idles.polish(c: Frame, e: number, f: number, t: number, s: number)
	c.armRight += 0.26 * sin(t * 7) * e
	c.armLeft += 0.26 * sin(t * 7 + 2) * e
	c.orb += 0.5 * s * sin(f * TAU * 1.5) * e
	c.headPitch -= 0.12 * e
	c.headRoll += 0.12 * sin(f * TAU) * e
end
-- and looks up to see whether anybody misses it.
function Idles.stargaze(c: Frame, e: number, f: number, _: number, s: number)
	c.pitch += 0.12 * e
	c.y += 0.14 * s * e
	c.headPitch += 0.42 * e
	c.headYaw += 0.3 * glance(f) * e
end

-- Peacock spider: the dance. Both front feet wave high while the fan swings from side to side and shivers.
function Idles.dance(c: Frame, e: number, f: number, t: number, s: number)
	local beat = sin(f * TAU * 3)
	Frame.paws(c, e * (0.9 + 0.1 * beat), e * (0.9 - 0.1 * beat), 0.4, 0.8 + 0.08 * sin(t * 8), -0.24)
	c.tailYaw += 0.42 * beat * e
	c.middle += (0.2 + 0.05 * sin(t * 30)) * e
	c.x += 0.2 * s * beat * e
	c.roll -= 0.06 * beat * e
	c.y += 0.1 * s * e
end
-- and takes a bow, fan folded back.
function Idles.curtsy(c: Frame, e: number, f: number, _: number, s: number)
	local bow = bump(f, 0.1, 0.9) * e
	c.pitch -= 0.2 * bow
	c.y -= 0.18 * s * bow
	c.middle -= 0.5 * bow
	c.armRight += 0.4 * bow
	c.armLeft += 0.4 * bow
end

-- Habits of those who never land.
function Idles.airLook(c: Frame, e: number, f: number)
	local g = glance(f) * e
	c.headYaw += 0.5 * g
	c.yaw += 0.35 * g
	c.roll += 0.12 * g
end
function Idles.airSway(c: Frame, e: number, f: number, _: number, s: number)
	c.x += 0.9 * s * sin(f * TAU) * e
	c.roll -= 0.34 * math.cos(f * TAU) * e
end
function Idles.airDip(c: Frame, e: number, f: number, _: number, s: number)
	local dip = sin(f * TAU) * e
	c.hop -= 0.8 * s * dip
	c.pitch += 0.26 * math.cos(f * TAU) * e
	c.beat -= 0.35 * max(0, dip)
end
function Idles.airCurl(c: Frame, e: number, _: number, t: number)
	c.tail += (0.42 + 0.07 * sin(t * 7)) * e
	c.headPitch -= 0.32 * e
	c.pitch += 0.12 * e
	c.feeler -= 0.3 * e
end

-- Vampire moth: rolls its tongue out, tastes the air, rolls it up again.
function Idles.airUnroll(c: Frame, e: number, _: number, t: number)
	local taste = 0.75 + 0.12 * sin(t * 6)
	c.middle += taste * e
	c.tip += taste * e
	c.headPitch += 0.2 * e
	c.wing += 0.14 * e
end

-- Ashwing: folds up and shakes the ash out of its feathers.
function Idles.airShiver(c: Frame, e: number, f: number, t: number, s: number)
	local on = bump(f, 0.15, 0.7) * e
	c.wing += 0.55 * on + 0.1 * sin(t * 30) * on
	c.beat -= 0.8 * on
	c.roll += 0.08 * sin(t * 30) * on
	c.headRoll -= 0.16 * sin(t * 30 - 0.8) * on
	c.tailYaw += 0.14 * sin(t * 30 - 1.6) * on
	c.hop -= 0.35 * s * on
end
-- Phoenix: lifts a wing and smooths the feathers underneath, then holds its head high.
function Idles.airPreen(c: Frame, e: number, f: number, t: number, s: number)
	local tidy, proud = bump(f, 0, 0.62) * e, bump(f, 0.5, 1) * e
	c.headYaw += 0.85 * tidy
	c.headPitch += (-0.35 + 0.1 * sin(t * 9)) * tidy + 0.4 * proud
	c.roll -= 0.2 * tidy
	c.wing += 0.35 * proud
	c.pitch += 0.2 * proud
	c.hop += 0.3 * s * proud
end
-- Umbra knight: crosses its blades, bows, and opens them again.
function Idles.salute(c: Frame, e: number, f: number, _: number, s: number)
	local cross = bump(f, 0.05, 0.6) * e
	c.armYaw -= 0.5 * cross
	c.armRight -= 0.5 * cross
	c.armLeft -= 0.42 * cross
	c.headPitch -= 0.3 * cross
	c.y -= 0.12 * s * cross
	c.armYaw += 0.35 * bump(f, 0.6, 1) * e
	c.y += 0.1 * s * bump(f, 0.6, 1) * e
end
-- and lets the ring behind it spin up.
function Idles.loom(c: Frame, e: number, f: number, _: number, s: number)
	c.whirl += 2.4 * bump(f, 0, 1) * e
	c.pitch += 0.1 * e
	c.y += 0.16 * s * e
	c.armYaw += 0.3 * e
	c.headPitch -= 0.12 * e
end

-- Plays whatever this unit is up to at time t. `calm` 0..1 fades it out when there is something better to do.
function Idles.play(c: Frame, list: { Gesture }, t: number, seed: number, calm: number, s: number)
	local n = #list
	if n == 0 then
		return
	end
	local at = t / PERIOD + seed * 0.381966
	local turn = math.floor(at)
	local f = (at - turn - FROM) / (TO - FROM)
	if f <= 0 or f >= 1 then
		return
	end
	-- a fresh draw per turn and unit; one in four turns is spent standing still
	local draw = sin(turn % 4096 * 12.9898 + seed % 4096 * 78.233) * 43758.5453
	draw = (draw - math.floor(draw)) * (n * 1.34)
	local gesture = list[math.floor(draw) + 1]
	if gesture then
		gesture(c, min(1, 5 * f, 5 * (1 - f)) * calm, f, t, s)
	end
end
return Idles
