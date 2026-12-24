-- lune run tools/pacing [seeds]   How a sensible player's colony grows over a day, sleeping through part of it.
-- Read it after changing any price, rate or time in src/shared/Config.
local process = require("@lune/process")
local Bot = require("../tests/support/bot")

-- Hours on the clock with the game open: an evening, a night's sleep, and the next day in pieces.
local VISITS = { { 0, 3 }, { 3.5, 6 }, { 6.5, 8.5 }, { 16.5, 19 }, { 20, 24 } }
local MARKS = { 5, 10, 20, 30, 45, 60, 90, 120, 180, 240, 300, 360, 480, 1020, 1140, 1260, 1440 }
local FIRSTS = { "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
local WALL = 40 * 60 -- longest acceptable time without a purchase, played

local SUFFIX = { "", "K", "M", "B", "T", "Qa" }
local function short(n)
	local i = if n < 1000 then 0 else math.min(5, math.floor(math.log10(n) / 3))
	return string.format("%.3g%s", n / 1000 ^ i, SUFFIX[i + 1])
end
local function hours(seconds)
	return string.format("%d:%02d", seconds // 3600, seconds % 3600 // 60)
end

local bad = false
for seed = 1, tonumber(process.args[1]) or 3 do
	print(
		`\nseed {seed}\n  clock  played  sugar    income/s  workers  staffed  land  digs  goods/s  best forager`
	)
	local log = Bot.play({
		fresh = true,
		seed = seed,
		hours = 24,
		visits = VISITS,
		marks = MARKS,
		onMark = function(r)
			print(
				string.format(
					"  %5s  %5s   %-8s %-9s %3d/%-4d %4d     %3d   %3d   %5.1f    %s",
					hours(r.minute * 60),
					hours(r.played * 60),
					short(r.sugar),
					short(r.rate),
					r.workers,
					r.workerCap,
					r.staffed,
					r.land,
					r.digging,
					r.units,
					r.best
				)
			)
		end,
	})
	local parts = {}
	for _, rarity in FIRSTS do
		local first = log.first[rarity .. " forager"]
		table.insert(
			parts,
			`{rarity} {if first then `{hours(first.at)} ({hours(first.played)} played)` else "-"}`
		)
	end
	print(`  first forager bought: {table.concat(parts, ", ")}`)
	-- the longest dry spell in the first eight hours of play, and after them
	local last, gap, at, late = 0, 0, 0, 0
	for _, b in log.buys do
		if b.played - last > gap and b.played <= 8 * 3600 then
			gap, at = b.played - last, b.played
		elseif b.played > 8 * 3600 then
			late = math.max(late, b.played - last)
		end
		last = b.played
	end
	print(`  longest wait between purchases: {hours(gap)} ending {hours(at)} played; later: {hours(late)}`)
	bad = bad or gap > WALL
end
process.exit(if bad then 1 else 0)
