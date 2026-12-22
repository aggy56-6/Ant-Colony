--!strict
-- Greets a returning player with what the colony earned while they were away, and offers to sell it on the spot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Economy = require(Shared.Logic.Economy)
local Materials = require(Shared.Config.Materials)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Summary = {
	seconds: number,
	materials: { [string]: number }, -- already in the stores
	waiting: { [string]: number }?, -- still in the foragers
	built: { [string]: number }?,
	research: { string }?,
	amber: number?,
}
local Welcome = {}

function Welcome.open(layer: Instance, summary: Summary)
	local items: { Popups.Reward } = {}
	local gathered: { [string]: number } = {}
	for _, source in { summary.materials, summary.waiting or {} } :: { { [string]: number } } do
		for id, amount in source do
			gathered[id] = (gathered[id] or 0) + amount
		end
	end
	local worth = 0
	local prices = State.world.market.prices
	for id, amount in gathered do
		if amount >= 1 and Materials.byId[id] then
			worth += Economy.saleValue(id, amount, prices[id] or 1, State.me.derived.incomeMult)
			table.insert(items, { icon = "m:" .. id, text = "+" .. Format.short(amount) })
		end
	end
	table.sort(items, function(a, b)
		return a.icon < b.icon
	end)
	if (summary.amber or 0) > 0 then
		table.insert(items, { icon = "amber", text = `+{summary.amber}` })
	end
	local built = 0
	for _, n in summary.built or {} :: { [string]: number } do
		built += n
	end
	if built > 0 then
		table.insert(items, { icon = "shovel", text = `{built} built` })
	end
	local learned = if summary.research then #summary.research else 0
	if learned > 0 then
		table.insert(items, { icon = "research", text = `{learned} learned` })
	end
	if #items == 0 then
		return
	end

	local rows = math.clamp(math.ceil(#items / 5), 1, if View.compact then 1 else 2)
	local name = (Players.LocalPlayer :: Player).DisplayName
	local body, footer, close =
		Popups.dialog(layer, "Welcome back!", "gift", 158 + rows * 102, nil, { width = 700 })
	Ui.fit(`{name}, your colony worked for {Format.time(summary.seconds)} without you`, 23, {
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	local prize = Ui.frame({
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 106),
		Parent = body,
	})
	Motion.halo(prize, 230, Color3.fromRGB(150, 255, 110), { ZIndex = 0 })
	if worth > 0 then
		local total = Ui.title("", 74, "leaf", {
			Position = UDim2.fromOffset(20, 0),
			Size = UDim2.new(1, -40, 0, 78),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
			Parent = prize,
		}, 5)
		Motion.roll(total, 0, worth, 1.6, function(n)
			total.Text = "+" .. Format.short(math.floor(n))
		end)
		Ui.fit("Sugar worth of goods", 23, {
			Position = UDim2.fromOffset(0, 78),
			Size = UDim2.new(1, 0, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
			Parent = prize,
		}, 2.5)
	else
		Icons.at("yes", 96, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 2,
			Parent = prize,
		})
	end
	local grid =
		Ui.scroll({ Position = UDim2.fromOffset(0, 152), Size = UDim2.new(1, 0, 1, -152), Parent = body })
	Ui.apply(Ui.grid(UDim2.fromOffset(118, 92), 10) :: any, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grid,
	})
	Ui.pad(4).Parent = grid
	for i, item in items do
		Ui.card({ LayoutOrder = i, Parent = grid }, {
			Icons.at(
				item.icon,
				54,
				{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5) }
			) :: GuiObject,
			Ui.fit(item.text, 21, {
				Position = UDim2.new(0, 6, 1, -30),
				Size = UDim2.new(1, -12, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
		})
	end
	Motion.cascade(grid)

	local size = UDim2.fromOffset(250, View.touch)
	if worth > 0 then
		Ui.button("Keep it", "bark", { LayoutOrder = 1, Size = size, Parent = footer }, close)
		Popups.selectOnGamepad(
			Ui.button(
				"Sell it all!",
				"leaf",
				{ Name = "Glint", LayoutOrder = 2, Size = size, Parent = footer },
				function(button)
					button.setBusy(true)
					Net.request("CollectAll") -- refused when nothing is waiting, which is fine
					local ok, sale = Net.request("Sell")
					close()
					if ok then
						Bridge.sound:Fire("reward")
						Bridge.toast:Fire("reward", `Sold everything for {Format.short(sale.total)} Sugar!`)
					else
						Bridge.toast:Fire("bad", tostring(sale))
					end
				end
			)
		)
	else
		Popups.selectOnGamepad(
			Ui.button("Great!", "leaf", { Name = "Glint", Size = size, Parent = footer }, close)
		)
	end
	Bridge.sound:Fire("reward")
end
return Welcome
