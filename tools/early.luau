-- lune run tools/early [seeds] [minutes]   The first minutes of an eager player who opens every gift, takes the daily prize,
-- plays the Ant Games as soon as they may, claims every goal and types the codes in. What each of them paid, and what the
-- colony has then. `lune run tools/pacing` is the same player without any of that.
local process = require("@lune/process")
local Bot = require("../tests/support/bot")

local GAMES = 6 * 60 -- when most players have the Power for the Ant Games
local TIER = 4

local function short(n)
	return if n < 1e3
		then string.format("%d", n)
		elseif n < 1e6 then string.format("%.1fK", n / 1e3)
		else string.format("%.2fM", n / 1e6)
end

local minutes = tonumber(process.args[2]) or 40
for seed = 1, tonumber(process.args[1]) or 2 do
	local got, colonyOf, spinAt = {}, nil, GAMES
	local source = "selling"
	local function from(name, run)
		local before = source
		source = name
		local ok = run()
		source = before
		return ok
	end
	print(`\nseed {seed}\n   min   Sugar    all so far  income/s  best forager   Amber`)
	Bot.play({
		fresh = true,
		seed = seed,
		hours = minutes / 60,
		marks = { 3, 5, 8, 10, 15, 20, 30, 40, 60 },
		onMark = function(r)
			local all = 0
			for _, n in got do
				all += n
			end
			print(
				string.format(
					"  %4d   %-8s %-10s  %-8s  %-14s %d",
					r.minute,
					short(r.sugar),
					short(all),
					short(r.rate),
					r.best,
					if colonyOf then colonyOf.data.amber else 0
				)
			)
		end,
		onStep = function(h, p, colony, t)
			if colonyOf ~= colony then
				colonyOf = colony
				local give = colony.give
				colony.give = function(self, currency, amount, ...)
					if currency == "sugar" then
						got[source] = (got[source] or 0) + amount
					end
					return give(self, currency, amount, ...)
				end
				colony:set({ "settings", "tutorial" }, 100)
				h:request(p, "Ready")
				h:request(p, "RedeemCode", "FIRSTDIG")
				h:request(p, "RedeemCode", "SUGARRUSH")
			end
			from("play gifts", function()
				for i = 1, 8 do
					h:request(p, "ClaimPlayGift", i)
				end
			end)
			from("daily", function()
				h:request(p, "ClaimDaily")
			end)
			for _, goal in h:shared("Config/Goals").list do
				h:request(p, "ClaimGoal", goal.id)
			end
			local data = colony.data
			if data.groupGift.readyAt > 0 and data.groupGift.readyAt <= h.epoch + h.time then
				local box = if data.groupGift.count == 0 then "first" else "later"
				from("group gift", function()
					local Gift, Economy = h:shared("Config/GroupGift"), h:shared("Logic/Economy")
					colony:set(
						{ "groupGift" },
						{ readyAt = h.epoch + h.time + Gift.WAIT, count = data.groupGift.count + 1 }
					)
					colony:give("sugar", Economy.packSugar(data, Gift[box].sugar, Gift[box].hours))
					if box == "first" then
						for _, prize in Gift.first.prizes do
							if prize.building then
								h:serverModule("Services/BuildingService")
									.addItem(colony, prize.building, 1, true)
							elseif prize.boost then
								h:serverModule("Services/MonetizationService")
									.addBoost(colony, prize.boost, prize.seconds)
							end
						end
					end
				end)
			end
			if t >= spinAt then
				spinAt = t + 25 * 60
				from("wheel", function()
					local Wheel = h:shared("Logic/Wheel")
					local random = Random or require("@lune/roblox").Random
					local roll = function()
						return math.random()
					end
					local slices = Wheel.slices(data, TIER, 40, roll)
					local i = Wheel.draw(slices, roll)
					print(`        wheel: {slices[i].kind} {slices[i].id or ""} {slices[i].amount or ""}`)
					colony:set(
						{ "minigames", "spin" },
						{ game = "ant_race", tier = TIER, slices = slices, index = i }
					)
					h:serverModule("Services/MinigameService").settlePrize(colony)
				end)
			end
		end,
	})
	for name, n in got do
		print(`  {name}: {short(n)}`)
	end
end
