--!strict
-- Decoration shared by the screens: banners, ribbons, section headers, reward tiles, stamps and trims.
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Art = {}

-- A thin line of light just inside an edge: what makes a panel look moulded instead of cut out.
function Art.rim(radius: number, inset: number, transparency: number?, color: Color3?): Frame
	local line = Ui.stroke(2, color or Theme.white, transparency or 0.6)
	Ui.gradient(Theme.white, Color3.fromRGB(150, 140, 160)).Parent = line
	return Ui.frame({
		Name = "Rim",
		Position = UDim2.fromOffset(inset, inset),
		Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
	}, { Ui.corner(math.max(4, radius - inset)), line })
end

-- A short word on the top edge of a card, with folded ends. `flow` makes it shimmer.
function Art.ribbon(text: string, toneName: string, width: number, props: Ui.Props?, flow: string?): Frame
	local tone = Theme.tones[toneName]
	local band = Ui.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.white,
		ZIndex = 2,
	}, {
		Ui.corner(11),
		Ui.stroke(3.5),
		Art.rim(11, 3, 0.45) :: any,
		Ui.fit(text, 21, {
			Position = UDim2.fromOffset(8, 5),
			Size = UDim2.new(1, -16, 1, -10),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		}, 2.5),
	})
	if flow then
		Motion.flow(band, flow, 3)
	else
		Ui.gradient(tone.light, tone.face).Parent = band
	end
	local root = Ui.frame({ Name = "Ribbon", Size = UDim2.fromOffset(width, 34), ZIndex = 5 }, { band })
	for side = 0, 1 do
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(side, 0, 0, 8),
			Size = UDim2.fromOffset(26, 24),
			BackgroundColor3 = tone.lip,
			Parent = root,
		}, { Ui.corner(7), Ui.stroke(3.5) })
	end
	return Ui.apply(root, props)
end

-- Title of a part of a list: a glossy pill with beads running out to both sides, and a note at the right.
-- Returns the whole, the note and the title.
function Art.section(
	text: string,
	color: Color3,
	props: Ui.Props?,
	pillWidth: number?
): (Frame, TextLabel, TextLabel)
	local HEIGHT, PILL = 36, pillWidth or 250
	local root = Ui.frame({ Size = UDim2.new(1, 0, 0, HEIGHT) })
	local dark = Ui.shade(color, -0.45)
	for side = -1, 1, 2 do
		local line = Ui.frame({
			AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5),
			Position = UDim2.new(0.5, side * (PILL / 2 + 50), 0.5, 0),
			Size = UDim2.new(0.5, -PILL / 2 - 70, 0, 4),
			BackgroundColor3 = color,
			Parent = root,
		})
		local fade = Instance.new("UIGradient")
		fade.Transparency = if side < 0 then NumberSequence.new(1, 0.1) else NumberSequence.new(0.1, 1)
		fade.Parent = line
		for i, size in { 14, 10, 7 } do
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, side * (PILL / 2 + 1 + i * 13), 0.5, 0),
				Size = UDim2.fromOffset(size, size),
				BackgroundColor3 = Ui.shade(color, 0.25),
				Parent = root,
			}, { Ui.round(), Ui.stroke(2.5) })
		end
	end
	local title = Ui.fit(text, 24, {
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -28, 1, -8),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 3)
	local pill = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PILL, 34),
		BackgroundColor3 = Theme.white,
		Parent = root,
	}, {
		Ui.round(),
		Ui.stroke(4),
		Ui.gloss(Ui.shade(color, 0.3), color, dark:Lerp(color, 0.45)),
		Art.rim(18, 3, 0.5) :: any,
		title,
	})
	Motion.drift(pill, 18, 7, 0.3)
	local note = Ui.label("", 20, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(170, HEIGHT / 2 - 3),
		TextColor3 = Ui.shade(color, 0.45),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = root,
	}, 2)
	return Ui.apply(root, props), note, title
end

