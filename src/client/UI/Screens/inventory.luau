--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Rarity = require(Shared.Config.Rarity)
local Permanent = require(Shared.Logic.Permanent)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Market = require(UI.Market)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Selling = require(UI.Selling)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Sell = require(script.Parent.sell)

local function pinSlot(id: string): string?
	for _, key in Facts.PINS do
		if State.me.settings[key] == id then
			return key
		end
	end
	return nil
end
local function togglePin(id: string)
	local at = pinSlot(id)
	if at then
		Actions.setting(at, "")
		return
	end
	for _, key in Facts.PINS do
		local held = State.me.settings[key]
		-- a pin whose building ran out is free to reuse
		if type(held) ~= "string" or held == "" or (State.me.inventory[held] or 0) == 0 then
			Actions.setting(key, id)
			return
		end
	end
	Bridge.toast:Fire("bad", `Only {#Facts.PINS} pins fit on the hotbar`)
end

local function rankOf(def: typeof(Buildings.list[1])): number
	return -(table.find(Rarity.order, def.rarity) or 1) * 100 + def.order
end

-- Everything that stays through a prestige, wherever it is now, and how fast it stands when it is placed.
local function permanentTab(ctx: Window.Context)
	local plate = Ui.frame({
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.45,
		Parent = ctx.body,
	}, { Ui.corner(14), Icons.at("prestige", 40, { Position = UDim2.fromOffset(8, 2) }) :: any })
	Ui.fit("Yours for ever, even after a prestige. Dug once? Then it's instant!", 23, {
		Position = UDim2.fromOffset(56, 4),
		Size = UDim2.new(1, -68, 1, -8),
		Parent = plate,
	}, 2.5)
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -52),
		Parent = ctx.body,
	}, { layout, Ui.pad(8, 4, 14, 4) })
	local empty = Art.empty(
		"plum",
		"hoard",
		"prestige",
		"Nothing here yet. Gifts, Amber and Robux buildings come here. Each prestige lets you add one more!",
		{ Position = UDim2.fromScale(0.5, 0.55), Parent = ctx.body }
	)

	type Entry = { card: Cards.Card, place: Ui.Button, where: TextLabel, plate: Frame }
	local entries: { [string]: Entry } = {}
	local function newEntry(def: typeof(Buildings.list[1])): Entry
		local card = Cards.building(def, rankOf(def), cell)
		local place = Ui.button("Place", "leaf", {
			LayoutOrder = 1,
			TextSize = 27,
			Parent = card.footer,
		}, function()
			ctx.close()
			Bridge.place:Fire(def.id)
		end)
		local where = Ui.fit("", 21, {
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.new(1, -12, 1, -8),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		}, 2)
		local plate = Ui.frame({
			LayoutOrder = 2,
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.5,
			Parent = card.footer,
		}, { Ui.corner(14), where })
		card.root.Parent = grid
		return { card = card, place = place, where = where, plate = plate }
	end
	local function paint()
		local any = false
		local ids: { [string]: boolean } = {}
		for id in State.me.inventory do
			ids[id] = true
		end
		for _, b in State.me.buildings do
			ids[b.id] = true
		end
		for id in ids do
			local def = Buildings.byId[id]
			local copies = Permanent.copies(State.me, id)
			if not def or copies.count == 0 then
				ids[id] = nil
				continue
			end
			any = true
			local entry = entries[id] or newEntry(def)
			entries[id] = entry
			entry.card.setBadge(if copies.count > 1 then "x" .. copies.count else nil, Theme.tones.plum.lip)
			local both = copies.stashed > 0 and copies.placed > 0
			entry.place.root.Visible = copies.stashed > 0
			entry.place.root.Size = UDim2.new(if both then 0.54 else 1, if both then -3 else 0, 1, 0)
			entry.plate.Visible = copies.placed > 0
			entry.plate.Size = UDim2.new(if both then 0.46 else 1, if both then -3 else 0, 1, 0)
			entry.where.Text = if copies.count == 1 then "In your colony" else `{copies.placed} placed`
			-- of the next one to be placed; of those that all stand, whether they would be back at once
			local digging = false
			for _, b in State.me.buildings do
				digging = digging or b.id == id and not b.built and Permanent.is(b)
			end
			if def.buildTime <= 0 or copies.ready > 0 or (copies.stashed == 0 and not digging) then
				entry.card.setNote("Instant", "speed", "leaf")
			elseif copies.stashed == 0 then
				entry.card.setNote("Being dug", "shovel", "honey")
			else
				entry.card.setNote(`First dig: {Format.time(def.buildTime)}`, "shovel", "honey")
			end
		end
		for id, entry in entries do
			if not ids[id] then
				entry.card.root:Destroy()
				entries[id] = nil
			end
		end
		empty.Visible = not any
	end
	local dirty = true
	for _, path in { "me.inventory", "me.buildings", "me.kept", "me.dug" } do
		ctx.observe(path, function()
			dirty = true
		end)
	end
	ctx.tick(function()
		if dirty then -- buildings change all the time
			dirty = false
			paint()
		end
	end)
