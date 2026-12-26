--!strict
-- Look of the whole interface: the loading screen's. Flat dark earth, amber light, crooked slabs with cut corners.
-- Three kinds of window share it, see Window: the tunnel, the shop underground and the matchbox.
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Tone = { face: Color3, light: Color3, lip: Color3 }
local function tone(light: Color3, face: Color3, lip: Color3): Tone
	return { light = light, face = face, lip = lip }
end

local ink, light, amber = rgb(20, 14, 18), rgb(255, 233, 178), rgb(231, 143, 66)
local Theme = {
	ink = ink, -- the earth: panels, outlines, letters on something bright
	light = light, -- the brightest thing there is: the one button that matters
	rim = rgb(118, 50, 32), -- lit edge of the earth
	clay = rgb(194, 90, 42), -- lower edge of what is lit
	rust = rgb(164, 58, 30),
	-- The light in a tunnel, from the dark end to the sun
	bands = {
		rgb(150, 64, 31),
		rgb(171, 85, 41),
		rgb(190, 102, 50),
		rgb(210, 122, 58),
		rgb(231, 143, 66),
		rgb(242, 164, 83),
		rgb(246, 186, 116),
		rgb(251, 209, 147),
		light,
	},
	soil = rgb(53, 36, 31), -- raised plates
	soilDark = rgb(41, 27, 24), -- wells, tracks and pills
	soilLight = rgb(143, 122, 102),
	paper = rgb(34, 23, 23), -- cards
	paperDim = rgb(28, 19, 20),
	paperEdge = rgb(74, 42, 31),
	text = rgb(255, 240, 207), -- body text on cards
	textDim = rgb(204, 180, 146),
	white = rgb(255, 255, 255),
	cream = ink, -- panel body

	-- The matchbox: printed labels in two inks
	label = rgb(245, 223, 176),
	labelDim = rgb(170, 142, 92),
	labelInk = rgb(20, 66, 60),
	labelRed = rgb(168, 56, 32),
	-- The two inks of a label: the dark one for words and floors, the light one for rays. See Art.inks.
	prints = { -- the light ink has the hue of Cards.tint: a rarity looks the same in every menu
		Common = { ink, rgb(150, 154, 156) },
		Uncommon = { rgb(40, 70, 32), rgb(132, 164, 98) },
		Rare = { rgb(20, 50, 88), rgb(106, 150, 190) },
		Epic = { rgb(62, 32, 92), rgb(158, 116, 182) },
		Legendary = { rgb(107, 36, 19), rgb(213, 139, 65) },
		Mythic = { rgb(112, 26, 46), rgb(204, 98, 112) },
		Secret = { rgb(34, 36, 88), rgb(124, 128, 182) },
		Divine = { rgb(94, 76, 28), rgb(206, 180, 100) },
		Titan = { rgb(10, 60, 54), rgb(86, 172, 154) },
		Rebirth = { rgb(94, 29, 18), rgb(222, 112, 78) },
		Plain = { ink, rgb(172, 148, 106) }, -- no rarity
	} :: { [string]: { Color3 } },

	good = rgb(173, 201, 110),
	bad = rgb(255, 152, 118),
	amber = rgb(242, 164, 83),
	spark = light, -- jumps off whatever is pressed
	sugar = light,

	tones = {
		leaf = tone(rgb(150, 178, 92), rgb(96, 132, 62), rgb(48, 74, 40)),
		honey = tone(rgb(246, 186, 116), amber, rgb(150, 64, 31)),
		berry = tone(rgb(222, 112, 78), rgb(184, 62, 36), rgb(94, 29, 18)),
		dew = tone(rgb(143, 195, 207), rgb(70, 128, 146), rgb(33, 66, 80)),
		plum = tone(rgb(200, 148, 196), rgb(134, 80, 134), rgb(68, 36, 72)),
		bark = tone(rgb(210, 160, 112), rgb(150, 92, 58), rgb(74, 42, 31)),
		stone = tone(rgb(143, 122, 102), rgb(74, 60, 56), rgb(41, 31, 30)), -- unavailable
	} :: { [string]: Tone },

	-- Buttons say how much they matter, not what they are about: one bright one, one warm one, the rest dark.
	buttons = {
		leaf = { face = light, lip = rgb(194, 90, 42), text = ink }, -- what to do here
		honey = { face = amber, lip = rgb(150, 64, 31), text = ink },
		berry = { face = rgb(184, 62, 36), lip = rgb(94, 29, 18), text = light }, -- leaves or destroys
		dew = { face = rgb(66, 45, 38), lip = rgb(41, 27, 24), text = light },
		bark = { face = rgb(66, 45, 38), lip = rgb(41, 27, 24), text = light },
		plum = { face = rgb(118, 40, 30), lip = rgb(66, 22, 18), text = light }, -- Robux
		stone = { face = rgb(48, 38, 37), lip = rgb(33, 25, 25), text = rgb(143, 122, 102) }, -- unavailable
		-- on the cream paper of a label; there is also one for each rarity, in its ink
		print = { face = ink, lip = rgb(170, 142, 92), text = light }, -- what to do
		paper = { face = rgb(222, 196, 143), lip = rgb(170, 142, 92), text = ink }, -- everything else
		faded = { face = rgb(222, 199, 152), lip = rgb(222, 199, 152), text = rgb(112, 88, 52) }, -- unavailable
	} :: { [string]: { face: Color3, lip: Color3, text: Color3 } },

	-- Bars of things with a limit, see Facts.fill
	level = {
		ok = light,
		near = amber,
		full = rgb(184, 62, 36),
	} :: { [string]: Color3 },

	-- Header colour of each window, by its icon. Anything else gets honey.
	headers = {
		shop = "honey",
		sell = "berry",
		research = "dew",
		queens = "plum",
		quests = "leaf",
		craft = "bark",
		settings = "dew",
		allies = "leaf",
		stash = "dew",
		swarm = "berry",
		night = "plum",
		robux = "plum",
		calendar = "dew",
		book = "dew",
		supercolony = "plum",
		prestige = "honey",
	} :: { [string]: string },

	-- One face for everything, cut from blocks like the name of the game. `body` is for sentences.
	display = Font.fromEnum(Enum.Font.DenkOne :: any) :: Font,
	body = Font.fromEnum(Enum.Font.DenkOne :: any) :: Font,
}
for name, inks in Theme.prints do
	Theme.buttons[name] = { face = inks[1], lip = inks[2], text = Theme.label }
end
return Theme
