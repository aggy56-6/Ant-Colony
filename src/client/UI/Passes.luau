--!strict
-- The passes: bought once with Robux, kept for ever. They are a tab of the Shop; every other place that speaks of one
-- opens it with Bridge.open:Fire("shop", { pass = key }).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Cards = require(script.Parent.Cards)
local Icons = require(script.Parent.Icons)
local Members = require(script.Parent.Members)
local Store = require(script.Parent.Store)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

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

-- The tab's content, in a window called `title`. `ctx.detail` { pass = key } brings that one into view.
function Passes.build(ctx: Window.Context, title: string)
	Passes.open = true
	ctx.trove:add(function()
		Passes.open = false
	end)
	local wanted: string? = if type(ctx.detail) == "table" then ctx.detail.pass else nil
	-- in the sky, so the cards keep their room
	Cards.sky(ctx, true, title, "yes", Theme.tones.leaf.lip).label.Text = "Yours forever"
	local columns = if View.compact then 3 else 4
	local GAP = Cards.gap
	local width = ctx.width - 18
	local cell = math.floor((width - GAP * (columns - 1)) / columns)
	local height = if View.compact then 430 else 290
	local top = if View.upright then Cards.LINE + 8 else 0
	local list = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.list("y", 24), Ui.pad(0, 0, 8, 0) })
	local texts: { string } = {}
	for i, pass in Shop.passes do
		texts[i] = pass.desc
	end
	local lines = Cards.lines(texts, cell)
	local grid = Ui.frame({
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, math.ceil(#Shop.passes / columns) * (height + GAP) - GAP),
		Parent = list,
	}, { Ui.grid(UDim2.fromOffset(cell, height), GAP) })
	Members.build(ctx, list, 2)
	for i, pass in Shop.passes do
		local card = Cards.new({
			picture = Icons.view(Passes.icon[pass.key] or "gift", nil, 0.04),
			color = Cards.color(i),
			name = pass.name,
			line = pass.desc,
			lines = lines,
			width = cell,
			height = height,
			order = i,
			size = 0.94,
		})
		if pass.key == wanted then
			card.setWall(Theme.amber)
			card.root.Name = "Wanted"
			card.setFloor("This one")
			list.CanvasPosition =
				Vector2.new(0, (i - 1) // columns * (height + GAP) * View.scale * View.windowZoom) -- real pixels; Roblox stops at the end by itself
		end
		local button = Store.passButton(pass, { Size = UDim2.fromScale(1, 1), Parent = card.footer })
		card.root.Parent = grid
		ctx.observe("me.passes", function(owned: any)
			if owned[pass.key] then
				button.setText("Yours!")
				button.setEnabled(false)
			end
		end)
	end
end
return Passes
