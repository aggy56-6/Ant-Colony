--!strict
-- The building card used by the shop, stash, night market and rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local State = require(Client.State)
local Palette = require(Shared.Config.Palette)
local Rarity = require(Shared.Config.Rarity)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Bridge = require(script.Parent.Parent.Bridge)
local Art = require(script.Parent.Art)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Card = {
	root: Frame,
	footer: Frame, -- holds the action buttons, View.touch high
	setBadge: (string?, Color3?) -> (), -- top right, e.g. stock
	setNote: (string?, string?, string?) -> (), -- over the foot of the picture: words, icon, tone
	setPitch: (string) -> (), -- the line that sells it, made for this player
	setStamp: (string?, string?, string?) -> (), -- why it cannot be had: words, tone, and a line underneath
	cheer: (string) -> (), -- jumps and spins, with a word flying up
}

local SHINY = { Rare = true, Epic = true, Legendary = true } :: { [string]: boolean }
local SPARKLES =
	{ Epic = 2, Legendary = 3, Mythic = 4, Secret = 4, Divine = 5, Titan = 5 } :: { [string]: number }
local RAINBOW = { Mythic = true, Secret = true, Divine = true, Titan = true } :: { [string]: boolean }
-- Rarity colours as cards wear them. Common is grey everywhere else, which looks switched off at this size.
-- Rebirth is no rarity but a page of the Index.
local TINT = {
	Common = Color3.fromRGB(150, 172, 222),
	Secret = Color3.fromRGB(92, 84, 128),
	Rebirth = Color3.fromRGB(255, 116, 48),
} :: { [string]: Color3 }
local GAP = 14
local PAD = 9
local ROW = 32 -- a line of facts and the gap under it

local Cards = { gap = GAP }

function Cards.tint(rarity: string): Color3
	return TINT[rarity] or Rarity.color[rarity]
end
function Cards.colonyColor(): Color3
	return Palette.colony[State.me.identity.color] or Palette.colony[1]
end

function Cards.height(): number
	return View.touch + 200
end
-- How wide each of `columns` cards is in a list this wide.
function Cards.width(room: number, columns: number): number
	return math.floor((room - 16 - GAP * (columns - 1)) / columns)
end
-- Grid cell that fills `width` with cards about 240 wide.
function Cards.layout(width: number): (Instance, number)
	local cell = Cards.width(width, math.max(2, math.floor((width + GAP) / 244)))
	return Ui.grid(UDim2.fromOffset(cell, Cards.height()), GAP), cell
end

-- A second line on a buy button for what cannot be paid yet: how much is missing. Nil takes it away.
function Cards.short(button: Ui.Button): (number?) -> ()
	local row = button.label.Parent :: Frame
	local line = Ui.fit("", 17, {
		Name = "Short",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.new(1, -8, 0, if View.compact then 25 else 18),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 5,
		Parent = button.face,
	}, 2)
	return function(missing: number?)
		line.Visible = missing ~= nil
		line.Text = if missing then `Need {Format.short(math.ceil(missing))} more` else ""
		row.Size = UDim2.new(1, 0, 1, if missing then -line.Size.Y.Offset + 3 else 0)
	end
end

-- "What?" on the building whose sentence is not enough: the whole story, before anyone pays for it.
function Cards.explain(def: Types.BuildingDef, props: Ui.Props)
	if def.tag == "mutate" then
		local button = Ui.button("What?", "plum", {
			Name = "Mutations",
			Size = UDim2.fromOffset(
				if View.compact then 110 else 84,
				if View.compact then View.touch else 40
			),
			TextSize = 23,
		}, function()
			Bridge.mutations:Fire()
		end)
		Ui.apply(button.root, props)
	end
end

