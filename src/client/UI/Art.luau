--!strict
-- Pieces shared by the screens: section headers, reward tiles, stamps, banners, dens with light in them and the printed
-- labels of the matchbox.
local Icons = require(script.Parent.Icons)
local Letters = require(script.Parent.Letters)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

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

-- Title of a part of a list: a plain word standing in the light, and a note at the right. Returns the whole, the note and
-- the title.
function Art.section(
	text: string,
	_color: Color3?,
	props: Ui.Props?,
	titleWidth: number?
): (Frame, TextLabel, TextLabel)
	local HEIGHT, WIDE, NOTE = 36, titleWidth or 420, 170
	local title = Ui.fit(text, 26, {
		Position = UDim2.fromOffset(4, 3),
		Size = UDim2.new(0, WIDE, 1, -6),
		TextColor3 = Theme.light,
	}, 3)
	local note = Ui.label("", 20, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(NOTE, HEIGHT - 4),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, 3)
	return Ui.apply(Ui.frame({ Size = UDim2.new(1, 0, 0, HEIGHT) }, { title :: GuiObject, note }), props),
		note,
		title
end

-- A colour from the yard, where it is as bright as paint, as it looks down here.
Art.earth = Color3.fromRGB(104, 52, 32) -- of large slabs: warm, so that a list is no dark hole in the light
function Art.muted(color: Color3): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, math.min(s, 0.62), math.clamp(v * 0.8, 0.24, 0.76)):Lerp(Theme.rim, 0.12)
end

-- What stands for a menu or a currency: the flat mark where there is one that may go into lists, else the picture.
local SIGNS: { [string]: string } = {
	sugar = "sugar",
	sell = "sugar",
	amber = "amber",
	robux = "robux",
	clock = "clock",
	shovel = "shovel",
	lock = "lock",
	gift = "gift",
	queens = "crown",
	flag = "army",
	stash = "stash",
}
function Art.sign(icon: string, size: number, props: Ui.Props?): Frame
	local mark = SIGNS[icon]
	return if mark then Marks.at(mark, size, props) else Icons.at(icon, size, props)
end

-- The colour (Theme.tones) of the hole a picture stands in, where nobody names another.
local HOLES: { [string]: string } = {
	sell = "honey",
	amber = "plum", -- it would be lost on its own colour
	picnic = "leaf",
	twig = "leaf",
	flower = "plum",
	dew = "dew",
	home = "honey",
	stump = "bark",
	music = "plum",
	sound = "dew",
	speed = "dew",
	heart = "berry",
	book = "leaf",
	mandibles = "berry",
	swarm = "berry",
	no = "stone",
	yes = "leaf",
	["m:berry"] = "leaf",
	["m:pebbles"] = "dew",
}
function Art.toneOf(icon: string): string
	local mark = Marks.of(icon)
	return HOLES[icon] or (if mark then Marks.tone(mark) else "honey")
end

-- One picture in a lit hole of its own colour, so that no line stands there as words alone. Big ones have a dark rim.
function Art.hole(icon: string, width: number, height: number, toneName: string?, props: Ui.Props?): Frame
	local tone = Theme.tones[toneName or Art.toneOf(icon)]
	local lit = tone.light:Lerp(tone.face, 0.4)
	local rim = if math.min(width, height) >= 52 then 6 else 0
	local root = Ui.frame({
		Name = "Hole",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = if rim > 0 then tone.lip else lit,
	})
	if rim > 0 then
		Ui.slab(lit, 5, {
			Position = UDim2.fromOffset(rim + 5, rim + 5),
			Size = UDim2.new(1, -rim * 2 - 10, 1, -rim * 2 - 10),
			Parent = root,
		})
	end
	local size = math.min(width, height) - rim * 2 - (if rim > 0 then 0 else 2)
	local place: Ui.Props = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 2,
		Parent = root,
	}
	if Icons.has(icon) then
		Icons.at(icon, size, place)
	else
		Marks.at(icon, size - 6, place, { Theme.ink, lit, Theme.ink })
	end
	return Ui.apply(root, props)
end

-- The same at the left of a button, whose words make room for it.
function Art.face(button: Ui.Button, icon: string, toneName: string?, size: number?): Ui.Button
	local wide = size or 44
	local left = if View.compact then 5 else 7
	Art.hole(icon, wide, wide, toneName, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, left, 0.5, 0),
		ZIndex = 4,
		Parent = button.face,
	})
	button.label.Position = UDim2.fromOffset(left + wide + 5, 4)
	button.label.Size = UDim2.new(1, -left - wide - 10, 1, -8)
	return button
