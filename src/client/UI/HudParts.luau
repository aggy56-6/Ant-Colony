--!strict
-- What the main screen is built of: small cards, and flat marks with a word under them.
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local HudParts = {}

export type Measures = {
	drop: number, -- the top cards are so much lower, where Roblox's own buttons leave no room beside them
	start: number, -- where its content begins, right of those
	ceiling: number, -- where those end
	goal: number, -- how high the goal is that stands under them
	ground: number, -- how high the cards at the bottom reach
}
local MARGIN = 14
-- Where the cards are on this screen; cards and lessons keep clear of it.
function HudParts.measure(): Measures
	local compact = View.compact
	local taken = View.bar + 12
	local drop = if View.width - taken < 984 then View.top else 0
	return {
		drop = drop,
		start = if drop > 0 then MARGIN else math.max(MARGIN, taken),
		ceiling = drop + (if compact then 82 else 74),
		goal = if compact then 56 else 62,
		ground = if compact then 114 else 130,
	}
end

-- A card of its own: a slab with a dark rim that fills `parent`, behind what that holds. `color`: Theme.soil, or the dark
-- tone of what it is about. Nothing on the main screen lies in a bar from edge to edge, the yard shows between the cards.
-- It may lie in a button, so nothing of it may be Active: on a touch screen Roblox gives a tap to the topmost Active
-- thing, and a button with such a frame in it never hears of it. A mouse still gets through, so a computer hides that.
function HudParts.card(parent: GuiObject, color: Color3): Frame
	local rim = Ui.slab(Theme.ink, 6, { Name = "Rim", Parent = parent })
	local inner = Ui.slab(color, 5, {
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -19), -- lower at the foot, like the buttons
		Parent = parent,
	})
	rim.LayoutOrder, inner.LayoutOrder = -2, -1
	return inner
end
-- The same behind something one only reads: a tap on it is not a tap on the yard. Never inside a button.
function HudParts.panel(parent: GuiObject, color: Color3)
	HudParts.card(parent, color)
	parent.Active = true
end

-- The same dark rim round a button that stands by itself in front of the yard.
function HudParts.rim(button: Ui.Button)
	Ui.slab(Theme.ink, 7, {
		Name = "Rim",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		ZIndex = -1,
		Parent = button.face.Parent,
	})
end