-- Striped band across a picture that says why a thing cannot be had.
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
		BackgroundColor3 = Theme.white,
	}, {
		Ui.stroke(3.5),
		Ui.gradient(tone.face, tone.lip),
		label :: GuiObject,
	})
	for _, y in { 0, 1 } do -- stitches along both edges
		Ui.frame({
			AnchorPoint = Vector2.new(0, y),
			Position = UDim2.new(0, 0, y, if y == 0 then 3 else -3),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = Theme.white,
			BackgroundTransparency = 0.55,
			ZIndex = 2,
			Parent = band,
		})
	end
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

-- One thing inside a pack: a dark window with light behind the picture and its name underneath.
function Art.tile(
	picture: GuiObject,
	text: string,
	color: Color3,
	width: number,
	height: number,
	props: Ui.Props?
): Frame
	local tall = math.max(25, Ui.room(text, width - 10))
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.new(0.5, 0, 0.5, -11)
	local size = math.min(width - 6, height - 18)
	picture.Size = UDim2.fromOffset(size, size)
	picture.ZIndex = 3
	local root = Ui.frame({
		Name = "Tile",
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.white,
	}, {
		Ui.corner(14),
		Ui.stroke(3),
		Ui.gradient(Ui.shade(color, -0.3), Ui.shade(color, -0.72)),
		Art.rim(14, 2, 0.45, Ui.shade(color, 0.4)) :: any,
		picture,
		Ui.fit(text, 22, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 5, 1, -4),
			Size = UDim2.new(1, -10, 0, tall),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}, 3),
	})
	if not Motion.plain then
		Scenery.rays(Ui.shade(color, -0.12), width / height, 14, Vector2.new(0.5, 0.42), nil, {
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.new(1, -6, 1, -6),
			ZIndex = 1,
			Parent = root,
		})
	end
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
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.38,
	}, { Ui.corner(10), Ui.stroke(1.5, Theme.white, 0.8) })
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
	}, 1.5)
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
			}, { Ui.round() }),
			Ui.frame({
				Size = UDim2.fromScale(1, 0.8),
				BackgroundColor3 = Theme.white,
			}, { Ui.round(), Ui.gradient(Ui.shade(color, 0.25), Ui.shade(color, -0.3)) }),
		}),
		props
	)
end

export type Dress = {
	corner: number?,
	light: Vector2?, -- beams from here
	sign: string?, -- printed over it like wallpaper
	rim: number?, -- how see-through the inner edge is
}
-- Turns a plain card of a known size into a coloured one with some depth. Safe on cards without a layout.
function Art.dress(card: GuiObject, color: Color3, width: number, height: number, how: Dress?)
	local d: Dress = how or {}
	local corner = d.corner or 16
	Art.rim(corner, 3, d.rim or 0.55, Ui.shade(color, 0.5)).Parent = card
	if Motion.plain then
		return
	end
	if d.light then
		Scenery.rays(color, width / height, corner - 1, d.light, nil, {
			ZIndex = 0,
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
			Parent = card,
		})
	end
	if d.sign then
		local print = Ui.frame({
			Name = "Print",
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 0,
			Parent = card,
		})
		Motion.pattern(print, d.sign, 26, 0.93, width - 24, height - 20)
	end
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
			BackgroundColor3 = Theme.white,
		}, {
			Ui.corner(16),
			Ui.stroke(3),
			Ui.gloss(Ui.shade(color, 0.12), Ui.shade(color, -0.3)),
			Art.rim(16, 3, 0.4, Ui.shade(color, 0.5)) :: any,
			picture,
		}),
	})
	Art.bricks(card:FindFirstChild("Plate") :: Frame, height / 5, height, height, 0.8)
	Ui.apply(card, props, children)
	Art.dress(card, color, width, height, { sign = "•", rim = 0.72 })
	return card
end

