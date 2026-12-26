--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local Window = require(UI.Window)

local function build(ctx: Window.Context)
	local _, _, timer = Art.section("", Theme.tones.plum.face, { Parent = ctx.body })
	ctx.tick(function()
		local market = State.world.nightMarket
		timer.Text =
			`{if market.open then "Closes" else "Opens"} in {Format.time(market.changesAt - Clock.now())}`
	end)
	-- Wide cards: every power is a sentence, and it has to be readable on a phone too.
	local columns = math.max(1, math.floor(ctx.width / 480))
	local cell = Cards.width(ctx.width - 6, columns)
	local layout = Ui.grid(UDim2.fromOffset(cell, Cards.height()), Cards.gap)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		Parent = ctx.body,
	}, { layout, Ui.pad(8, 4, 14, 4) })
	local closed = Art.empty(
		"plum",
		"night",
		"The moths are asleep. Rare finds for Amber when they return!",
		{ Parent = ctx.body }
	)

	type Entry = { card: Cards.Card, buy: Ui.Button, short: (number?) -> () }
	local entries: { [string]: Entry } = {}
	local function paint()
		local market = State.world.nightMarket
		local present: { [string]: boolean } = {}
		for i, item in market.items do
			local def = Buildings.get(item.id)
			present[item.id] = true
			if not entries[item.id] then
				local card = Cards.building(def, i, cell, true)
				local buy = Ui.button(
					tostring(item.amber),
					"plum",
					{ TextSize = 28, Parent = card.footer },
					function(button)
						Actions.send(button, function()
							Bridge.sound:Fire("reward")
							Bridge.toast:Fire("good", `{def.name} is in your Stash`)
						end, "BuyNightItem", item.id)
					end,
					Icons.at("amber", 36)
				)
				entries[item.id] = { card = card, buy = buy, short = Cards.short(buy) }
				card.root.Parent = grid
			end
			local full = Economy.room(State.me, def) < 1
			local entry = entries[item.id]
			entry.card.setBadge(if item.stock > 0 then "x" .. item.stock else nil, Theme.tones.plum.lip)
			if item.stock <= 0 then
				entry.card.setStamp("SOLD OUT", "berry")
			elseif full then
				entry.card.setStamp("NO ROOM FOR MORE", "stone")
			else
				entry.card.setStamp(nil)
			end
			entry.buy.setEnabled(item.stock > 0 and not full)
			local short = item.amber - State.me.amber
			entry.buy.setTone(if short <= 0 then "plum" else "berry")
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
