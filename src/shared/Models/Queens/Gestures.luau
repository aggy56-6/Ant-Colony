--!strict
-- What queens do: a habit of her own for each, a grand entrance, and thanks for the crown. Same rules as Ants/Attacks:
-- c = the frame to add to, p = progress 0..1, s = scale. Everything but an entrance starts and ends in the rest pose.
local Curves = require(script.Parent.Parent.Ants.Curves)
local Frame = require(script.Parent.Parent.Ants.Frame)
local Idles = require(script.Parent.Parent.Ants.Idles)
type Frame = Frame.Frame
export type Act = {
	run: (c: Frame, p: number, s: number) -> (),
	seconds: number,
	walks: number?, -- on her feet until this progress
}
local sin, max, min, abs = math.sin, math.max, math.min, math.abs
local bump, smooth = Curves.bump, Curves.smooth
local TAU = 2 * math.pi

-- Up between `from` and `to`, held, and down by `off`.
local function hold(p: number, from: number, to: number, on: number, off: number): number
	return smooth((p - from) / (to - from)) * (1 - smooth((p - on) / (off - on)))
end
-- A knock at `at` that rings out.
local function jolt(p: number, at: number, long: number): number
	local q = (p - at) / long
	return if q <= 0 or q >= 1 then 0 else sin(q * TAU * 2) * (1 - q) * (1 - q)
end
local function beat(p: number, times: number): number
	return sin(p * TAU * times)
end

local Gestures = {}

---------------------------------------------------------------- small habits every queen has

local function regard(c: Frame, e: number, f: number)
	c.headYaw += 0.5 * sin(f * TAU) * e
	c.headPitch += 0.12 * e
	c.headRoll += 0.08 * sin(f * TAU * 2) * e
	c.feeler += 0.15 * e
end
-- Strokes one antenna with the free hand.
local function preen(c: Frame, e: number, f: number, _: number, s: number)
	c.armLeft += (0.85 + 0.08 * beat(f, 4)) * e
	c.headRoll -= 0.2 * e
	c.headYaw += 0.28 * e
	c.headPitch -= 0.12 * e
	c.feeler -= 0.25 * (0.5 + 0.5 * beat(f, 4)) * e
	c.y += 0.04 * s * e
end
local function fan(c: Frame, e: number, f: number)
	c.wing += (0.22 + 0.14 * beat(f, 5)) * e
	c.tailPitch -= 0.1 * e
	c.headPitch += 0.1 * e
end
-- Shifts her weight and settles again.
local function settle(c: Frame, e: number, f: number, _: number, s: number)
	local rock = sin(f * TAU) * e
	c.x += 0.14 * s * rock
	c.roll -= 0.045 * rock
	c.headRoll += 0.09 * rock
	c.tailYaw += 0.12 * rock
	c.armRight += 0.12 * e
end
Gestures.habits = { regard, preen, fan, settle, Idles.pulse } :: { Idles.Gesture }

---------------------------------------------------------------- one of a kind

local own: { [string]: Act } = {}
Gestures.own = own
local function habit(id: string, seconds: number, run: (c: Frame, p: number, s: number) -> ())
	own[id] = { run = run, seconds = seconds }
end

