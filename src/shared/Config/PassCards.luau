--!strict
-- The small card that suggests a pass now and then: which one fits what the player has just been through, and how rarely
-- it may come. Only the client reads this; when each was shown is saved in one short setting. No countdowns, no
-- discounts: it says what the pass does, and an X puts it away.
local Types = require(script.Parent.Parent.Types)

-- What happened in this visit: times something was done (requests by name), seconds something went on, and
-- "full" = a good reached its limit, "away" = the ants had to stop while the player was gone.
export type Seen = { [string]: number }
export type Card = {
	pass: string, -- key in Config/Shop
	code: string, -- one capital in the save (small letters are digits there): never reuse or change one
	text: string,
	early: boolean?, -- right for somebody who has just come back
	ready: (me: Types.PlayerState, seen: Seen) -> boolean,
}

local PassCards = {
	PLAYED = 900, -- seconds of play in all before the very first
	FIRST = 900, -- of a visit before its first one,
	EARLY = 60, -- or this many for an `early` one
	GAP = 1200, -- between two
	MOST = 3, -- in one visit
	DAYS = 6, -- before the same one comes again
	CALM = 4, -- nothing else may have been going on for so long
	SHOW = 20, -- on the screen
	READ = 4, -- on the screen that count as shown
	SETTING = "passCards", -- when each was shown
	SWITCH = "offers", -- the switch in the settings
}

local function has(name: string, least: number): (Types.PlayerState, Seen) -> boolean
	return function(_, seen)
		return (seen[name] or 0) >= least
	end
end

-- The closest fit first
PassCards.list = {
	{
		pass = "night_shift",
		code = "N",
		text = "Your ants ran out of room while you were away. Night Shift doubles it!",
		early = true,
		ready = has("away", 1),
	},
	{
		pass = "auto_collect",
		code = "C",
		text = "Your stores keep filling up. Haulers can empty your foragers for you!",
		ready = has("full", 2),
	},
	{
		pass = "auto_sell",
		code = "S",
		text = "Sold again! Your goods could sell by themselves, at the price you like.",
		ready = has("Sell", 4),
	},
	{
		pass = "fast_dig",
		code = "D",
		text = "So much to dig! Fast Diggers build everything twice as fast.",
		ready = has("digging", 90),
	},
	{
		pass = "fast_mind",
		code = "M",
		text = "A long lesson! Quick Minds make every skill take half the time.",
		ready = has("learning", 90),
	},
	{
		pass = "double_workers",
		code = "W",
		text = "Your foragers need more workers. Bigger Clutches hatch twice as many!",
		ready = has("shorthanded", 180),
	},
	{
		pass = "swift",
		code = "L",
		text = "That was a long walk! Swift Legs carry you half again as fast.",
		ready = has("walked", 300),
	},
	{
		pass = "extra_queen",
		code = "Q",
		text = "Every throne is taken. A third one lets another queen help!",
		ready = function(me)
			local met = 0
			for _ in me.queens.met do
				met += 1
			end
			return me.derived.queenSlots >= 2
				and #me.queens.equipped >= me.derived.queenSlots
				and met > #me.queens.equipped
		end,
	},
	{
		pass = "custom_colony",
		code = "F",
		text = "Nice flag! Want to give your colony a name of your own too?",
		ready = has("SetIdentity", 1),
	},
	{
		pass = "double_speed",
		code = "B",
		text = "You sell faster than your ants gather. Busy Foragers work twice as fast!",
		ready = function(_, seen)
			return (seen.Sell or 0) >= 3 and (seen.full or 0) == 0
		end,
	},
	{
		pass = "double_sugar",
		code = "X",
		text = "You sell a lot! With Double Sugar every sale pays twice as much.",
		ready = has("Sell", 8),
	},
} :: { Card }

-- Two days are one step, and two hex digits hold it: enough to tell "lately" from "long ago", short enough for a setting.
local STEP = 2 * 86400
local function stepOf(now: number): number
	return now // STEP % 256
end
function PassCards.lately(saved: string, code: string, now: number): boolean
	local at = saved:match(code .. "(%x%x)")
	return at ~= nil and (stepOf(now) - (tonumber(at, 16) :: number)) % 256 < PassCards.DAYS * 86400 / STEP
end
function PassCards.note(saved: string, code: string, now: number): string
	return saved:gsub(code .. "%x%x", "") .. code .. string.format("%02x", stepOf(now))
end

-- The one to show now. `early`: the visit has only just begun.
function PassCards.pick(
	me: Types.PlayerState,
	seen: Seen,
	saved: string,
	now: number,
	early: boolean,
	onSale: (string) -> boolean
): Card?
	for _, card in PassCards.list do
		if
			(card.early or not early)
			and not me.passes[card.pass]
			and onSale(card.pass)
			and not PassCards.lately(saved, card.code, now)
			and card.ready(me, seen)
		then
			return card
		end
	end
	return nil
end
return PassCards
