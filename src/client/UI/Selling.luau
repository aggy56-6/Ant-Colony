--!strict
-- Selling buildings asks first when they are dear, the same way everywhere: the Stash, the merchant, the building's own
-- card and the quick key.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Types = require(Shared.Types)
local Permanent = require(Shared.Logic.Permanent)
local Cards = require(script.Parent.Cards)
local Facts = require(script.Parent.Facts)
local Model3D = require(script.Parent.Model3D)
local Ui = require(script.Parent.Ui)

local Selling = {}
local quietUntil = -math.huge -- the player ticked "Don't ask again"; for this session only

-- Whether to ask before `count` copies go. A permanent one always asks. `used` = it stands in the colony, or it is all of
-- them at once: then cheap ones ask too.
function Selling.asks(def: Types.BuildingDef, count: number, used: boolean?): boolean
	if Permanent.loses(State.me, def.id, count) then
		return true
	end
	return os.clock() >= quietUntil and (used == true or Facts.dear(State.me, def, count))
end

-- Runs `sell` at once or after a yes.
function Selling.ask(def: Types.BuildingDef, count: number, used: boolean?, sell: () -> ())
	if not Selling.asks(def, count, used) then
		sell()
		return
	end
	local permanent = Permanent.loses(State.me, def.id, count)
	Bridge.ask:Fire({
		title = if count > 1 then "Remove buildings?" else "Remove building?",
		icon = "no",
		text = Facts.sellWarning(State.me, def, count, Facts.payback(def, count)),
		yes = "Remove",
		no = if count > 1 then "Keep them" else "Keep it",
		tone = "berry",
		picture = function(props: Ui.Props)
			local color = Cards.tint(def.rarity)
			local well = Ui.frame({ BackgroundColor3 = color }, {
				Ui.stroke(3, Ui.shade(color, -0.45)),
				Model3D.building(def.id, Cards.colonyColor(), {
					Position = UDim2.fromOffset(4, 4),
					Size = UDim2.new(1, -8, 1, -8),
				}, { outline = 0.035 }) :: any,
			})
			Ui.fit(def.rarity, 19, {
				Position = UDim2.fromOffset(8, 5),
				Size = UDim2.new(1, -16, 0, 24),
				TextColor3 = Cards.on(color),
				ZIndex = 4,
				Parent = well,
			})
			if count > 1 then
				Ui.label("x" .. count, 24, {
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -8, 1, -4),
					TextColor3 = Cards.on(color),
					Size = UDim2.new(1, -16, 0, 28),
					TextXAlignment = Enum.TextXAlignment.Right,
					ZIndex = 4,
					Parent = well,
				})
			end
			Ui.apply(well, props)
		end,
		-- giving up a permanent one asks every time, so there is no box to tick
		check = if permanent
			then nil
			else `Don't ask again for {math.round(Game.SELL_ASK.QUIET / 60)} minutes`,
		onYes = function(quiet: boolean)
			if quiet then
				quietUntil = os.clock() + Game.SELL_ASK.QUIET
			end
			sell()
		end,
	})
end
return Selling