habit("breeze", 3.2, function(c, p, s) -- flutters off the ground, parasol up, and floats down
	local e, up = hold(p, 0.05, 0.25, 0.62, 0.85), hold(p, 0.2, 0.45, 0.55, 0.88)
	c.wing += 0.42 * beat(p, 22) * e
	c.hop += 0.75 * s * up
	c.air += up
	c.y -= 0.16 * s * (bump(p, 0.06, 0.26) + bump(p, 0.82, 1))
	c.armRight += 0.5 * e
	c.armLeft += 0.5 * e
	c.headPitch += 0.2 * up
	c.roll += 0.06 * beat(p, 2) * up
	c.tailPitch += 0.16 * up
end)
habit("clove", 3.4, function(c, p) -- buries her face in the sheaf, sighs
	local e, sigh = hold(p, 0, 0.22, 0.52, 0.66), bump(p, 0.56, 1)
	c.armLeft += 0.6 * e
	c.headYaw += 0.42 * e
	c.headPitch += (-0.24 + 0.05 * beat(p, 9)) * e + 0.24 * sigh
	c.headRoll += 0.14 * e - 0.1 * sigh
	c.feeler += 0.24 * beat(p, 9) * e
	c.pitch += 0.05 * sigh
	c.armRight += 0.35 * sigh
end)
habit("nettle", 2.6, function(c, p, s) -- spars with nobody, on her toes
	local e = hold(p, 0, 0.14, 0.82, 1)
	local jab = max(0, beat(p, 4))
	c.hop += 0.16 * s * abs(beat(p, 4)) * e
	c.air += 0.35 * abs(beat(p, 4)) * e
	c.armRight += (0.2 + 0.85 * jab * jab) * e
	c.armLeft += 0.75 * e
	c.yaw += 0.2 * beat(p, 2) * e
	c.z -= 0.24 * s * jab * e
	c.headPitch -= 0.1 * e
	c.jaw += 0.5 * jab * e
	c.wing += 0.3 * beat(p, 12) * e
end)
habit("cobble", 3.2, function(c, p, s) -- three blows of the hammer, then looks whether it is straight
	local e = hold(p, 0, 0.08, 0.6, 0.72)
	local swing = max(0, sin(p / 0.66 * TAU * 3)) ^ 2
	c.armRight += (1.1 * swing - 0.14) * e
	c.headPitch -= 0.22 * e
	c.y -= 0.1 * s * (1 - swing) * e
	c.roll += 0.03 * jolt(p, 0.14, 0.2) + 0.03 * jolt(p, 0.36, 0.2) + 0.05 * jolt(p, 0.58, 0.24)
	local check = bump(p, 0.66, 1)
	c.headRoll += 0.34 * check
	c.headYaw -= 0.3 * check
end)
habit("bristle", 3, function(c, p, s) -- heels together, salute, eyes front
	local e = hold(p, 0.12, 0.2, 0.74, 0.84)
	c.y += 0.16 * s * e - 0.12 * s * bump(p, 0.02, 0.14)
	c.pitch += 0.07 * e
	c.headPitch += 0.08 * e + 0.05 * jolt(p, 0.2, 0.2)
	c.armLeft += 1.42 * e
	c.armRight += 0.12 * e + 0.6 * bump(p, 0.78, 1)
	c.roll += 0.05 * jolt(p, 0.18, 0.22) + 0.04 * jolt(p, 0.84, 0.16)
	c.jaw += 0.7 * bump(p, 0.36, 0.52)
end)
habit("fern", 4, function(c, p, s) -- lifts the spyglass and sweeps the horizon
	local e = hold(p, 0, 0.18, 0.84, 1)
	local sweep = sin((p - 0.18) * TAU * 1.5) * hold(p, 0.16, 0.3, 0.78, 0.86)
	c.armRight += 0.78 * e
	c.armLeft += 0.5 * e
	c.yaw += 0.3 * sweep
	c.headYaw += (0.24 * sweep) - 0.14 * e
	c.headPitch -= 0.08 * e
	c.y += 0.1 * s * e
	c.tailYaw -= 0.26 * sweep
end)
habit("sorrel", 4.6, function(c, p, s) -- nods off over her spade and wakes with a start
	local doze = smooth(p / 0.5) * (1 - smooth((p - 0.6) / 0.05))
	local start = bump(p, 0.58, 0.82)
	c.headPitch += (-0.5 + 0.05 * beat(p, 5)) * doze + 0.34 * start
	c.headRoll += 0.18 * doze
	c.pitch -= 0.08 * doze
	c.y -= 0.12 * s * doze
	c.feeler -= 0.4 * doze - 0.6 * start
	c.hop += 0.22 * s * bump(p, 0.6, 0.72)
	c.headYaw += 0.4 * beat((p - 0.66) * 2, 1) * hold(p, 0.66, 0.72, 0.88, 1)
	c.jaw += 0.5 * start
end)
habit("marigold", 4, function(c, p) -- addresses the court, left and right
	local e = hold(p, 0, 0.12, 0.86, 1)
	c.armRight += (0.75 + 0.3 * beat(p, 3)) * e
	c.armLeft += 0.3 * e
	c.yaw += 0.14 * beat(p, 1) * e
	c.headYaw += 0.3 * beat(p, 1) * e
	c.headPitch += (0.08 + 0.09 * beat(p, 6)) * e
	c.jaw += 0.45 * max(0, beat(p, 7)) * e
	c.pitch += 0.05 * e
end)
habit("ember", 3, function(c, p, s) -- draws breath, and the fire roars up
	local breath, roar = bump(p, 0, 0.42), hold(p, 0.36, 0.42, 0.7, 0.96)
	c.tailPitch += 0.18 * breath - 0.2 * roar
	c.y += s * (0.14 * breath - 0.06 * roar)
	c.pitch += 0.08 * breath + 0.1 * roar
	c.headPitch += -0.1 * breath + 0.24 * roar
	c.jaw += 0.9 * roar
	c.armRight += 0.9 * roar
	c.armLeft += 0.7 * roar
	c.roll += 0.018 * beat(p, 24) * roar
	c.load += 0.12 * s * roar
end)
habit("swift", 3, function(c, p, s) -- flies a turn without moving from the spot
	local e = hold(p, 0.04, 0.2, 0.78, 0.94)
	c.hop += 0.55 * s * e
	c.air += e
	c.roll += 0.42 * beat(p, 1.5) * e
	c.yaw += 0.24 * beat(p, 1.5) * e
	c.headRoll -= 0.26 * beat(p, 1.5) * e
	c.wing += (0.1 + 0.24 * beat(p, 16)) * e
	c.armRight += 0.55 * e
	c.armLeft += 0.55 * e
	c.tailPitch += 0.2 * e
	c.y -= 0.16 * s * (bump(p, 0, 0.12) + bump(p, 0.9, 1))
end)
habit("umbra", 4, function(c, p, s) -- hides behind her hands, then lets the night out
	local hide, show = hold(p, 0, 0.2, 0.42, 0.54), hold(p, 0.44, 0.58, 0.76, 1)
	c.armRight += 0.95 * hide + 0.3 * show
	c.armLeft += 0.95 * hide + 0.5 * show
	c.headPitch += -0.34 * hide + 0.26 * show
	c.pitch += -0.06 * hide + 0.08 * show
	c.y += s * (-0.14 * hide + 0.14 * show)
	c.headYaw += 0.2 * beat(p, 2) * show
	c.tailPitch -= 0.14 * show
end)
habit("sage", 4.4, function(c, p) -- writes, thinks, writes the last word
	local write = hold(p, 0, 0.1, 0.4, 0.48) + hold(p, 0.72, 0.78, 0.9, 1)
	local think = hold(p, 0.44, 0.54, 0.66, 0.74)
	c.armRight += (0.42 + 0.07 * beat(p, 16)) * write + 0.95 * think
	c.headYaw += 0.3 * write - 0.22 * think
	c.headPitch += -0.2 * write + 0.22 * think
	c.headRoll += 0.16 * think
	c.yaw += 0.08 * write
	c.armLeft += 0.4 * write
end)
habit("thorn", 3, function(c, p, s) -- lance to the sky, once, and again
	local first, second = bump(p, 0.08, 0.42), hold(p, 0.42, 0.52, 0.76, 0.96)
	c.armRight += 0.9 * first + 1.15 * second
	c.armLeft += 0.4 * second
	c.pitch += 0.08 * first + 0.2 * second
	c.y += s * (0.1 * first + 0.2 * second)
	c.headPitch += 0.1 * first + 0.12 * second
	c.jaw += 0.5 * first + 1 * second
	c.roll += 0.05 * jolt(p, 0.38, 0.2) + 0.02 * beat(p, 20) * second
	c.tailPitch -= 0.2 * second
end)
habit("goldie", 2.8, function(c, p, s) -- tosses a coin, follows it with her eyes, catches it
	local fly = hold(p, 0.2, 0.34, 0.6, 0.74)
	c.armRight += -0.12 * bump(p, 0.04, 0.2) + 0.5 * bump(p, 0.14, 0.4) + 0.2 * bump(p, 0.68, 0.92)
	c.headPitch += 0.36 * fly
	c.headYaw -= 0.2 * hold(p, 0.08, 0.2, 0.8, 0.95)
	c.y -= 0.1 * s * (bump(p, 0.04, 0.2) + bump(p, 0.72, 0.9))
	c.headRoll += 0.14 * bump(p, 0.76, 1)
	c.armLeft += 0.12 * fly
end)
habit("aurora", 4.4, function(c, p, s) -- lifts the morning
	local e = hold(p, 0.02, 0.42, 0.66, 1)
	c.armRight += 1.15 * e
	c.armLeft += 1.15 * e
	c.headPitch += 0.24 * e
	c.pitch += 0.09 * e
	c.y += 0.22 * s * e
	c.feeler += 0.24 * e
	c.tailPitch -= 0.12 * e
	c.load += 0.24 * s * e
	c.roll += 0.03 * beat(p, 2) * e
end)
habit("obsidian", 3.2, function(c, p, s) -- rears up and brings all her weight down
	local rear, down = hold(p, 0.02, 0.3, 0.34, 0.42), bump(p, 0.36, 0.7)
	c.pitch += 0.26 * rear - 0.05 * down
	c.y += s * (0.22 * rear - 0.24 * down)
	c.stepUp += 0.6 * s * rear
	c.step += 0.3 * s * rear
	c.armRight += 1.05 * rear + 0.2 * down
	c.armLeft += 0.4 * rear + 0.3 * down
	c.headPitch += 0.06 * rear - 0.14 * down
	c.jaw += 0.8 * rear
	c.roll += 0.05 * jolt(p, 0.42, 0.34)
	c.headYaw += 0.12 * jolt(p, 0.42, 0.3)
	c.load += 0.16 * s * max(0, jolt(p, 0.42, 0.3))
end)
habit("mirage", 4.2, function(c, p, s) -- comes apart, sways between her echoes, is whole again
	local e = hold(p, 0.04, 0.3, 0.7, 0.98)
	c.x += 0.3 * s * beat(p, 2) * e
	c.headYaw += 0.34 * beat(p, 2) * e
	c.armRight += 0.6 * e
	c.armLeft += 0.6 * e
	c.headRoll += 0.14 * beat(p, 1) * e
	c.y += 0.16 * s * e
	c.load += 0.3 * s * e
end)
habit("tempest", 3.4, function(c, p, s) -- calls the lightning
	local e, crack = hold(p, 0.04, 0.24, 0.72, 0.96), hold(p, 0.34, 0.37, 0.6, 0.8)
	c.armRight += 0.75 * e + 0.45 * crack
	c.armLeft += 0.7 * e
	c.wing += 0.2 * e + 0.2 * beat(p, 26) * crack
	c.headPitch += 0.16 * e + 0.1 * crack
	c.pitch += 0.06 * e + 0.08 * crack
	c.jaw += 1 * crack
	c.roll += 0.026 * beat(p, 30) * crack
	c.hop += 0.3 * s * hold(p, 0.3, 0.38, 0.6, 0.84)
	c.air += 0.7 * hold(p, 0.3, 0.38, 0.6, 0.84)
end)
habit("solstice", 5, function(c, p, s) -- noon: rises with open arms, hangs there, comes down
	local e, up = hold(p, 0, 0.3, 0.68, 1), hold(p, 0.1, 0.42, 0.58, 0.94)
	c.armRight += 1 * e
	c.armLeft += 1.1 * e
	c.wing += 0.3 * e + 0.1 * beat(p, 8) * e
	c.hop += 0.95 * s * up
	c.air += up
	c.headPitch += 0.2 * e
	c.tailPitch += 0.2 * up
	c.load += 0.2 * s * up
end)
habit("primordia", 5.4, function(c, p, s) -- sinks into herself; then everything in her wakes
	local sink, wake = hold(p, 0, 0.24, 0.3, 0.46), hold(p, 0.32, 0.5, 0.74, 1)
	c.headPitch += -0.4 * sink + 0.24 * wake
	c.pitch += -0.07 * sink + 0.14 * wake
	c.y += s * (-0.26 * sink + 0.26 * wake)
	c.armRight += 0.95 * wake
	c.armLeft += 0.24 * sink + 1.1 * wake
	c.wing += -0.2 * sink + 0.34 * wake + 0.06 * beat(p, 10) * wake
	c.jaw += 0.7 * wake
	c.tailPitch += 0.12 * sink - 0.18 * wake
	c.roll += 0.02 * beat(p, 18) * hold(p, 0.36, 0.44, 0.52, 0.66)
end)

