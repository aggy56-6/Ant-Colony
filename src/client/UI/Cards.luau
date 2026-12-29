--!strict
-- The card for everything that has a price: a den in the colour of its rarity with the thing standing in the light, and
-- under it, straight on the earth, its name, one line of what it does and the buttons. Used by the shop, the stash, the
-- merchant and the night market for buildings, and by the Honey Pot for packs, boosts and passes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local State = require(Client.State)
local Palette = require(Shared.Config.Palette)
local Rarity = require(Shared.Config.Rarity)
local Units = require(Shared.Config.Units)
local Types = require(Shared.Types)
local Well = require(Shared.Logic.Well)
local Format = require(Shared.Util.Format)
local Bridge = require(script.Parent.Parent.Bridge)
local Art = require(script.Parent.Art)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Letters = require(script.Parent.Letters)
local Marks = require(script.Parent.Marks)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

export type Card = {
	root: Frame, -- may be given another width
	den: Frame,
	title: TextLabel,
	footer: Frame, -- holds the action buttons, View.touch high
	setCorner: (string?) -> (), -- top right in the den, e.g. stock
	setLine: (string) -> (), -- what it does
	setFloor: (string?, string?) -> (), -- on the dark floor: words and an icon
	setState: (string?) -> (), -- why it cannot be had: takes the place of the floor's words, and the light goes out
	setAside: (string?) -> (), -- on a flag at the right of the name, for the card that stands out
	setProgress: (number?) -> (), -- a line at the foot of the den
	setWall: (Color3?) -> (), -- a bright wall round the den, for the same and for great finds
	cheer: (string) -> (), -- jumps and spins, with a word flying up
}
export type Look = {
	picture: GuiObject, -- sized and placed by the card
	color: Color3,
	word: string?, -- top left in the den
	name: string,
	line: string?,
	lines: number?, -- pixels kept for that line, see Cards.lines
	width: number,
	height: number,
	order: number?,
	small: boolean?, -- one of many: a smaller name and a lower floor
	size: number?, -- of the picture, as a share of what there is room for
}

-- The rarities of Config, as they look on a wall of earth. Letters on them are bright, or dark on the pale ones, and
-- both can be read: see Cards.on. Rebirth is no rarity but a page of the Index.
local TINT = {
	Common = Color3.fromRGB(103, 111, 121),
	Uncommon = Color3.fromRGB(74, 121, 60),
	Rare = Color3.fromRGB(55, 109, 168),
	Epic = Color3.fromRGB(127, 79, 168),
	Legendary = Color3.fromRGB(205, 128, 36),
	Mythic = Color3.fromRGB(182, 52, 74),
	Secret = Color3.fromRGB(80, 86, 150),
	Divine = Color3.fromRGB(212, 194, 134),
	Titan = Color3.fromRGB(29, 119, 106),
	Rebirth = Color3.fromRGB(178, 76, 36),
} :: { [string]: Color3 }
-- For what has no rarity: packs and passes, one after the other.
local ROW = { "Uncommon", "Mythic", "Rare", "Legendary", "Epic", "Titan" }
local GAP = 14
local WALL = 4 -- the den's wall, outside of it

local Cards = { gap = GAP, LINE = 40 }

function Cards.tint(rarity: string): Color3
	return TINT[rarity] or Rarity.color[rarity]
end
-- Words straight on a flat colour: whichever of the two stands out more.
function Cards.on(color: Color3): Color3
	return if Ui.contrast(Theme.ink, color) > Ui.contrast(Theme.text, color) then Theme.ink else Theme.text
end
-- Words in a den, where the light falls: on a little plate in the dark of the den's own colour. None without words.
function Cards.tag(text: string, size: number, color: Color3, props: Ui.Props): (TextLabel, (string) -> ())
	local label = Ui.label(text, size, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 4),
		BackgroundTransparency = 0,
		BackgroundColor3 = color:Lerp(Theme.ink, 0.68),
		TextColor3 = Theme.text,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Ui.pad(0, 6).Parent = label
	local function say(value: string)
		label.Text = value
		label.Visible = value ~= ""
	end
	say(text)
	return Ui.apply(label, props), say
