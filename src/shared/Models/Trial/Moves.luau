--!strict
-- How the fighters of "Last Ant Standing" hold themselves. A move adds to one Frame, like the attacks of the army's
-- ants: c = the frame, p = progress 0..1 (loops: seconds), s = the creature's scale, reach = studs it lunges.
-- "windup" ends in the pose "special" starts from, so the two halves join; "attack" is a whole move by itself.
local Ants = script.Parent.Parent.Ants
local Attacks = require(Ants.Attacks)
local Curves = require(Ants.Curves)
local Frame = require(Ants.Frame)
local bump, smooth = Curves.bump, Curves.smooth
local sin, cos, abs, min, max, pi, exp = math.sin, math.cos, math.abs, math.min, math.max, math.pi, math.exp
type Frame = Frame.Frame
export type Move = (c: Frame, p: number, s: number, reach: number) -> ()
export type Set = { [string]: Move }

-- Gone at once and slowly back: for the follow-through of a half that starts at its extreme.
local function release(p: number, by: number): number
	return 1 - smooth(p / by)
end
local function overshoot(p: number, turns: number): number
	return sin(p * 2 * pi * turns) * exp(-4 * p) * (1 - p)
end

---------------------------------------------------------------- champion

-- Two quick bites from the shoulders. The legs go on running under it.
local function bite(c: Frame, p: number, s: number)
	local lunge = bump(p, 0.08, 0.55)
	c.jaw += 1.1 * bump(p, 0, 0.34) - 0.3 * bump(p, 0.3, 0.7)
	c.z += s * (0.25 * bump(p, 0, 0.2) - 0.75 * lunge)
	c.pitch += 0.1 * bump(p, 0, 0.24) - 0.12 * lunge
	c.headPitch += 0.4 * bump(p, 0, 0.24) - 0.3 * lunge
	c.headYaw += 0.5 * overshoot(max(0, p - 0.3) / 0.7, 1.5)
	c.tailPitch += 0.12 * lunge
	c.feeler += 0.5 * lunge
end
local champion: Set = {
	attack = bite,
	windup = function(c, p, s)
		local k = smooth(p * 1.4)
		c.y -= 0.42 * s * k
		c.z += 0.5 * s * k
		c.pitch += 0.1 * k
		c.tailPitch += 0.08 * k
		c.jaw += 0.3 * k
	end,
	-- the dash: off like a bolt, stretched flat with the legs trailing, then on its heels
	special = function(c, p, s)
		local fly = 1 - smooth((p - 0.55) / 0.25)
		local brake = bump(p, 0.6, 1)
		c.air += 0.85 * fly
		c.y += s * (-0.35 * fly - 0.2 * brake)
		c.z -= 0.35 * s * fly
		c.pitch += -0.16 * fly + 0.26 * brake
		c.headPitch += 0.1 * fly - 0.2 * brake
		c.feeler += 1.1 * fly - 0.4 * brake
		c.tailPitch += 0.12 * fly -- out of the cape's way
		c.tailYaw += 0.4 * overshoot(max(0, p - 0.55) / 0.45, 1)
		c.jaw += 0.5 * fly
	end,
}

---------------------------------------------------------------- queens

-- Upright, with two hands: the arms do what the jaws and paws do for others. All of it is played big, because she is
-- seen from high above.
local queen: Set = {
	-- the right hand strikes, whatever it holds, and the whole trunk goes with it
	attack = function(c, p, s)
		local draw, hit = bump(p, 0, 0.3), bump(p, 0.12, 0.72)
		c.armRight += 1.3 * draw - 0.7 * hit
		c.armLeft += 0.9 * hit
		c.yaw += -0.35 * draw + 0.55 * hit
		c.z += s * (0.2 * draw - 0.75 * hit)
		c.pitch += 0.1 * draw - 0.24 * hit
		c.headPitch += 0.16 * hit
		c.headYaw -= 0.3 * hit
		c.jaw += 1.2 * hit
		c.tailPitch -= 0.2 * hit
		c.wing += 0.4 * hit
	end,
	windup = function(c, p, s)
		local k = smooth(p * 1.4)
		c.y -= 0.36 * s * k
		c.z += 0.4 * s * k
		c.pitch += 0.12 * k
		c.armRight += 0.4 * k
		c.armLeft += 0.4 * k
	end,
	-- the dash: low over the sand, wings and arms swept back, then she digs her feet in
	special = function(c, p, s)
		local fly = 1 - smooth((p - 0.55) / 0.25)
		local brake = bump(p, 0.6, 1)
		c.air += 0.8 * fly
		c.hop += 0.3 * s * fly
		c.y += s * (-0.3 * fly - 0.2 * brake)
		c.pitch += -0.42 * fly + 0.22 * brake
		c.headPitch += 0.34 * fly - 0.16 * brake
		c.feeler += 0.8 * fly
		c.tailPitch += 0.2 * fly
		c.wing += (0.5 + 0.2 * sin(p * 60)) * fly
		c.armRight += -0.7 * fly + 0.7 * brake
		c.armLeft += -0.7 * fly + 0.7 * brake
		c.load -= 0.1 * s * fly
	end,
}

