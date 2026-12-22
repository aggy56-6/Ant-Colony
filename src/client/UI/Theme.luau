--!strict
-- Look of the whole interface: soil browns for frames, cream paper for cards, leaf, honey and berry for actions.
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Tone = { face: Color3, light: Color3, lip: Color3 }
local function tone(light: Color3, face: Color3, lip: Color3): Tone
	return { light = light, face = face, lip = lip }
end

return {
	ink = rgb(43, 24, 14), -- outlines and dark text
	soil = rgb(92, 58, 36),
	soilDark = rgb(66, 40, 25),
	soilLight = rgb(132, 88, 54),
	paper = rgb(253, 241, 214),
	paperDim = rgb(240, 220, 181),
	paperEdge = rgb(214, 184, 138),
	text = rgb(74, 45, 27), -- body text on paper
	textDim = rgb(142, 108, 76),
	white = rgb(255, 255, 255),
	cream = rgb(255, 246, 224),

	good = rgb(74, 158, 52),
	bad = rgb(214, 62, 54),
	amber = rgb(255, 166, 38),
	sugar = rgb(134, 226, 92),

	tones = {
		leaf = tone(rgb(164, 226, 82), rgb(98, 186, 58), rgb(52, 118, 38)),
		honey = tone(rgb(255, 217, 92), rgb(247, 170, 40), rgb(178, 98, 20)),
		berry = tone(rgb(255, 130, 112), rgb(226, 70, 66), rgb(142, 34, 44)),
		dew = tone(rgb(134, 220, 246), rgb(62, 162, 222), rgb(30, 94, 154)),
		plum = tone(rgb(214, 154, 246), rgb(152, 92, 216), rgb(90, 48, 146)),
		bark = tone(rgb(190, 142, 96), rgb(146, 98, 62), rgb(88, 54, 34)),
		stone = tone(rgb(212, 202, 186), rgb(172, 160, 144), rgb(116, 104, 92)), -- unavailable
	} :: { [string]: Tone },

	-- Chunky rounded face for titles, numbers and buttons; the body face stays legible at small sizes.
	display = Font.fromEnum(Enum.Font.FredokaOne :: any) :: Font,
	body = Font.new("rbxasset://fonts/families/Nunito.json" :: any, Enum.FontWeight.ExtraBold),
}