end

---------------------------------------------------------------- the buildings

-- width of the plate about the one that is picked
local function side(): number
	return if View.compact then 244 else 262
end
local GAP = 12
local PAD = 6
local PICTURE = 92
local HEADING = 28
local MANY = 12 -- kinds of buildings from which the row of filters is worth its room

type Def = typeof(Buildings.list[1])
type Tile = { root: Frame, paint: () -> () }

-- Picture, name and count; everything else is on the plate beside the list.
local function newTile(
	ctx: Window.Context,
	def: Def,
	width: number,
	pick: () -> (),
	picked: () -> boolean
): Tile
	local names = if View.compact then 56 else 40
	local color = Cards.tint(def.rarity)
	local ring = Ui.stroke(3, Theme.ink) :: UIStroke
	local root = Ui.frame({
		Name = "Tile_" .. def.id,
		LayoutOrder = rankOf(def),
		BackgroundColor3 = Theme.soil,
	}, { Ui.corner(16), ring })
	local _, body = Ui.pressable({
		Name = "Pick",
		Size = UDim2.new(1, 0, 0, PAD + PICTURE + names),
		Parent = root,
	}, pick)
	local well = Ui.frame({
		Position = UDim2.fromOffset(PAD, PAD),
		Size = UDim2.new(1, -PAD * 2, 0, PICTURE),
		BackgroundColor3 = Ui.shade(color, -0.35),
		Parent = body,
	}, {
		Ui.corner(12),
		Model3D.building(def.id, Cards.colonyColor(), {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, 0, 1, 0),
		}, { aspect = (width - PAD * 2) / PICTURE, outline = if Motion.plain then nil else 0.045 }) :: any,
	})
	local count, countText = Ui.pill("", 20, Theme.tones.dew.lip, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -4),
		ZIndex = 4,
		Parent = well,
	})
	Ui.fit(def.name, 20, {
		Position = UDim2.fromOffset(PAD, PAD + PICTURE + 2),
		Size = UDim2.new(1, -PAD * 2, 0, names - 4),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	}, 2)
	Ui.button("Place", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, PAD, 1, -PAD),
		Size = UDim2.new(1, -PAD * 2, 0, View.touch - 8),
		TextSize = 22,
		Parent = root,
	}, function()
		ctx.close()
		Bridge.place:Fire(def.id)
	end)
	return {
		root = root,
		paint = function()
			local n = State.me.inventory[def.id] or 0
			count.Visible = n > 1
			countText.Text = "x" .. n
			local on = picked()
			ring.Color = if on then Theme.white else Theme.ink
			ring.Thickness = if on then 4 else 3
		end,
	}
end

