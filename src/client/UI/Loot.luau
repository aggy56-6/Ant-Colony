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
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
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
				icon(boost.icon, `{boost.name} {seconds // 3600}h`, BOOST_TONE[boost.key] or "plum")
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

-- One lit tile. Buildings wear their rarity and say how many there are.
function Loot.tile(cell: Cell, width: number, height: number, props: Ui.Props?): Frame
	local tile = Art.tile(cell.picture(), cell.text, cell.color, width, height, props)
	if cell.def then
		Ui.pill(cell.def.rarity, 13, Ui.shade(cell.color, -0.45), {
			Position = UDim2.fromOffset(-5, -9),
			ZIndex = 6,
			Parent = tile,
		})
		Kinds.tag(
			cell.def,
			width * 0.95,
			{ Position = UDim2.fromOffset(-5, 17), ZIndex = 6, Parent = tile },
			true
		)
		if (cell.count or 1) > 1 then
			Ui.title(`x{cell.count}`, 27, "gold", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(44, 28),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 6,
				Parent = tile,
			}, 3.5)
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
	local card = Ui.card({
		Name = "Tomorrow",
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, TEASER),
		BackgroundColor3 = Theme.white,
		Parent = body,
	}, {
		Ui.gradient(Ui.shade(cells[1].color, -0.15), Ui.shade(cells[1].color, -0.6)) :: any,
		Ui.fit(heading, 21, {
			Position = UDim2.fromOffset(132, 10),
			Size = UDim2.new(1, -146, 0, 24),
			ZIndex = 3,
		}, 2.5),
		Ui.title(Loot.dayName(index), 38, if star then "rainbow" else "gold", {
			Position = UDim2.fromOffset(132, 34),
			Size = UDim2.new(1, -146, 0, 40),
			ZIndex = 3,
		}, 4),
		Ui.fit(
			words or `And {if after == 1 then "the day after" else `{after} days later`}: {special}!`,
			19,
			{
				Position = UDim2.fromOffset(132, 76),
				Size = UDim2.new(1, -146, 0, 22),
				ZIndex = 3,
			},
			2.2
		),
	})
	if star then
		Motion.twinkle(card, 4)
	end
	local middle = UDim2.new(0, 66, 0.5, -2)
	local def = if day.building then Buildings.get(day.building) else nil
	local picture: GuiObject
	if def then
		picture = Loot.portrait(def, card, middle, 124, 4, instead ~= nil)
	else
		picture = Ui.apply(cells[1].picture(), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = UDim2.fromOffset(124, 124),
			ZIndex = 4,
			Parent = card,
		})
	end
	Motion.bob(picture, 4)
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
	local perRow = if #cells > 4 then 4 else math.max(1, #cells)
	if #cells <= 2 then -- one thing alone deserves the room
		wide, tall = 220, 152
	end
	local rows = math.ceil(#cells / perRow)
	local gridAt = 42
	local gridTall = rows * (tall + GAP)
	local tomorrow = what.tomorrow
	local trove = Trove.new()
	local body, footer, close = Popups.dialog(
		layer,
		what.title,
		what.icon,
		gridAt + gridTall + (if tomorrow then TEASER + 14 else 0),
		nil,
		{ width = 720 }
	)
	Ui.fit(what.intro, 23, {
		Size = UDim2.new(1, 0, 0, 27),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	Motion.halo(
		Ui.frame({
			Position = UDim2.fromOffset(0, gridAt),
			Size = UDim2.new(1, 0, 0, gridTall),
			Parent = body,
		}),
		480,
		Color3.fromRGB(255, 236, 140)
	)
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
		Loot.tile(cell, wide, tall, { LayoutOrder = i, ZIndex = 2, Parent = grid })
	end
	Motion.cascade(grid)
	if tomorrow then
		teaser(body, tomorrow, gridAt + gridTall + 8)
	end
	local function button(text: string, tone: string, order: number, run: () -> ()): Ui.Button
		return Ui.button(text, tone, {
			Name = if tone == "leaf" then "Glint" else "Button",
			LayoutOrder = order,
			Size = UDim2.fromOffset(230, View.touch),
			Parent = footer,
		}, run)
	end
	local first = cells[1].def
	if first then
		button("Later", "bark", 1, close)
	end
	Popups.selectOnGamepad(
		button(
			if not first then "Great!" elseif kinds == 1 then "Place it!" else "Open Stash",
			"leaf",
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