export type Banner = {
	width: number,
	height: number,
	tone: string,
	place: string?, -- see Scenery
	lightAt: Vector2, -- where the hero stands
	flow: string?, -- moving rim: "gold" or "rainbow"
	order: number?,
}
-- A big illustrated card. The hero and the words go on top with ZIndex 3 and up.
function Art.banner(b: Banner): Frame
	local tone = Theme.tones[b.tone]
	local aspect = b.width / b.height
	local root = Ui.frame({
		Name = "Banner",
		LayoutOrder = b.order or 0,
		Size = UDim2.fromOffset(b.width, b.height),
		BackgroundColor3 = Theme.white,
	}, {
		Ui.corner(22),
		Ui.gradient(tone.face, tone.lip, 80),
		(if b.flow then Ui.glow(5, b.flow) else Ui.stroke(4.5)) :: any,
		Art.rim(22, if b.flow then 3 else 4, 0.3) :: any,
	})
	if not Motion.plain then
		Scenery.rays(tone.face:Lerp(tone.light, 0.6), aspect, 21, b.lightAt, if b.place then 0.012 else nil, {
			ZIndex = 0,
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.new(1, -2, 1, -2),
			Parent = root,
		})
		if b.place then
			Scenery.view(b.place, b.tone, aspect, 21, {
				Position = UDim2.fromOffset(1, 1),
				Size = UDim2.new(1, -2, 1, -2),
				Parent = root,
			})
		end
	end
	Motion.drift(root, 22, 8, 0.16)
	return root
end

-- What a screen shows when it has nothing to list: a picture and a line that says what to do next.
function Art.empty(toneName: string, place: string, icon: string, text: string, props: Ui.Props?): Frame
	local card = Art.banner({
		width = 600,
		height = 280,
		tone = toneName,
		place = place,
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
	Ui.corner(14).Parent = words
	Ui.pad(4, 14).Parent = words
	return Ui.apply(card, props)
end

-- Classic brick studs moulded into a surface of a known size, `pitch` apart: a dark copy below, a light one above.
-- One label holds every second row, because lines of text cannot stand as close together as the studs do.
local DOT, GAP, LINE, MIDDLE = 0.342, 0.595, 1.21, 0.658 -- of this font, in ems: dot, dot and space, line, dot below the top
function Art.bricks(parent: GuiObject, pitch: number, width: number, height: number, strength: number?)
	if Motion.plain then
		return
	end
	local em = pitch / GAP
	local columns, rows = math.floor((width - 8) / pitch), math.floor((height - 8) / pitch)
	if columns < 1 or rows < 1 then
		return
	end
	local left, top = (width - columns * pitch) / 2, (height - rows * pitch) / 2
	local line = string.rep("• ", columns)
	local sheet = Ui.frame({
		Name = "Bricks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = parent,
	})
	for i = 0, 3 do
		local odd, dark = i % 2, i < 2
		local lines = (rows + 1 - odd) // 2
		if lines < 1 then
			continue
		end
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextSize = em * LINE
		label.TextColor3 = if dark then Theme.ink else Theme.white
		label.TextTransparency = 1 - (strength or 1) * (if dark then 0.2 else 0.36)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Text = string.rep(line .. "\n", lines)
		label.ZIndex = if dark then 1 else 2
		label.Position = UDim2.fromOffset(
			left + (pitch - DOT * em) / 2 + (if dark then pitch * 0.05 else 0),
			top + pitch * (odd + 0.5) - MIDDLE * em + (if dark then pitch * 0.1 else 0)
		)
		label.Size = UDim2.fromOffset(width, lines * em * LINE + 2)
		label.Parent = sheet
	end
end
-- Amber beads in the corners of a panel, held by a dark setting.
function Art.studs(parent: GuiObject, color: Color3, inset: number, top: number?)
	for i = 0, 3 do
		local x, y = i % 2, i // 2
		if y == 0 and top then
			continue
		end
		Ui.frame({
			Name = "Stud",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x, if x == 0 then inset else -inset, y, if y == 0 then inset else -inset),
			Size = UDim2.fromOffset(13, 13),
			BackgroundColor3 = Theme.white,
			ZIndex = 4,
			Parent = parent,
		}, { Ui.round(), Ui.stroke(2.5), Ui.gradient(Ui.shade(color, 0.6), Ui.shade(color, -0.25)) })
	end
end
return Art