-- `wide` puts the picture beside the words, for the finds that deserve more room.
function Cards.building(def: Types.BuildingDef, order: number, width: number, wide: boolean?): Card
	local color = Cards.tint(def.rarity)
	local best = RAINBOW[def.rarity] == true
	local height = Cards.height()
	local wellWidth = if wide then math.floor(width * 0.46) else width - PAD * 2
	local wellHeight = if wide then height - PAD * 2 else 116
	-- What a special building does says more than any number. Its sentence may need several lines: the picture makes room.
	local plain = not wide and def.kind == "special" and not def.material
	local sentence = if plain
		then def.desc
		elseif def.material or def.unit then ""
		else Facts.headline(def).text
	local chipRoom = if wide then width * 0.54 - 68 else width - PAD * 2 - 40
	local chipHeight = math.clamp(Ui.room(sentence, chipRoom, "body") + 7, 29, if wide then 64 else 90)
	-- Two facts share a row; both get a second line when the narrow one needs it.
	local rowHeight = chipHeight
	if
		not wide
		and not View.compact
		and not def.workers
		and not def.jobs
		and chipHeight == 29
		and width >= 260
	then
		local other = Facts.building(def)[2]
		local room = (width - PAD * 2 - 2) * 0.44 - 18
		rowHeight = if other then math.clamp(Ui.room(other.text, room, "body") + 7, 29, 50) else 29
	end
	wellHeight -= if wide then 0 else rowHeight - 29
	-- A forager says on a line of its own who has to work there: that is part of its price.
	if def.jobs and not wide then
		wellHeight -= ROW
	end
	local textX = if wide then PAD + wellWidth + 12 else PAD + 2
	local textY = if wide then PAD + 4 else PAD + wellHeight + 5
	local textWidth = width - textX - PAD

	local well = Ui.frame({
		Name = "Well",
		Position = UDim2.fromOffset(PAD, PAD),
		Size = UDim2.fromOffset(wellWidth, wellHeight),
		BackgroundColor3 = Theme.white,
	}, {
		Ui.corner(13),
		Ui.stroke(3, Ui.shade(color, -0.7)),
		Ui.gradient(Ui.shade(color, -0.12), Ui.shade(color, -0.6)),
	})
	if not Motion.plain then
		Scenery.rays(
			Ui.shade(color, 0.22),
			wellWidth / wellHeight,
			13,
			Vector2.new(0.5, 0.55),
			if best then 0.02 else nil,
			{ Parent = well }
		)
	end
	Art.stand(color, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if wide then -22 else -5),
		Size = UDim2.new(0, math.min(wellWidth - 24, if wide then 220 else 150), 0, if wide then 40 else 28),
		Parent = well,
	})
	local badge, badgeText = Ui.pill("", 21, Theme.soil, {
		AnchorPoint = Vector2.new(1, 0),
		Position = if wide then UDim2.fromOffset(PAD + wellWidth + 2, 3) else UDim2.new(1, -4, 0, 3),
		Visible = false,
		ZIndex = 6,
	})
	-- Larger than its window, so the roof pokes out over the frame.
	local grow = Instance.new("UIScale")
	local model = Model3D.building(def.id, Cards.colonyColor(), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(PAD + wellWidth / 2, PAD + wellHeight + (if wide then -14 else 4)),
		Size = UDim2.fromOffset(wellWidth, if wide then math.min(wellHeight, wellWidth) else wellHeight + 12),
		ZIndex = 3,
	}, {
		aspect = wellWidth / (if wide then math.min(wellHeight, wellWidth) else wellHeight + 12),
		zoom = 1.12,
		outline = if Motion.plain or (View.compact and not wide) then nil else 0.045,
	})
	grow.Parent = model

	local stamp, stampText = Art.stamp("berry", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0, PAD + wellHeight * (if wide then 0.76 else 0.7)),
		Size = UDim2.new(0, if wide then wellWidth + PAD + 2 else width, 0, 38),
		Visible = false,
		ZIndex = 5,
	})
	local under = Ui.fit("", 19, {
		Position = UDim2.new(0, 34, 1, 5),
		Size = UDim2.new(1, -40, 0, 22),
		ZIndex = 5,
		Parent = stamp,
	}, 2.5)
	local lock = Icons.at("lock", 28, { Position = UDim2.new(0, 4, 1, 1), ZIndex = 6, Parent = stamp })
	local dim = Ui.frame({
		Name = "Dim",
		Position = UDim2.fromOffset(PAD, PAD),
		Size = UDim2.fromOffset(wellWidth, wellHeight),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.6,
		Visible = false,
		ZIndex = 4,
	}, { Ui.corner(13) })

	local NOTE = math.max(26, View.least + 11)
	local noteText = Ui.label("", math.max(19, View.least), {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextTruncate = Enum.TextTruncate.None,
	}, 2.5)
	local note = Ui.frame({
		Name = "Note",
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromOffset(PAD + wellWidth + 4, PAD + wellHeight + 1),
		BackgroundColor3 = Theme.white,
		Size = UDim2.fromOffset(0, NOTE),
		Visible = false,
		ZIndex = 6,
	}, { Ui.round(), Ui.stroke(2.5), Ui.pad(0, 10, 0, 4), Ui.list("x", 3), noteText })

	local overlay = Ui.frame({ Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	Cards.explain(def, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromOffset(PAD + wellWidth - 4, PAD + wellHeight - 4),
		ZIndex = 7,
		Parent = overlay,
	})
	local footer = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, if wide then textX else PAD, 1, -PAD),
		Size = UDim2.new(1, -PAD - (if wide then textX else PAD), 0, View.touch),
		ZIndex = 4,
	}, { Ui.list("x", 6) })
	local facts = Facts.building(def)
	local power = if wide then Facts.power(def) else nil
	local roomy = power ~= nil and View.compact -- on a phone its sentence takes the place of one chip, or it would be tiny
	if roomy then
		table.remove(facts, 1)
	end
	if wide and facts[1].icon == "craft" and #facts > 1 then -- the description beside it already says so
		table.remove(facts, 1)
	end
	local first, second =
		facts[1],
		if (wide or width >= (if View.compact then 340 else 260))
				and not def.workers
				and not roomy
				and chipHeight == 29
			then facts[2]
			else nil
	if plain then
		first, second = { icon = first.icon, text = def.desc }, nil
	end
	local descHeight = if View.compact then 61 else 46 -- three lines or two
	local chips = Ui.frame({
		Position = UDim2.fromOffset(
			textX,
			if roomy then textY + 122 elseif wide then textY + 40 + descHeight + 4 else textY + 32
		),
		Size = UDim2.fromOffset(textWidth, if wide then 64 elseif def.jobs then 29 + ROW else rowHeight),
		ZIndex = 2,
	}, { Ui.list(if wide or def.jobs then "y" else "x", if def.jobs then ROW - 29 else 6) })
	local pitch: Frame
	if def.jobs then
		Art.chip("worker", `Needs {def.jobs} worker{if def.jobs == 1 then "" else "s"}`, {
			Name = "Jobs",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 29),
			Parent = chips,
		})
		local earns = Format.short(Facts.earns(def))
		if View.compact then -- two halves would be too small to read there; the goods are a picture at the end
			pitch = Art.chip("sugar", `{earns} Sugar/min`, { LayoutOrder = 2, Parent = chips })
			Icons.at(first.icon, 27, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 1),
				Parent = pitch,
			});
			(pitch:FindFirstChildOfClass("TextLabel") :: TextLabel).Size -= UDim2.fromOffset(28, 0)
		else
			local both = Ui.frame(
				{ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 29), Parent = chips },
				{ Ui.list("x", 5) }
			)
			local half = UDim2.new(0.5, -3, 1, 0)
			local rate = `{Format.short(def.rate or 0)}/10s`
			pitch = Art.chip(first.icon, rate, { LayoutOrder = 1, Size = half, Parent = both })
			Art.chip("sugar", `{earns}/min`, { LayoutOrder = 2, Size = half, Parent = both })
		end
	else
		pitch = Art.chip(if chipHeight > 29 then nil else first.icon, first.text, {
			LayoutOrder = 1,
			Size = UDim2.new(
				if second and not wide then 0.56 else 1,
				0,
				0,
				if wide then chipHeight else rowHeight
			),
			Parent = chips,
		})
		if second then
			Art.chip(if wide then second.icon else nil, second.text, {
				LayoutOrder = 2,
				Size = UDim2.new(
					if wide then 1 else 0.44,
					if wide then 0 else -6,
					0,
					if wide then 29 else rowHeight
				),
				Parent = chips,
			})
		end
	end

	local troop: Frame? = nil
	if roomy then -- no line is left for how many hatch there
		troop = Ui.frame({
			Name = "Squad",
			Position = UDim2.fromOffset(PAD + 5, PAD + wellHeight - 36),
			Size = UDim2.fromOffset(72, 31),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.25,
			ZIndex = 4,
			Parent = overlay,
		}, {
			Ui.round(),
			Icons.at("soldier", 29, { Position = UDim2.fromOffset(3, 1) }) :: any,
			Ui.fit(`x{def.squad or 1}`, 21, {
				Position = UDim2.fromOffset(34, 3),
				Size = UDim2.new(1, -40, 1, -6),
			}, 2),
		})
	end

	local pattern = Ui.frame(
		{ Name = "Print", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 0 },
		{}
	)
	local root = Ui.frame({ LayoutOrder = order, BackgroundColor3 = Theme.white }, {
		Ui.corner(18),
		Ui.gradient(Ui.shade(color, 0.3), Ui.shade(color, -0.45)),
		(if best then Ui.glow(4.5) else Ui.stroke(4)) :: any,
		pattern :: GuiObject,
		Art.rim(18, 3, 0.4),
		well,
		dim,
		overlay,
		model,
		Ui.pill(def.rarity, 16, Ui.shade(color, -0.45), { Position = UDim2.fromOffset(4, 4), ZIndex = 6 }) :: any,
		Kinds.tag(def, wellWidth * 0.62, { Position = UDim2.fromOffset(4, 34), ZIndex = 6 }),
		badge,
		Ui.fit(def.name, if wide then 33 else 27, {
			Position = UDim2.fromOffset(textX, textY),
			Size = UDim2.fromOffset(textWidth, if wide then 38 else 31),
			ZIndex = 3,
		}, 3),
		chips,
		footer,
		stamp,
		note,
	})
	if wide then
		Ui.fit(
			power or def.desc,
			if roomy then 23 else 20,
			{ -- what nobody else can do sells better than a joke
				FontFace = Theme.body,
				TextColor3 = Theme.white,
				TextWrapped = true,
				Position = UDim2.fromOffset(textX, textY + 40),
				Size = UDim2.fromOffset(textWidth, if roomy then 81 else descHeight),
				ZIndex = 3,
				Parent = root,
			},
			1.8
		)
	end
	if not Motion.plain then
		Motion.pattern(pattern, "•", 24, 0.88, width - 20, height - 24)
	end
	if best or SHINY[def.rarity] then
		Motion.drift(root, 18, 6, 0.2)
	end
	local sparkles = SPARKLES[def.rarity]
	if sparkles then
		Motion.twinkle(root, sparkles)
	end
	-- Pointing at a card brings its building forward and turns it with the pointer.
	local size = Motion.spring(root, 1, 2.6, 0.4, function(value)
		grow.Scale = value
	end)
	local turn = Motion.spring(root, 0, 1.6, 0.4, Motion.turners[model])
	root.MouseEnter:Connect(function()
		size.to(1.14)
		turn.kick(300)
	end)
	root.MouseMoved:Connect(function(x: number)
		turn.to(((x - root.AbsolutePosition.X) / math.max(1, root.AbsoluteSize.X) - 0.5) * 110)
	end)
	root.MouseLeave:Connect(function()
		size.to(1)
		turn.to(0)
	end)
	return {
		root = root,
		footer = footer,
		setBadge = function(text: string?, tint: Color3?)
			badge.Visible = text ~= nil
			badgeText.Text = text or ""
			badge.BackgroundColor3 = tint or Theme.soil
		end,
		setNote = function(text: string?, icon: string?, tone: string?)
			local key = `{text}|{icon}|{tone}`
			if note:GetAttribute("Key") == key then
				return
			end
			note:SetAttribute("Key", key)
			note.Visible = text ~= nil
			noteText.Text = text or ""
			note.BackgroundColor3 = Theme.tones[tone or "plum"].lip
			local old = note:FindFirstChild("Icon")
			if old then
				old:Destroy()
			end
			if icon then
				Icons.at(icon, NOTE - 2, { Name = "Icon", LayoutOrder = 1, Parent = note })
			end
		end,
		-- Swaps the line that sells it for what it would do for this player.
		setPitch = function(text: string)
			(pitch:FindFirstChildOfClass("TextLabel") :: TextLabel).Text = text
		end,
		setStamp = function(text: string?, toneName: string?, line: string?)
			stamp.Visible, dim.Visible = text ~= nil, text ~= nil
			lock.Visible, under.Visible = line ~= nil, line ~= nil
			if troop then
				troop.Visible = text == nil -- the stamp lies over it
			end
			-- the line under it must not lie over the name
			local middle = PAD + wellHeight * (if wide then 0.76 else 0.7)
			if line and def.jobs and not wide then
				middle = PAD + wellHeight - 46
			end
			stamp.Position = UDim2.new(0, 0, 0, middle)
			if text then
				local tone = Theme.tones[toneName or "stone"]
				stampText.Text, under.Text = text, line or ""
				(stamp:FindFirstChildOfClass("UIGradient") :: UIGradient).Color =
					ColorSequence.new(tone.face, tone.lip)
			end
		end,
		cheer = function(text: string)
			size.kick(7)
			turn.kick(1500)
			Motion.burst(well, Theme.spark, 13)
			Motion.float(root, function()
				return Ui.label(text, 46, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(PAD + wellWidth / 2, wellHeight * 0.6),
					Size = UDim2.fromOffset(160, 50),
					TextColor3 = Theme.good,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 8,
				}, 4.5)
			end)
		end,
	}
end
return Cards