end

-- A thin bar with its numbers above its right end. `height` is that of both together.
function Art.meter(color: Color3, props: Ui.Props?, textSize: number?): Ui.Bar
	local THIN = 10
	local fill = Ui.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = color })
	local label = Ui.fit("", textSize or 20, {
		Size = UDim2.new(1, 0, 1, -THIN - 3),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	})
	local root = Ui.frame({ Name = "Meter", Size = UDim2.new(1, 0, 0, 36) }, {
		label :: GuiObject,
		Ui.frame({
			Name = "Track",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, THIN),
			BackgroundColor3 = Theme.paperEdge,
		}, { fill }),
	})
	Ui.apply(root, props)
	local flow = Motion.spring(fill, 0, 1.6, 0.7, function(value)
		fill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
	end)
	local first = true
	return {
		root = root,
		set = function(fraction: number, text: string?)
			if first then
				flow.set(fraction)
			else
				flow.to(fraction)
			end
			first = false
			label.Text = text or ""
		end,
		setColor = function(value: Color3)
			fill.BackgroundColor3 = value
		end,
	}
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

-- Half of a box in one colour, cut off along its diagonal. Hard stops instead of a turned block, which would not be cut
-- off by a list.
local function slope(color: Color3, wide: number, tall: number, left: boolean, props: Ui.Props): Frame
	local cut = Instance.new("UIGradient")
	local near = if left then 1 else 0 -- what is before the diagonal
	cut.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, near),
		NumberSequenceKeypoint.new(0.499, near),
		NumberSequenceKeypoint.new(0.501, 1 - near),
		NumberSequenceKeypoint.new(1, 1 - near),
	})
	local turn = math.deg(math.atan2(wide, tall))
	cut.Rotation = if left then turn else -turn
	return Ui.apply(
		Ui.frame({ Size = UDim2.fromOffset(wide, tall), BackgroundColor3 = color }, { cut :: any }),
		props
	)
end

-- A room under the ground with a shaft of light falling in from above, in the colour of what stands there, and a dark
-- floor `floor` high. The wall round it is 4 thick and lies outside. Nothing in it is turned, so it may go into lists. The
-- thing itself goes on top with ZIndex 3 and up. Its Size may be changed to any other width.
function Art.den(color: Color3, width: number, height: number, floor: number?, props: Ui.Props?): Frame
	local low = floor or 26
	local tall = height - low
	local lit = Ui.shade(color, 0.42)
	local side = math.floor(math.min(tall * 0.3, width * 0.24)) -- how far the light spreads on its way down
	local root = Ui.frame({
		Name = "Den",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = color,
	}, {
		Ui.stroke(4, Ui.shade(color, -0.45)) :: any,
		Ui.frame({ -- the light: straight in the middle, and a slope on either side
			Name = "Shaft",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.34, 0, 0, tall),
			BackgroundColor3 = lit,
		}, {
			slope(lit, side, tall, true, { AnchorPoint = Vector2.new(1, 0) }),
			slope(lit, side, tall, false, { Position = UDim2.fromScale(1, 0) }),
		}),
		Ui.frame({
			Name = "Floor",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, low),
			BackgroundColor3 = Theme.ink,
			ZIndex = 2,
		}),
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
export type Inks = Color3 | string -- a rarity, or any colour to be muted into two inks
-- The two inks of a label: a dark one for words, lines and floors, and a light one for rays.
function Art.inks(color: Inks): (Color3, Color3)
	if type(color) == "string" then
		local pair = Theme.prints[color] or Theme.prints.Common
		return pair[1], pair[2]
	end
	local h, s, v = (color :: Color3):ToHSV()
	return Color3.fromHSV(h, math.min(s * 1.2, 0.7), 0.27),
		Color3.fromHSV(h, math.min(s, 0.5), math.clamp(v, 0.6, 0.76))
