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
local Marks = require(UI.Marks)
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
	Cards.strip("prestige", Theme.tones.honey.lip, 34, {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -14, 0, 34),
		Parent = ctx.body,
	}).label.Text =
		"Yours for ever, even after a prestige. Dug once? Then it's instant!"
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40),
		Parent = ctx.body,
	}, { layout, Ui.pad(0, 0, 8, 0) })
	local empty = Art.empty(
		"plum",
		"prestige",
		"Nothing here yet. Gifts, Amber and Robux buildings come here. Each prestige lets you add one more!",
		{ Position = UDim2.fromScale(0.5, 0.55), Parent = ctx.body }
	)

	type Entry = { card: Cards.Card, place: Ui.Button }
	local entries: { [string]: Entry } = {}
	local function newEntry(def: typeof(Buildings.list[1])): Entry
		local card = Cards.building(def, rankOf(def), cell, { brief = true })
		local place = Ui.button("Place", "leaf", {
			Size = UDim2.fromScale(1, 1),
			TextSize = 27,
			Parent = card.footer,
		}, function()
			ctx.close()
			Bridge.place:Fire(def.id)
		end)
		card.root.Parent = grid
		return { card = card, place = place }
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
			local card = entry.card
			card.setCorner(if copies.count > 1 then "x" .. copies.count else nil)
			if copies.placed > 0 and copies.stashed > 0 then
				card.setFloor(`{copies.placed} placed`)
			elseif def.material or not (def.unit or def.workers) then
				card.setFloor(Cards.floor(def, true))
			else -- the line below says how long it takes to stand
				local fact = Facts.headline(def)
				card.setFloor(fact.text, fact.icon)
			end
			entry.place.setEnabled(copies.stashed > 0)
			entry.place.setText(if copies.stashed > 0 then "Place" else "In your colony")
			-- of the next one to be placed; of those that all stand, whether they would be back at once
			local digging = false
			for _, b in State.me.buildings do
				digging = digging or b.id == id and not b.built and Permanent.is(b)
			end
			if def.buildTime <= 0 or copies.ready > 0 or (copies.stashed == 0 and not digging) then
				card.setLine("Instant")
			elseif copies.stashed == 0 then
				card.setLine("Being dug")
			else
				card.setLine(`First dig: {Format.time(def.buildTime)}`)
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
	return if View.compact then 292 else 240
end
local GAP = 12
local HEADING = 32
local MANY = 12 -- kinds of buildings from which the row of filters is worth its room

type Def = typeof(Buildings.list[1])
type Tile = { root: Frame, paint: () -> () }

local function tileHeight(): number
	return View.touch + (if View.compact then 154 else 136)
end
-- Picture, name and count; everything else is on the plate beside the list.
local function newTile(
	ctx: Window.Context,
	def: Def,
	width: number,
	pick: () -> (),
	picked: () -> boolean
): Tile
	local card = Cards.new({
		picture = Model3D.building(def.id, Cards.colonyColor(), nil, {
			zoom = 1.16,
			outline = if Motion.plain or View.compact then nil else 0.035,
		}),
		color = Cards.tint(def.rarity),
		word = def.rarity,
		name = def.name,
		width = width,
		height = tileHeight(),
		order = rankOf(def),
		small = true,
	})
	card.root.Name = "Tile_" .. def.id
	Ui.pressable({
		Name = "Pick",
		Size = UDim2.new(1, 0, 1, -View.touch - 4),
		ZIndex = 6,
		Parent = card.root,
	}, pick)
	Ui.button("Place", "dew", {
		Size = UDim2.fromScale(1, 1),
		TextSize = 24,
		Parent = card.footer,
	}, function()
		ctx.close()
		Bridge.place:Fire(def.id)
	end, Marks.at("shovel", 24))
	local wall = card.den:FindFirstChildWhichIsA("UIStroke") :: any
	local plain = wall.Color
	return {
		root = card.root,
		paint = function()
			local n = State.me.inventory[def.id] or 0
			card.setCorner(if n > 1 then "x" .. n else nil)
			wall.Color = if picked() then Theme.light else plain
		end,
	}
end

-- Upright the plate lies under the list: a picture, its words beside it, and all buttons in one row.
local FACTS = 214
local function lying(): number
	return FACTS + 10 + View.touch
