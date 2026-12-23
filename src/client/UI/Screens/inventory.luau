--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Rarity = require(Shared.Config.Rarity)
local Actions = require(UI.Actions)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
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

local function build(ctx: Window.Context)
	if ctx.tab == "goods" then
		Sell.build(ctx)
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
		Bridge.open:Fire("shop")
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
				local rank = table.find(Rarity.order, def.rarity) or 1
				local card = Cards.building(def, -rank * 100 + def.order, cell)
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
	ctx.observe("me.settings", paint)
end

return {
	title = "Stash",
	icon = "stash",
	tabs = {
		{ id = "buildings", label = "Buildings", icon = "stash", tone = "dew" },
		{ id = "goods", label = "Goods", icon = "sell", tone = "honey" },
	},
	build = build,
} :: Window.Screen