end
-- A printed label, as on a matchbox: cream paper, a double line round it and two inks. What is printed goes on top in
-- `ink`, with ZIndex 2 and up and at least 14 pixels from the edge. A `small` one has one line, 5 pixels from the edge.
function Art.label(color: Inks, props: Ui.Props?, small: boolean?): Label
	local ink, tint = Art.inks(color)
	local thick = if View.compact then 1.5 else 1
	local root = Ui.frame({ Name = "Label" }, {
		Ui.slab(tint, 4, { Name = "Lip", Position = UDim2.fromOffset(4, 8) }) :: GuiObject,
		Ui.slab(Theme.label, 4, { Name = "Paper" }),
	})
	local insets: { number } = if small then { 5 } else { 6, 11 }
	for i, inset in insets do
		Ui.frame({
			Name = "Rule",
			Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
			Parent = root,
		}, { Ui.stroke((if i == 1 and not small then 2.5 else 1.2) * thick, ink) })
	end
	return { root = Ui.apply(root, props), ink = ink, tint = tint }
end
-- The picture on such a label: rays behind whatever stands there, and a floor in the darker ink. `spin` turns the rays:
-- for the moment something is won, nowhere else. false = a
-- plain picture without rays, for long lists.
function Art.print(
	color: Inks,
	width: number,
	height: number,
	floor: number?,
	props: Ui.Props?,
	spin: (number | false)?
): Frame
	local ink, tint = Art.inks(color)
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
			Size = UDim2.new(1, 0, 0, floor or 22),
			BackgroundColor3 = ink,
			ZIndex = 2,
		}),
	})
	if Motion.plain or spin == false then
		root.BackgroundColor3 = tint
	else
		Ui.apply(
			Scenery.rays(tint, width / height, Vector2.new(0.5, 0.56), spin :: number?),
			{ Name = "Rays", Parent = root }
		)
	end
	return Ui.apply(root, props)
end
-- Turns a dialog of Popups into one large printed label under its title: paper, a double line and pale rays from `at`.
-- Its `body` and footer lie on it, so what is written there is in ink and its buttons are "print" and "paper".
function Art.paper(body: GuiObject, color: Inks, at: Vector2?, spin: number?): (Color3, Color3)
	local dialog = body.Parent :: Frame
	local over, under = 12, 8 -- so that neither words nor buttons touch the printed line
	dialog.Size += UDim2.fromOffset(0, over + under)
	body.Position += UDim2.fromOffset(0, over)
	body.Size -= UDim2.fromOffset(0, over + under)
	for _, child in dialog:GetChildren() do
		local part = child :: any
		if child:IsA("Frame") and part ~= body and part.AnchorPoint.Y == 1 then -- the footer
			part.Position -= UDim2.fromOffset(0, under)
		end
	end
	local width, height = dialog.Size.X.Offset, dialog.Size.Y.Offset
	local TOP, SIDE = 58, 12
	local wide, tall = width - SIDE * 2, height - TOP - SIDE - 2
	local label = Art.label(color, {
		Name = "Sheet",
		Position = UDim2.fromOffset(SIDE, TOP),
		Size = UDim2.fromOffset(wide, tall),
		ZIndex = 0,
		Parent = dialog,
	})
	if not Motion.plain then
		Scenery.rays(
			label.tint:Lerp(Theme.label, 0.45),
			(wide - 28) / (tall - 28),
			at or Vector2.new(0.5, 0.4),
			spin,
			{
				Name = "Rays",
				Position = UDim2.fromOffset(14, 14),
				Size = UDim2.new(1, -28, 1, -28),
				ZIndex = 1,
				Parent = label.root,
			}
		)
	end
	return label.ink, label.tint
end
-- A thin line between two facts on a label.
function Art.rule(color: Color3, props: Ui.Props): Frame
	return Ui.apply(
		Ui.frame({
			Name = "Rule",
			Size = UDim2.new(1, 0, 0, if View.compact then 3 else 2),
			BackgroundColor3 = color,
			ZIndex = 2,
		}),
		props
	)
end
-- A small label for one thing that was won or lies in a pack: its picture on the rays, its name on the paper below.
function Art.stub(
	picture: GuiObject,
	text: string,
	color: Inks,
	width: number,
	height: number,
	props: Ui.Props?,
	spin: (number | false)?
): Frame
	local tall = math.max(26, Ui.room(text, width - 22))
	local room = height - tall - 14
	local label = Art.label(color, { Size = UDim2.fromOffset(width, height) }, true)
	Art.print(color, width - 14, room, math.floor(room * 0.24), {
		Position = UDim2.fromOffset(7, 7),
		ZIndex = 2,
		Parent = label.root,
	}, spin)
	local size = math.min(width - 14, room - 2)
	Ui.apply(picture, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 7 + room - 2),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 3,
		Parent = label.root,
	})
	Ui.fit(text, 22, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -6),
		Size = UDim2.new(1, -20, 0, tall),
		TextColor3 = label.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = label.root,
	})
	label.root.Name = "Stub"
	return Ui.apply(label.root, props)
