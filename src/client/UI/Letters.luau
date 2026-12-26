--!strict
-- The letters of the loading screen, for the titles of windows: cut out of blocks, each a little crooked, on a darker
-- lower edge. Turned blocks cannot be clipped, so they never go into a list.
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

type Stroke = { number } -- from x, y to x, y and its thickness, in a box 130 high
local SPACE, GAP, HIGH = 46, 12, 130

local function octagon(w: number): { Stroke }
	local r = w - 21
	return {
		{ 38, 21, w - 38, 21, 42 },
		{ 38, 109, w - 38, 109, 42 },
		{ 21, 38, 21, 92, 42 },
		{ r, 38, r, 92, 42 },
		{ 20, 45, 45, 20, 34 },
		{ w - 45, 20, w - 20, 45, 34 },
		{ 20, 85, 45, 110, 34 },
		{ w - 45, 110, w - 20, 85, 34 },
	}
end
local LETTERS: { [string]: { wide: number, strokes: { Stroke } } } = {
	A = {
		wide = 122,
		strokes = {
			{ 21, 130, 47, 0, 40 },
			{ 101, 130, 75, 0, 40 },
			{ 44, 14, 78, 14, 28 },
			{ 40, 92, 82, 92, 26 },
		},
	},
	B = {
		wide = 100,
		strokes = {
			{ 19, 0, 19, 130, 38 },
			{ 10, 16, 84, 16, 32 },
			{ 10, 66, 88, 66, 26 },
			{ 10, 114, 90, 114, 32 },
			{ 76, 8, 76, 62, 32 },
			{ 84, 62, 84, 122, 32 },
		},
	},
	C = {
		wide = 102,
		strokes = {
			{ 38, 21, 100, 21, 42 },
			{ 38, 109, 100, 109, 42 },
			{ 21, 38, 21, 92, 42 },
			{ 20, 45, 45, 20, 34 },
			{ 20, 85, 45, 110, 34 },
		},
	},
	D = {
		wide = 104,
		strokes = {
			{ 20, 0, 20, 130, 40 },
			{ 10, 17, 70, 17, 34 },
			{ 10, 113, 70, 113, 34 },
			{ 84, 38, 84, 92, 40 },
			{ 60, 20, 85, 45, 34 },
			{ 60, 110, 85, 85, 34 },
		},
	},
	E = {
		wide = 90,
		strokes = {
			{ 20, 0, 20, 130, 40 },
			{ 10, 17, 88, 17, 34 },
			{ 10, 65, 78, 65, 30 },
			{ 10, 113, 90, 113, 34 },
		},
	},
	F = { wide = 88, strokes = { { 20, 0, 20, 130, 40 }, { 10, 18, 88, 18, 36 }, { 10, 70, 76, 70, 32 } } },
	G = {
		wide = 106,
		strokes = {
			{ 38, 20, 100, 20, 40 },
			{ 38, 110, 104, 110, 40 },
			{ 21, 38, 21, 92, 42 },
			{ 20, 45, 45, 20, 34 },
			{ 20, 85, 45, 110, 34 },
			{ 87, 60, 87, 126, 38 },
			{ 60, 72, 100, 72, 26 },
		},
	},
	H = { wide = 106, strokes = { { 20, 0, 20, 130, 40 }, { 86, 0, 86, 130, 40 }, { 20, 65, 86, 65, 36 } } },
	I = { wide = 40, strokes = { { 20, 0, 20, 130, 40 } } },
	J = { wide = 86, strokes = { { 66, 0, 66, 112, 40 }, { 6, 110, 74, 110, 40 }, { 17, 84, 17, 118, 34 } } },
	K = { wide = 108, strokes = { { 20, 0, 20, 130, 40 }, { 86, 4, 50, 68, 40 }, { 50, 60, 88, 126, 40 } } },
	L = { wide = 88, strokes = { { 20, 0, 20, 130, 40 }, { 10, 111, 88, 111, 38 } } },
	M = {
		wide = 136,
		strokes = {
			{ 19, 0, 19, 130, 38 },
			{ 117, 0, 117, 130, 38 },
			{ 26, 14, 68, 86, 36 },
			{ 110, 14, 68, 86, 36 },
		},
	},
	N = { wide = 110, strokes = { { 20, 0, 20, 130, 40 }, { 90, 0, 90, 130, 40 }, { 22, 18, 88, 112, 38 } } },
	O = { wide = 112, strokes = octagon(112) },
	P = {
		wide = 100,
		strokes = {
			{ 20, 0, 20, 130, 40 },
			{ 10, 16, 84, 16, 32 },
			{ 10, 76, 84, 76, 32 },
			{ 82, 10, 82, 82, 36 },
		},
	},
	Q = { wide = 118, strokes = octagon(112) },
	R = {
		wide = 106,
		strokes = {
			{ 20, 0, 20, 130, 40 },
			{ 10, 16, 84, 16, 32 },
			{ 10, 72, 84, 72, 32 },
			{ 82, 10, 82, 78, 36 },
			{ 62, 72, 86, 128, 38 },
		},
	},
	S = {
		wide = 98,
		strokes = {
			{ 14, 17, 92, 17, 34 },
			{ 12, 65, 86, 65, 30 },
			{ 4, 113, 84, 113, 34 },
			{ 18, 10, 18, 70, 36 },
			{ 80, 60, 80, 120, 36 },
		},
	},
	T = { wide = 104, strokes = { { 0, 19, 104, 19, 38 }, { 52, 10, 52, 130, 40 } } },
	U = {
		wide = 104,
		strokes = {
			{ 20, 0, 20, 104, 40 },
			{ 84, 0, 84, 104, 40 },
			{ 26, 111, 78, 111, 38 },
			{ 18, 92, 42, 116, 32 },
			{ 86, 92, 62, 116, 32 },
		},
	},
	V = { wide = 112, strokes = { { 20, 0, 50, 126, 40 }, { 92, 0, 62, 126, 40 }, { 40, 116, 72, 116, 28 } } },
	W = {
		wide = 150,
		strokes = {
			{ 20, 0, 38, 128, 38 },
			{ 130, 0, 112, 128, 38 },
			{ 44, 122, 75, 30, 30 },
			{ 106, 122, 75, 30, 30 },
		},
	},
	X = { wide = 112, strokes = { { 22, 0, 90, 130, 42 }, { 90, 0, 22, 130, 42 } } },
	Y = { wide = 112, strokes = { { 20, 0, 56, 74, 40 }, { 92, 0, 56, 74, 40 }, { 56, 62, 56, 130, 40 } } },
	Z = { wide = 96, strokes = { { 0, 18, 94, 18, 36 }, { 2, 112, 96, 112, 36 }, { 78, 20, 18, 110, 38 } } },
	["'"] = { wide = 32, strokes = { { 16, 0, 16, 42, 30 } } },
	["&"] = { wide = 96, strokes = { { 48, 30, 48, 104, 34 }, { 12, 67, 86, 67, 34 } } }, -- a plus
}
table.insert(LETTERS.Q.strokes, { 66, 84, 112, 134, 30 })
local TILT = { -2, 1.4, -0.8, 2, -1.5, 0.7, 1.8, -1.1 }

