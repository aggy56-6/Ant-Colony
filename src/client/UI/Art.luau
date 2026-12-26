--!strict
-- Pieces shared by the screens: section headers, reward tiles, stamps, banners, dens with light in them and the printed
-- labels of the matchbox.
local Earth = require(script.Parent.Earth)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Art = {}

-- A short word on the top edge of a card.
function Art.ribbon(text: string, toneName: string, width: number, props: Ui.Props?): Frame
	local tone = Theme.buttons[toneName]
	return Ui.apply(
		Ui.frame({ Name = "Ribbon", Size = UDim2.fromOffset(width, 34), ZIndex = 5 }, {
			Ui.slab(tone.face, 5) :: GuiObject,
			Ui.fit(text, 21, {
				Position = UDim2.fromOffset(8, 5),
				Size = UDim2.new(1, -16, 1, -10),
				TextColor3 = tone.text,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}),
		}),
		props
	)
end

-- Title of a part of a list: a plain word with a block of its colour before it, a line after it, and a note at the right.
-- Returns the whole, the note and the title.
function Art.section(
	text: string,
	color: Color3,
	props: Ui.Props?,
	titleWidth: number?
): (Frame, TextLabel, TextLabel)
	local HEIGHT, WIDE, NOTE = 36, titleWidth or 250, 170
	local bright = Ui.shade(color, 0.35)
	local title = Ui.fit(text, 26, {
		Position = UDim2.fromOffset(22, 3),
		Size = UDim2.new(0, WIDE, 1, -6),
	})
	local note = Ui.label("", 20, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(NOTE, HEIGHT - 8),
		TextColor3 = bright,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local root = Ui.frame({ Size = UDim2.new(1, 0, 0, HEIGHT) }, {
		Ui.frame({
			Position = UDim2.fromOffset(4, 7),
			Size = UDim2.fromOffset(10, HEIGHT - 14),
			BackgroundColor3 = bright,
		}) :: GuiObject,
		Ui.frame({
			Name = "Line",
			Position = UDim2.new(0, 4, 1, -3),
			Size = UDim2.new(1, -8, 0, 3),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.4,
		}),
		title,
		note,
	})
	return Ui.apply(root, props), note, title
end

-- Band across a picture that says why a thing cannot be had.
function Art.stamp(toneName: string, props: Ui.Props?): (Frame, TextLabel)
	local tone = Theme.tones[toneName]
	local label = Ui.fit("", 27, {
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -16, 1, -10),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 3)
	local band = Ui.frame({
		Name = "Stamp",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = tone.face:Lerp(tone.lip, 0.5),
	}, {
		Ui.stroke(3.5),
		label :: GuiObject,
	})
	return Ui.apply(band, props), label
end

-- A price that is not asked: small, red and struck through.
function Art.strike(text: string, size: number, props: Ui.Props?): (Frame, TextLabel)
	local label = Ui.label(text, size, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 4),
		TextColor3 = Color3.fromRGB(255, 150, 150),
		TextTruncate = Enum.TextTruncate.None,
	}, 2.5)
	local root = Ui.frame({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 4),
	}, {
		label :: GuiObject,
		Ui.frame({
			Name = "Strike",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.new(1, 10, 0, 3),
			BackgroundColor3 = Color3.fromRGB(255, 50, 60),
			ZIndex = 2,
		}),
	})
	return Ui.apply(root, props), label
end

-- A room under the ground with light falling in from above, in the colour of what stands there, and a dark floor
-- `floor` high. Nothing in it is turned, so it may go into lists. The thing itself goes on top with ZIndex 3 and up.
function Art.den(color: Color3, width: number, height: number, floor: number?, props: Ui.Props?): Frame
	local low = floor or 26
	local face, lit = Ui.shade(color, -0.12), Ui.shade(color, 0.32)
	local root = Ui.frame({
		Name = "Den",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = face,
		ClipsDescendants = true,
	})
	local STEPS = if Motion.plain then 1 else 6
	for i = 1, STEPS do -- a shaft of light that widens in steps
		local tall = (height - low) / STEPS
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, (i - 1) * tall),
			Size = UDim2.fromOffset(width * (0.3 + 0.5 * (i - 1) / math.max(1, STEPS - 1)), tall + 1),
			BackgroundColor3 = lit,
			Parent = root,
		})
	end
	Ui.frame({
		Name = "Floor",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, low),
		BackgroundColor3 = Theme.ink,
		ZIndex = 2,
		Parent = root,
	})
	for i, x in { 0.08, 0.34, 0.71 } do -- lumps, so that the floor is not a line
		Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(x, 0, 1, 1 - low),
			Size = UDim2.new(0.24 - i * 0.03, 0, 0, 3 + i % 2 * 2),
			BackgroundColor3 = Theme.ink,
			ZIndex = 2,
			Parent = root,
		})
	end
	return Ui.apply(root, props)
end

export type Label = { root: Frame, ink: Color3, tint: Color3 }
-- A printed label, as on a matchbox: cream paper, a double line round it and two inks. What is printed goes on top in
-- `ink`, with ZIndex 2 and up and at least 14 pixels from the edge.
function Art.label(color: Color3, props: Ui.Props?): Label
	local ink = Ui.shade(color, -0.55)
	local root = Ui.frame({ Name = "Label", BackgroundColor3 = Theme.label }, { Ui.stroke(4, Theme.label) })
	for i, inset in { 3, 8 } do
		Ui.frame({
			Name = "Rule",
			Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
			Parent = root,
		}, { Ui.stroke(if i == 1 then 2 else 1, ink) })
	end
	return { root = Ui.apply(root, props), ink = ink, tint = color:Lerp(Theme.label, 0.25) }