end
-- For places without a den, on something dark: the rarity as a word in its colour, and as a solid band beside a picture.
function Cards.word(rarity: string, size: number, props: Ui.Props?): TextLabel
	return Ui.apply(
		Ui.fit(rarity, size, { Name = "Rarity", TextColor3 = Ui.shade(Cards.tint(rarity), 0.35) }),
		props
	)
end
function Cards.band(rarity: string, props: Ui.Props?): Frame
	return Ui.apply(
		Ui.frame({ Name = "Band", Size = UDim2.new(0, 8, 1, 0), BackgroundColor3 = Cards.tint(rarity) }),
		props
	)
end
function Cards.color(n: number): Color3
	return TINT[ROW[(n - 1) % #ROW + 1]]
end
function Cards.colonyColor(): Color3
	return Palette.colony[State.me.identity.color] or Palette.colony[1]
end

function Cards.height(): number
	return View.touch + (if View.compact then 272 else 226)
end
-- How wide each of `columns` cards is in a list this wide.
function Cards.width(room: number, columns: number): number
	return math.floor((room - 16 - GAP * (columns - 1)) / columns)
end
-- Grid cell that fills `width` with cards about 240 wide.
function Cards.layout(width: number): (Instance, number)
	local cell = Cards.width(width, math.max(2, math.floor((width + GAP) / 224)))
	return Ui.grid(UDim2.fromOffset(cell, Cards.height()), GAP), cell
end

local function lineSize(): number
	return if View.compact then 24 else 18
end
-- Pixels that the longest of these lines needs on a card this wide.
function Cards.lines(texts: { string }, width: number): number
	local size = if View.compact then 21 else 17 -- a sentence may be a little smaller than a few words
	local most = lineSize() + 3
	for _, text in texts do
		local lines = TextFit.lines(text, size, (width - 4) * TextFit.WIDE)
		most = math.max(most, math.ceil(lines * size / TextFit.TALL) + 2)
	end
	return math.min(most, if View.compact then 92 else 75)
end

-- A currency on a button: its mark in the inks that suit the button's colour. Returns what sets that.
function Cards.coin(currency: string, size: number, props: Ui.Props?): (Frame, (boolean) -> ())
	local dark = Marks.at(currency, size, nil, { Theme.ink, Theme.clay, Theme.clay })
	local light = Marks.at(currency, size)
	local root = Ui.apply(
		Ui.frame({ Name = "Coin", Size = UDim2.fromOffset(size, size) }, { dark :: any, light }),
		props
	)
	local function set(bright: boolean) -- is the button a bright one?
		dark.Visible, light.Visible = bright, not bright
	end
	set(true)
	return root, set
end

-- Where the title of a window ends, from the left edge of its body. `rail`: has it tabs?
function Cards.beside(ctx: Window.Context, rail: boolean, title: string): number
	local wide = ctx.width + (if rail then 208 else 36)
	if View.upright then -- its own buttons are over the title there
		return Letters.width(title, 42) + 18
	end
	local corner = 28
	if View.compact and View.jump > 0 then -- Roblox's own buttons push it aside, see Window
		corner =
			math.max(corner, (116 / View.scale - (View.width - wide * View.windowZoom) / 2) / View.windowZoom)
	end
	return corner + Letters.width(title, 42) + 18 - (if rail then 196 else 24)
end

export type Strip = {
	root: Frame,
	label: TextLabel,
	color: (Color3) -> (),
	picture: (string, () -> GuiObject) -> (), -- changes only with the key
	fill: (number?, Color3?) -> (), -- a line along its foot, 0 to 1
}
-- One line that says something: a slab in a colour of its own, its picture in a dark hole at the left, words beside it.
function Cards.strip(icon: string?, color: Color3, height: number, props: Ui.Props, size: number?): Strip
	local hole = Ui.frame({
		Name = "Hole",
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.fromOffset(height + 4, height - 6),
		BackgroundColor3 = Ui.shade(color, -0.45),
	})
	local slab = Ui.slab(color, 5)
	local label = Ui.fit("", size or 21, {
		Position = UDim2.fromOffset(height + 14, 2),
		Size = UDim2.new(1, -height - 20, 1, -6),
		TextColor3 = Theme.light,
	})
	local line = Ui.frame({
		Name = "Fill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, height + 12, 1, -2),
		Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = Theme.amber,
		Visible = false,
	})
	local root = Ui.frame({ Name = "Strip", Size = UDim2.new(1, 0, 0, height) }, {
		slab :: any,
		hole,
		label,
		line,
	})
	local shown = ""
	local strip: Strip = {
		root = root,
		label = label,
		color = function(value)
			slab.BackgroundColor3 = value
			hole.BackgroundColor3 = Ui.shade(value, -0.45)
		end,
		picture = function(key, make)
			if key ~= shown then
				shown = key
				Ui.clear(hole)
				Ui.apply(make(), {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(height, height),
					ZIndex = 3,
					Parent = hole,
				})
			end
		end,
		fill = function(share, ink)
			line.Visible = share ~= nil
			local s = math.clamp(share or 0, 0, 1)
			line.Size = UDim2.new(s, -(height + 18) * s, 0, 4)
			line.BackgroundColor3 = ink or Theme.amber
		end,
	}
	if icon then
		strip.picture(icon, function()
			return Icons.view(icon, nil, 0.04)
		end)
	end
	Ui.apply(root, props)
	return strip
end

-- One line in the sky, between the title and the money. Upright there is no sky to spare: it is the first line of the
-- body, `Cards.LINE` high, and the caller keeps that free.
function Cards.sky(ctx: Window.Context, rail: boolean, title: string, icon: string, color: Color3): Strip
	if View.upright then
		return Cards.strip(icon, color, Cards.LINE, {
			Name = "Sky",
			Size = UDim2.new(1, -2, 0, Cards.LINE),
			Parent = ctx.body,
		}, 22)
	end
	local left = Cards.beside(ctx, rail, title)
	local right = ctx.width + 12 - 378
	return Cards.strip(icon, color, 40, {
		Name = "Sky",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(right, -81),
		Size = UDim2.fromOffset(math.min(236, right - left), 40),
		Parent = ctx.body,
	})
end
-- A clock there. `read` gives its words and how far it is, 0 to 1.
function Cards.clock(ctx: Window.Context, rail: boolean, title: string, read: () -> (string, number)): Strip
	local strip = Cards.sky(ctx, rail, title, "clock", Theme.tones.dew.lip)
	ctx.tick(function()
		local text, share = read()
		strip.label.Text = text
		strip.fill(share)
	end)
	return strip
end

-- A second line on a buy button for what cannot be paid yet: how much is missing. Nil takes it away.
function Cards.short(button: Ui.Button): (number?) -> ()
	local row = button.label.Parent :: Frame
	local line = Ui.fit("", 17, {
		Name = "Short",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.new(1, -8, 0, if View.compact then 25 else 18),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 5,
		Parent = button.face,
	})
	return function(missing: number?)
		line.Visible = missing ~= nil
		line.Text = if missing then `Need {Format.short(math.ceil(missing))} more` else ""
		row.Size = UDim2.new(1, 0, 1, if missing then -line.Size.Y.Offset + 3 else 0)
	end
end

-- "What?" on the building whose sentence is not enough: the whole story, before anyone pays for it.
function Cards.explain(def: Types.BuildingDef, props: Ui.Props)
	if def.tag == "mutate" then
		local button = Ui.button("What?", "dew", {
			Name = "Mutations",
			Size = UDim2.fromOffset(
				if View.compact then 110 else 78,
				if View.compact then View.touch else 38
			),
			TextSize = 22,
		}, function()
			Bridge.mutations:Fire()
		end)
		Ui.apply(button.root, props)
	end
end

function Cards.new(o: Look): Card
	local compact = View.compact
	local LOW = if o.small then 16 elseif compact then 38 else 28 -- the floor
	local NAME = if o.small then 29 elseif compact then 40 else 29
	local CORNER = if o.small then 17 elseif compact then 21 else 17
	local lines = if o.line then o.lines or lineSize() + 3 else 0
	local deep = o.height - WALL * 2 - 6 - NAME - lines - 7 - View.touch
	local den = Art.den(o.color, o.width - WALL * 2, deep, LOW, {
		Position = UDim2.fromOffset(WALL, WALL),
		Size = UDim2.new(1, -WALL * 2, 0, deep),
	})
	local space = math.min(deep - LOW + 8, o.width - WALL * 2) * (o.size or 1)
	local grow = Instance.new("UIScale")
	Ui.apply(o.picture, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, WALL + deep - LOW + 9),
		Size = UDim2.fromOffset(space, space),
		ZIndex = 3,
	}, { grow })
	local dim = Ui.frame({
		Name = "Dim",
		Position = UDim2.fromOffset(WALL, WALL),
		Size = UDim2.new(1, -WALL * 2, 0, deep),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.45,
		Visible = false,
		ZIndex = 4,
	})
	local corner, setCorner = Cards.tag("", CORNER, o.color, {
		Name = "Corner",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -WALL - 5, 0, WALL + 5),
		ZIndex = 5,
	})
	local floorText = Ui.label("", CORNER, {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextTruncate = Enum.TextTruncate.None,
	})
	local floor = Ui.frame({
		Name = "Ground",
		Position = UDim2.fromOffset(WALL + 6, WALL + deep - CORNER - 7),
		Size = UDim2.new(1, -WALL * 2 - 12, 0, CORNER + 4),
		ZIndex = 5,
	}, { Ui.list("x", 5, { HorizontalAlignment = Enum.HorizontalAlignment.Center }), floorText })
	local top = WALL * 2 + deep + 6
	local name = Ui.fit(o.name, if compact and not o.small then 37 else 26, {
		Name = "Title",
		Position = UDim2.fromOffset(2, top),
		Size = UDim2.new(1, -4, 0, NAME),
		TextColor3 = Theme.light,
		ZIndex = 3,
	})
	local FLAG = if compact then 23 else 18
	local flagText = Ui.fit("", FLAG, {
		Position = UDim2.fromOffset(6, 2),
		Size = UDim2.new(1, -12, 1, -4),
		TextColor3 = Theme.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local aside = Ui.frame({
		Name = "Aside",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0, top + NAME / 2),
		Visible = false,
		ZIndex = 3,
	}, { Ui.slab(Theme.amber, 4) :: any, flagText })
	local line = Ui.fit(o.line or "", lineSize(), {
		Name = "Line",
		Position = UDim2.fromOffset(2, top + NAME),
		Size = UDim2.new(1, -4, 0, lines),
		TextColor3 = Theme.tones.honey.light,
		TextYAlignment = Enum.TextYAlignment.Top,
		Visible = o.line ~= nil,
		ZIndex = 3,
	})
	local footer = Ui.frame({
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, View.touch),
		ZIndex = 4,
	}, { Ui.list("x", 6) })
	local root = Ui.frame({
		Name = "Card",
		LayoutOrder = o.order or 0,
		Size = UDim2.fromOffset(o.width, o.height),
	}, { den :: any, o.picture, dim, corner, floor, name, aside, line, footer })
	if o.word then
		Cards.tag(o.word, CORNER, o.color, {
			Name = "Word",
			Position = UDim2.fromOffset(WALL + 5, WALL + 5),
			ZIndex = 5,
			Parent = root,
		})
	end

	-- Pointing at a card brings the thing forward and turns it with the pointer.
	local size = Motion.spring(root, 1, 2.6, 0.4, function(value)
		grow.Scale = value
	end)
	local turn = Motion.spring(root, 0, 1.6, 0.4, function(value)
		local turner = Motion.turners[o.picture]
		if turner then
			turner(value)
		end
	end)
	root.MouseEnter:Connect(function()
		size.to(1.08)
		turn.kick(300)
	end)
	root.MouseMoved:Connect(function(x: number)
		turn.to(((x - root.AbsolutePosition.X) / math.max(1, root.AbsoluteSize.X) - 0.5) * 110)
	end)
	root.MouseLeave:Connect(function()
		size.to(1)
		turn.to(0)
	end)

	local wall = den:FindFirstChildWhichIsA("UIStroke") :: any
	local plain = wall.Color
	local meter = Ui.frame({
		Name = "Meter",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.amber,
		Visible = false,
		ZIndex = 3,
		Parent = den,
	})
	local usual: { string? } = {}
	local shown = ""
	local state: string? = nil
	local function ground()
		local text, icon = state or usual[1], if state then nil else usual[2]
		local key = `{text}|{icon}`
		if key == shown then
			return
		end
		shown = key
		floorText.Text = text or ""
		local old = floor:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		if icon then
			Art.sign(icon, CORNER + 5, { Name = "Icon", LayoutOrder = 1, Parent = floor })
		end
	end
	return {
		root = root,
		den = den,
		title = name,
		footer = footer,
		setCorner = function(text: string?)
			setCorner(text or "")
		end,
		setLine = function(text: string)
			line.Text = text
		end,
		setFloor = function(text: string?, icon: string?)
			usual = { text, icon }
			ground()
		end,
		setState = function(text: string?)
			state = text
			dim.Visible = text ~= nil
			ground()
		end,
		setAside = function(text: string?)
			local wide = if text then math.ceil(TextFit.width(text, FLAG) / TextFit.WIDE) + 18 else 0
			aside.Visible, flagText.Text = text ~= nil, text or ""
			aside.Size = UDim2.fromOffset(wide, FLAG + 9)
			name.Size = UDim2.new(1, -4 - (if text then wide + 6 else 0), 0, NAME)
		end,
		setProgress = function(share: number?)
			meter.Visible = share ~= nil
			meter.Size = UDim2.new(math.clamp(share or 0, 0, 1), 0, 0, 5)
		end,
		setWall = function(color: Color3?)
			wall.Color, wall.Thickness = color or plain, if color then WALL + 1 else WALL
		end,
		cheer = function(text: string)
			size.kick(7)
			turn.kick(1500)
			Motion.burst(den, Theme.spark)
			Motion.float(root, function()
				return Ui.label(text, 46, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, deep * 0.55),
					Size = UDim2.fromOffset(160, 50),
					TextColor3 = Theme.light,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 8,
				}, 4)
			end)
		end,
	}