---------------------------------------------------------------- abilities

local CAST_AT = 0.4
-- Gathers until just before the strike, then opens and settles: 0..1 each.
local function gather(p: number): number
	return smooth(p / 0.26) * (1 - smooth((p - 0.32) / (CAST_AT - 0.32)))
end
local function open(p: number): number
	return smooth((p - 0.32) / (CAST_AT - 0.32)) * (1 - smooth((p - 0.62) / 0.38))
end

-- Folds up small, then throws herself wide open.
local function burst(c: Frame, p: number, s: number)
	local g, o = gather(p), open(p)
	c.armRight += 0.5 * g + 1.25 * o
	c.armLeft += 0.5 * g + 1.25 * o
	c.y += s * (-0.5 * g + 0.45 * o)
	c.pitch += -0.24 * g + 0.26 * o
	c.headPitch += -0.4 * g + 0.3 * o
	c.wing += -0.2 * g + 0.6 * o
	c.hop += 0.6 * s * bump(p, 0.34, 0.66)
	c.air += 0.7 * bump(p, 0.34, 0.66)
	c.load += 0.35 * s * o
	c.jaw += o
	c.roll += 0.03 * sin(p * 90) * o
end
-- Winds up with one arm and hurls.
local function throw(c: Frame, p: number, s: number)
	local g, o = gather(p), open(p)
	c.armRight += 1.7 * g - 0.8 * o
	c.armLeft += -0.3 * g + 0.8 * o
	c.yaw += -0.6 * g + 0.6 * o
	c.headYaw += 0.45 * g - 0.4 * o
	c.pitch += 0.24 * g - 0.26 * o
	c.z += s * (0.4 * g - 0.7 * o)
	c.wing += 0.4 * o
	c.jaw += 0.8 * o
end
-- Rears up over everybody and comes down with all her weight.
local function stamp(c: Frame, p: number, s: number)
	local g, o = gather(p), open(p)
	c.pitch += 0.5 * g - 0.12 * o
	c.y += s * (0.7 * g - 0.5 * o)
	c.stepUp += 1 * s * g
	c.step += 0.5 * s * g
	c.armRight += 1.4 * g - 0.3 * o
	c.armLeft += 1.4 * g - 0.3 * o
	c.headPitch += -0.1 * g - 0.2 * o
	c.splay += 0.6 * o
	c.jaw += 0.9 * g
	c.wing += 0.5 * g
	c.roll += 0.06 * overshoot(max(0, p - CAST_AT) / (1 - CAST_AT), 2)
end
-- Goes up on her wings, or without any, and spins once.
local function soar(c: Frame, p: number, s: number)
	local g, o = gather(p), open(p)
	local up = bump(p, 0.18, 0.86)
	c.y -= 0.4 * s * g
	c.hop += 1.7 * s * up
	c.air += up
	c.yaw += 2 * pi * smooth((p - 0.2) / 0.55)
	c.armRight += 0.9 * up
	c.armLeft += 0.9 * up
	c.wing += (0.3 + 0.3 * sin(p * 80)) * up
	c.headPitch += 0.2 * o
	c.tailPitch += 0.2 * up
	c.load += 0.2 * s * up
end
-- Lifts both hands to the sky and calls, trembling.
local function call(c: Frame, p: number, s: number)
	local e, o = smooth(p / 0.3) * (1 - smooth((p - 0.7) / 0.3)), open(p)
	c.armRight += 1.35 * e
	c.armLeft += 1.35 * e
	c.y += s * (0.35 * e + 0.15 * o)
	c.pitch += 0.2 * e
	c.headPitch += 0.4 * e
	c.headYaw += 0.12 * sin(p * 50) * o
	c.feeler += 0.5 * e
	c.wing += 0.5 * e
	c.tailPitch -= 0.16 * e
	c.load += 0.4 * s * e
	c.jaw += 1.1 * o