end
-- The picture on such a label: rays behind whatever stands there, and a floor in the darker ink.
function Art.print(color: Color3, width: number, height: number, floor: number?, props: Ui.Props?): Frame
	local low = floor or 22
	local root = Ui.frame({
		Name = "Print",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.label,
		ClipsDescendants = true,
	}, {
		Ui.frame({
			Name = "Floor",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, low),
			BackgroundColor3 = Ui.shade(color, -0.55),
			ZIndex = 2,
		}),
	})
	if not Motion.plain then
		Scenery.rays(
			color:Lerp(Theme.label, 0.25),
			width / height,
			Vector2.new(0.5, 0.62),
			nil,
			{ Parent = root }
		)
	end
	return Ui.apply(root, props)
end

-- One thing inside a pack: a den of its colour with the picture in the light and its name underneath.
function Art.tile(
	picture: GuiObject,
	text: string,
	color: Color3,
	width: number,
	height: number,
	props: Ui.Props?
): Frame
	local tall = math.max(25, Ui.room(text, width - 10))
	local size = math.min(width - 6, height - tall)
	picture.AnchorPoint = Vector2.new(0.5, 1)
	picture.Position = UDim2.new(0.5, 0, 1, -tall)
	picture.Size = UDim2.fromOffset(size, size)
	picture.ZIndex = 4
	local root = Ui.frame({ Name = "Tile", Size = UDim2.fromOffset(width, height) }, {
		Art.den(color, width, height, tall + 4) :: GuiObject,
		picture,
		Ui.fit(text, 22, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 5, 1, -2),
			Size = UDim2.new(1, -10, 0, tall),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}),
	})
	return Ui.apply(root, props)
end

function Art.plus(position: UDim2): TextLabel
	return Ui.label("+", 46, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(40, 46),
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 6,
	}, 5)
end

-- A fact on a dark plate: picture and a few words.
function Art.chip(icon: string?, text: string, props: Ui.Props?): Frame
	local f = Ui.frame({
		Size = UDim2.new(1, 0, 0, 29),
		BackgroundColor3 = Theme.soil,
	})
	if icon then
		Icons.at(icon, 27, { Position = UDim2.fromOffset(3, 1), Parent = f })
	end
	Ui.fit(text, 20, {
		FontFace = Theme.body,
		TextColor3 = Theme.white,
		Position = UDim2.fromOffset(if icon then 32 else 7, 3),
		Size = UDim2.new(1, if icon then -38 else -14, 1, -6),
		TextXAlignment = if icon then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
		Parent = f,
	})
	return Ui.apply(f, props)
end

-- A stand under a model: soil with a lit top, in the colour of what it carries.
function Art.stand(color: Color3, props: Ui.Props?): Frame
	return Ui.apply(
		Ui.frame({ Name = "Stand" }, {
			Ui.frame({
				Position = UDim2.fromScale(0, 0.24),
				Size = UDim2.fromScale(1, 0.76),
				BackgroundColor3 = Ui.shade(color, -0.62),
			}),
			Ui.frame({
				Size = UDim2.fromScale(1, 0.8),
				BackgroundColor3 = Ui.shade(color, 0.25):Lerp(Ui.shade(color, -0.3), 0.5),
			}, {}),
		}),
		props
	)
end

-- One line of a list in the colour of what it is about, its picture on a glossy plate. Words start at `height + 14`.
function Art.row(
	color: Color3,
	width: number,
	height: number,
	picture: GuiObject,
	props: Ui.Props?,
	children: Ui.Children?
): Frame
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.ZIndex = 3
	local card = Ui.card({
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.paper:Lerp(Ui.shade(color, -0.4), 0.5),
	}, {
		Ui.frame({
			Name = "Plate",
			Size = UDim2.fromOffset(height, height),
			BackgroundColor3 = Ui.shade(color, -0.3),
		}, {
			Ui.stroke(3),
			picture,
		}),
	})
	Ui.apply(card, props, children)
	return card
end

export type Banner = {
	width: number,
	height: number,
	tone: string,
	lightAt: Vector2, -- where the hero stands
	flow: string?, -- moving rim: "gold" or "rainbow"
	order: number?,
}
-- A big card with light in the colour of its tone. The hero and the words go on top with ZIndex 3 and up.
function Art.banner(b: Banner): Frame
	local tone = Theme.tones[b.tone]
	local bands = {
		tone.lip,
		tone.lip:Lerp(tone.face, 0.5),
		tone.face,
		tone.face:Lerp(tone.light, 0.35),
		tone.face:Lerp(tone.light, 0.7),
	}
	local root = Ui.frame({
		Name = "Banner",
		LayoutOrder = b.order or 0,
		Size = UDim2.fromOffset(b.width, b.height),
		BackgroundColor3 = tone.lip,
	}, { (if b.flow then Ui.glow(4, b.flow) else Ui.stroke(4, tone.lip)) :: any })
	Earth.light(
		{ Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root },
		b.lightAt,
		b.height * 0.42,
		bands
	)
	return root
end

-- What a screen shows when it has nothing to list: a picture and a line that says what to do next.
function Art.empty(toneName: string, icon: string, text: string, props: Ui.Props?): Frame
	local card = Art.banner({
		width = 600,
		height = 280,
		tone = toneName,
		lightAt = Vector2.new(0.5, 0.35),
	})
	Ui.apply(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	Motion.bob(
		Icons.view(icon, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 12),
			Size = UDim2.fromOffset(134, 134),
			ZIndex = 4,
			Parent = card,
		}, 0.06),
		5
	)
	local words = Ui.body(text, 25, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
		Size = UDim2.new(1, -28, 0, 82),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = card,
	})
	Ui.pad(4, 14).Parent = words
	return Ui.apply(card, props)
end
return Art