end

-- The one line about a building: who has to work there, what it brings this player, who hatches there, or what it does.
-- `brief` never says more than a few words.
function Cards.line(def: Types.BuildingDef, brief: boolean?): string
	if def.jobs and def.material then
		return `Needs {def.jobs} worker{if def.jobs == 1 then "" else "s"}`
	elseif def.workers then
		return if brief then `+{def.workers} workers` else Facts.chamber(State.me, def)
	elseif def.unit then
		return if def.amber and not brief then Facts.power(def) or def.desc else Facts.headline(def).text
	end
	return if brief then Kinds.of(def).does else def.desc
end

-- What stands on the floor of a building's den: the number that counts for its kind, with its picture.
function Cards.floor(def: Types.BuildingDef, brief: boolean?): (string?, string?)
	if def.material then
		return `{Format.short(Facts.earns(def))} Sugar/min`, "m:" .. def.material
	elseif def.unit then
		if def.amber then
			return Facts.headline(def).text, "soldier"
		end
		return `{Format.short(Units.byId[def.unit].hp)} health`, "heart"
	elseif def.tag == "storage" or def.aura then
		local fact = Facts.headline(def)
		return fact.text, fact.icon
	elseif not brief and def.buildTime > 0 then
		return `{Format.time(def.buildTime)} to dig`, "shovel"
	end
	return nil, nil
