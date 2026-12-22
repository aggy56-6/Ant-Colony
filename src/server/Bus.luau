--!strict
-- Server-side events between services. A service may require services listed before it in Main.server; anything
-- that has to travel the other way goes through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
type Colony = any -- ColonyService.Colony; `any` avoids a cyclic require

return {
	joined = Signal.new() :: Signal.Signal<Colony>, -- profile loaded, plot assigned, before the client is ready
	ready = Signal.new() :: Signal.Signal<Colony>, -- client has its first snapshot; safe to send Toast/Effect/Units
	leaving = Signal.new() :: Signal.Signal<Colony>, -- still loaded; write anything that must be saved, do not yield
	left = Signal.new() :: Signal.Signal<Colony, boolean>, -- after the last save; true when it is durable. May yield
	modifiers = Signal.new() :: Signal.Signal<Colony>, -- the colony's modifier stack changed

	itemGained = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, buildingId) entered the stash
	buildingsChanged = Signal.new() :: Signal.Signal<Colony>, -- any building placed, moved, finished or removed
	buildingFinished = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, uid)
	buildingRemoved = Signal.new() :: Signal.Signal<Colony, string>,
	researchDone = Signal.new() :: Signal.Signal<Colony, string>, -- (colony, researchId)
	territoryChanged = Signal.new() :: Signal.Signal<string, string?, string?>, -- (territoryId, newOwnerId, oldOwnerId)
	unitKilled = Signal.new() :: Signal.Signal<Colony, string>, -- (killer, owner of the dead unit; a user id for players)
	eventStarted = Signal.new() :: Signal.Signal<string>,
	eventEnded = Signal.new() :: Signal.Signal<string>,

	giftOpened = Signal.new() :: Signal.Signal<Colony>, -- the one-time welcome gift
	armySent = Signal.new() :: Signal.Signal<Colony>,

	-- Counters for quests, stats and analytics: (colony, metric, amount, arg)
	--   collect(material) build(kind) kill(unit) capture(territoryKind) hold(territoryKind, seconds) earn buy(id)
	--   research(id) play(seconds) allied(seconds) bossDamage roll(queenId) craft(id) donate
	metric = Signal.new() :: Signal.Signal<Colony, string, number, string?>,
}
