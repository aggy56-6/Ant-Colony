--!strict
-- What a Mutation Pool does: the table of all mutations with chance and effect, for its panel, and the card with the whole
-- story, which the shop shows before anyone pays. Every number comes from Config.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Mutations = require(Shared.Config.Mutations)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Popups = require(script.Parent.Popups)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local POOL = Buildings.get("mutation_pool")
local GAP = 4
local COLUMNS = { 0.33, 0.18, 0.18, 0.31 } -- shares of the width
local HEADS = { "Mutation", "Chance", "Goods", "Soldier power" }

local MutationTable = {}

-- Height of a line of the table.
local function rowHeight(): number
	return if View.compact then 34 else 30
end
function MutationTable.height(): number
	return (#Mutations.list + 1) * (rowHeight() + GAP) - GAP
end

function MutationTable.new(props: Ui.Props): Frame
	local tall = rowHeight()
	local root = Ui.frame({ Name = "Mutations", Size = UDim2.new(1, 0, 0, MutationTable.height()) })
	local function row(n: number, texts: { string }, color: Color3?)
		local holder = Ui.frame({
			Position = UDim2.fromOffset(0, n * (tall + GAP)),
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundColor3 = if color then Ui.shade(color, -0.62) else Theme.ink,
			BackgroundTransparency = if color then 0.1 else 1,
			Parent = root,
		}, if color then { Ui.corner(10), Ui.stroke(2.5, color) } else nil)
		local x = 0
		for i, text in texts do
			Ui.fit(text, if color then 22 else 19, {
				Position = UDim2.new(x, 8, 0, 3),
				Size = UDim2.new(COLUMNS[i], -10, 1, -6),
				TextColor3 = if not color
					then Theme.textDim
					elseif i == 1 then Ui.shade(color, 0.35)
					else Theme.white,
				TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
				Parent = holder,
			}, 2)
			x += COLUMNS[i]
		end
	end
	row(0, HEADS)
	for i, m in Mutations.list do
		row(
			i,
			{ m.name, Facts.pct(Facts.mutationChance(m)), `x{m.mult}`, `+{Facts.pct(m.soldiers - 1)}` },
			m.color
		)
	end
	return Ui.apply(root, props)
end

-- Everything one should know before paying for it.
function MutationTable.explain(layer: Instance): () -> ()
	local lines = {
		{ "craft", Facts.POOL_WHAT },
		{ "clock", `Free once it is built. {Facts.poolPace(POOL)}` },
		{ "yes", Facts.POOL_KEEPS },
	}
	local tall = if View.compact then 50 else 40
	local width = if View.compact then 720 else 640
	local top = 12
	local height = top + #lines * (tall + 6) + MutationTable.height() + 8
	local body, footer, close = Popups.dialog(layer, "Mutations", "craft", height, nil, { width = width })
	for i, line in lines do
		local y = top + (i - 1) * (tall + 6) + (if i > 1 then MutationTable.height() + 8 else 0)
		Icons.at(line[1], 34, { Position = UDim2.fromOffset(0, y + tall / 2 - 17), Parent = body })
		Ui.fit(line[2], 23, {
			FontFace = Theme.body,
			Position = UDim2.fromOffset(44, y),
			Size = UDim2.new(1, -44, 0, tall),
			Parent = body,
		})
	end
	MutationTable.new({ Position = UDim2.fromOffset(0, top + tall + 6), Parent = body })
	Popups.selectOnGamepad(
		Ui.button("Got it!", "leaf", { Size = UDim2.fromOffset(240, View.touch), Parent = footer }, close)
	)
	return close
end
return MutationTable
