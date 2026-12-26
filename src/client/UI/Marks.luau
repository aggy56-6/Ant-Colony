--!strict
-- Flat pictures for menus and currencies, made of blocks so that they are sharp at any size without an upload. Things
-- and queens are never drawn like this: those are shown as they are (Model3D). Some have turned blocks, which Roblox
-- does not clip: only those in `STRAIGHT` may go into a scrolling list.
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

type Block = { any } -- ink (a main, b cut out, c accent), then x, y, w, h from the top left of a 100 box, and a turn
local a, b, c = 1, 2, 3
local PICTURES: { [string]: { Block } } = {
	shop = { -- basket
		{ a, 20, 12, 9, 44, 18 },
		{ a, 71, 12, 9, 44, -18 },
		{ a, 28, 8, 44, 9 },
		{ c, 32, 24, 18, 26, 12 },
		{ c, 52, 26, 18, 24, -10 },
		{ a, 6, 46, 88, 16 },
		{ a, 13, 60, 74, 32 },
		{ b, 20, 66, 60, 5 },
		{ b, 24, 78, 52, 5 },
	},
	quests = {
		{ a, 18, 6, 64, 88, -3 },
		{ c, 28, 22, 11, 11 },
		{ c, 28, 45, 11, 11 },
		{ c, 28, 68, 11, 11 },
		{ b, 46, 24, 28, 6 },
		{ b, 46, 47, 28, 6 },
		{ b, 46, 70, 28, 6 },
	},
	skills = { -- sapling
		{ a, 44, 30, 12, 66 },
		{ a, 22, 44, 34, 10, 38 },
		{ a, 48, 46, 34, 10, -38 },
		{ c, 36, 4, 28, 28, 8 },
		{ c, 6, 20, 30, 24, -10 },
		{ c, 66, 18, 28, 26, 12 },
	},
	prestige = { -- mound under a star
		{ a, 34, 44, 32, 14 },
		{ a, 22, 56, 56, 18 },
		{ a, 8, 72, 84, 22 },
		{ b, 40, 70, 20, 24 },
		{ c, 40, 8, 22, 22 },
		{ c, 40, 8, 22, 22, 45 },
	},
	mound = { -- one's own: a hill with a door and a flag
		{ a, 46, 6, 7, 34 },
		{ c, 53, 6, 28, 18 },
		{ a, 34, 36, 32, 16 },
		{ a, 20, 50, 60, 20 },
		{ a, 6, 68, 88, 26 },
		{ b, 40, 68, 20, 26 },
	},
	land = { -- a piece of the yard, and a plus
		{ a, 42, 4, 16, 46 },
		{ a, 27, 19, 46, 16 },
		{ c, 4, 60, 92, 16 },
		{ a, 4, 76, 92, 18 },
		{ b, 20, 82, 14, 6 },
		{ b, 60, 82, 18, 6 },
	},
	collect = { -- down into the crate
		{ c, 41, 4, 18, 32 },
		{ c, 28, 32, 44, 13 },
		{ c, 39, 45, 22, 12 },
		{ a, 6, 50, 15, 44 },
		{ a, 79, 50, 15, 44 },
		{ a, 6, 70, 88, 24 },
		{ b, 26, 78, 48, 6 },
	},
	more = { { a, 8, 16, 84, 16 }, { a, 8, 42, 84, 16 }, { a, 8, 68, 84, 16 } },
	stash = { -- acorn
		{ c, 44, 2, 12, 14 },
		{ c, 18, 14, 64, 14 },
		{ c, 8, 26, 84, 18 },
		{ b, 8, 34, 84, 4 },
		{ a, 18, 47, 64, 24 },
		{ a, 28, 70, 44, 14 },
		{ a, 40, 83, 20, 12 },
	},
	move = {
		{ a, 43, 14, 14, 72 },
		{ a, 14, 43, 72, 14 },
		{ a, 38, 5, 24, 24, 45 },
		{ a, 38, 71, 24, 24, 45 },
		{ a, 5, 38, 24, 24, 45 },
		{ a, 71, 38, 24, 24, 45 },
	},
	army = { { a, 16, 4, 10, 92 }, { c, 26, 8, 58, 14 }, { c, 26, 21, 46, 18 }, { c, 26, 38, 58, 14 } }, -- flag
	run = {
		{ a, 12, 30, 44, 15, 48 },
		{ a, 12, 55, 44, 15, -48 },
		{ a, 48, 30, 44, 15, 48 },
		{ a, 48, 55, 44, 15, -48 },
	},
	watch = { { a, 8, 34, 84, 32 }, { a, 22, 22, 56, 56 }, { b, 36, 36, 28, 28 }, { c, 43, 43, 14, 14 } },
	clock = { { a, 18, 6, 64, 88 }, { a, 6, 18, 88, 64 }, { b, 46, 22, 9, 34 }, { b, 46, 48, 26, 9 } },
	crown = {
		{ a, 8, 62, 84, 28 },
		{ a, 8, 26, 16, 40 },
		{ a, 42, 12, 16, 54 },
		{ a, 76, 26, 16, 40 },
		{ c, 8, 74, 84, 7 },
	},
	shovel = { { a, 45, 14, 10, 50 }, { a, 30, 6, 40, 11 }, { c, 30, 56, 40, 24 }, { c, 38, 78, 24, 16 } },
	gift = {
		{ a, 6, 28, 88, 20 },
		{ a, 12, 52, 76, 42 },
		{ c, 42, 28, 16, 66 },
		{ c, 24, 10, 22, 14 },
		{ c, 54, 10, 22, 14 },
	},
	soldier = { -- a head behind open jaws
		{ a, 20, 10, 14, 46, 22 },
		{ a, 66, 10, 14, 46, -22 },
		{ a, 30, 2, 20, 12, 30 },
		{ a, 50, 2, 20, 12, -30 },
		{ a, 24, 46, 52, 40 },
		{ a, 34, 84, 32, 12 },
		{ b, 32, 58, 12, 12 },
		{ b, 56, 58, 12, 12 },
	},
	worker = { -- an ant's face
		{ a, 24, 2, 8, 28, -20 },
		{ a, 68, 2, 8, 28, 20 },
		{ a, 22, 24, 56, 14 },
		{ a, 12, 36, 76, 32 },
		{ a, 24, 66, 52, 14 },
		{ a, 28, 78, 12, 14 },
		{ a, 60, 78, 12, 14 },
		{ b, 26, 44, 15, 15 },
		{ b, 59, 44, 15, 15 },
	},
	book = {
		{ a, 12, 8, 76, 84 },
		{ c, 12, 8, 15, 84 },
		{ b, 38, 26, 38, 8 },
		{ b, 38, 44, 38, 8 },
	},
	craft = { { a, 38, 32, 16, 62 }, { c, 10, 8, 62, 28 }, { c, 72, 14, 18, 14 } }, -- hammer
	allies = { -- two ants' faces
		{ a, 2, 26, 44, 34 },
		{ a, 10, 58, 28, 14 },
		{ a, 8, 10, 7, 18 },
		{ a, 32, 10, 7, 18 },
		{ c, 54, 38, 44, 34 },
		{ c, 62, 70, 28, 14 },
		{ c, 60, 22, 7, 18 },
		{ c, 84, 22, 7, 18 },
		{ b, 10, 36, 10, 12 },
		{ b, 28, 36, 10, 12 },
		{ b, 62, 48, 10, 12 },
		{ b, 80, 48, 10, 12 },
	},
	clan = { -- a banner
		{ a, 6, 6, 88, 11 },
		{ c, 18, 17, 64, 50 },
		{ c, 18, 67, 22, 22 },
		{ c, 60, 67, 22, 22 },
		{ a, 38, 30, 24, 24 },
	},
	settings = {
		{ a, 6, 16, 88, 11 },
		{ a, 6, 45, 88, 11 },
		{ a, 6, 74, 88, 11 },
		{ c, 20, 9, 16, 25 },
		{ c, 62, 38, 16, 25 },
		{ c, 36, 67, 16, 25 },
	},
	help = {
		{ a, 20, 6, 60, 18 },
		{ a, 20, 6, 18, 28 },
		{ a, 62, 6, 18, 42 },
		{ a, 41, 38, 39, 16 },
		{ a, 41, 38, 18, 30 },
		{ c, 41, 76, 18, 18 },
	},
	calendar = {
		{ a, 8, 16, 84, 76 },
		{ c, 8, 16, 84, 20 },
		{ a, 24, 6, 11, 20 },
		{ a, 65, 6, 11, 20 },
		{ b, 20, 45, 16, 14 },
		{ b, 42, 45, 16, 14 },
		{ b, 64, 45, 16, 14 },
		{ b, 20, 68, 16, 14 },
		{ c, 42, 68, 16, 14 },
	},
	night = { -- crescent and star
		{ a, 14, 22, 30, 56 },
		{ a, 24, 8, 36, 24 },
		{ a, 24, 68, 36, 24 },
		{ a, 56, 64, 22, 16 },
		{ c, 66, 18, 18, 18 },
	},
	event = { -- lightning
		{ a, 42, 2, 26, 44, 20 },
		{ a, 20, 38, 58, 18 },
		{ c, 34, 50, 22, 48, 20 },
	},
	shield = {
		{ a, 12, 6, 76, 52 },
		{ a, 22, 56, 56, 18 },
		{ a, 36, 72, 28, 20 },
		{ c, 43, 16, 14, 60 },
		{ c, 24, 30, 52, 14 },
	},
	games = { -- a die
		{ a, 10, 10, 80, 80 },
		{ b, 22, 22, 16, 16 },
		{ b, 62, 22, 16, 16 },
		{ c, 42, 42, 16, 16 },
		{ b, 22, 62, 16, 16 },
		{ b, 62, 62, 16, 16 },
	},
	trophy = {
		{ a, 24, 6, 52, 46 },
		{ c, 6, 12, 18, 9 },
		{ c, 6, 12, 9, 26 },
		{ c, 76, 12, 18, 9 },
		{ c, 85, 12, 9, 26 },
		{ a, 34, 50, 32, 12 },
		{ a, 43, 60, 14, 20 },
		{ c, 26, 78, 48, 15 },
	},
	chest = { { c, 8, 16, 84, 26 }, { a, 8, 47, 84, 43 }, { b, 42, 47, 16, 22 }, { a, 46, 50, 8, 10 } },
	yes = { { a, 8, 52, 40, 17, 45 }, { a, 28, 40, 72, 17, -48 } },
	plus = { { a, 40, 14, 20, 72 }, { a, 14, 40, 72, 20 } },
	minus = { { a, 14, 40, 72, 20 } },
	close = { { a, 40, 2, 20, 96, 45 }, { a, 40, 2, 20, 96, -45 } },
	sugar = { -- three cubes
		{ a, 26, 10, 26, 40 },
		{ c, 52, 10, 22, 40 },
		{ a, 4, 52, 26, 40 },
		{ c, 30, 52, 20, 40 },
		{ a, 52, 52, 26, 40 },
		{ c, 78, 52, 18, 40 },
	},
	amber = { -- a cut stone, lit from the left
		{ a, 20, 10, 60, 14 },
		{ a, 8, 22, 84, 22 },
		{ a, 18, 43, 64, 16 },
		{ a, 30, 58, 40, 14 },
		{ a, 42, 71, 16, 15 },
		{ b, 62, 22, 30, 22 },
		{ b, 58, 43, 24, 16 },
		{ b, 54, 58, 16, 14 },
		{ b, 50, 71, 8, 15 },
		{ c, 26, 10, 28, 8 },
		{ c, 18, 22, 18, 12 },
	},
	robux = { { a, 26, 6, 48, 88 }, { a, 8, 22, 84, 56 }, { a, 16, 14, 68, 72 }, { b, 38, 38, 24, 24 } }, -- a premium token
	luck = { -- a clover of four leaves
		{ c, 46, 60, 9, 36 },
		{ a, 10, 6, 36, 34 },
		{ a, 54, 6, 36, 34 },
		{ a, 10, 46, 36, 34 },
		{ a, 54, 46, 36, 34 },
		{ b, 38, 32, 24, 22 },
	},
	lock = {
		{ a, 24, 12, 12, 38 },
		{ a, 64, 12, 12, 38 },
		{ a, 24, 8, 52, 12 },
		{ a, 12, 44, 76, 48 },
		{ b, 44, 58, 12, 20 },
	},
}
local STRAIGHT = {
	book = true,
	craft = true,
	allies = true,
	clan = true,
	settings = true,
	help = true,
	calendar = true,
	night = true,
	shield = true,
	games = true,
	trophy = true,
	chest = true,
	more = true,
	stash = true,
	army = true,
	watch = true,
	clock = true,
	crown = true,
	shovel = true,
	gift = true,
	plus = true,
	minus = true,
	sugar = true,
	amber = true,
	robux = true,
	lock = true,
	luck = true,
}
-- Colours unless the caller has others: on something dark.
local INKS: { [string]: { Color3 } } = {
	sugar = { Theme.light, Theme.ink, Theme.clay },
	amber = { Theme.tones.honey.face, Theme.clay, Theme.light },
}
-- What colour (Theme.tones) a thing has wherever its mark is shown; tabs of windows use the same.
local TONES: { [string]: string } = {
	shop = "leaf",
	quests = "dew",
	skills = "leaf",
	prestige = "honey",
	mound = "honey",
	land = "leaf",
	collect = "honey",
	more = "bark",
	stash = "bark",
	move = "dew",
	army = "berry",
	soldier = "leaf",
	worker = "honey",
	shovel = "honey",
	run = "leaf",
	watch = "dew",
	clock = "dew",
	crown = "plum",
	gift = "plum",
	book = "leaf",
	craft = "bark",
	allies = "honey",
	clan = "plum",
	settings = "dew",
	help = "honey",
	calendar = "berry",
	night = "dew",
	event = "plum",
	shield = "dew",
	games = "honey",
	trophy = "honey",
	chest = "bark",
	sugar = "dew",
	amber = "honey",
	robux = "berry",
	lock = "stone",
}
local PLAIN = { Theme.light, Theme.ink, Theme.tones.honey.face }

