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
	amber = { -- a cut stone
		{ c, 24, 10, 52, 14 },
		{ a, 10, 22, 80, 24 },
		{ a, 22, 45, 56, 18 },
		{ a, 34, 62, 32, 16 },
		{ a, 44, 77, 12, 13 },
		{ b, 10, 22, 20, 24 },
		{ b, 70, 22, 20, 24 },
		{ b, 36, 45, 28, 18 },
	},
	robux = { { a, 26, 6, 48, 88 }, { a, 8, 22, 84, 56 }, { a, 16, 14, 68, 72 }, { b, 38, 38, 24, 24 } }, -- a premium token
	lock = {
		{ a, 24, 12, 12, 38 },
		{ a, 64, 12, 12, 38 },
		{ a, 24, 8, 52, 12 },
		{ a, 12, 44, 76, 48 },
		{ b, 44, 58, 12, 20 },
	},
}
local STRAIGHT = {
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
}
-- Colours unless the caller has others: on something dark.
local INKS: { [string]: { Color3 } } = {
	sugar = { Theme.light, Theme.ink, Theme.clay },
	amber = { Theme.tones.honey.face, Theme.clay, Theme.light },
}
local PLAIN = { Theme.light, Theme.ink, Theme.tones.honey.face }

local Marks = {}
function Marks.has(name: string): boolean
	return PICTURES[name] ~= nil
end
function Marks.straight(name: string): boolean
	return STRAIGHT[name] == true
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
