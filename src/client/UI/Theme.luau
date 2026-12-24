--!strict
-- Look of the whole interface: dark burrow panels, bright candy headers and buttons, thick near-black outlines.
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Tone = { face: Color3, light: Color3, lip: Color3 }
local function tone(light: Color3, face: Color3, lip: Color3): Tone
	return { light = light, face = face, lip = lip }
end

return {
	ink = rgb(20, 11, 16), -- outlines
	soil = rgb(74, 50, 58), -- raised plates
	soilDark = rgb(26, 17, 24), -- wells, tracks and pills
	soilLight = rgb(126, 96, 104),
	paper = rgb(58, 41, 50), -- cards
	paperDim = rgb(46, 32, 40),
	paperEdge = rgb(98, 74, 84),
	text = rgb(255, 250, 240), -- body text on cards
	textDim = rgb(214, 194, 190),
	white = rgb(255, 255, 255),
	cream = rgb(36, 24, 32), -- panel body

	good = rgb(132, 236, 92),
	bad = rgb(255, 112, 100),
	amber = rgb(255, 166, 38),
	spark = rgb(255, 238, 150), -- jumps off whatever is pressed
	sugar = rgb(134, 226, 92),

	tones = {
		leaf = tone(rgb(196, 255, 92), rgb(66, 206, 48), rgb(28, 118, 34)),
		honey = tone(rgb(255, 232, 84), rgb(255, 158, 24), rgb(176, 84, 10)),
		berry = tone(rgb(255, 138, 112), rgb(240, 42, 74), rgb(140, 16, 50)),
		dew = tone(rgb(110, 232, 255), rgb(30, 140, 250), rgb(18, 70, 164)),
		plum = tone(rgb(216, 130, 255), rgb(124, 58, 240), rgb(66, 24, 150)),
		bark = tone(rgb(222, 160, 104), rgb(160, 98, 62), rgb(88, 48, 34)),
		stone = tone(rgb(172, 164, 172), rgb(112, 104, 114), rgb(64, 58, 68)), -- unavailable
	} :: { [string]: Tone },

	-- Bars of things with a limit, see Facts.fill
	level = {
		ok = rgb(66, 206, 48),
		near = rgb(255, 158, 24),
		full = rgb(240, 42, 74),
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

	-- Chunky rounded face for titles, numbers and buttons; the body face stays legible at small sizes.
	display = Font.fromEnum(Enum.Font.FredokaOne :: any) :: Font,
	body = Font.new("rbxasset://fonts/families/Nunito.json" :: any, Enum.FontWeight.ExtraBold),
}