end
-- What else a buyer wants to know, beside the line and the floor.
function Cards.more(def: Types.BuildingDef): { Facts.Fact }
	local shown, out, room = { [(Cards.floor(def)) or ""] = true }, {}, nil :: Facts.Fact?
	for i, fact in Facts.building(def) do
		if
			not shown[fact.text]
			and fact.icon ~= "sugar"
			and fact.icon ~= "worker"
			and (i > 1 or def.material ~= nil)
		then
			if def.material and fact.icon == "stash" then
				room = fact
			else
				table.insert(out, fact)
			end
		end
	end
	if room then -- last: a narrow screen can do without it
		table.insert(out, room)
	end
	return out
end

export type Options = {
	height: number?,
	lines: number?, -- see Cards.lines
	brief: boolean?,
	kind: boolean?, -- false where the tab says what sort of building all of them are
}
function Cards.building(def: Types.BuildingDef, order: number, width: number, options: Options?): Card
	local o: Options = options or {}
	local card = Cards.new({
		picture = Model3D.building(def.id, Cards.colonyColor(), nil, {
			zoom = 1.16,
			outline = if Motion.plain or View.compact then nil else 0.035,
		}),
		color = Cards.tint(def.rarity),
		word = def.rarity,
		name = def.name,
		line = Cards.line(def, o.brief),
		lines = o.lines,
		width = width,
		height = o.height or Cards.height(),
		order = order,
	})
	card.setFloor(Cards.floor(def, o.brief))
	if o.kind ~= false then
		Kinds.tag(def, width - WALL * 2 - 10, {
			Position = UDim2.fromOffset(WALL + 5, WALL + (if View.compact then 34 else 30)),
			ZIndex = 5,
			Parent = card.root,
		})
	end
	Cards.explain(def, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 0, card.den.Size.Y.Offset - (if View.compact then 36 else 26)),
		ZIndex = 7,
		Parent = card.root,
	})
	return card
