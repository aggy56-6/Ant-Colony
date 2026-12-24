-- lune run tools/queens [players]    Days until the first queen of each rarity, by the rules in Logic/Court.
-- Run it after changing chances, Royal Favour, refunds or what Amber pays (tools/amber). Aim for the active player: Epic
-- in days, Legendary in 1 to 2 weeks, Mythic in a month, Secret in 2, Divine in 3 to 4, Titan in 6 to 9, a year at most.
local process = require("@lune/process")
local Harness = require("../tests/harness")
local h = Harness.new({})
local Court, Pick = h:shared("Logic/Court"), h:shared("Logic/Pick")
local Queens, Rarity = h:shared("Config/Queens"), h:shared("Config/Rarity")
local COST = h:shared("Config/Game").QUEEN_ROLL_COST

local PLAYERS = tonumber(process.args[1]) or 400
local SPENT = 2 / 3 -- of the Amber goes to queens
local REFUNDED = 0.5 -- of the guests who are here already
-- Free Amber a day from tools/amber; the days on which the two luck researches are done
local KINDS = {
	{ name = "active, 4 h a day", amber = 450, luck = { 7, 21 } },
	{ name = "casual, 1 h a day", amber = 180, luck = { 21, 60 } },
}
local LAST = 3000 -- days

math.randomseed(7)
for _, kind in KINDS do
	local first = {}
	local invites, paid, back = 0, 0, 0
	for _, rarity in Rarity.order do
		first[rarity] = {}
	end
	for _ = 1, PLAYERS do
		local owned, met, missing = {}, {}, #Rarity.order
		local amber, rolls, day = COST, 0, 0 -- the first one is free
		while missing > 0 and day < LAST do
			day += 1
			amber += kind.amber * SPENT
			local luck = 1
				+ (if day >= kind.luck[1] then 0.25 else 0)
				+ (if day >= kind.luck[2] then 0.5 else 0)
			while amber >= COST do
				amber -= COST
				local chances = Court.chances(rolls, luck, owned)
				local queen = Pick.weighted(Queens.list, function(q)
					return chances[q.id]
				end, math.random())
				rolls += 1
				invites += 1
				paid += COST
				local copies = owned[queen.id] or 0
				if copies >= Queens.LEVELS or copies > 0 and math.random() < REFUNDED then
					local refund = Court.refund(queen, COST)
					amber += refund
					back += refund
				else
					owned[queen.id] = copies + 1
				end
				if not met[queen.rarity] then
					met[queen.rarity] = true
					missing -= 1
					table.insert(first[queen.rarity], { day = day, rolls = rolls })
				end
			end
		end
	end
	print(
		string.format(
			"\n%s: %d Amber a day, %.0f%% on queens, %.0f%% of that comes back",
			kind.name,
			kind.amber,
			SPENT * 100,
			back / paid * 100
		)
	)
	print("  first ...    median day   90% by day   latest day   median invites")
	for _, rarity in Rarity.order do
		local list = first[rarity]
		table.sort(list, function(a, b)
			return a.day < b.day
		end)
		local n = #list
		print(
			string.format(
				"  %-10s %12d %12d %12d %16d",
				rarity,
				list[math.ceil(n / 2)].day,
				list[math.ceil(n * 0.9)].day,
				list[n].day,
				list[math.ceil(n / 2)].rolls
			)
		)
	end
end
