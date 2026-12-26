--!strict
-- The mark of a wild colony's level, the same wherever one is named: a disc in the colour of the level with its numeral,
-- round at level I and with more and more spikes after it. Colours and words are in Config/Raids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Raids = require(Shared.Config.Raids)
local Types = require(Shared.Types)
local Ui = require(script.Parent.Ui)

local WildBadge = {}

-- "Level II: Medium"
function WildBadge.words(level: number): string
	return `Level {Raids.numerals[level]}: {Raids.rank(level).word}`
end

-- The level of the wild colony that lives there; nil for people and empty plots.
function WildBadge.level(plot: Types.PublicPlot?): number?
	return if plot and plot.owner and plot.wild then plot.level or 1 else nil
end

-- Bars over and under the numeral, or II looks like a pause button.
local function serif(y: number, level: number, layer: number): Frame
	return Ui.frame({
		Name = "Serif",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromScale(if level == 3 then 0.6 elseif level == 1 then 0.34 else 0.5, 0.09),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = layer,
	}, { Ui.stroke(1.5) })
end

-- Fills a square of any size; `props` place it. `plain`: only the disc, where nothing may be turned.
function WildBadge.build(level: number, props: Ui.Props, plain: boolean?): Frame
	local color = Raids.rank(level).color
	local layer = (props :: any).ZIndex or 1
	props.Name = props.Name or "WildLevel"
	local root = Ui.frame(props)
	local squares = if plain then 0 else level - 1
	for i = 1, squares do
		Ui.frame({
			Name = "Spikes",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.74, 0.74),
			Rotation = 45 + 90 / squares * (i - 1),
			BackgroundColor3 = Ui.shade(color, -0.35),
			ZIndex = layer,
			Parent = root,
		}, { Ui.stroke(2) })
	end
	Ui.frame({
		Name = "Disc",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.78, 0.78),
		BackgroundColor3 = color,
		ZIndex = layer + 1,
		Parent = root,
	}, {
		Ui.round() :: any,
		Ui.stroke(2.5),
		Ui.fit(Raids.numerals[level], 60, {
			Position = UDim2.fromScale(0.1, 0.16),
			Size = UDim2.fromScale(0.8, 0.68),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = layer + 3,
		}, 2.5),
		serif(0.2, level, layer + 2),
		serif(0.8, level, layer + 2),
	})
	return root
end
return WildBadge