end
-- How lucky the player is right now, in the shop (the wishing well included; a tap says how much is whose) or with queens.
-- `brief`: only the clover and the number.
function Cards.luck(
	ctx: Window.Context,
	kind: "shop" | "queen",
	height: number,
	props: Ui.Props,
	brief: boolean?
): GuiObject
	local function parts(): (number, number)
		local own = if kind == "shop" then State.me.derived.shopLuck else State.me.derived.queenLuck
		return own - 1, if kind == "shop" then Well.luck(State.world.well.coins) else 0
	end
	local function percent(x: number): string
		return `+{math.floor(x * 100 + 0.5)}%`
	end
	local root: GuiObject, body: GuiObject
	if kind == "shop" then
		local button, inside = Ui.pressable(props, function()
			local own, well = parts()
			Bridge.toast:Fire(
				"info",
				`You {percent(own)}, Wishing Well {percent(well)}. More luck brings rarer buildings. Prestige for more!`
			)
		end)
		root, body = button, inside
	else -- the chances stand beside it
		local plain = Ui.frame(props)
		root, body = plain, plain
	end
	root.Name = "Luck"
	local strip = Cards.strip(nil, Theme.tones.leaf.lip, height, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Parent = body,
	}, 22)
	strip.picture("luck", function()
		return Marks.at(
			"luck",
			height - 8,
			nil,
			{ Theme.tones.leaf.light, Theme.light, Theme.tones.leaf.face }
		)
	end)
	ctx.tick(function()
		local own, well = parts()
		local all = (1 + own) * (1 + well) - 1
		strip.label.Text = if brief
			then percent(all)
			elseif kind == "shop" then `Shop luck {percent(all)}`
			else `Queen luck {percent(all)}`
	end)
	return root
end

return Cards
