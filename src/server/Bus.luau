--!strict
-- Server-side events between services. A service may require services listed before it in Main.server; anything
-- that has to travel the other way goes through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
type Colony = any -- ColonyService.Colony; `any` avoids a cyclic require

return {
	-- Every colony, wild ones run by the server included. For what stands in the yard: buildings, soldiers, land.
	settled = Signal.new() :: Signal.Signal<Colony>, -- it has its plot; for a player, fired just before `joined`
	vacating = Signal.new() :: Signal.Signal<Colony>, -- it is about to go; for a player, fired just before `leaving`

	-- Players only.
	joined = Signal.new() :: Signal.Signal<Colony>, -- profile loaded, plot assigned, before the client is ready
	ready = Signal.new() :: Signal.Signal<Colony>, -- client has its first snapshot; safe to send Toast/Effect/Units
	leaving = Signal.new() :: Signal.Signal<Colony>, -- still loaded; write anything that must be saved, do not yield
	left = Signal.new() :: Signal.Signal<Colony, boolean>, -- after the last save; true when it is durable. May yield
	-- The rest speaks of every colony, unless it says otherwise.
	modifiers = Signal.new() :: Signal.Signal<Colony>, -- the colony's modifier stack changed

	itemGained = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, buildingId) entered the stash
	buildingsChanged = Signal.new() :: Signal.Signal<Colony>, -- any building placed, moved, finished or removed
	goodsChanged = Signal.new() :: Signal.Signal<Colony>, -- goods left the colony or came from outside: there is other room for more
	buildingFinished = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, uid)
	buildingRemoved = Signal.new() :: Signal.Signal<Colony, string>,
	researchDone = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, researchId)
	-- (territoryId, newOwnerId, oldOwnerId, true when it was only taken back after a visit: LandService). That earns nothing.
	territoryChanged = Signal.new() :: Signal.Signal<string, string?, string?, boolean?>,
	drivenOut = Signal.new() :: Signal.Signal<Colony, string>, -- a wild colony won its own mound back from them
	-- (colony, territoryId -> false if it was under attack), what a colony that goes had to leave behind; in `vacating`
	landFreed = Signal.new() :: Signal.Signal<Colony, { [string]: boolean }>,
	-- (player's colony, territoryId, who held it, how many of their soldiers fell there), just before the "capture" metric.
	-- No holder = its garrison was beaten. Not fired for land that lay open: given up, or left behind by someone who went.
	conquered = Signal.new() :: Signal.Signal<Colony, string, string?, number>,
	protection = Signal.new() :: Signal.Signal<Colony>, -- a new player's protection began, ended or started counting down
	sheltered = Signal.new() :: Signal.Signal<string>, -- (territoryId) from now on it is kept for a new player
	unitKilled = Signal.new() :: Signal.Signal<Colony, string>, -- (killing player's colony, owner of the dead unit)
	eventStarted = Signal.new() :: Signal.Signal<string>,
	eventEnded = Signal.new() :: Signal.Signal<string>,

	asked = Signal.new() :: Signal.Signal<Colony, string, boolean, any>, -- (colony, request, accepted?, what was answered), after every request
	giftOpened = Signal.new() :: Signal.Signal<Colony>, -- the one-time welcome gift
	armySent = Signal.new() :: Signal.Signal<Colony>,
	-- players only: (colony, "sugar" | "amber", amount, negative when spent, the service it came through or a reason)
	wallet = Signal.new() :: Signal.Signal<Colony, string, number, string>,
	purchased = Signal.new() :: Signal.Signal<Colony, string, number>, -- (colony, product or pass key, Robux paid)

	-- (colony), the moment the tutorial is over, played or skipped
	tutorialDone = Signal.new() :: Signal.Signal<Colony>,
	-- Counters for quests, stats and analytics, players only: (colony, metric, amount, arg)
	--   collect(material) build(kind) kill(unit) capture(territoryKind) hold(territoryKind, seconds) earn buy(id)
	--   research(id) play(seconds) allied(seconds) bossDamage roll(queenId) craft(id) donate
	--   spend (Sugar: shop, land, instincts) boss(unit, defeated) drop (amber drop picked up) hourly (quest claimed) trial (run ended) game(id, run ended) wheel(kind of prize) prestige wish(sugar or amber)
	metric = Signal.new() :: Signal.Signal<Colony, string, number, string?>,
	-- The same counters without what could be repeated for ever: a place counts once an hour, soldiers of other players
	-- up to a limit, and "build" not at all. For hourly quests and challenges; HourlyService fires it.
	feat = Signal.new() :: Signal.Signal<Colony, string, number, string?>,
}
