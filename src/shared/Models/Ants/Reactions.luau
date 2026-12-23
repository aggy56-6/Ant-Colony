--!strict
-- What happens to a creature, on top of whatever it is doing: being hit, being wary, winning, working.
local Curves = require(script.Parent.Curves)
local Frame = require(script.Parent.Frame)
type Frame = Frame.Frame
local sin, abs, exp, max, min = math.sin, math.abs, math.exp, math.max, math.min
local bump, smooth = Curves.bump, Curves.smooth
local Reactions = {}

-- Knocked along (x, z), a direction in its own space, over planted feet. `power` 0..1.
function Reactions.flinch(c: Frame, p: number, power: number, x: number, z: number, s: number)
	if p <= 0 or p >= 1 then
		return
	end
	local q = p * 6
	local e = q * exp(1 - q) * (1 - p) * power
	local shiver = sin(p * 22) * (1 - p) * (1 - p) * power * min(1, p * 8)
	c.x += 0.42 * s * x * e
	c.z += 0.42 * s * z * e
	c.y -= 0.3 * s * e
	c.pitch += 0.2 * z * e
	c.roll -= 0.22 * x * e
	c.headPitch += 0.3 * z * e
	c.headYaw += 0.24 * shiver
	c.headRoll += 0.12 * shiver
	c.tailPitch -= 0.26 * e
	c.tailYaw -= 0.2 * shiver
	c.jaw += 0.5 * e
	c.feeler += 0.7 * e
	c.wing += 0.3 * e
end

-- Enemies about: up on its toes, leaning in, jaws apart, antennae forward.
function Reactions.wary(c: Frame, k: number, t: number, s: number, rear: number)
	if k <= 0 then
		return
	end
	c.y += 0.14 * s * k
	c.z -= 0.12 * s * k
	c.pitch += (0.06 + 0.4 * rear) * k
	c.headPitch += (0.05 - 0.3 * rear + 0.04 * sin(t * 2.3)) * k
	c.headYaw += 0.16 * sin(t * 0.9) * k
	c.jaw += (0.34 + 0.12 * max(0, sin(t * 5))) * k
	c.feeler += 0.22 * k
	c.spread += 0.18 * k
	c.tailPitch -= 0.12 * k
	c.armRight -= 0.2 * k
	c.armLeft -= 0.2 * k
end

-- The ground is ours: three hops with the front feet in the air. Fliers roll over once.
function Reactions.cheer(c: Frame, p: number, t: number, s: number, fly: boolean)
	if p <= 0 or p >= 1 then
		return
	end
	local e = min(1, 6 * p, 6 * (1 - p))
	if fly then
		c.hop += 1.4 * s * bump(p, 0, 1)
		c.roll += 2 * math.pi * smooth((p - 0.12) / 0.7)
		c.pitch += 0.3 * bump(p, 0, 0.5)
		return
	end
	local hop = abs(sin(p * 3 * math.pi))
	c.hop += 0.5 * s * hop * e
	c.air += min(1, 1.4 * hop) * e
	c.y -= 0.2 * s * (1 - hop) * e
	c.pitch += 0.26 * e
	c.headPitch += 0.24 * e
	c.headYaw += 0.3 * sin(p * 18) * e
	c.jaw += 0.55 * (1 - hop) * e
	c.feeler += 0.3 * e
	c.middle -= 0.5 * e
	c.armRight += 0.8 * sin(t * 13) * e
	c.armLeft -= 0.8 * sin(t * 13) * e
	c.tailPitch -= 0.2 * e
	Frame.paws(
		c,
		e * (0.85 + 0.15 * sin(t * 13)),
		e * (0.85 - 0.15 * sin(t * 13)),
		0.45,
		0.3 + 0.1 * sin(t * 13),
		-0.45
	)
end

-- Digging, one scoop every 1.2 s: bite down, scrape with alternating feet, toss it over the shoulder.
Reactions.SCOOP = 1.2
Reactions.TOSS_AT = 0.62 -- of a scoop: the soil flies
function Reactions.dig(c: Frame, k: number, t: number, s: number)
	if k <= 0 then
		return
	end
	local p = t / Reactions.SCOOP % 1
	local down, toss = bump(p, 0, 0.6), bump(p, 0.5, 0.86)
	c.headPitch += (-0.52 * down + 0.5 * toss) * k
	c.headYaw += 0.34 * toss * k
	c.pitch += (-0.17 * down + 0.1 * toss) * k
	c.y -= 0.14 * s * down * k
	c.z += s * (-0.14 * down + 0.16 * toss) * k
	c.jaw += (0.6 * bump(p, 0.04, 0.36) - 0.15 * toss) * k
	c.feeler += 0.3 * down * k
	local scrape = sin(p * 6 * math.pi)
	local paws = bump(p, 0.08, 0.6) * k
	Frame.paws(c, max(0, scrape) * paws, max(0, -scrape) * paws, 0.2, -0.32, -0.5)
end
return Reactions
