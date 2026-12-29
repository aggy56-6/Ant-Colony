--!strict
-- What a pack or a daily reward holds, as pictures: tiles for a card, and the window that hands it all over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Eggs = require(Shared.Config.Eggs)
local Rarity = require(Shared.Config.Rarity)
local Shop = require(Shared.Config.Shop)
local Units = require(Shared.Config.Units)
local Economy = require(Shared.Logic.Economy)
local Ants = require(Shared.Models.Ants)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local EggView = require(script.Parent.EggView)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Cell = {
	picture: () -> GuiObject,
	text: string,
	color: Color3,
	def: Types.BuildingDef?,
	count: number?,
}
-- Amounts as they are paid out.
export type Haul = {
	sugar: number?,
	amber: number?,
	buildings: { [string]: number }?,
	boosts: { [string]: number }?,
	eggs: { [string]: number }?,
}

local BOOST_TONE = { sugar = "leaf", speed = "honey", dig = "dew" } :: { [string]: string }
local GAP = 12
local TEASER = 108
local Loot = {}

local function icon(name: string, text: string, tone: string): Cell
	return {
		picture = function()
			return Icons.view(name, nil, 0.06)
		end,
		text = text,
		color = Theme.tones[tone].face,
	}
end

function Loot.building(def: Types.BuildingDef, count: number?): Cell
	return {
		picture = function()
			return Model3D.building(def.id, Cards.colonyColor(), nil, { zoom = 1.12, outline = 0.045 })
		end,
		text = def.name,
		color = Cards.tint(def.rarity),
		def = def,
		count = count or 1,
	}
end

-- The rarest building first, since it is what somebody wants the whole thing for, then the small change.
function Loot.cells(haul: Haul): { Cell }
	local found: { Cell } = {}
	for _, def in Buildings.list do
		local count = if haul.buildings then haul.buildings[def.id] else nil
		if count then
			local rank, at = table.find(Rarity.order, def.rarity) :: number, 1
			while found[at] and (table.find(Rarity.order, (found[at].def :: any).rarity) :: number) >= rank do
				at += 1
			end
			table.insert(found, at, Loot.building(def, count))
		end
	end
	for _, kind in Eggs.order do
		if haul.eggs and haul.eggs[kind] then
			table.insert(found, {
				picture = function()
					return EggView.picture(kind)
				end,
				text = Eggs.byId[kind].name,
				color = Theme.tones.dew.face,
			})
		end
	end
	if haul.sugar and haul.sugar > 0 then
		table.insert(found, icon("sugar", "+" .. Format.short(haul.sugar), "leaf"))
	end
	if haul.amber and haul.amber > 0 then
		table.insert(found, icon("amber", `+{haul.amber} Amber`, "honey"))
	end
	for _, boost in Shop.boosts do
		local seconds = if haul.boosts then haul.boosts[boost.key] else nil
		if seconds then
			table.insert(
				found,
				icon(
					boost.icon,
					if seconds < 3600
						then `{boost.name} {seconds // 60} min`
						else `{boost.name} {seconds // 3600}h`,
					BOOST_TONE[boost.key] or "plum"
				)
			)
		end
	end
	return found
end

function Loot.ofPack(product: Shop.Product): Haul
	local g = product.grant
	return {
		sugar = if g.sugar then Economy.paidSugar(State.me, g, Clock.now()) else nil,
		amber = g.amber,
		buildings = g.buildings,
		boosts = g.boosts,
	}
end
function Loot.ofDay(index: number): Haul
	local day = Daily.days[index]
	local instead = Daily.instead(day, State.me)
	return {
		sugar = Daily.sugar(day, State.me, State.world.market.prices),
		amber = instead or day.amber,
		buildings = if day.building and not instead then { [day.building] = 1 } else nil,
	}
end
-- A day of the calendar in a word or two.
function Loot.dayName(index: number): string
	local haul = Loot.ofDay(index)
	local text = Loot.cells(haul)[1].text
	return if not haul.buildings and (haul.sugar or 0) > 0 then text .. " Sugar" else text
end

-- The same as part of a sentence.
function Loot.theDay(index: number): string
	local name = Loot.dayName(index)
	return if name:sub(1, 1) == "+" then name else "the " .. name
end