-- What the picked building is, what it does and what can be done with it. Returns how to bring it up to date.
local function plate(ctx: Window.Context, parent: Instance): (Def?) -> ()
	local root = Ui.frame({
		Name = "Details",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, side(), 1, 0),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.45,
		Parent = parent,
	}, { Ui.corner(18) })
	local shown = ""
	return function(def: Def?)
		root.Visible = def ~= nil
		if not def then
			shown = ""
			return
		end
		local me = State.me
		local n = me.inventory[def.id] or 0
		local copies = Permanent.copies(me, def.id)
		local pinned = pinSlot(def.id) ~= nil
		local key = `{def.id} {n} {copies.stashed} {copies.ready} {pinned}`
		if key == shown then
			return
		end
		shown = key
		Ui.clear(root)

		local chips: { Facts.Fact } = {}
		if def.buildTime > 0 then
			table.insert(
				chips,
				if copies.ready == 0
					then { icon = "shovel", text = `First dig: {Format.time(def.buildTime)}` }
					elseif copies.ready == n then { icon = "speed", text = "Stands at once" }
					else { icon = "speed", text = `{copies.ready} of {n} stand at once` }
			)
		end
		if copies.stashed > 0 then
			table.insert(chips, {
				icon = "prestige",
				text = if copies.stashed == n then "Permanent" else `{copies.stashed} of {n} permanent`,
			})
		end
		for _, fact in Facts.building(def) do
			if fact.icon ~= "shovel" then
				table.insert(chips, fact)
			end
		end

		-- from the bottom up: buttons, then as many facts as fit under a picture of a decent size
		local buttons = View.touch * 2 + 8
		local room = ctx.height - 12 * 2 - buttons - 10 - 66
		local inner = side() - 24
		local tall: { number }, facts, used = {}, 0, 0
		for i, chip in chips do
			local height = math.clamp(Ui.room(chip.text, inner - 40, "body") + 7, 30, 90)
			if used + height + 6 > room - 84 then
				break
			end
			tall[i], facts = height, i
			used += height + 6
		end
		local picture = math.min(room - used - 4, 170)
		Ui.frame({
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(inner, picture),
			BackgroundColor3 = Ui.shade(Cards.tint(def.rarity), -0.35),
			Parent = root,
		}, {
			Ui.corner(14),
			Model3D.building(def.id, Cards.colonyColor(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -4),
				Size = UDim2.new(1, 0, 1, -4),
			}, { aspect = inner / picture, outline = if Motion.plain then nil else 0.045 }) :: any,
		})
		Ui.fit(def.name, 27, {
			Position = UDim2.fromOffset(12, 12 + picture + 4),
			Size = UDim2.fromOffset(inner, 32),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = root,
		}, 3)
		Ui.fit(def.rarity, 19, {
			Position = UDim2.fromOffset(12, 12 + picture + 36),
			Size = UDim2.fromOffset(inner, 24),
			TextColor3 = Ui.shade(Cards.tint(def.rarity), 0.35),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = root,
		}, 2)
		local down = 12 + picture + 66
		for i = 1, facts do
			Art.chip(chips[i].icon, chips[i].text, {
				Position = UDim2.fromOffset(12, down),
				Size = UDim2.fromOffset(inner, tall[i]),
				Parent = root,
			})
			down += tall[i] + 6
		end

		local sells = not def.keep and (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
		local half = if sells then (inner - 8) / 2 else inner
		Ui.button("Place", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12 - View.touch - 8),
			Size = UDim2.fromOffset(inner, View.touch),
			TextSize = 30,
			Parent = root,
		}, function()
			ctx.close()
			Bridge.place:Fire(def.id)
		end)
		Ui.button(if pinned then "Pinned" else "Pin", if pinned then "honey" else "bark", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.fromOffset(half, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			togglePin(def.id)
		end)
		if sells then
			Ui.button("Sell", "berry", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -12, 1, -12),
				Size = UDim2.fromOffset(half, View.touch),
				TextSize = 24,
				Parent = root,
			}, function(button)
				Selling.ask(def, 1, false, function()
					Actions.send(button, function()
						Bridge.sound:Fire("sell")
						Bridge.toast:Fire("reward", `Sold {def.name} for {Facts.payback(def, 1)}`)
					end, "SellItem", def.id, 1)
				end)
			end)
		end
	end
end

