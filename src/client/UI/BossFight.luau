--!strict
-- How to join in when a boss sits on the Picnic: one press on its bar or on the card that announced it asks, sends every
-- free army there and shows the way; the next one shows the fight from above.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(script.Parent.Facts)
local March = require(script.Parent.March)
local Market = require(script.Parent.Market)

local PLACE = March.BOSS_PLACE
local BossFight = {}
local sent = false -- the armies there went for the boss, not for the place

local function joined(): string?
	return March.armiesAt(State.me, PLACE)[1]
end

-- The line under its name: where it is and what a press does.
function BossFight.line(): string
	return if joined()
		then "Your ants are after it! Tap to watch"
		else `At {Territories.byId[PLACE].name}. Tap to join the fight!`
end

function BossFight.join()
	local boss = State.world.boss
	if not boss then
		return
	end
	local key = joined()
	if key and State.me.derived.soldiers > 0 then
		Bridge.watch:Fire(key)
		return
	end
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	local keys, _, why = March.free(State.me, State.world, id, Clock.now())
	if not Facts.hasBarracks(State.me) then
		Bridge.ask:Fire({
			title = boss.name,
			icon = "swarm",
			text = `It sits at {Territories.byId[PLACE].name}, in the middle of the yard. Get soldiers, then send them there. Everybody who helps wins Amber!`,
			yes = "Get soldiers",
			no = "Not now",
			onYes = function()
				Market.lead("shop", "barracks")
			end,
		})
	elseif #keys == 0 then
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("info", why)
	else
		Bridge.ask:Fire({
			title = boss.name,
			icon = "swarm",
			text = `It sits at {Territories.byId[PLACE].name}, in the middle of the yard. Send your soldiers: everybody who helps wins Amber!`,
			yes = "Attack it!",
			no = "Not now",
			onYes = function()
				March.order(PLACE, boss.name, keys, nil, function()
					sent = true
				end)
			end,
		})
	end
end

-- It fell, or left: nobody stays behind to fight the garrison that comes back.
function BossFight.over()
	local keys = March.armiesAt(State.me, PLACE)
	if sent and #keys > 0 then
		March.back(keys)
	end
	sent = false
end
return BossFight