-- The building with whoever hatches there standing in front of it, into a square of `size` around `middle`. With
-- `amber` that is what lies in front: the set is complete and the day pays Amber.
function Loot.portrait(
	def: Types.BuildingDef,
	parent: Instance,
	middle: UDim2,
	size: number,
	z: number,
	amber: boolean?
): Frame
	local stage = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = middle,
		Size = UDim2.fromOffset(size, size),
		ZIndex = z,
		Parent = parent,
	}, {
		Model3D.building(def.id, Cards.colonyColor(), nil, { zoom = 1.2, outline = 0.05 }) :: any,
	})
	if amber then
		Icons.view("amber", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.7, 0.71),
			Size = UDim2.fromScale(0.56, 0.56),
			ZIndex = 2,
			Parent = stage,
		}, 0.06)
	elseif def.unit then
		local unit, color = Units.byId[def.unit], Cards.colonyColor()
		Model3D.lazy(`unit:{unit.id}:{color:ToHex()}`, function()
			return Ants.build(Ants.keyFor(unit), color, 1, 3).model
		end, { zoom = 1.15, outline = 0.06, yaw = 32, pitch = 14 }, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.72, 0.71),
			Size = UDim2.fromScale(0.62, 0.62),
			ZIndex = 2,
			Parent = stage,
		})
	end
	return stage
end

-- One label. Buildings wear their rarity and say how many there are. `spin` turns its rays: for what was just won.
function Loot.tile(
	cell: Cell,
	width: number,
	height: number,
	props: Ui.Props?,
	spin: (number | false)?
): Frame
	local def = cell.def
	local tile = Art.stub(
		cell.picture(),
		cell.text,
		if def then def.rarity else cell.color,
		width,
		height,
		props,
		spin
	)
	if def then
		local floor = tile:FindFirstChild("Floor", true) :: Frame
		local size = math.max(17, View.least)
		local kind = Kinds.of(def).name
		local both = (TextFit.width(def.rarity, size) + TextFit.width(kind, size)) / TextFit.WIDE + 10
		floor.Size = UDim2.new(1, 0, 0, size + 6)
		Ui.fit(def.rarity, size, {
			Name = "Rarity",
			Position = UDim2.fromOffset(11, 6 + (floor.Parent :: Frame).Size.Y.Offset - size - 3),
			Size = UDim2.fromOffset(width - 22, size + 4),
			TextColor3 = Theme.label,
			ZIndex = 5,
			Parent = tile,
		})
		if both <= width - 22 then -- the kind across from it, on tiles wide enough for two words
			Ui.fit(kind, size, {
				Name = "Kind",
				Position = UDim2.fromOffset(11, 6 + (floor.Parent :: Frame).Size.Y.Offset - size - 3),
				Size = UDim2.fromOffset(width - 22, size + 4),
				TextColor3 = Theme.label,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 5,
				Parent = tile,
			})
		end
		local picture = (tile:FindFirstChild("Picture") :: any) :: GuiObject
		picture.Position -= UDim2.fromOffset(0, size - 4)
		picture.Size -= UDim2.fromOffset(size - 4, size - 4)
		if (cell.count or 1) > 1 then
			Ui.fit(`x{cell.count}`, 25, {
				Name = "Count",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -7, 0, 7),
				Size = UDim2.fromOffset(38, 30),
				BackgroundColor3 = Theme.label,
				BackgroundTransparency = 0,
				TextColor3 = Art.inks(def.rarity),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 6,
				Parent = tile,
			})
		end
	end
	return tile
end

