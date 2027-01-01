--!strict
-- Client-side messages between the UI and the world controllers, so neither requires the other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

return {
	-- UI asks the world for something
	place = Signal.new() :: Signal.Signal<string>, -- start placing one `buildingId` from the inventory
	move = Signal.new() :: Signal.Signal<string>, -- start moving building uid
	buyLand = Signal.new() :: Signal.Signal<>, -- show purchasable land chunks
	hammer = Signal.new() :: Signal.Signal<boolean>, -- hammer mode: tapping a building selects it for editing
	cancel = Signal.new() :: Signal.Signal<>, -- leave any world mode
	warCamera = Signal.new() :: Signal.Signal<boolean>, -- overhead view (War Table)
	aim = Signal.new() :: Signal.Signal<string>, -- aim the spell of this crowned queen, from above
	watch = Signal.new() :: Signal.Signal<string?>, -- follow this army from above; nil = the one that is under way
	stall = Signal.new() :: Signal.Signal<string>, -- somebody was sent to this stall and stands there: its prompt hops
	arrived = Signal.new() :: Signal.Signal<Vector3?>, -- the avatar was put somewhere: look where it looks, or this way
	sprint = Signal.new() :: Signal.Signal<>, -- run button: start or stop running

	-- World tells the UI
	sprinting = Signal.new() :: Signal.Signal<boolean>,
	cinema = Signal.new() :: Signal.Signal<boolean>, -- a film is on: the interface is out of the way
	play = Signal.new() :: Signal.Signal<boolean>, -- one of the Ant Games has begun: the yard's interface is hidden meanwhile
	aside = Signal.new() :: Signal.Signal<string, string>, -- a toast that came during one, (kind, text)
	mode = Signal.new() :: Signal.Signal<string?, any?>, -- "place" | "move" | "land" | "hammer" | "spell" | "watch" | nil, detail (e.g. building id)
	selected = Signal.new() :: Signal.Signal<string?>, -- own building uid tapped, nil = deselected
	mutations = Signal.new() :: Signal.Signal<>, -- show the card about what a Mutation Pool does
	ask = Signal.new() :: Signal.Signal<any>, -- a yes/no question over everything, a Popups.Question
	territoryTapped = Signal.new() :: Signal.Signal<string>, -- territory id tapped in the world or war view
	landTapped = Signal.new() :: Signal.Signal<number, number, number, boolean?>, -- chunk x, z, price: UI requests BuyLand; true = asks first

	-- Anyone
	-- The player did something themselves: a request the server accepted, with its first argument, or a convenience that
	-- needs none, such as "label" or "key:home". Config/Tips tells which ones count as learned.
	did = Signal.new() :: Signal.Signal<string, any?>,
	daily = Signal.new() :: Signal.Signal<number, any, number?>, -- a daily reward was claimed: which day, what came out, how many of a star one has
	playGift = Signal.new() :: Signal.Signal<number, any>, -- one of Config/PlayGifts was opened: which one, its haul
	gift = Signal.new() :: Signal.Signal<any>, -- the welcome gift was opened; what was in it
	open = Signal.new() :: Signal.Signal<string?, any?>, -- open a screen by name (nil closes): "shop" "sell" "inventory" "colony" "research" "queens" "craft" "quests" "settings" "premium" "nightMarket" "allies" "games" "prestige"
	game = Signal.new() :: Signal.Signal<string>, -- play this one of the Ant Games, standing at the mound
	walk = Signal.new() :: Signal.Signal<string>, -- "Show me!": start this lesson from Config/Walkthroughs
	offer = Signal.new() :: Signal.Signal<string>, -- Roblox's purchase prompt is about to open for this product or pass key
	track = Signal.new() :: Signal.Signal<string, string>, -- for analytics: "card" or "walk" and what happened, see TrackService
	landBack = Signal.new() :: Signal.Signal<any>, -- show the card about the land that went free; given to it: what to do when it is closed
	groupGift = Signal.new() :: Signal.Signal<any>, -- what the gift beside the gate held; nil = show what it asks for
	toast = Signal.new() :: Signal.Signal<string, string>, -- (kind, text), same kinds as the Toast remote, and "trophy"
	tune = Signal.new() :: Signal.Signal<string?>, -- the music of the game being played: "race" for music_race; nil = the yard's again
	sound = Signal.new() :: Signal.Signal<string, number?>, -- a name from SoundController's list, and its pitch
	soundAt = Signal.new() :: Signal.Signal<string, Vector3>, -- the same, somewhere in the world
}
