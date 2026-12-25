--!strict
-- "Ant Race": one button. Tap to hop, hold to fly further, and keep your feet on the ground under a spider.
-- Lengths in studs, speeds in studs a second, times in seconds. The rules are in Logic/Games/ant_race.
return {
	seconds = 90, -- whoever is still on the way then has lost
	tiers = { 0, 300, 540, 780, 1060 }, -- measured with `lune run tools/games`
	length = 1240,
	speed = { start = 12, most = 25, gain = 7, stumble = 5, after = 13 },
	jump = { up = 26, gravity = 90, held = 42, holdFor = 0.55, early = 0.17 }, -- `early`: pressed just before landing
	stumble = { lasts = 0.55, safe = 0.9 },
	puddleSpeed = 11,
	sugar = { extra = 8, lasts = 1, reach = 2.4, high = 6 },
	-- `tall`: how high she has to be over it; a spider is the other way round: how high she may be under it
	things = {
		pebble = { long = 2, tall = 1.6 },
		log = { long = 3.4, tall = 2.6 },
		puddle = { long = 15, tall = 0.3 },
		spider = { long = 4, tall = 2.2 },
	},
	gap = { first = 60, from = 36, to = 25, spread = 14, finish = 34 },
	-- share of the way from which each comes, and how often
	mix = {
		{ kind = "pebble", from = 0, weight = 4 },
		{ kind = "log", from = 0.1, weight = 3 },
		{ kind = "puddle", from = 0.2, weight = 3 },
		{ kind = "spider", from = 0.33, weight = 3 },
	},
	-- skill: how many things in 1000 they get over; tempo: their top speed in thousandths of hers, for each third of the way.
	-- Bolt is the one to beat. The others stay together behind him, so that there is always somebody to overtake: Rosie is
	-- off like a shot and tires, Pip runs evenly, Snooze wakes up at the end.
	-- wait: how many thousandths slower they are when 100 studs ahead of her, or more; less far ahead, less of it
	rivals = {
		{ name = "Bolt", skill = 965, tempo = { 1130, 1130, 1130 }, wait = 80 },
		{ name = "Rosie", skill = 920, tempo = { 1150, 1080, 1050 }, wait = 250 },
		{ name = "Pip", skill = 860, tempo = { 1080, 1070, 1050 }, wait = 550 },
		{ name = "Snooze", skill = 790, tempo = { 1000, 1040, 1100 }, wait = 900 },
	},
	hurry = 60, -- and how much faster when 100 studs behind her
	score = { places = { 600, 440, 300, 170, 60 }, par = 80, second = 8, sugar = 5 },
	outro = 2.2, -- seconds the others keep running after her finish
}
