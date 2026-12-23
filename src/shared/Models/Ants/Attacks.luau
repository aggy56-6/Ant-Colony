--!strict
-- One strike per way of fighting. Each gathers, lands exactly at Curves.STRIKE_AT, follows through and settles.
-- c = the frame to add to, p = progress 0..1, s = the creature's scale, reach = studs to lunge.
-- Fliers also get how far off (`far`) and how far below (`below`) their target is.
local Curves = require(script.Parent.Curves)
local Frame = require(script.Parent.Frame)
local wind, hit, kick, ring, bump = Curves.wind, Curves.hit, Curves.kick, Curves.ring, Curves.bump
type Frame = Frame.Frame
export type Attack = (c: Frame, p: number, s: number, reach: number, far: number, below: number) -> ()

-- Jaws thrown open, held open through the charge and shut on contact.
local function snap(c: Frame, p: number, open: number)
	if p < Curves.STRIKE_AT then
		local h = hit(p)
		c.jaw += open * (math.min(1, wind(p) + h) - h * h * h) - 0.3 * h * h * h
	else
		c.jaw -= 0.3 * hit(p)
	end
end
-- The whole creature charges: hind feet stay, the others step in with the blow and step back afterwards.
local function charge(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	c.z += reach * (0.55 * w - h)
	c.step += reach * 0.75 * h
	c.stepUp += s * 0.34 * (bump(p, 0.27, 0.42) + bump(p, 0.52, 0.94))
	c.y -= s * (0.2 * w + 0.06 * h)
end
-- Both front feet off the ground, aimed `x` out, `y` up and `z` back from the hip.
local function paws(c: Frame, amount: number, x: number, y: number, z: number)
	Frame.paws(c, amount, amount, x, y, z)
end

local Attacks = {}

-- Ants and termites: lunge, bite, and a tug from side to side.
function Attacks.bite(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 1.15)
	snap(c, p, 0.95)
	c.pitch += 0.13 * w - 0.05 * h
	c.headPitch += 0.42 * w - 0.3 * h
	local tug = ring(p, 2)
	c.headYaw += 0.42 * tug
	c.yaw += 0.09 * tug
	c.feeler += 0.5 * w + 0.7 * h
	c.tailPitch += -0.2 * w + 0.16 * h
end

-- Banner major: stands up on its hind legs, comes down with its whole weight.
function Attacks.stomp(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach)
	snap(c, p, 0.9)
	c.pitch += 0.38 * w - 0.12 * h + 0.05 * ring(p, 2)
	c.y += s * 0.42 * w
	c.headPitch += 0.15 * w - 0.25 * h
	paws(c, w, 0.35, 0.02, -0.55)
	c.tailPitch += 0.18 * w - 0.1 * h
end

-- Stag beetle: closes its antlers low, then heaves the catch up.
function Attacks.pincer(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 1.1)
	snap(c, p, 0.75)
	local heave = bump(p, 0.42, 0.86)
	c.pitch += -0.08 * w - 0.05 * h + 0.24 * heave
	c.headPitch += -0.26 * w - 0.12 * h + 0.62 * heave
	c.y += s * 0.22 * heave
	c.headRoll += 0.16 * ring(p, 1.5)
end

-- Hercules beetle: horn under the target, a toss over the shoulder.
function Attacks.toss(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 1.15)
	local heave = bump(p, 0.36, 0.8)
	c.pitch += -0.16 * w - 0.08 * h + 0.42 * heave
	c.headPitch += -0.1 * w + 0.22 * heave
	c.middle += -1.2 * w + h
	c.y += s * (0.3 * heave - 0.08 * w)
	c.roll += 0.13 * ring(p, 1)
	c.tailPitch += 0.1 * w
end

-- Weevil: hammers with its beak, a hard blow and a second tap.
function Attacks.peck(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	local again = bump(p, 0.6, 0.78)
	charge(c, p, s, reach * 1.25)
	c.pitch += 0.26 * w - 0.16 * h - 0.1 * again
	c.headPitch += 0.4 * w - 0.38 * h - 0.3 * again + 0.2 * bump(p, 0.5, 0.66)
	c.middle += -0.9 * w - 0.25 * h - 0.4 * again
	c.y += s * 0.14 * w
end

-- Ladybird: a shoulder charge that bounces off.
function Attacks.ram(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 1.35)
	c.pitch += -0.1 * w + 0.05 * h + 0.16 * kick(p)
	c.headPitch += -0.34 * w - 0.2 * h
	c.z += s * 0.34 * kick(p)
	c.y += s * 0.16 * kick(p)
	c.roll += 0.1 * ring(p, 2)
end

-- Field cricket: a leap off its great hind legs, head first, and a hop back.
function Attacks.leap(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	c.y -= s * 0.55 * w
	c.z += s * 0.35 * w
	c.leap += reach * 1.25 * h
	c.hop += s * (1.15 * bump(p, 0.3, 0.46) + 0.7 * bump(p, 0.5, 0.92))
	c.air += bump(p, 0.29, 0.44) + bump(p, 0.52, 0.9)
	c.pitch += 0.2 * w - 0.14 * h + 0.12 * kick(p)
	c.headPitch += 0.12 * w - 0.35 * h
	c.feeler += 0.5 * h
end

-- Bullet and velvet ant: rears over the target and drives the sting in from below, pumping twice.
function Attacks.sting(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 0.7)
	local pump = bump(p, 0.48, 0.62) + bump(p, 0.62, 0.76)
	c.tail += -0.4 * w + 1.15 * h + 0.14 * pump
	c.pitch += -0.1 * w + 0.36 * h
	c.y += s * (0.1 * w + 0.42 * h)
	c.headPitch += 0.2 * w - 0.3 * h
	paws(c, h, 0.45, 0.02, -0.6)
	c.feeler += 0.4 * w
	snap(c, p, 0.6)
end

-- Acid spitter: rears up, whips the abdomen over its head and is thrown back by the shot.
function Attacks.spit(c: Frame, p: number, s: number)
	local w, h, k = wind(p), hit(p), kick(p)
	c.tail += 0.5 * w + 1.95 * h + 0.14 * ring(p, 2)
	c.pitch += 0.22 * w + 0.12 * h + 0.1 * k
	c.headPitch += -0.12 * w - 0.34 * h
	c.y += s * (0.12 * w - 0.1 * h - 0.16 * k)
	c.z += s * (-0.12 * w + 0.12 * h + 0.42 * k)
	paws(c, math.min(1, w + 0.6 * h), 0.5, 0.12, -0.55)
	c.feeler -= 0.5 * h
	c.spread += 0.4 * h
end

-- Nasute termite: the head is the gun.
function Attacks.squirt(c: Frame, p: number, s: number)
	local w, h, k = wind(p), hit(p), kick(p)
	c.headPitch += 0.34 * w - 0.12 * h + 0.55 * k
	c.pitch += 0.12 * w + 0.12 * k
	c.z += s * (0.34 * w - 0.34 * h + 0.75 * k)
	c.y -= s * 0.16 * w
	c.tailPitch += -0.24 * w + 0.2 * h + 0.16 * ring(p, 2)
end

-- Bombardier: turns its flank, swings the cannon over its shoulder and fires in three bursts.
function Attacks.spray(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	local k = kick(p) + 0.6 * bump(p, 0.52, 0.62) + 0.4 * bump(p, 0.62, 0.72)
	local aim = Curves.smooth(p / 0.3) * (1 - Curves.smooth((p - 0.72) / 0.28))
	c.yaw += 0.55 * aim
	c.headYaw -= 0.5 * aim
	c.tailYaw -= 0.55 * aim
	c.tail += 0.9 * w + 2.6 * h
	c.tailPitch += 0.22 * k
	c.pitch += -0.05 * w - 0.1 * h + 0.12 * k
	c.y -= s * (0.16 * w + 0.2 * h)
	c.z += s * 0.4 * k
end

-- Antlion: digs its jaws in and flings a load of sand.
function Attacks.fling(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	c.jaw += 0.55 * w - 0.2 * h
	c.pitch += -0.17 * w + 0.27 * h
	c.headPitch += -0.42 * w + 0.72 * h + 0.12 * ring(p, 2)
	c.y += s * (-0.22 * w + 0.2 * h)
	c.z += reach * (-0.8 * w + 0.6 * h) + s * 0.3 * kick(p)
	c.headYaw += 0.3 * ring(p, 2.5)
end

-- Scorpion: claws spread to hold, the tail cocks back and comes over the top.
function Attacks.tail(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	-- the first link throws, the outer ones straighten, so the sting lands ahead of the head
	c.middle += -0.6 * w + 1.9 * h + 0.12 * ring(p, 2.5)
	c.tip += 0.9 * w - 2.3 * h
	c.armYaw += 0.4 * w - 0.12 * h
	c.armRight += -2.2 * w + 0.4 * h
	c.armLeft += -2.2 * w + 0.4 * h
	snap(c, p, 0.7)
	c.pitch += 0.09 * w - 0.12 * h
	c.y += s * (-0.14 * w + 0.2 * h)
	c.z += reach * (0.6 * w - 0.9 * h) + s * 0.2 * kick(p)
end

-- Mantis: both scythes go up, the right one falls first and the left one answers.
function Attacks.scythe(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	local late = p - 0.13
	charge(c, p, s, reach * 0.85)
	c.armRight += -1.05 * w + h
	c.armLeft += -1.05 * math.max(w, wind(late)) + hit(math.min(1, late + late * late * 0.2))
	c.pitch += 0.2 * w - 0.2 * h
	c.yaw += -0.1 * w + 0.2 * bump(p, 0.32, 0.52) - 0.24 * bump(p, 0.46, 0.72)
	c.headPitch += -0.12 * w + 0.16 * h
	c.y += s * 0.3 * w
	c.feeler -= 0.4 * w
end

-- Tarantula: threatens with raised legs, pounces, bites down, springs back.
function Attacks.pounce(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	paws(c, math.min(1, w + bump(p, 0.28, 0.46)), 0.42, 0.42, -0.52)
	c.pitch += 0.3 * w - 0.16 * h
	c.y += s * (-0.3 * w - 0.18 * h)
	c.z += s * 0.55 * w
	c.leap += reach * 1.7 * h
	c.hop += s * (1.25 * bump(p, 0.29, 0.45) + 0.75 * bump(p, 0.52, 0.92))
	c.air += bump(p, 0.29, 0.43) + bump(p, 0.54, 0.88)
	c.armRight += -0.75 * w + 0.75 * h
	c.armLeft += -0.75 * w + 0.75 * h
	c.tail += 0.7 * w - 0.6 * h + 0.3 * ring(p, 2)
end

-- Centipede: the front third rears up and crashes down, jaws first.
function Attacks.rear(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	c.coil += 0.62 * w - 0.05 * h + 0.05 * ring(p, 2)
	c.headPitch += -0.35 * w - 0.12 * h
	c.z += reach * (0.5 * w - 0.8 * h)
	snap(c, p, 0.8)
	c.headYaw += 0.22 * ring(p, 2)
	c.feeler += 0.5 * w - 0.3 * h
end

-- War drummer: both sticks high, one great beat, an echo.
function Attacks.drum(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.drum = math.min(1, math.min(p, 1 - p) * 12)
	c.mallet += -1 * w + 0.7 * h - 0.55 * bump(p, 0.5, 0.66) - 0.4 * bump(p, 0.68, 0.84)
	c.pitch += 0.2 * w - 0.1 * h + 0.08 * ring(p, 2)
	c.y += s * (0.16 * w - 0.24 * kick(p))
	c.headPitch += 0.3 * w - 0.3 * h + 0.25 * ring(p, 2)
end

-- Medic: rears up and lifts the dew towards whoever needs it.
function Attacks.mend(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.y += s * (-0.3 * w + 0.16 * h)
	c.pitch += -0.1 * w + 0.26 * h
	c.headPitch += -0.34 * w + 0.26 * h
	c.load += s * (-0.18 * w + 0.85 * h + 0.12 * ring(p, 2))
	paws(c, h, 0.32, 0.34, -0.5)
	c.feeler += 0.4 * h
	c.spread += 0.4 * h
end

---------------------------------------------------------------- fliers

-- Darts at the target and back; the hover height is spent on the way.
local function dive(c: Frame, p: number, s: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	c.leap += far * h - s * 1.1 * w
	c.hop += s * 0.7 * w - below * h
end

-- Wasps and bees: up, over, and in with the sting.
function Attacks.dive(c: Frame, p: number, s: number, _: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	dive(c, p, s, far, below)
	c.pitch += 0.4 * w + 0.62 * h + 0.18 * ring(p, 2)
	c.tail += -0.25 * w + h
	c.headPitch += -0.25 * w - 0.4 * h
	c.beat += 0.3 * w
	c.wing += 0.45 * h
	c.roll += 0.16 * ring(p, 1)
end

-- Winged ant and dragonfly: checks in the air, flicks the tail under and is pushed back by the shot.
function Attacks.airSpit(c: Frame, p: number, s: number)
	local w, h, k = wind(p), hit(p), kick(p)
	c.pitch += -0.16 * w + 0.4 * h + 0.22 * k
	c.tail += -0.8 * w + 1.6 * h
	c.tailPitch += -0.2 * w + 0.45 * h
	c.headPitch += 0.1 * w - 0.36 * h
	c.leap += s * (-0.5 * w + 0.7 * h - 1.3 * k)
	c.hop += s * (0.4 * w - 0.15 * h + 0.4 * k)
	c.wing += 0.3 * h
end

-- Emperor moth: wings high, then one huge downbeat throws the dust forward.
function Attacks.gust(c: Frame, p: number, s: number)
	local w, h, k = wind(p), hit(p), kick(p)
	c.beat -= math.min(1, w + h)
	c.wing += 1.05 * w - 0.75 * h
	c.pitch += -0.12 * w + 0.5 * h
	c.hop += s * (-0.5 * w + 0.9 * h + 0.3 * k)
	c.leap -= s * (0.4 * w + 0.9 * k)
	c.tail += 0.5 * h
	c.headPitch += 0.1 * w - 0.35 * h
end

-- Firefly: swings the lantern forward, holds it steady while it burns.
function Attacks.beam(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.pitch += -0.14 * w + 0.6 * h
	c.tail += -0.5 * w + 1.35 * h
	c.headPitch += 0.1 * w - 0.45 * h
	c.hop += s * (0.35 * w + 0.12 * h)
	c.leap -= s * (0.25 * w + 0.7 * kick(p))
	c.roll += 0.08 * ring(p, 3)
end

-- Lacewing: sinks, then swings the drop of tonic forward and lets it go.
function Attacks.airMend(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.pitch += -0.16 * w + 0.4 * h
	c.tail += -0.9 * w + 2.6 * h
	c.hop += s * (-0.5 * w + 0.4 * h)
	c.headPitch += -0.3 * h
	c.wing += 0.35 * w + 0.2 * h
	c.beat -= 0.3 * h
end

---------------------------------------------------------------- bosses

-- The whole front rises high enough to be seen from across the yard, hangs, and crashes down.
local function tower(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 0.8)
	c.pitch += 0.6 * w - 0.17 * h + 0.04 * ring(p, 2.5)
	c.y += s * (0.78 * w - 0.3 * h - 0.14 * kick(p))
	c.x += s * 0.05 * w * math.sin(p * 90)
	paws(c, w, 0.5, 0.18, -0.5)
end
function Attacks.kingSlam(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	tower(c, p, s, reach)
	snap(c, p, 1.1)
	c.headPitch += 0.1 * w - 0.34 * h + 0.12 * ring(p, 2.5)
	c.tailPitch += 0.3 * w - 0.3 * h
end
function Attacks.scytheSlam(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	tower(c, p, s, reach)
	c.armRight += -1.25 * w + 1.15 * h
	c.armLeft += -1.25 * w + 1.15 * h
	c.armYaw += 0.3 * w - 0.1 * h
	c.headPitch += -0.3 * w + 0.12 * h
end
function Attacks.queenDive(c: Frame, p: number, s: number, reach: number, far: number, below: number)
	Attacks.dive(c, p, s, reach, far, below)
	local w, h = wind(p), hit(p)
	c.hop += s * 0.9 * w
	c.pitch += 0.2 * w
	c.tail += 0.2 * h
	c.roll += 0.12 * ring(p, 2)
end
return Attacks
