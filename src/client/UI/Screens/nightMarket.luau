--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local function build(ctx: Window.Context)
	Cards.clock(ctx, false, "NIGHT MARKET", function()
		local market = State.world.nightMarket
		return `{if market.open then "Closes" else "Opens"} in {Format.time(market.changesAt - Clock.now())}`,
			1 - (market.changesAt - Clock.now()) / (if market.open
				then Game.NIGHT_MARKET_OPEN
				else Game.NIGHT_MARKET_CLOSED)
	end)
	-- Every power is a sentence, and it has to be readable on a phone too.
	local upright = View.upright
	local columns = if upright then 2 elseif View.compact then 3 else 4
	local top = if upright then Cards.LINE + 8 else 0
	local cell = Cards.width(ctx.width - 4, columns)
	local height = if View.compact then ctx.height - 14 else math.min(ctx.height - 14, 470)
	if upright then -- two rows, or as much of the second as there is room for
		height = math.clamp(math.floor((ctx.height - top - Cards.gap - 14) / 2), 450, 560)
	end
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, height), Cards.gap), Ui.pad(0, 0, 6, 0) })
	local closed = Art.empty(
		"plum",
		"night",
		"The moths are asleep. Rare finds for Amber when they return!",
		{ Parent = ctx.body }
	)

	type Entry = { card: Cards.Card, buy: Ui.Button, short: (number?) -> (), bright: (boolean) -> () }
	local entries: { [string]: Entry } = {}
	local function paint()
		local market = State.world.nightMarket
		local present: { [string]: boolean } = {}
		for i, item in market.items do
			local def = Buildings.get(item.id)
			present[item.id] = true
			if not entries[item.id] then
				local card = Cards.building(
					def,
					i,
					cell,
					{ height = height, lines = if View.compact then 112 else 98 }
				)
				local compared = Facts.compare(def)
				if compared then -- how good the soldiers are, for who knows the others
					card.setLine(`{Cards.line(def)}\n{compared.text}`)
				end
				local coin, bright = Cards.coin("amber", 30)
				local buy = Ui.button(
					tostring(item.amber),
					"leaf",
					{ TextSize = 28, Parent = card.footer },
					function(button)
						Actions.send(button, function()
							Bridge.sound:Fire("reward")
							Bridge.toast:Fire("good", `{def.name} is in your Stash`)
						end, "BuyNightItem", item.id)
					end,
					coin
				)
				entries[item.id] = { card = card, buy = buy, short = Cards.short(buy), bright = bright }
				card.root.Parent = grid
			end
			local full = Economy.room(State.me, def) < 1
			local entry = entries[item.id]
			entry.card.setCorner(if item.stock > 0 then `{item.stock} left` else nil)
			if item.stock <= 0 then
				entry.card.setState("Sold out")
			elseif full then
				entry.card.setState("No room for more")
			else
				entry.card.setState(nil)
			end
			entry.buy.setEnabled(item.stock > 0 and not full)
			local short = item.amber - State.me.amber
			local can = short <= 0 and item.stock > 0 and not full
			entry.buy.setTone(if can then "leaf" else "dew")
			entry.bright(can)
			entry.short(if short > 0 and item.stock > 0 and not full then short else nil)
		end
		for id, entry in entries do
			if not present[id] then
				entry.card.root:Destroy()
				entries[id] = nil
			end
		end
		closed.Visible = not market.open
	end
	ctx.observe("world.nightMarket", paint)
	ctx.observe("me.amber", paint)
	ctx.observe("me.inventory", paint)
end

return {
	title = "Night Market",
	style = "shop",
	icon = "night",
	width = 1140,
	spends = "amber",
	build = build,
} :: Window.Screen