end
-- Which goes with what each of them does, see Config/Trial.
local casts: Set = {
	breeze = throw,
	clove = soar,
	nettle = burst,
	cobble = stamp,
	bristle = call,
	fern = throw,
	sorrel = stamp,
	marigold = call,
	ember = burst,
	swift = throw,
	umbra = burst,
	sage = call,
	thorn = stamp,
	goldie = call,
	aurora = call,
	obsidian = stamp,
	mirage = soar,
	tempest = call,
	solstice = soar,
	primordia = burst,
}

---------------------------------------------------------------- nipper

local nipper: Set = {
	-- a hop with the mouth wide open
	attack = function(c, p, s)
		local jump = bump(p, 0.16, 0.6)
		c.y -= 0.3 * s * bump(p, 0, 0.24)
		c.z += 0.5 * s * bump(p, 0, 0.24)
		c.hop += 0.9 * s * jump
		c.leap += 1.1 * s * jump
		c.jaw += 1.5 * bump(p, 0, 0.44) - 0.3 * bump(p, 0.4, 0.8)
		c.pitch += 0.4 * bump(p, 0.1, 0.36) - 0.3 * bump(p, 0.3, 0.6)
		c.tailPitch -= 0.5 * jump
	end,
	-- wiggles its rear like a cat
	windup = function(c, p, s)
		local k = smooth(p * 2)
		c.y -= 0.34 * s * k
		c.z += 0.5 * s * k
		c.pitch -= 0.2 * k
		c.headPitch += 0.4 * k
		c.tailYaw += 0.7 * sin(p * 30) * k
		c.yaw += 0.12 * sin(p * 30) * k
		c.jaw += 0.8 * k
	end,
	special = function(c, p, s)
		local jump = sin(min(1, p / 0.8) * pi)
		c.hop += 1.3 * s * jump
		c.pitch += 0.4 * bump(p, 0, 0.45) - 0.35 * bump(p, 0.4, 0.95)
		c.jaw += 1.4 * jump
		c.tailPitch -= 0.4 * jump
	end,
}

---------------------------------------------------------------- spitter

local spitter: Set = {
	attack = function(c, p, s)
		Attacks.spit(c, p, s)
	end,
	-- tail up over the head, pumping harder and harder
	windup = function(c, p, s)
		local k = smooth(p * 1.8)
		local pump = sin(p * p * 26) * k
		c.tail += (0.95 + 0.12 * pump) * k
		c.pitch += 0.2 * k
		c.headPitch -= 0.2 * k
		c.y += s * (0.1 * k + 0.05 * pump)
		c.z -= 0.14 * s * k
		c.spread += 0.35 * k
		Frame.paws(c, k, k, 0.5, 0.12, -0.5)
	end,
	-- lets go, is thrown back and rocks to rest
	special = function(c, p, s)
		local held, kick = release(p, 0.8), bump(p, 0, 0.5)
		c.tail += 0.95 * held + 0.95 * bump(p, 0, 0.34) + 0.2 * overshoot(p, 2)
		c.pitch += 0.2 * held + 0.2 * kick
		c.headPitch -= 0.2 * held + 0.2 * kick
		c.y += s * (0.1 * held - 0.25 * kick)
		c.z += s * (-0.14 * held + 0.75 * kick)
		c.spread += 0.35 * held
		Frame.paws(c, held, held, 0.5, 0.12, -0.5)
	end,
}

---------------------------------------------------------------- brute

