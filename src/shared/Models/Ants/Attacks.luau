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
	c.middle += -0.6 * w + 1.75 * h + 0.12 * ring(p, 2.5)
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

-- Peacock spider: tips its fan at the target, springs, and the feathers stream behind until it lands.
function Attacks.dazzle(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	Attacks.pounce(c, p, s, reach)
	c.middle += 0.3 * w - 0.32 * h + 0.14 * ring(p, 2)
	c.tailYaw += 0.12 * ring(p, 2)
end

---------------------------------------------------------------- the Night Market's hunters

-- Bolas spider: whirls the drop round its head, throws from the shoulder and leans after it.
function Attacks.cast(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.whirl += 1.25 * w
	c.armRight += -0.75 * w + 1.1 * h
	c.armLeft += 0.4 * w - 0.5 * h
	c.cast += 2.5 * h + 0.3 * ring(p, 2)
	c.pitch += 0.24 * w - 0.12 * h
	c.yaw += -0.2 * w + 0.16 * h
	c.y += s * (0.2 * w - 0.12 * h)
	c.z += s * (0.3 * w - 0.35 * h)
	c.tail += 0.6 * w - 0.4 * h
end
-- The web holds: heaves back on the thread, twice, until whoever hangs on it is down.
function Attacks.reel(c: Frame, p: number, s: number)
	local w = wind(p)
	local heave = bump(p, 0.22, 0.6) + 0.7 * bump(p, 0.56, 0.92)
	c.cast += 1.2 * w + 0.9 * bump(p, 0.2, 0.95)
	c.armRight += 0.8 * w - 1.1 * heave
	c.armLeft += 0.5 * w - 0.9 * heave
	c.pitch += -0.1 * w + 0.3 * heave
	c.z += s * (-0.3 * w + 0.6 * heave)
	c.y -= s * 0.3 * heave
	c.tailYaw += 0.16 * ring(p, 2)
end

-- Assassin bug: grabs with both arms and unfolds the dagger into the hold.
function Attacks.stab(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach)
	c.armRight += -0.9 * w + 0.7 * h
	c.armLeft += -0.9 * w + 0.7 * h
	c.middle += -0.2 * w + 1.05 * h + 0.12 * ring(p, 2.5)
	c.headPitch += 0.2 * w - 0.12 * h
	c.pitch += 0.08 * w - 0.06 * h
end
-- Out of nowhere: flat on the ground, then the whole creature is in the air with the dagger first.
function Attacks.ambush(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	c.y -= s * 0.62 * w
	c.z += s * 0.7 * w
	c.splay += 0.7 * w
	c.leap += reach * 2 * h
	c.hop += s * (1.9 * bump(p, 0.28, 0.47) + 0.7 * bump(p, 0.52, 0.94))
	c.air += bump(p, 0.28, 0.45) + bump(p, 0.54, 0.9)
	c.pitch += 0.12 * w - 0.34 * h + 0.2 * bump(p, 0.27, 0.4)
	c.armRight += -1.3 * w + 0.8 * h
	c.armLeft += -1.3 * w + 0.8 * h
	c.middle += -0.3 * w + 1.1 * h
	c.feeler -= 0.5 * w
	c.roll += 0.12 * ring(p, 2)
end

-- Vampire moth: folds its wings, drops on its prey and stays there for three long draughts.
function Attacks.drink(c: Frame, p: number, s: number, _: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	local stay = math.max(h, if p > Curves.STRIKE_AT then 1 - Curves.smooth((p - 0.72) / 0.28) else 0)
	c.leap += far * stay - s * 0.9 * w
	c.hop += s * 0.9 * w - below * stay
	c.wing += 0.7 * w + 0.75 * stay
	c.beat -= 0.4 * w + 0.6 * stay
	c.pitch += 0.3 * w + 0.2 * stay
	c.headPitch -= 0.2 * w + 0.3 * stay
	c.middle += 1.05 * stay
	c.tip += 1.05 * stay
	local gulp = bump(p, 0.44, 0.56) + bump(p, 0.56, 0.68) + bump(p, 0.68, 0.8)
	c.tailPitch += 0.32 * gulp
	c.z += s * 0.14 * gulp
end

-- Jewel wasp: two exact stings, the first to the body and the second to the mind.
function Attacks.needle(c: Frame, p: number, s: number, _: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	dive(c, p, s, far, below)
	local again = bump(p, 0.52, 0.72)
	c.pitch += 0.3 * w + 0.7 * h + 0.2 * again
	c.tail += -0.5 * w + 1.15 * h - 0.45 * bump(p, 0.46, 0.6) + 0.35 * again
	c.headPitch += -0.2 * w - 0.45 * h
	c.wing += 0.4 * h
	c.yaw += 0.3 * bump(p, 0.5, 0.9)
end
-- Get up: rises, opens everything wide and draws the fallen up with it.
function Attacks.beckon(c: Frame, p: number, s: number)
	local w = wind(p)
	local lift = bump(p, 0.2, 1)
	c.hop += s * (-0.4 * w + 1.5 * lift)
	c.pitch += -0.2 * w + 0.7 * lift
	c.headPitch -= 0.55 * lift
	c.tail += 1.3 * lift
	c.tailYaw += 0.3 * math.sin(p * 20) * lift
	c.feeler += 0.6 * lift
	c.spread += 0.7 * lift
	c.wing += 0.35 * lift
end

-- Whip scorpion: braces on its claws, the lash runs out from root to tip and cracks over its head.
function Attacks.crack(c: Frame, p: number, s: number)
	local w, h = wind(p), hit(p)
	c.middle += -0.4 * w + 1.75 * h + 0.1 * ring(p, 2.5)
	c.tip += -1.3 * w - 1.2 * h + 0.6 * ring(p, 2)
	c.armYaw += 0.35 * w - 0.1 * h
	c.armRight += -1.6 * w + 0.8 * h
	c.armLeft += -1.6 * w + 0.8 * h
	snap(c, p, 0.6)
	c.pitch += 0.12 * w - 0.13 * h
	c.y += s * (-0.12 * w + 0.12 * h - 0.12 * kick(p))
	c.z += s * (0.3 * w - 0.25 * h + 0.3 * kick(p))
	c.feeler += 0.4 * w
end

-- Moon roller: hauls the moon close and bowls it through whoever stands there; it always rolls back.
function Attacks.bowl(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach * 0.7)
	c.orb += s * (-0.35 * w + 2.1 * h)
	c.orbUp += s * 0.3 * bump(p, 0.3, 0.44)
	c.armRight += -0.9 * w + 0.8 * h
	c.armLeft += -0.9 * w + 0.8 * h
	c.pitch += 0.12 * w - 0.14 * h
	c.headPitch += 0.2 * w - 0.3 * h + 0.15 * ring(p, 2)
end
-- Rears up and holds the moon over its head.
function Attacks.eclipse(c: Frame, p: number, s: number)
	local up = Curves.smooth(p / 0.38) * (1 - Curves.smooth((p - 0.68) / 0.32))
	c.orbUp += s * 3.1 * up
	c.orb -= s * 1.7 * up
	c.pitch += 0.3 * up
	c.y += s * 0.3 * up
	c.armRight -= 2.1 * up
	c.armLeft -= 2.1 * up
	c.headPitch += 0.25 * up
	c.tailPitch -= 0.1 * up
end

---------------------------------------------------------------- what prestige hatches

-- Ashwing: folds up high over its prey, drops in one screw and throws its wings open as it lands.
function Attacks.stoop(c: Frame, p: number, s: number, _: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	dive(c, p, s, far, below)
	c.hop += s * 0.6 * w
	c.beat -= math.min(1, w + h)
	c.wing += 1.05 * w - 0.35 * h
	c.roll += 2 * math.pi * Curves.smooth((p - 0.2) / 0.3)
	c.pitch += 0.35 * w - 0.25 * h + 0.5 * bump(p, 0.44, 0.8)
	c.headPitch += 0.2 * w - 0.2 * h
	c.tail += -0.3 * w + 0.6 * h
end

-- Phoenix: hangs with its wings spread like a shield, sweeps in breast first and beats twice over the fire.
function Attacks.blaze(c: Frame, p: number, s: number, _: number, far: number, below: number)
	local w, h = wind(p), hit(p)
	dive(c, p, s, far, below)
	local again = bump(p, 0.5, 0.68) + bump(p, 0.68, 0.86)
	c.beat -= math.min(1, w + h)
	c.wing += 0.9 * w - 0.5 * h + 0.75 * again
	c.pitch += 0.55 * w + 0.1 * h + 0.18 * again
	c.headPitch += -0.35 * w - 0.25 * h
	c.tail += -0.5 * w + 0.9 * h
	c.hop += s * 0.35 * again
end
-- Falls as a bundle of feathers, then shoots up out of its own ashes, turning once, with everything wide open.
function Attacks.reborn(c: Frame, p: number, s: number)
	local fold = Curves.smooth(p / 0.16) * (1 - Curves.smooth((p - 0.34) / 0.12))
	local rise = bump(p, 0.32, 1)
	c.beat -= math.min(1, fold + rise)
	c.wing += 1.2 * fold + 0.5 * rise
	c.tail += 1.1 * fold - 0.6 * rise
	c.headPitch += -0.9 * fold + 0.5 * rise
	c.pitch += -0.5 * fold + 0.45 * rise
	c.hop += s * (-1.1 * fold + 2.6 * rise)
	c.yaw += 2 * math.pi * Curves.smooth((p - 0.32) / 0.5)
end

-- Umbra knight: opens both crescents wide and shuts them like shears, the ring at its back racing.
function Attacks.cleave(c: Frame, p: number, s: number, reach: number)
	local w, h = wind(p), hit(p)
	charge(c, p, s, reach)
	c.armYaw += 0.75 * w - 0.55 * h
	c.armRight += -0.7 * w + 0.45 * h
	c.armLeft += -0.7 * w + 0.45 * h
	c.pitch += 0.16 * w - 0.14 * h
	c.headPitch += 0.1 * w - 0.2 * h
	c.whirl += 2 * math.pi * Curves.smooth(p)
	c.yaw += 0.1 * ring(p, 1.5)
end
-- Rises on its hind legs with open arms, then snatches everything around it to its chest.
function Attacks.darken(c: Frame, p: number, s: number)
	local open = Curves.smooth(p / 0.26) * (1 - Curves.smooth((p - 0.34) / 0.16))
	local grab = bump(p, 0.36, 0.95)
	c.pitch += 0.34 * open - 0.1 * grab
	c.y += s * (0.5 * open - 0.16 * grab)
	c.armYaw += 0.9 * open - 0.6 * grab
	c.armRight -= 0.9 * open + 0.2 * grab
	c.armLeft -= 0.9 * open + 0.2 * grab
	c.headPitch += 0.25 * open - 0.3 * grab
	c.whirl += 2 * math.pi * Curves.smooth(p)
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
