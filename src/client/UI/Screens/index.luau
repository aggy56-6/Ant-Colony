--!strict
-- The collection book: one page per rarity, black shapes until the building has been owned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client.State)
local Index = require(Shared.Config.Index)
local Types = require(Shared.Types)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Trove = require(Shared.Util.Trove)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 12
local PER_ROW = 5

local function build(ctx: Window.Context)
	local sideWidth = if View.compact then 300 else 330
	local listWidth = ctx.width - sideWidth - 16
	local seen = State.me.index
	local FOOT = 58

	local list = Ui.scroll({
		Size = UDim2.new(0, listWidth, 1, -FOOT - 10),
		Parent = ctx.body,
	}, { Ui.list("y", 14), Ui.pad(5, 4, 12, 5) })
	local side = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, sideWidth, 1, 0),
		Parent = ctx.body,
	})
	local total = Ui.bar(Theme.tones.leaf.face, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 4, 1, -4),
		Size = UDim2.fromOffset(listWidth - 8, FOOT - 8),
		Parent = ctx.body,
	}, 28)

	local shown = ctx.trove:add(Trove.new())
	local function details(def: Types.BuildingDef, page: Index.Page)
		shown:clean()
		Ui.clear(side)
		local known = State.me.index[def.id] == true
		local color = Cards.tint(def.rarity)
		local pageSize = 190
		local card = Ui.frame({
			Size = UDim2.new(1, -4, 1, -pageSize - GAP),
			BackgroundColor3 = Theme.white,
			Parent = side,
		}, { Ui.corner(20), Ui.stroke(4), Ui.gradient(Ui.shade(color, 0.35), Ui.shade(color, -0.45)) })
		Motion.drift(card, 20, 6)
		Art.dress(card, Ui.shade(color, 0.12), sideWidth, ctx.height - pageSize - GAP, {
			corner = 20,
			light = Vector2.new(0.5, 0.42),
			rim = 0.3,
		})
		Art.stand(color, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, if View.compact then 0.58 else 0.67),
			Size = UDim2.new(0.62, 0, 0, if View.compact then 24 else 38),
			ZIndex = 2,
			Parent = card,
		})
		Kinds.tag(def, sideWidth - 20, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 9),
			ZIndex = 4,
			Parent = card,
		})
		Ui.fit(Kinds.of(def).does, 19, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 14 + math.max(20, View.least + 5)),
			Size = UDim2.new(1, -20, 0, math.max(22, View.least + 3)),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		if known then
			Motion.twinkle(card, 3)
		end
		local art = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, if View.compact then 0.33 else 0.4),
			Size = UDim2.new(1, -24, if View.compact then 0.62 else 0.68, 0),
			ZIndex = 3,
			Parent = card,
		}, {
			Model3D.building(def.id, Cards.colonyColor(), nil, {
				zoom = 1.12,
				silhouette = not known,
				outline = if known then 0.045 else nil,
			}) :: any,
			Instance.new("UIAspectRatioConstraint") :: any,
		})
		Motion.bob(art, 5)
		local fact = if known
			then Facts.headline(def).text
			elseif def.prestige then `Prestige {def.prestige}`
			else def.rarity
		local tall = math.max(26, Ui.room(fact, sideWidth - 24))
		Ui.fit(if known then def.name else "???", 34, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -14 - tall),
			Size = UDim2.new(1, -20, 0, 38),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 3.5)
		Ui.fit(fact, 23, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -12),
			Size = UDim2.new(1, -20, 0, tall),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 2.5)

		local done = Index.found(page, State.me.index) == #page.items
		local reward = Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, -4, 0, pageSize),
			BackgroundColor3 = Theme.white,
			Parent = side,
		}, { Ui.corner(20), Ui.stroke(4), Ui.gradient(Ui.shade(color, -0.55), Ui.shade(color, -0.8)) })
		Art.dress(
			reward,
			Ui.shade(color, -0.42),
			sideWidth,
			pageSize,
			{ corner = 20, light = Vector2.new(0.17, 0.42) }
		)
		Ui.fit(`{page.id} page`, 26, {
			Position = UDim2.fromOffset(10, 10),
			Size = UDim2.new(1, -20, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = reward,
		}, 2.5)
		Icons.at("sugar", 64, { Position = UDim2.fromOffset(22, 44), Parent = reward })
		Ui.title(`+{Facts.pct(page.bonus)}`, 48, "leaf", {
			Position = UDim2.fromOffset(98, 44),
			Size = UDim2.new(1, -110, 0, 44),
			Parent = reward,
		})
		Ui.fit("income for good", 21, {
			Position = UDim2.fromOffset(98, 86),
			Size = UDim2.new(1, -110, 0, 24),
			Parent = reward,
		}, 2)
		local bar = Ui.bar(if done then Theme.tones.leaf.face else color, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -16),
			Size = UDim2.new(1, -28, 0, 40),
			Parent = reward,
		}, 24)
		local found = Index.found(page, State.me.index)
		bar.set(found / #page.items, if done then "Complete!" else `{found}/{#page.items}`)
	end

	local allFound = 0
	local filled = 0 -- pixels of the list spoken for so far
	local first: Types.BuildingDef? = nil
	for order, page in Index.pages do
		local color = Cards.tint(page.id)
		local found = Index.found(page, seen)
		allFound += found
		local cell = math.floor((listWidth - 52 - GAP * (PER_ROW - 1)) / PER_ROW)
		local rows = math.ceil(#page.items / PER_ROW)
		local section = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, -4, 0, 58 + rows * (cell + GAP)),
			BackgroundColor3 = Theme.white,
			Parent = list,
		}, {
			Ui.corner(20),
			Ui.stroke(3.5, Theme.ink),
			Ui.gradient(Ui.shade(color, -0.5), Ui.shade(color, -0.82)),
		})
		Art.dress(section, color, listWidth, 58 + rows * (cell + GAP), { corner = 20, sign = "•" })
		Ui.title(page.id, 32, if found == #page.items then "gold" else "silver", {
			Position = UDim2.fromOffset(16, 8),
			Size = UDim2.new(0.5, 0, 0, 36),
			Parent = section,
		}, 3)
		local bar = Ui.bar(color, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 11),
			Size = UDim2.new(0.42, 0, 0, 30),
			Parent = section,
		}, 21)
		bar.set(found / #page.items, `{found}/{#page.items}`)
		local grid = Ui.frame({
			Position = UDim2.fromOffset(12, 52),
			Size = UDim2.new(1, -24, 1, -52),
			Parent = section,
		}, { Ui.grid(UDim2.fromOffset(cell, cell), GAP) })
		local function put(i: number)
			local def = page.items[i]
			local known = seen[def.id] == true
			local button, body = Ui.pressable({ LayoutOrder = i, Parent = grid }, function()
				details(def, page)
			end)
			Ui.frame({
				Name = "Face",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.white,
				Parent = body,
			}, {
				Ui.corner(16),
				Ui.stroke(3.5),
				if known
					then Ui.gloss(Ui.shade(color, 0.42), color, Ui.shade(color, -0.35))
					else Ui.gradient(Ui.shade(color, -0.2), Ui.shade(color, -0.62)),
				Art.rim(16, 3, if known then 0.25 else 0.7) :: any,
				Model3D.building(def.id, Cards.colonyColor(), {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.46),
					Size = UDim2.fromScale(0.86, 0.86),
				}, { silhouette = not known }),
				Ui.fit(if known then def.name else "???", 20, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 4, 1, -4),
					Size = UDim2.new(
						1,
						-8,
						0,
						if known then math.max(22, Ui.room(def.name, cell - 8)) else 22
					),
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 3,
				}, 2.5),
			})
			button.Name = def.id
		end
		for i, def in page.items do
			if seen[def.id] and not first then
				first = def
			end
			if filled + (i - 1) // PER_ROW * (cell + GAP) < ctx.height then
				put(i)
			else -- starts out of sight
				ctx.later(function()
					put(i)
				end)
			end
		end
		filled += 58 + rows * (cell + GAP)
	end
	total.set(allFound / Index.total, `Discovered: {allFound}/{Index.total}`)
	local start = first or Index.pages[1].items[1]
	for _, page in Index.pages do
		if page.id == Index.pageOf(start) then
			details(start, page)
		end
	end
end

return {
	title = "Colony Index",
	icon = "book",
	width = 1240,
	build = build,
} :: Window.Screen
