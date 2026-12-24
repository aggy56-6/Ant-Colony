--!strict
-- The passes: bought once with Robux, kept for ever. They are a tab of the Shop; every other place that speaks of one
-- opens it with Bridge.open:Fire("shop", { pass = key }).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Members = require(script.Parent.Members)
local Motion = require(script.Parent.Motion)
local Store = require(script.Parent.Store)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

local PASS_TONE = { "leaf", "berry", "dew", "plum", "honey" }
local PRIZED = 100 -- Robux from which a pass gets the golden frame

local Passes = {
	open = false, -- is the tab on the screen?
}
Passes.icon = {
	auto_collect = "m:crumbs",
	auto_sell = "sell",
	double_workers = "worker",
	custom_colony = "flag",
	fast_dig = "shovel",
	fast_mind = "research",
	double_sugar = "sugar",
	double_speed = "m:seeds",
	extra_queen = "queens",
	night_shift = "night",
	swift = "speed",
} :: { [string]: string }

-- The tab's content. `ctx.detail` { pass = key } brings that one into view.
function Passes.build(ctx: Window.Context)
	Passes.open = true
	ctx.trove:add(function()
		Passes.open = false
	end)
	local wanted: string? = if type(ctx.detail) == "table" then ctx.detail.pass else nil
	local list = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 20), Ui.pad(16, 6, 16, 7) })
	local PASS = if View.compact then 212 else 180
	local LEFT = if View.compact then 140 else 174 -- where the words begin
	local width = math.floor((ctx.width - 26 - 14) / 2)
	Members.build(ctx, list, 0)
	Art.section("Yours forever", Theme.tones.honey.face, { LayoutOrder = 1, Parent = list })
	local grid = Ui.frame({
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, math.ceil(#Shop.passes / 2) * (PASS + 14)),
		Parent = list,
	}, { Ui.grid(UDim2.fromOffset(width, PASS), 14) })
	for i, pass in Shop.passes do
		local prized = pass.robux >= PRIZED
		-- Two columns: shifting every other row keeps neighbours in different colours.
		local card = Art.banner({
			width = width,
			height = PASS,
			tone = PASS_TONE[(i - 1 + (i - 1) // 2) % #PASS_TONE + 1],
			lightAt = Vector2.new(0.19, 0.5),
			flow = if prized then "gold" else nil,
			order = i,
		})
		card.Parent = grid
		if prized then
			Motion.twinkle(card, 3)
		end
		Motion.bob(
			Icons.view(Passes.icon[pass.key] or "gift", {
				Position = UDim2.fromOffset(8, 12),
				Size = UDim2.fromOffset(LEFT - 18, 156),
				ZIndex = 4,
				Parent = card,
			}, 0.08),
			4
		)
		if pass.key == wanted then
			card.Name = "Wanted"
			Motion.sweep(card, 20)
			list.CanvasPosition = Vector2.new(0, Members.height() + 20 + (i - 1) // 2 * (PASS + 14)) -- Roblox stops at the end by itself
		end
		Ui.fit(pass.name, 37, {
			Position = UDim2.fromOffset(LEFT, 12),
			Size = UDim2.new(1, -LEFT - 16, 0, 40),
			ZIndex = 4,
			Parent = card,
		}, 4)
		Ui.fit(pass.desc, 22, {
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(LEFT, 54),
			Size = UDim2.new(1, -LEFT - 16, 0, if View.compact then 62 else 52),
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		local button = Store.passButton(pass, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -12),
			Size = UDim2.new(1, -LEFT - 14, 0, View.touch),
			ZIndex = 5,
			Parent = card,
		})
		ctx.observe("me.passes", function(owned: any)
			if owned[pass.key] then
				button.setText("Yours!")
				button.setEnabled(false)
			end
		end)
	end
end
return Passes