---------------------------------------------------------------- the crown

-- Bows; the crown rises off her head, sinks back onto it, and she looks up with open arms.
Gestures.crowned = {
	seconds = 2.8,
	run = function(c, p, s)
		local bow, proud = hold(p, 0, 0.18, 0.46, 0.6), hold(p, 0.52, 0.66, 0.8, 1)
		c.pitch += -0.17 * bow + 0.1 * proud
		c.headPitch += -0.3 * bow + 0.22 * proud
		c.y += s * (-0.2 * bow + 0.16 * proud) - 0.07 * s * bump(p, 0.52, 0.62)
		c.load += 1.25 * s * hold(p, 0.08, 0.26, 0.36, 0.54)
		c.armRight += 0.24 * bow + 0.7 * proud
		c.armLeft += 0.3 * bow + 0.95 * proud
		c.wing += -0.12 * bow + 0.34 * proud
		c.feeler += -0.35 * bow + 0.3 * proud
		c.tailPitch += 0.12 * bow - 0.12 * proud
		c.jaw += 0.4 * proud
	end,
} :: Act

---------------------------------------------------------------- entrances; these begin somewhere else

-- Walks in from behind and curtseys.
local stride: Act = {
	seconds = 2.4,
	walks = 0.5,
	run = function(c, p, s)
		c.leap -= 4.5 * s * (1 - min(1, p / 0.5) * (2 - min(1, p / 0.5)))
		local bow, proud = bump(p, 0.48, 0.82), bump(p, 0.68, 1)
		c.pitch -= 0.16 * bow
		c.headPitch += -0.26 * bow + 0.2 * proud
		c.y -= 0.16 * s * bow
		c.armLeft += 0.5 * bow + 0.6 * proud
		c.armRight += 0.4 * proud
	end,
}
-- Comes down on beating wings.
local alight: Act = {
	seconds = 2.8,
	run = function(c, p, s)
		local down = smooth(p / 0.55)
		c.hop += 6.5 * s * (1 - down)
		c.air += 1 - smooth((p - 0.46) / 0.1)
		c.wing += (0.2 + 0.42 * beat(p, 20)) * (1 - smooth((p - 0.5) / 0.25))
		c.roll += 0.1 * beat(p, 2.5) * (1 - down)
		c.y -= 0.34 * s * bump(p, 0.52, 0.72)
		local proud = hold(p, 0.62, 0.74, 0.84, 1)
		c.headPitch += -0.2 * bump(p, 0.5, 0.7) + 0.24 * proud
		c.armRight += 0.75 * proud
		c.armLeft += 0.95 * proud
		c.wing += 0.3 * proud
		c.tailPitch += 0.24 * (1 - down)
	end,
}
-- Drops like a stone and does not mind.
local stomp: Act = {
	seconds = 2.6,
	run = function(c, p, s)
		local fall = min(1, p / 0.22)
		c.hop += 7 * s * (1 - fall * fall)
		c.air += 1 - smooth((p - 0.18) / 0.05)
		c.y -= 0.5 * s * bump(p, 0.2, 0.5)
		c.splay += bump(p, 0.2, 0.5)
		c.headPitch -= 0.3 * bump(p, 0.2, 0.52)
		c.roll += 0.07 * jolt(p, 0.22, 0.34)
		local proud = hold(p, 0.5, 0.64, 0.8, 1)
		c.pitch += 0.12 * proud
		c.y += 0.14 * s * proud
		c.armRight += 1 * proud
		c.armLeft += 0.5 * proud
		c.headPitch += 0.1 * proud
		c.jaw += 0.9 * proud
	end,
}
-- Sinks out of the light, slowly, while whatever circles her closes in.
local descend: Act = {
	seconds = 3.6,
	run = function(c, p, s)
		local down = smooth(p / 0.62)
		c.hop += 6.5 * s * (1 - down)
		c.air += 1 - smooth((p - 0.54) / 0.12)
		local open = 1 - smooth((p - 0.72) / 0.28)
		c.armRight += 0.9 * open
		c.armLeft += 1 * open
		c.wing += (0.25 + 0.12 * beat(p, 7)) * open
		c.headPitch += (-0.24 + 0.5 * smooth((p - 0.5) / 0.2)) * open
		c.y -= 0.18 * s * bump(p, 0.58, 0.76)
		c.load += 0.8 * s * (1 - smooth((p - 0.6) / 0.2))
		c.tailPitch += 0.2 * (1 - down)
	end,
}
local entrances: { [string]: Act } = {
	breeze = alight,
	swift = alight,
	tempest = alight,
	cobble = stomp,
	thorn = stomp,
	obsidian = stomp,
	umbra = descend,
	aurora = descend,
	mirage = descend,
	solstice = descend,
	primordia = descend,
}
function Gestures.entrance(id: string): Act
	return entrances[id] or stride
end
return Gestures