local Marks = {}
function Marks.has(name: string): boolean
	return PICTURES[name] ~= nil
end
function Marks.tone(name: string): string
	return TONES[name] or "bark"
end
-- Inks for a mark in its own colour on the bare earth, and for one in a hole of that colour (`Theme.tones[..].lip`).
local PARTLY = { army = true, stash = true, skills = true } -- only the cloth, the cap and the leaves are coloured
function Marks.lit(name: string): { Color3 }
	local light = Theme.tones[Marks.tone(name)].light
	return INKS[name]
		or if PARTLY[name] then { Theme.light, Theme.ink, light } else { light, Theme.ink, Theme.light }
end
function Marks.held(name: string, tone: string?): { Color3 }
	local t = Theme.tones[tone or Marks.tone(name)]
	return INKS[name] or { Theme.light, t.lip, t.light }
end
function Marks.straight(name: string): boolean
	return STRAIGHT[name] == true
end
-- The mark that stands for one of the pictures in Icons, for places that are given one of those.
local ICONS: { [string]: string } = {
	research = "skills",
	queens = "crown",
	supercolony = "clan",
	swarm = "army",
	flag = "army",
	mandibles = "move",
	speed = "run",
	trial = "games",
	starter = "chest",
	no = "close",
	home = "prestige",
	sell = "sugar",
}
function Marks.of(icon: string): string?
	local name = ICONS[icon] or icon
	return if PICTURES[name] then name else nil
end
-- A square of `size`. `inks` are main, cut out and accent; the cut-out colour is that of whatever lies behind.
function Marks.at(name: string, size: number, props: Ui.Props?, inks: { Color3 }?): Frame
	local picture = PICTURES[name] or error("no mark " .. name)
	local colors = inks or INKS[name] or PLAIN
	local root = Ui.frame({ Name = "Mark" .. name, Size = UDim2.fromOffset(size, size) })
	for i, p in picture do
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((p[2] + p[4] / 2) / 100, (p[3] + p[5] / 2) / 100),
			Size = UDim2.fromScale(p[4] / 100, p[5] / 100),
			Rotation = p[6] or 0,
			BackgroundColor3 = colors[p[1]],
			ZIndex = i,
			Parent = root,
		})
	end
	return Ui.apply(root, props)
end
return Marks