-- What waits tomorrow, large enough to be missed.
local function teaser(body: Frame, index: number, y: number)
	local cells = Loot.cells(Loot.ofDay(index))
	local day = Daily.days[index]
	local star, instead = day.star, Daily.instead(day, State.me)
	local heading, words = "Come back tomorrow for:", star
	if star then
		local have, most = Daily.set(day, State.me)
		if instead then
			words = `{Buildings.get(day.building :: string).name}: you have all {most}!`
		else
			heading = `Come back tomorrow for THIS, number {have + 1} of {most}:`
		end
	end
	local after = 0 -- days from then to the next special one
	repeat
		after += 1
		local coming = (index - 1 + after) % #Daily.days + 1
	until Daily.days[coming].star
	local special = Loot.theDay((index - 1 + after) % #Daily.days + 1)
	local def = if day.building then Buildings.get(day.building) else nil
	local inks: Art.Inks = if def then def.rarity elseif day.amber then "Legendary" else "Common"
	local label = Art.label(inks, {
		Name = "Tomorrow",
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, TEASER),
		Parent = body,
	}, true)
	local card = label.root
	Art.print(inks, 122, TEASER - 14, 24, { Position = UDim2.fromOffset(7, 7), ZIndex = 2, Parent = card })
	local function line(text: string, size: number, at: number, h: number, color: Color3)
		Ui.fit(text, size, {
			Position = UDim2.fromOffset(144, at),
			Size = UDim2.new(1, if def and at > 70 then -276 else -158, 0, h),
			TextColor3 = color,
			ZIndex = 3,
			Parent = card,
		})
	end
	line(heading, 21, 10, 25, Theme.labelRed)
	line(Loot.dayName(index), 34, 35, 38, label.ink)
	if def then
		Ui.fit(def.rarity, 22, {
			Name = "Rarity",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -7, 1, -7),
			Size = UDim2.fromOffset(112, 30),
			BackgroundColor3 = label.ink,
			BackgroundTransparency = 0,
			TextColor3 = Theme.label,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		})
	end
	line(
		words or `And {if after == 1 then "the day after" else `{after} days later`}: {special}!`,
		20,
		74,
		24,
		Theme.ink
	)
	local middle = UDim2.new(0, 68, 0.5, -4)
	if def then
		Loot.portrait(def, card, middle, 96, 4, instead ~= nil)
	else
		Ui.apply(cells[1].picture(), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = UDim2.fromOffset(86, 86),
			ZIndex = 4,
			Parent = card,
		})
	end
end

export type Shown = {
	title: string,
	icon: string,
	intro: string,
	haul: Haul,
	tomorrow: number?, -- day of the calendar to look forward to
}
-- Everything the player just got, over all windows.
function Loot.show(layer: Instance, what: Shown): () -> ()
	local cells = Loot.cells(what.haul)
	local wide, tall = 152, 128
	local most = if View.upright then 3 else 4
	local perRow = if #cells > most then most else math.max(1, #cells)
	if #cells <= 2 then -- one thing alone deserves the room
		wide, tall = 230, 164
	end
	local rows = math.ceil(#cells / perRow)
	local gridAt = 42
	local gridTall = rows * (tall + GAP)
	local tomorrow = what.tomorrow
	local trove = Trove.new()
	local best = cells[1]
	local inks: Art.Inks = if best.def then best.def.rarity else "Legendary"
	local body, footer, close, ink = Popups.dialog(
		layer,
		what.title,
		what.icon,
		gridAt + gridTall + (if tomorrow then TEASER + 14 else 0),
		nil,
		{ width = if View.upright then 600 else 720, print = inks, at = Vector2.new(0.5, 0.3), spin = 0.012 }
	)
	Ui.fit(what.intro, 23, {
		TextColor3 = ink,
		Size = UDim2.new(1, 0, 0, 27),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	local grid = Ui.frame({
		Position = UDim2.fromOffset(0, gridAt),
		Size = UDim2.new(1, 0, 0, gridTall),
		Parent = body,
	})
	Ui.apply(Ui.grid(UDim2.fromOffset(wide, tall), GAP) :: any, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		FillDirectionMaxCells = perRow,
		Parent = grid,
	})
	local kinds = 0
	for i, cell in cells do
		kinds += if cell.def then 1 else 0
		Loot.tile(
			cell,
			wide,
			tall,
			{ LayoutOrder = i, ZIndex = 2, Parent = grid },
			if i == 1 then 0.03 else nil
		)
	end
	Motion.cascade(grid)
	if tomorrow then
		teaser(body, tomorrow, gridAt + gridTall + 8)
	end
	local function button(text: string, tone: string, order: number, run: () -> ()): Ui.Button
		return Ui.button(text, tone, {
			Name = if tone == "print" then "Glint" else "Button",
			LayoutOrder = order,
			Size = UDim2.fromOffset(230, View.touch),
			Parent = footer,
		}, run)
	end
	local first = cells[1].def
	if first then
		button("Later", "paper", 1, close)
	end
	Popups.selectOnGamepad(
		button(
			if not first then "Great!" elseif kinds == 1 then "Place it!" else "Open Stash",
			"print",
			2,
			function()
				close()
				if first and kinds == 1 then
					Bridge.open:Fire(nil)
					Bridge.place:Fire(first.id)
				elseif first then
					Bridge.open:Fire("inventory")
				end
			end
		)
	)
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			close()
		end
	end))
	trove:add(body.Destroying:Connect(function()
		trove:clean()
	end))
	Bridge.sound:Fire("reward")
	return close
end

return Loot