-- One shelf for each kind of building, under a line with its name and how many are there.
local function buildingsTab(ctx: Window.Context)
	local listWidth = ctx.width - side() - GAP
	local room = listWidth - 36 -- beside the scroll bar
	local columns = math.max(2, math.floor((room + GAP) / 143))
	local width = math.floor((room - GAP * (columns - 1)) / columns)
	local height = PAD * 2 + PICTURE + (if View.compact then 56 else 40) + View.touch - 6
	local filters = Ui.frame(
		{ Size = UDim2.fromOffset(listWidth, 0), Parent = ctx.body },
		{ Ui.list("x", 4) }
	)
	local back = Ui.frame({
		Size = UDim2.new(0, listWidth, 1, 0),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.45,
		Parent = ctx.body,
	}, { Ui.corner(18) })
	local list = Ui.scroll({
		Name = "Shelves",
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Parent = back,
	}, { Ui.pad(10, 10, 14, 12) })
	local describe = plate(ctx, ctx.body)
	local empty = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(460, 240),
		Parent = ctx.body,
	}, {
		Icons.at("stash", 120, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) }) :: GuiObject,
		Ui.body("Your stash is empty. Buildings you buy wait here.", 24, {
			Position = UDim2.fromOffset(0, 126),
			Size = UDim2.new(1, 0, 0, 34),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Theme.textDim,
		}),
	})
	Ui.button("Open the Shop", "leaf", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(260, View.touch),
		Parent = empty,
	}, function()
		Market.go("shop")
	end)

	type Shelf = { root: Frame, count: TextLabel, grid: Frame }
	local shelves: { [string]: Shelf } = {}
	local tiles: { [string]: Tile } = {}
	local coming: { [string]: boolean } = {} -- out of sight, so their tiles are made a little later
	local picked: string? = nil
	local only: string? = nil -- the kind that is filtered for
	local filterKey = ""
	local paint: () -> ()

	local function newShelf(kind: Kinds.Kind): Shelf
		local tone = Theme.tones[kind.tone]
		local count = Ui.label("", 20, {
			LayoutOrder = 3,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, HEADING),
			TextColor3 = Theme.textDim,
			TextTruncate = Enum.TextTruncate.None,
		}, 2)
		local grid = Ui.frame({
			Position = UDim2.fromOffset(0, HEADING + 6),
			Size = UDim2.new(1, 0, 1, -HEADING - 6),
		}, { Ui.grid(UDim2.fromOffset(width, height), GAP) })
		local root = Ui.frame({ Name = "Shelf_" .. kind.id, Parent = list }, {
			Ui.frame({ Size = UDim2.new(1, 0, 0, HEADING) }, {
				Ui.list("x", 6),
				Icons.at(kind.icon, HEADING, { LayoutOrder = 1 }) :: any,
				Ui.label(kind.many, 23, {
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, HEADING),
					TextColor3 = Ui.shade(tone.face, 0.45),
					TextTruncate = Enum.TextTruncate.None,
				}, 3),
				count,
			}),
			grid,
		})
		return { root = root, count = count, grid = grid }
	end

	local function paintFilters(kinds: { Kinds.Kind }, many: boolean)
		local key = if many then only or "all" else ""
		if many then
			for _, kind in kinds do
				key ..= " " .. kind.id
			end
		end
		if key == filterKey then
			return
		end
		filterKey = key
		Ui.clear(filters)
		local tall = if many then View.touch else 0
		filters.Size = UDim2.fromOffset(listWidth, tall)
		local top = if many then tall + 8 else 0
		back.Position, back.Size = UDim2.fromOffset(0, top), UDim2.new(0, listWidth, 1, -top)
		if not many then
			return
		end
		local each = math.min(84, math.floor((listWidth - 4 * #kinds) / (#kinds + 1)))
		local function chip(order: number, id: string?, text: string, tone: string, icon: string?)
			local button = Ui.button(text, if only == id then tone else "stone", {
				Name = "Filter_" .. (id or "all"),
				LayoutOrder = order,
				Size = UDim2.fromOffset(each, tall),
				TextSize = 24,
				Parent = filters,
			}, function()
				only = id
				list.CanvasPosition = Vector2.zero
				paint()
			end)
			if icon then
				Icons.at(icon, 40, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 5,
					Parent = button.face,
				})
			end
		end
		chip(0, nil, "All", "dew")
		for i, kind in kinds do
			chip(i, kind.id, "", kind.tone, kind.icon)
		end
	end

	paint = function()
		local byKind: { [string]: { Def } } = {}
		local total, first = 0, nil :: Def?
		for id, count in State.me.inventory do
			local def = Buildings.byId[id]
			if def and count > 0 then
				total += 1
				local kind = Kinds.of(def).id
				byKind[kind] = byKind[kind] or {}
				table.insert(byKind[kind], def)
			end
		end
		local kinds: { Kinds.Kind } = {}
		for _, kind in Kinds.list do
			if byKind[kind.id] then
				table.insert(kinds, kind)
			end
		end
		local many = total > MANY and #kinds > 1
		if only and not (many and byKind[only]) then
			only = nil
		end
		paintFilters(kinds, many)

		-- Small shelves stand side by side: `down` and `along` say where the next one goes, in pixels and in tiles.
		local fresh, down, along, deep = next(tiles) == nil, 0, 0, 0
		for _, kind in Kinds.list do
			local shelf, defs = shelves[kind.id], byKind[kind.id]
			if not defs then
				if shelf then
					shelf.root:Destroy()
					shelves[kind.id] = nil
				end
				continue
			end
			local here = shelf or newShelf(kind)
			shelves[kind.id] = here
			table.sort(defs, function(a, b)
				return rankOf(a) < rankOf(b)
			end)
			local shows = only == nil or only == kind.id
			first = first or (if shows then defs[1] else nil)
			if shows then
				if along > 0 and along + #defs > columns then
					down, along, deep = down + deep, 0, 0
				end
				here.root.Position = UDim2.fromOffset(along * (width + GAP), down)
				here.root.Size = UDim2.fromOffset(
					math.min(#defs, columns) * (width + GAP),
					HEADING + 6 + math.ceil(#defs / columns) * (height + GAP)
				)
			end
			local n = 0
			for i, def in defs do
				n += State.me.inventory[def.id]
				local id = def.id
				if tiles[id] or coming[id] then
					continue
				end
				local function add()
					coming[id] = nil
					if tiles[id] or (State.me.inventory[id] or 0) <= 0 or shelves[kind.id] ~= here then
						return
					end
					local tile = newTile(ctx, def, width, function()
						picked = id
						paint()
					end, function()
						return picked == id
					end)
					tiles[id] = tile
					tile.paint()
					tile.root.Parent = here.grid
				end
				if fresh and down + (i - 1) // columns * (height + GAP) > ctx.height then
					coming[id] = true
					ctx.later(add)
				else
					add()
				end
			end
			here.root.Visible = shows
			here.count.Text = tostring(n)
			if shows then
				along += #defs
				deep = math.max(deep, here.root.Size.Y.Offset + 4)
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, down + deep + 24)
		local now = if picked then Buildings.byId[picked] else nil
		if not now or (State.me.inventory[now.id] or 0) <= 0 or only and Kinds.of(now).id ~= only then
			now = first
			picked = if first then first.id else nil
		end
		for id, tile in tiles do
			if (State.me.inventory[id] or 0) <= 0 then
				tile.root:Destroy()
				tiles[id] = nil
			else
				tile.paint()
			end
		end
		empty.Visible = total == 0
		describe(now)
	end
	for _, path in { "me.inventory", "me.kept", "me.dug", "me.settings" } do
		ctx.observe(path, function()
			paint()
		end)
	end
end

local function build(ctx: Window.Context)
	if ctx.tab == "goods" then
		Sell.build(ctx)
	elseif ctx.tab == "permanent" then
		permanentTab(ctx)
	else
		buildingsTab(ctx)
	end
end

return {
	title = "Stash",
	icon = "stash",
	tabs = {
		{ id = "buildings", label = "Buildings", icon = "stash", tone = "dew" },
		{ id = "permanent", label = "Permanent", icon = "prestige", tone = "plum" },
		{ id = "goods", label = "Goods", icon = "sell", tone = "honey" },
	},
	build = build,
} :: Window.Screen
