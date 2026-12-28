--!strict
-- What a player learns in their first fights for wild land, once the tutorial is over: that more bugs come while the flag
-- goes up, and what to do when the whole army has fallen. Controllers/WarController shows the cards.
local Types = require(script.Parent.Parent.Types)

local WarLessons = {
	SHOWN = "warCards", -- the setting: a letter for each card shown
	WAVE = "w",
	BEATEN = "b",
	MOST = 2, -- times the question after a defeat is asked, ever
	-- seconds
	FRESH = 10, -- the card about a wave comes no later than this
	WAIT = 40, -- the question waits so long for a quiet moment
	READ = 9, -- a card that only says something stays
	WATCH = 12, -- the offer to watch an army on its way to a wild colony's mound
	ASK = 25, -- no answer for so long means: keep attacking
}

-- Somebody who has never taken more than a camp.
function WarLessons.early(me: Types.PlayerState): boolean
	return (me.stats.capture or 0) <= (me.stats["capture:TwigCamp"] or 0)
end

-- After a retreat. `need` = what it takes to win there, as the war room says it.
function WarLessons.advice(power: string, need: string, enough: boolean): string
	return if enough
		then "Build more barracks to get more soldiers. Then try again!"
		else `Build more barracks! Your power is {power}. This place needs {need}.`
end
return WarLessons