local Letters = {}
function Letters.can(text: string): boolean
	for letter in text:upper():gmatch(".") do
		if letter ~= " " and not LETTERS[letter] then
			return false
		end
	end
	return true
end
function Letters.width(text: string, height: number): number
	local wide = -GAP
	for letter in text:upper():gmatch(".") do
		wide += if letter == " " then SPACE else LETTERS[letter].wide + GAP
	end
	return wide * height / HIGH
end

-- Words `height` high whose top left corner is the frame's. `edge` is the colour of the lower edge.
function Letters.row(text: string, height: number, props: Ui.Props?, color: Color3?, edge: Color3?): Frame
	local k = height / HIGH
	local root = Ui.frame({ Name = "Letters", Size = UDim2.fromOffset(Letters.width(text, height), height) })
	local x = 0
	for i = 1, #text do
		local name = text:sub(i, i):upper()
		if name == " " then
			x += SPACE * k
			continue
		end
		local letter = LETTERS[name]
		local box = Ui.frame({
			Name = name,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(letter.wide * k, height),
			Rotation = TILT[(i - 1) % #TILT + 1],
			Parent = root,
		})
		for layer, tint in { edge or Theme.clay, color or Theme.light } do
			for _, s in letter.strokes do
				local dx, dy = s[3] - s[1], s[4] - s[2]
				Ui.frame({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(
						(s[1] + s[3]) / 2 * k,
						(s[2] + s[4]) / 2 * k + (if layer == 1 then height * 0.12 else 0)
					),
					Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) * k, s[5] * k),
					Rotation = math.deg(math.atan2(dy, dx)),
					BackgroundColor3 = tint,
					ZIndex = layer,
					Parent = box,
				})
			end
		end
		x += (letter.wide + GAP) * k
	end
	root:SetAttribute("Text", text) -- what it says, for the tests
	return Ui.apply(root, props)
end
return Letters