local brute: Set = {
	attack = function(c, p, s, reach)
		Attacks.toss(c, p, s, reach)
		c.headPitch += 0.5 * bump(p, 0.36, 0.7)
	end,
	-- a bull: head down, paws the ground three times, snorts, and settles back on its haunches
	windup = function(c, p, s)
		local k = smooth(p * 2.2)
		local scrape = (p * 3.4) % 1
		local paw = if p < 0.88 then bump(scrape, 0, 0.9) * k else 0
		local coil = smooth((p - 0.8) / 0.2)
		c.pitch -= 0.13 * k
		c.headPitch -= (0.34 + 0.12 * coil) * k
		c.headRoll += 0.12 * sin(p * 20) * k * (1 - coil)
		c.y -= s * (0.16 * k + 0.16 * coil)
		c.z += s * (0.3 * k + 0.75 * coil)
		c.roll += 0.05 * sin(p * 21) * k
		c.tailPitch -= 0.25 * k
		-- the hoof reaches out on the way up and rakes back on the way down
		Frame.paws(c, paw, 0, 0.3, -0.42, -0.75 + 1.1 * scrape)
	end,
	-- the charge, for as long as it lasts: horns low, shoulders pumping. `p` = seconds
	special = function(c, p, s)
		local k = smooth(0.4 + p * 5)
		c.pitch += (-0.16 + 0.07 * sin(p * 24)) * k
		c.headPitch += (-0.24 - 0.05 * sin(p * 24)) * k
		c.y += s * (-0.14 + 0.12 * abs(sin(p * 12))) * k
		c.z -= 0.35 * s * k
		c.roll += 0.06 * sin(p * 12) * k
		c.tailPitch -= 0.35 * k
	end,
}

---------------------------------------------------------------- burster

local burster: Set = {
	attack = bite,
	-- how full it is comes from the size of its belly, see Trial.pose; the rest of it only tries to hold on
	windup = function(c, p, s)
		local shake = sin(p * p * 70) * p
		c.y += 0.5 * s * p
		c.x += 0.14 * s * shake
		c.roll += 0.1 * shake
		c.pitch -= 0.24 * p
		c.tail += 0.35 * p
		c.headPitch += 0.5 * p
		c.headYaw += 0.25 * sin(p * 40) * p
		c.splay += 0.6 * p
		c.feeler += 0.6 * p
	end,
}

---------------------------------------------------------------- matriarch

local function reared(c: Frame, k: number, s: number)
	c.pitch += 0.72 * k
	c.y += 0.95 * s * k
	c.z += 0.6 * s * k
	c.headPitch -= 0.42 * k
	c.tailPitch += 0.42 * k
	c.jaw += 0.8 * k
	Frame.paws(c, k, k, 0.62, 0.34, -0.62)
end
local matriarch: Set = {
	attack = function(c, p, s, reach)
		Attacks.stomp(c, p, s, reach)
	end,
	-- gathers low, then up and up, and hangs there
	windup = function(c, p, s)
		local up = smooth((p - 0.16) / 0.5)
		c.y -= 0.35 * s * bump(p, 0, 0.36)
		c.pitch -= 0.12 * bump(p, 0, 0.36)
		reared(c, up * (1 + 0.05 * sin(p * 28) * up), s)
		c.headYaw += 0.2 * sin(p * 9) * up
		c.pawX += 0.1 * sin(p * 28) * up
	end,
	-- the whole weight comes down, bounces once, and she shakes herself
	special = function(c, p, s)
		local fall = min(1, p / 0.1)
		local up = 1 - fall * fall
		if up > 0 then
			reared(c, up, s)
		end
		local crash = if p > 0.1 then 1 - smooth((p - 0.1) / 0.5) else fall * fall
		c.y -= 0.62 * s * crash
		c.splay += 0.7 * crash
		c.pitch -= 0.14 * crash
		c.headPitch -= 0.3 * crash
		c.y += 0.3 * s * bump(p, 0.1, 0.3)
		c.tailPitch -= 0.5 * bump(p, 0.04, 0.4)
		c.headRoll += 0.3 * overshoot(max(0, p - 0.4) / 0.6, 2.5)
		c.jaw += 0.5 * crash
	end,
	-- calls her brood: throws the head back and shrieks. `p` = seconds
	cheer = function(c, p, s)
		local k = smooth(p * 4)
		c.pitch += 0.3 * k
		c.y += 0.35 * s * k
		c.headPitch += (0.55 + 0.08 * sin(p * 34)) * k
		c.jaw += (0.9 + 0.2 * sin(p * 34)) * k
		c.feeler += 0.5 * k
		c.tailPitch += 0.2 * sin(p * 9) * k
		Frame.paws(c, k, k, 0.7, 0.2, -0.45)
	end,
}

---------------------------------------------------------------- the host

