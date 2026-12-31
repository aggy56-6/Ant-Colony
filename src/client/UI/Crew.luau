--!strict
-- A forager without workers makes nothing, or takes them from the older ones. Whoever buys or places one that their
-- workers cannot fill is told before, and led to the chambers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(script.Parent.Facts)
local Market = require(script.Parent.Market)

local SURE = 600 -- seconds for which "anyway" holds
local Crew = {}
local sure = -math.huge

-- Workers missing with `count` more of it, counting what is still being dug: 0 when all is well.
function Crew.missing(me: Types.PlayerState, def: Types.BuildingDef, count: number): number
	if not def.material or not def.jobs then
		return 0
	end
	local workers, jobs = me.derived.workers, me.derived.jobs + def.jobs * count
	for _, b in me.buildings do
		local other = if b.built then nil else Buildings.byId[b.id]
		if other then
			workers += math.floor((other.workers or 0) * me.derived.workerMult)
			jobs += other.jobs or 0
		end
	end
	return math.max(0, jobs - workers)
end

-- Goes on when there are enough workers, or the player wants to all the same. `yes`: what going on is called.
function Crew.ask(def: Types.BuildingDef, count: number, yes: string, go: () -> ())
	local me = State.me
	local missing = Crew.missing(me, def, count)
	if
		missing <= 0
		or (tonumber(me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE
		or os.clock() - sure < SURE
	then
		go()
		return
	end
	Bridge.ask:Fire({
		title = "Not enough workers!",
		icon = "worker",
		text = `{def.name} needs workers, and you have {missing} too few. It would take them from your other foragers. Build a chamber first!`,
		yes = "Get a chamber",
		no = yes,
		onYes = function()
			Market.lead("shop", "chambers")
		end,
		onNo = function()
			sure = os.clock()
			go()
		end,
	})
end
return Crew