export type Badge = (string?) -> ()
-- The red block with a number at the top left of a mark; the function sets what it says.
function HudParts.badge(body: Instance, at: UDim2): Badge
	local words = Ui.label("", 19, {
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
	})
	local badge = Ui.frame({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(28, 26),
		BackgroundColor3 = Theme.rust,
		Visible = false,
		ZIndex = 6,
		Parent = body,
	}, { words })
	local throb = Instance.new("UIScale")
	throb.Parent = badge
	Motion.pulse(throb, 0.12)
	return function(value: string?)
		badge.Visible = value ~= nil
		words.Text = value or ""
		badge.Size = UDim2.fromOffset(math.max(28, 14 + #words.Text * 11), 26)
	end
end

-- `rattles`: something to claim, which shakes now and then. `den`: its mark stands in a lit
-- hole. `card`: all of it lies on a card in its colour.
export type Look = {
	mark: string,
	text: string,
	picture: number,
	letters: number,
	rattles: boolean?,
	den: boolean?,
	card: boolean?,
	bright: boolean?, -- that card is amber: ready to be taken
}
-- A flat mark with a word under it, and nothing around it. Returns the button, its badge and the word.
function HudParts.button(look: Look, props: Ui.Props, onPress: () -> ()): (TextButton, Badge, TextLabel)
	local own = table.clone(props)
	own.Name = own.Name or look.text
	local button, body = Ui.pressable(own, onPress)
	local amber = Theme.buttons.honey
	local tall = look.picture + 3 + look.letters
	local up = if look.card then -2 else 0 -- a card has a foot
	local home = -tall / 2 + look.picture / 2 + up
	local hopper = Ui.frame({
		Name = "Mark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, home),
		Size = UDim2.fromOffset(look.picture, look.picture),
		ZIndex = 2,
		Parent = body,
	})
	local drawn = look.picture
	if look.den then
		drawn -= 12
		Ui.slab(Theme.tones[Marks.tone(look.mark)].lip, 5, {
			Name = "Den",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, -tall / 2 + 1),
			Size = UDim2.fromOffset(look.picture + 18, look.picture - 2),
			ZIndex = 1,
			Parent = body,
		})
	end
	if look.card then
		HudParts.card(body, if look.bright then amber.face else Theme.tones[Marks.tone(look.mark)].lip)
	end
	local picture = Marks.at(
		look.mark,
		drawn,
		{
			Position = UDim2.fromOffset((look.picture - drawn) / 2, (look.picture - drawn) / 2),
			Parent = hopper,
		},
		if look.bright
			then { amber.lip, Theme.light, Theme.light }
			elseif look.den or look.card then Marks.held(look.mark)
			else Marks.lit(look.mark)
	)
	if look.rattles then
		picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		Motion.rattle(picture)
	else
		Motion.bob(picture, 2)
	end
	-- there is no slab for the light to fall on, so the mark itself hops
	local hop = Motion.spring(hopper, 0, 2.6, 0.3, function(value)
		hopper.Position = UDim2.new(0.5, 0, 0.5, home - value)
	end)
	local function jump()
		hop.kick(130)
	end
	button.MouseEnter:Connect(jump)
	button.SelectionGained:Connect(jump)
	local word = Ui.label(look.text, look.letters, {
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, tall / 2 + 2 + up),
		Size = UDim2.new(1, 4, 0, look.letters + 4),
		TextColor3 = if look.bright then amber.text else Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 3,
		Parent = body,
	})
	local corner = if look.card
		then UDim2.fromOffset(14, 10)
		else UDim2.new(0.5, -look.picture / 2, 0.5, -tall / 2 + 5)
	return button, HudParts.badge(body, corner), word
end

-- A small dark slab with a mark and a few words. `hit` is the height one can press, `tall` what one sees.
function HudParts.chip(
	mark: string,
	tall: number,
	hit: number,
	onPress: () -> (),
	color: Color3?
): (TextButton, TextLabel)
	local button, body = Ui.pressable({ Size = UDim2.fromOffset(120, hit) }, onPress)
	local words = Ui.label("", 21, {
		Position = UDim2.fromOffset(tall + 7, 0),
		Size = UDim2.new(1, -tall - 10, 1, 0),
		TextColor3 = Theme.light,
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 2,
	})
	Ui.frame({
		Name = "Plate",
		Size = UDim2.new(1, 0, 0, tall),
		Parent = body,
	}, {
		Ui.slab(Theme.ink, 5, { Name = "Rim" }) :: GuiObject,
		Ui.slab(Theme.tones[Marks.tone(mark)].lip, 4, {
			Position = UDim2.fromOffset(7, 7),
			Size = UDim2.new(1, -14, 1, -14),
		}),
		Ui.slab(Theme.tones[Marks.tone(mark)].face:Lerp(Theme.ink, 0.1), 4, { -- the hole its mark stands in
			Name = "Den",
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.fromOffset(tall - 5, tall - 8),
		}),
		Marks.at(
			mark,
			tall - 15,
			{ Position = UDim2.fromOffset(9, 7), ZIndex = 2 },
			if color then { color, Theme.ink, Theme.light } else Marks.held(mark)
		),
		words,
	})
	return button, words
end

-- A red block that blinks behind a number that wants something done. `left`: where it begins.
function HudParts.alarm(parent: GuiObject, left: number): Frame
	local block = Ui.frame({
		Name = "Alarm",
		Position = UDim2.new(0, left - 2, 0, 2),
		Size = UDim2.new(1, -left + 2, 1, -4),
		BackgroundColor3 = Theme.rust,
		Visible = false,
		Parent = parent,
	})
	Motion.add(block, function(t)
		block.BackgroundColor3 = if t % 1 < 0.6 then Theme.rust else Theme.rim
	end)
	return block
end
return HudParts
