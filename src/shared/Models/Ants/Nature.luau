--!strict
-- Who moves how: each model's way of fighting, its habits, and how quickly it does everything.
local Attacks = require(script.Parent.Attacks)
local Idles = require(script.Parent.Idles)

export type Nature = {
	attack: Attacks.Attack,
	idles: { Idles.Gesture },
	pace: number, -- 1 = a small, restless ant; heavy bodies breathe and look about more slowly
	paws: number, -- how many front pairs of legs may leave the ground for a gesture
	muzzle: number?, -- kind of joint its shots leave from
}
type Habits = { Idles.Gesture }
local I = Idles
local function nature(attack: Attacks.Attack, pace: number, idles: { Idles.Gesture }, paws: number?): Nature
	return { attack = attack, idles = idles, pace = pace, paws = paws or 1 }
end

local ANT: Habits = { I.antenna, I.rubFeet, I.look, I.stretch, I.clack, I.sniff, I.scratch }
local SPITTER: Habits = { I.antenna, I.pulse, I.look, I.stretch, I.pulse, I.sniff, I.rubFeet }
local STINGER: Habits = { I.antenna, I.pulse, I.look, I.shake, I.rubFeet, I.stretch }
local HEAVY: Habits = { I.look, I.shake, I.brandish, I.stretch, I.sniff, I.scratch }
local FLIER: Habits = { I.airLook, I.airSway, I.airDip, I.airCurl }
local WORKER: Habits = { I.antenna, I.look, I.sniff, I.rubFeet, I.scratch }

local natures = {
	ant = nature(Attacks.bite, 1, ANT),
	soldier = nature(Attacks.bite, 0.95, ANT),
	termite = nature(Attacks.bite, 0.95, { I.clack, I.look, I.sniff, I.rubFeet, I.stretch }),
	worker = nature(Attacks.bite, 1.1, WORKER),
	worker_crumb = nature(Attacks.bite, 1.1, { I.look, I.scratch, I.shake }),
	worker_leaf = nature(Attacks.bite, 1.1, { I.look, I.scratch, I.shake }),
	digger = nature(Attacks.bite, 1, { I.look, I.sniff, I.rubFeet, I.clack, I.scratch }),
	major = nature(Attacks.stomp, 0.7, { I.look, I.brandish, I.stretch, I.clack }),
	spitter = nature(Attacks.spit, 1, SPITTER),
	venom_adept = nature(Attacks.spit, 0.95, SPITTER),
	termite_gunner = nature(Attacks.squirt, 1, { I.look, I.sniff, I.brandish, I.rubFeet, I.pulse }),
	bullet = nature(Attacks.sting, 0.85, STINGER),
	velvet = nature(Attacks.sting, 0.8, STINGER),
	drummer = nature(Attacks.drum, 0.9, { I.drumRoll, I.look, I.drumRoll, I.shake }),
	medic = nature(Attacks.mend, 1, { I.minding, I.look, I.rubFeet, I.minding, I.antenna }),
	beetle = nature(Attacks.pincer, 0.8, { I.antenna, I.look, I.shake, I.clack, I.stretch, I.sniff }),
	stag = nature(Attacks.pincer, 0.62, { I.brandish, I.look, I.shake, I.clack, I.stretch }),
	hercules = nature(Attacks.toss, 0.5, { I.brandish, I.look, I.shake, I.stretch }),
	weevil = nature(Attacks.peck, 0.65, { I.brandish, I.sniff, I.look, I.shake }),
	ladybird = nature(Attacks.ram, 0.75, HEAVY),
	antlion = nature(Attacks.fling, 0.7, { I.clack, I.brandish, I.look, I.shake }),
	bombardier = nature(Attacks.spray, 0.8, { I.antenna, I.pulse, I.look, I.shake, I.sniff }),
	cricket = nature(Attacks.leap, 1, { I.antenna, I.scratch, I.look, I.shake, I.pulse }),
	mantis = nature(Attacks.scythe, 0.75, { I.wipeScythe, I.sway, I.look, I.sway }, 0),
	spider = nature(Attacks.pounce, 0.7, { I.feelAir, I.rubFeet, I.pulse, I.shake }),
	scorpion = nature(Attacks.tail, 0.75, { I.snapClaws, I.shake, I.snapClaws, I.pulse }, 0),
	centipede = nature(Attacks.rear, 0.7, { I.uncoil, I.look, I.clack }, 0),
	alate = nature(Attacks.airSpit, 1, FLIER),
	dragonfly = nature(Attacks.airSpit, 0.9, FLIER),
	wasp = nature(Attacks.dive, 1, FLIER),
	hornet = nature(Attacks.dive, 0.9, FLIER),
	bumblebee = nature(Attacks.dive, 0.9, FLIER),
	lacewing = nature(Attacks.airMend, 0.9, FLIER),
	firefly = nature(Attacks.beam, 0.9, FLIER),
	moth = nature(Attacks.gust, 0.6, FLIER),
	boss_mantis = nature(Attacks.scytheSlam, 0.6, { I.wipeScythe, I.sway, I.look }, 0),
	boss_termite_king = nature(Attacks.kingSlam, 0.6, { I.brandish, I.look, I.clack, I.shake }),
	boss_wasp_queen = nature(Attacks.queenDive, 0.7, FLIER),
} :: { [string]: Nature }

local HEAD, ABDOMEN, ARM, LOAD = 5, 8, 10, 16 -- Pose.Kind, which cannot be required from here
local muzzles: { [string]: number } = {
	spitter = ABDOMEN,
	venom_adept = ABDOMEN,
	bombardier = ABDOMEN,
	alate = ABDOMEN,
	dragonfly = ABDOMEN,
	firefly = ABDOMEN,
	lacewing = ABDOMEN,
	termite_gunner = HEAD,
	antlion = HEAD,
	moth = HEAD,
	scorpion = ARM,
	medic = LOAD,
}
for key, kind in muzzles do
	natures[key].muzzle = kind
end
return natures
