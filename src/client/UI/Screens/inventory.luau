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
local Market = require(UI.Market)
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
			local dug = State.me.dug[id] or 0
			if def.buildTime <= 0 or copies.ready > 0 or (copies.stashed == 0 and dug >= copies.count) then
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

local function build(ctx: Window.Context)
	if ctx.tab == "goods" then
		Sell.build(ctx)
		return
	elseif ctx.tab == "permanent" then
		permanentTab(ctx)
		return
	end
	local top = Ui.frame({ Size = UDim2.new(1, 0, 0, View.touch), Parent = ctx.body })
	local summary = Ui.fit("", 24, {
		Size = UDim2.new(1, -250, 1, 0),
		TextColor3 = Theme.textDim,
		Parent = top,
	})
	Ui.button("Buy Land", "honey", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(220, View.touch),
		TextSize = 26,
		Parent = top,
	}, function()
		ctx.close()
		Bridge.buyLand:Fire()
	end, Icons.at("shovel", 38))
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, View.touch + 10),
		Size = UDim2.new(1, 0, 1, -View.touch - 10),
		Parent = ctx.body,
	}, { layout, Ui.pad(8, 4, 14, 4) })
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

	type Entry = { card: Cards.Card, pin: Ui.Button }
	local entries: { [string]: Entry } = {}
	local function paint()
		local kinds, total = 0, 0
		for id, count in State.me.inventory do
			local def = Buildings.byId[id]
			if not def or count <= 0 then
				continue
			end
			kinds += 1
			total += count
			if not entries[id] then
				local card = Cards.building(def, rankOf(def), cell)
				Ui.button("Place", "leaf", {
					LayoutOrder = 1,
					Size = UDim2.new(1, -92, 1, 0),
					TextSize = 27,
					Parent = card.footer,
				}, function()
					ctx.close()
					Bridge.place:Fire(id)
				end)
				local pin = Ui.button("Pin", "bark", {
					LayoutOrder = 2,
					Size = UDim2.new(0, 84, 1, 0),
					TextSize = 23,
					Parent = card.footer,
				}, function()
					togglePin(id)
				end)
				card.root.Parent = grid
				entries[id] = { card = card, pin = pin }
			end
			entries[id].card.setBadge("x" .. count, Theme.tones.dew.lip)
			if Permanent.copies(State.me, id).stashed > 0 then
				entries[id].card.setNote("Permanent", "prestige", "plum")
			else
				entries[id].card.setNote(nil)
			end
			entries[id].pin.setTone(if pinSlot(id) then "honey" else "bark")
			entries[id].pin.setText(if pinSlot(id) then "Pinned" else "Pin")
		end
		for id, entry in entries do
			if (State.me.inventory[id] or 0) <= 0 then
				entry.card.root:Destroy()
				entries[id] = nil
			end
		end
		empty.Visible = kinds == 0
		summary.Text = if kinds == 0 then "" else `{total} ready to place`
	end
	ctx.observe("me.inventory", paint)
	ctx.observe("me.kept", paint)
	ctx.observe("me.settings", paint)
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