-- Up on the hind legs, as he liked to stand before a bout; both front pairs are free.
local function upright(c: Frame, k: number, s: number)
	c.pitch += 0.5 * k
	c.y += 0.55 * s * k
	c.z += 0.3 * s * k
	c.headPitch -= 0.4 * k
	c.tailPitch += 0.3 * k
end
-- All loops: `p` = seconds. `k` rises when a loop begins, so it grows out of standing.
local host: Set = {
	-- "Come on, come on": a big scoop with one paw, the head going with it, a nod towards the hole
	beckon = function(c, p, s)
		local k = smooth(p * 3)
		local scoop = 0.5 - 0.5 * cos(p * 7.5)
		c.pitch += 0.2 * k
		c.y += 0.22 * s * k
		c.headRoll += 0.16 * sin(p * 3.75) * k
		c.headPitch += (0.2 * scoop - 0.1) * k
		c.jaw += 0.4 * scoop * k
		c.yaw += 0.1 * sin(p * 3.75) * k
		Frame.paws(c, k, 0, 0.35 + 0.25 * scoop, -0.1 + 0.6 * scoop, -0.95 + 0.6 * scoop)
	end,
	-- both paws high, swaying
	wave = function(c, p, s)
		local k = smooth(p * 4)
		local sway = sin(p * 9)
		upright(c, k, s)
		c.headRoll += 0.14 * sway * k
		c.jaw += 0.5 * k
		c.feeler += 0.3 * sway * k
		c.y += 0.12 * s * abs(sway) * k
		Frame.paws(c, k, k, 0.62 + 0.25 * sway, 0.75, -0.5)
	end,
	-- jab, jab, hook, duck: two seconds a round, fought against nobody
	box = function(c, p, s)
		local k = smooth(p * 4)
		local beat = p % 2
		local left, right = bump(beat, 0.1, 0.42) + bump(beat, 0.44, 0.76), bump(beat, 0.8, 1.2)
		local duck = bump(beat, 1.3, 1.85)
		upright(c, k * (1 - 0.8 * duck), s)
		c.y += s * (0.1 * abs(sin(p * 9)) - 0.5 * duck) * k
		c.x += 0.35 * s * sin(p * 3.14) * k
		c.yaw += (0.3 * right - 0.24 * left) * k
		c.roll += 0.25 * duck * k
		c.z -= 0.5 * s * (left * 0.7 + right) * k
		c.headPitch -= 0.15 * k
		c.jaw += 0.3 * (left + right) * k
		local punch = max(left, right)
		Frame.paws(
			c,
			k * (0.62 + 0.38 * right) * (1 - 0.5 * left),
			k * (0.62 + 0.38 * left) * (1 - 0.5 * right),
			0.3 - 0.2 * punch,
			0.3 + 0.1 * punch,
			-0.6 - 0.6 * punch
		)
	end,
	-- shades his eyes and searches the yard
	look = function(c, p, s)
		local k = smooth(p * 3)
		local search = sin(p * 1.9)
		c.pitch += 0.26 * k
		c.y += 0.3 * s * k
		c.headYaw += 0.85 * search * k
		c.yaw += 0.2 * search * k
		c.headPitch += 0.06 * sin(p * 4) * k
		c.feeler += 0.4 * k
		Frame.paws(c, k, 0, 0.1, 0.72, -0.72)
	end,
	-- shows off the belt: chest out, paws to it, a kiss of the head left and right
	flex = function(c, p, s)
		local k = smooth(p * 3)
		local pump = 0.5 - 0.5 * cos(p * 5)
		upright(c, k, s)
		c.headYaw += 0.7 * sin(p * 2.5) * k
		c.headPitch += 0.3 * k
		c.roll += 0.12 * sin(p * 2.5) * k
		c.jaw += 0.3 * pump * k
		Frame.paws(c, k, k, 0.95 - 0.35 * pump, 0.35 + 0.35 * pump, -0.1)
	end,
}

local Moves: { [string]: Set } = {
	champion = champion,
	queen = queen,
	nipper = nipper,
	spitter = spitter,
	brute = brute,
	burster = burster,
	matriarch = matriarch,
	host = host,
}
-- Moves that go on for as long as they are asked for, in seconds instead of progress.
local loops: { [string]: { [string]: boolean } } = {
	brute = { special = true },
	matriarch = { cheer = true },
	host = { beckon = true, wave = true, box = true, look = true, flex = true },
}
return { of = Moves, loops = loops, casts = casts, CAST_AT = CAST_AT }
