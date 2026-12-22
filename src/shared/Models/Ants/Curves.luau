--!strict
-- Shapes over the progress of a move, 0..1. Every one starts and ends at exactly 0 and never jumps, so moves can be
-- mixed freely and always come home to the rest pose.
local STRIKE_AT = 0.42 -- progress at which the blow lands
local WOUND = 0.28 -- wind-up complete
local HELD = 0.48 -- the blow is held this long, so the eye catches it
local sin, exp, pi = math.sin, math.exp, math.pi

local Curves = { STRIKE_AT = STRIKE_AT }

function Curves.smooth(x: number): number
	return if x <= 0 then 0 elseif x >= 1 then 1 else x * x * (3 - 2 * x)
end
-- Anticipation: gathers, then is let go into the blow.
function Curves.wind(p: number): number
	if p <= 0 or p >= STRIKE_AT then
		return 0
	elseif p < WOUND then
		return sin(p / WOUND * pi / 2)
	end
	local u = (p - WOUND) / (STRIKE_AT - WOUND)
	return 1 - u * u
end
-- The blow: speeds up all the way into contact, holds, returns softly.
function Curves.hit(p: number): number
	if p <= WOUND or p >= 1 then
		return 0
	elseif p < STRIKE_AT then
		local u = (p - WOUND) / (STRIKE_AT - WOUND)
		return u * u
	elseif p < HELD then
		return 1
	end
	return 1 - Curves.smooth((p - HELD) / (1 - HELD))
end
-- Recoil from the moment of contact: a jolt that dies away.
function Curves.kick(p: number): number
	if p <= STRIKE_AT or p >= 1 then
		return 0
	end
	local q = (p - STRIKE_AT) / (1 - STRIKE_AT)
	return q * 9 * exp(1 - q * 9) * (1 - q)
end
-- Shaking after contact, `turns` swings to either side.
function Curves.ring(p: number, turns: number): number
	if p <= STRIKE_AT or p >= 1 then
		return 0
	end
	local q = (p - STRIKE_AT) / (1 - STRIKE_AT)
	return sin(q * 2 * pi * turns) * (1 - q) * (1 - q)
end
-- One soft rise and fall between two moments.
function Curves.bump(p: number, from: number, to: number): number
	if p <= from or p >= to then
		return 0
	end
	local s = sin((p - from) / (to - from) * pi)
	return s * s
end
return Curves
