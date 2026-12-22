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
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local Window = require(UI.Window)

local function build(ctx: Window.Context)
	Icons.at("clock", 34, { Parent = ctx.body })
	local timer = Ui.label("", 24, {
		Position = UDim2.fromOffset(44, 4),
		Size = UDim2.new(1, -50, 0, 28),
		Parent = ctx.body,
	})
	ctx.tick(function()
		local market = State.world.nightMarket
		timer.Text =
			`{if market.open then "Closes" else "Opens"} in {Format.time(market.changesAt - Clock.now())}`
	end)
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		Parent = ctx.body,
	}, { layout, Ui.pad(8, 4, 14, 4) })
	local closed = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 210),
		Parent = ctx.body,
	}, {
		Icons.at("night", 120, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) }) :: GuiObject,
		Ui.body("The moths are asleep. Rare finds for Amber when they return!", 25, {
			Position = UDim2.fromOffset(0, 130),
			Size = UDim2.new(1, 0, 0, 70),
			TextColor3 = Theme.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})

	type Entry = { card: Cards.Card, buy: Ui.Button }
	local entries: { [string]: Entry } = {}
	local function paint()
		local market = State.world.nightMarket
		local present: { [string]: boolean } = {}
		for i, item in market.items do
			local def = Buildings.get(item.id)
			present[item.id] = true
			if not entries[item.id] then
				local card = Cards.building(def, i, cell)
				entries[item.id] = {
					card = card,
					buy = Ui.button(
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
					),
				}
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
			entry.buy.setTone(if State.me.amber >= item.amber then "plum" else "berry")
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

return { title = "Night Market", icon = "night", width = 1140, build = build } :: Window.Screen
