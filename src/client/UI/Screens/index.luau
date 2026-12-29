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
local TextFit = require(UI.TextFit)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 10
local PER_ROW = 5
local HEAD = 40
local LYING = 350 -- the chosen one on an upright phone, with the prize of its page

local function build(ctx: Window.Context)
	-- Upright the chosen one lies across the top, its picture beside its words, and the pages are below.
	local upright = View.upright
	local sideWidth = if upright then ctx.width elseif View.compact then 340 else 310
	local listWidth = if upright then ctx.width else ctx.width - sideWidth - 14
	local top = if upright then LYING + 8 else 0
	local seen = State.me.index

	local total = Ui.fit("", 26, {
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.fromOffset(240, 32),
		Parent = ctx.body,
	})
	local bar = Ui.bar(Theme.light, {
		Position = UDim2.fromOffset(250, top + 6),
		Size = UDim2.fromOffset(listWidth - 268, 20),
		Parent = ctx.body,
	})
	local list = Ui.scroll({
		Position = UDim2.fromOffset(0, top + HEAD),
		Size = UDim2.new(0, listWidth, 1, -top - HEAD),
		Parent = ctx.body,
	}, { Ui.list("y", 12), Ui.pad(2, 4, 12, 4) })
	local side = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = if upright then UDim2.new(1, 0, 0, LYING) else UDim2.new(0, sideWidth, 1, 0),
		Parent = ctx.body,
	})

	local function details(def: Types.BuildingDef, page: Index.Page)
		Ui.clear(side)
		local known = State.me.index[def.id] == true
		local wide, pageSize, EDGE = sideWidth - 4, 118, 17
		local tall = (if upright then LYING else ctx.height) - pageSize - GAP - 8
		local label = Art.label(page.id, { Size = UDim2.fromOffset(wide, tall), Parent = side })
		local ink = label.ink
		local fact = if known
			then Facts.headline(def).text
			elseif def.prestige then `Prestige {def.prestige}`
			else "Not in your colony yet"
		local kind = Kinds.of(def)
		local picture = tall - EDGE * 2
		local shown = if upright then picture + 40 else wide - EDGE * 2 -- width of the picture
		local beside = if upright then shown + 16 else 0 -- where the words begin
		local inner = wide - EDGE * 2 - beside
		local room = math.max(27, Ui.room(fact, inner))
		if not upright then
			picture -= 76 + room
		end
		local print = Art.print(page.id, shown, picture, math.floor(picture * 0.24), {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = label.root,
		})
		Ui.fit(def.rarity, 23, {
			Name = "Rarity",
			Size = UDim2.fromOffset(TextFit.width(def.rarity, 23) / TextFit.WIDE + 22, 32),
			BackgroundColor3 = ink,
			BackgroundTransparency = 0,
			TextColor3 = Theme.label,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
			Parent = print,
		})
		Kinds.tag(def, shown, {
			Position = UDim2.fromOffset(EDGE, EDGE + 34),
			ZIndex = 5,
			Parent = label.root,
		})
		local size = math.min(shown, picture - 6)
		Model3D.building(def.id, Cards.colonyColor(), {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(EDGE + shown / 2, EDGE + picture - 4),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
			Parent = label.root,
		}, { zoom = 1.08, silhouette = not known })
		local base = if upright then math.floor((picture - 80 - room) / 2) else picture
		local function line(text: string, letters: number, y: number, h: number, color: Color3)
			Ui.fit(text, letters, {
				Position = UDim2.fromOffset(EDGE + beside, EDGE + base + y),
				Size = UDim2.fromOffset(inner, h),
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = label.root,
			})
		end
		line(if known then def.name else "???", 32, 7, 38, ink)
		line(fact, 23, 45, room, Theme.ink)
		line(kind.does, 21, 47 + room, 26, Theme.labelRed)

		local found = Index.found(page, State.me.index)
		local reward = Art.label(page.id, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -8),
			Size = UDim2.fromOffset(wide, pageSize),
			Parent = side,
		}, true)
		Icons.at("sugar", 62, { Position = UDim2.fromOffset(16, 28), ZIndex = 3, Parent = reward.root })
		local function word(text: string, letters: number, y: number, h: number, color: Color3)
			Ui.fit(text, letters, {
				Position = UDim2.fromOffset(92, y),
				Size = UDim2.new(1, -106, 0, h),
				TextColor3 = color,
				ZIndex = 3,
				Parent = reward.root,
			})
		end
		word(`{page.id} page`, 22, 10, 26, ink)
		word(`+{Facts.pct(page.bonus)} income for good`, 27, 38, 34, Theme.ink)
		word(
			if found == #page.items then "Complete!" else `{found} of {#page.items} found`,
			22,
			77,
			28,
			Theme.labelRed
		)
	end

	local allFound = 0
	local filled = 0 -- pixels of the list spoken for so far
	local first: Types.BuildingDef? = nil
	for order, page in Index.pages do
		local _, tint = Art.inks(page.id)
		local found = Index.found(page, seen)
		allFound += found
		local cell = math.floor((listWidth - (if upright then 28 else 24) - GAP * (PER_ROW - 1)) / PER_ROW)
		local tall = cell + 6
		local rows = math.ceil(#page.items / PER_ROW)
		local section = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, -4, 0, 42 + rows * (tall + GAP)),
			Parent = list,
		})
		Ui.fit(page.id, 27, {
			Size = UDim2.new(0.5, 0, 0, 32),
			TextColor3 = Theme.light,
			Parent = section,
		})
		Ui.fit(if found == #page.items then "Complete!" else `{found}/{#page.items}`, 24, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 0),
			Size = UDim2.fromOffset(110, 32),
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = section,
		})
		Ui.bar(tint, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -124, 0, 9),
			Size = UDim2.new(0.36, 0, 0, 14),
			Parent = section,
		}).set(found / #page.items)
		local grid = Ui.frame({
			Position = UDim2.fromOffset(2, 38),
			Size = UDim2.new(1, -4, 1, -38),
			Parent = section,
		}, { Ui.grid(UDim2.fromOffset(cell, tall), GAP) })
		local function put(i: number)
			local def = page.items[i]
			local known = seen[def.id] == true
			local button, body = Ui.pressable({ LayoutOrder = i, Parent = grid }, function()
				details(def, page)
			end)
			button.Name = def.id
			local picture = Model3D.building(def.id, Cards.colonyColor(), nil, { silhouette = not known })
			-- what is still to be found is a shape in front of its rarity
			local tile = Art.stub(
				picture,
				if known then def.name else def.rarity,
				page.id,
				cell,
				tall,
				{ Parent = body },
				false
			);
			(tile:FindFirstChild("Floor", true) :: Frame).Visible = known
		end
		for i, def in page.items do
			if seen[def.id] and not first then
				first = def
			end
			if filled + (i - 1) // PER_ROW * (tall + GAP) < ctx.height then
				put(i)
			else -- starts out of sight
				ctx.later(function()
					put(i)
				end)
			end
		end
		filled += 54 + rows * (tall + GAP)
	end
	bar.set(allFound / Index.total)
	total.Text = `Discovered: {allFound}/{Index.total}`
	local start = first or Index.pages[1].items[1]
	for _, page in Index.pages do
		if page.id == Index.pageOf(start) then
			details(start, page)
		end
	end
end

return {
	title = "Colony Index",
	style = "matchbox",
	icon = "book",
	width = 1240,
	build = build,
} :: Window.Screen