end
-- A name in the cut letters of the game's own, printed a little out of place, as wide as `room` at most. One that is
-- too long for that, or has letters we never cut, is written instead.
function Art.name(
	text: string,
	height: number,
	room: number,
	ink: Color3,
	tint: Color3,
	props: Ui.Props?
): Frame
	local tall = if Letters.can(text)
		then math.min(height, height * room / Letters.width(text, height))
		else 0
	if tall < 14 then
		return Ui.fit(
			text,
			height,
			Ui.apply(
				{
					Name = "Name",
					Size = UDim2.fromOffset(room, height * 1.1),
					TextColor3 = ink,
					ZIndex = 3,
				} :: any,
				props
			)
		) :: any
	end
	return Letters.row(text, tall, Ui.apply({ Name = "Name", ZIndex = 3 } :: any, props), ink, tint)
end

-- One thing inside a pack: a den of its colour with the picture in the light and its name on the floor.
function Art.tile(
	picture: GuiObject,
	text: string,
	color: Color3,
	width: number,
	height: number,
	props: Ui.Props?
): Frame
	local tall = math.max(26, Ui.room(text, width - 16))
	local size = math.min(width - 12, height - tall - 4)
	Ui.apply(picture, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -tall - 4),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
	})
	local root = Ui.frame({ Name = "Tile", Size = UDim2.fromOffset(width, height) }, {
		Art.den(color, width - 8, height - 8, tall + 2, { Position = UDim2.fromOffset(4, 4) }) :: GuiObject,
		picture,
		Ui.fit(text, 21, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 7, 1, -6),
			Size = UDim2.new(1, -14, 0, tall),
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

-- A fact: picture and a few words, straight on what lies behind.
function Art.chip(icon: string?, text: string, props: Ui.Props?): Frame
	local f = Ui.frame({ Size = UDim2.new(1, 0, 0, 29) })
	if icon then
		Art.hole(
			icon,
			27,
			27,
			nil,
			{ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = f }
		)
	end
	Ui.fit(text, 20, {
		Position = UDim2.fromOffset(if icon then 31 else 0, 1),
		Size = UDim2.new(1, if icon then -31 else 0, 1, -2),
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

-- One line of a list: a dark slab with its picture at the left. Words start at `height + 14`.
function Art.row(
	color: Color3?, -- of the plate behind the picture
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
		BackgroundColor3 = Art.earth,
	}, {
		Ui.frame({
			Name = "Plate",
			Size = UDim2.fromOffset(height, height),
			BackgroundTransparency = if color then 0 else 1,
			BackgroundColor3 = if color then Art.muted(color):Lerp(Theme.ink, 0.35) else Theme.ink,
		}, { picture }),
	})
	Ui.apply(card, props, children)
	return card
end

export type Banner = {
	width: number,
	height: number,
	order: number?,
	-- what it was once painted with; nothing of it is drawn any more
	tone: string?,
	lightAt: Vector2?,
	flow: string?,
	place: string?,
}
-- A big dark slab. What stands on it goes on top with ZIndex 3 and up.
function Art.banner(b: Banner): Frame
	return Ui.card({
		Name = "Banner",
		LayoutOrder = b.order or 0,
		Size = UDim2.fromOffset(b.width, b.height),
		BackgroundColor3 = Art.earth,
	})
end

-- What a screen shows when it has nothing to list: a line that says what to do next.
function Art.empty(_tone: string?, icon: string, text: string, props: Ui.Props?): Frame
	local mark = SIGNS[icon]
	local top = if mark then 96 else 24
	local card = Art.banner({ width = 600, height = top + 112 })
	Ui.apply(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	if mark then
		Marks.at(mark, 64, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 22),
			ZIndex = 4,
			Parent = card,
		})
	end
	Ui.body(text, 27, {
		Position = UDim2.fromOffset(28, top),
		Size = UDim2.new(1, -56, 0, 88),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = card,
	})
	return Ui.apply(card, props)
end
return Art