end
-- What the picked building is, what it does and what can be done with it. Returns how to bring it up to date.
local function plate(ctx: Window.Context, parent: Instance): (Def?) -> ()
	local upright = View.upright
	local root = Ui.frame({
		Name = "Details",
		AnchorPoint = if upright then Vector2.new(0, 1) else Vector2.new(1, 0),
		Position = if upright then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 0),
		Size = if upright then UDim2.new(1, 0, 0, lying()) else UDim2.new(0, side(), 1, 0),
		Parent = parent,
	})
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
		local room = if upright then FACTS - 40 else ctx.height - buttons - 10 - 46
		local shown = if upright then 228 else side() -- width of the picture
		local x = if upright then shown + 12 else 0 -- where the words begin
		local inner = if upright then ctx.width - x else shown
		local tall: { number }, facts, used = {}, 0, 0
		for i, chip in chips do
			local height = math.clamp(Ui.room(chip.text, inner - 44) + 6, 29, 90)
			if used + height + 3 > room - (if upright then 0 else 150) then
				break
			end
			tall[i], facts = height, i
			used += height + 3
		end
		local deep = if upright then FACTS else math.min(room - used, inner)
		local size = math.min(deep - 20, shown - 20)
		Art.den(Cards.tint(def.rarity), shown - 8, deep - 8, 24, {
			Position = UDim2.fromOffset(4, 4),
			Parent = root,
		})
		Model3D.building(def.id, Cards.colonyColor(), {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(shown / 2, deep - 14),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
			Parent = root,
		}, { zoom = 1.16, outline = if Motion.plain then nil else 0.035 })
		Cards.tag(def.rarity, if View.compact then 21 else 17, Cards.tint(def.rarity), {
			Position = UDim2.fromOffset(10, 9),
			ZIndex = 5,
			Parent = root,
		})
		Ui.fit(def.name, 32, {
			Position = UDim2.fromOffset(x + 2, if upright then 0 else deep + 4),
			Size = UDim2.fromOffset(inner - 4, 36),
			TextColor3 = Theme.light,
			Parent = root,
		})
		local down = if upright then 40 else deep + 42
		for i = 1, facts do
			Ui.frame({
				Position = UDim2.fromOffset(x, down),
				Size = UDim2.fromOffset(inner, tall[i]),
				Parent = root,
			}, {
				Ui.slab(Ui.shade(Cards.tint(def.rarity), -0.6), 4) :: any,
				Art.chip(chips[i].icon, chips[i].text, {
					Position = UDim2.fromOffset(6, 0),
					Size = UDim2.new(1, -12, 1, 0),
				}),
			})
			down += tall[i] + 3
		end

		local sells = not def.keep and (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
		local half = if sells then (inner - 8) / 2 else inner
		local place = UDim2.new(0, 0, 1, -View.touch - 8)
		local wide, pin = inner, 0
		if upright then
			half = math.floor(ctx.width * 0.27)
			wide = ctx.width - (half + 8) * (if sells then 2 else 1)
			place, pin = UDim2.fromScale(0, 1), wide + 8
		end
		Ui.button("Place", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = place,
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 30,
			Parent = root,
		}, function()
			ctx.close()
			Bridge.place:Fire(def.id)
		end)
		Ui.button(if pinned then "Pinned" else "Pin", if pinned then "honey" else "bark", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, pin, 1, 0),
			Size = UDim2.fromOffset(half, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			togglePin(def.id)
		end, Marks.at("army", 24, nil, if pinned then { Theme.ink, Theme.amber, Theme.clay } else nil))
		if sells then
			Ui.button("Sell", "berry", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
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
			end, Marks.at("sugar", 24))
		end
	end
end

-- One shelf for each kind of building, under a line with its name and how many are there.
local function buildingsTab(ctx: Window.Context)
	local upright = View.upright
	local below = if upright then lying() + GAP else 0 -- kept free for the plate
	local listWidth = if upright then ctx.width else ctx.width - side() - GAP
	local room = listWidth - 24 -- beside the scroll bar
	local columns = math.max(2, math.floor((room + GAP) / (if View.compact then 182 else 150)))
	local width = math.floor((room - GAP * (columns - 1)) / columns)
	local height = tileHeight()
	local filters = Ui.frame(
		{ Size = UDim2.fromOffset(listWidth, 0), Parent = ctx.body },
		{ Ui.list("x", 4) }
	)
	local back = Ui.frame({
		Size = UDim2.new(0, listWidth, 1, -below),
		Parent = ctx.body,
	})
	local list = Ui.scroll({
		Name = "Shelves",
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Parent = back,
	}, { Ui.pad(0, 0, 8, 0) })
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

	type Shelf = { root: Frame, count: TextLabel, name: string, grid: Frame }
	local shelves: { [string]: Shelf } = {}
	local tiles: { [string]: Tile } = {}
	local coming: { [string]: boolean } = {} -- out of sight, so their tiles are made a little later
	local picked: string? = nil
	local only: string? = nil -- the kind that is filtered for
	local filterKey = ""
	local paint: () -> ()

	local function newShelf(kind: Kinds.Kind): Shelf
		local grid = Ui.frame({
			Position = UDim2.fromOffset(0, HEADING + 6),
			Size = UDim2.new(1, 0, 1, -HEADING - 6),
		}, { Ui.grid(UDim2.fromOffset(width, height), GAP) })
		local root = Ui.frame({ Name = "Shelf_" .. kind.id, Parent = list }, {
			grid,
		})
		local head = Cards.strip(kind.icon, Theme.tones[kind.tone].lip, HEADING, {
			Size = UDim2.new(1, -GAP, 0, HEADING),
			Parent = root,
		})
		return { root = root, count = head.label, name = kind.many, grid = grid }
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
		back.Position, back.Size = UDim2.fromOffset(0, top), UDim2.new(0, listWidth, 1, -top - below)
		if not many then
			return
		end
		local each = math.min(84, math.floor((listWidth - 4 * #kinds) / (#kinds + 1)))
		local function chip(order: number, id: string?, text: string, icon: string?)
			local button = Ui.button(text, if only == id then "honey" else "dew", {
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
		chip(0, nil, "All")
		for i, kind in kinds do
			chip(i, kind.id, "", kind.icon)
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
			here.count.Text = `{here.name}  {n}`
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
	style = "shop",
	icon = "stash",
	tabs = {
		{ id = "buildings", label = "Buildings", icon = "stash" },
		{ id = "permanent", label = "Permanent", icon = "prestige" },
		{ id = "goods", label = "Goods", icon = "sell" },
	},
	build = build,
} :: Window.Screen
