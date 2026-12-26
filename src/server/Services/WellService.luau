--!strict
-- The wishing well beside the shop (Config/Well). The coins of the whole yard lie in World.well until the next restock,
-- when ShopService empties it; how many a player threw is in their save, so leaving and coming back makes none cheaper.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Config = require(Shared.Config.Well)
local Territories = require(Shared.Config.Territories)
local Well = require(Shared.Logic.Well)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local TUTORIAL_DONE = 100
local WellService = {}

local function near(colony: Colony): boolean
	local character = colony.player.Character
	local at = (Territories.MARKET * Config.SPOT).Position
	return if character
		then ((character:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude <= Config.REACH
		else false
end

-- Takes the coins out and returns the luck they bring.
function WellService.empty(): number
	local coins = World.root.well.coins
	if coins > 0 then
		World.set({ "well" }, { coins = 0 })
	end
	return Well.luck(coins)
end

local function throw(colony: Colony, currency: "sugar" | "amber"): (boolean, any?)
	local data, now = colony.data, Clock.now()
	if (tonumber(data.settings.tutorial) or 0) < TUTORIAL_DONE then
		return false, "Finish the tutorial first"
	elseif not near(colony) then
		return false, "Too far from the well"
	end
	if currency == "amber" then
		-- Amber can be bought, and luck is a chance: not where Roblox forbids paid random items
		if data.derived.noInvites then
			return false, "Not available in your region"
		elseif not colony:spend("amber", Config.AMBER) then
			return false, "Not enough Amber"
		end
	else
		local base, price, thrown = Well.base(data, now), Well.price(data, now), Well.thrown(data, now)
		if not colony:spend("sugar", price) then
			return false, "Not enough Sugar"
		end
		colony:set({ "well" }, { round = Well.round(now), thrown = thrown + 1, base = base })
		Bus.metric:Fire(colony, "spend", price)
	end
	Bus.metric:Fire(colony, "wish", 1, currency)
	World.set({ "well" }, {
		coins = World.root.well.coins + 1,
		by = colony.id,
		name = colony.player.DisplayName,
	})
	return true, World.root.well.coins
end

function WellService.Start()
	ColonyService.handle("ThrowCoin", throw)
end
return WellService
