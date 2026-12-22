-- A sensible greedy player for 60 virtual minutes. Prints the curve and fails when pacing drifts far from the targets.
local Harness = require("../harness")
local WAR =
	{ "UnitService", "TerritoryService", "ArmyService", "EventService", "WorldService", "LeaderboardService" }

local MARKS = { 5, 10, 20, 40, 60 }

local function play(seed)
	local h = Harness.new({ seed = seed })
	local services = h:service("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
	for _, name in WAR do
		local module = services:FindFirstChild(name)
		if module then
			module:Destroy()
		end
	end
	h:runScripts("server")
	h:advance(0.1)
	local Buildings = h:shared("Config/Buildings")
	local Materials = h:shared("Config/Materials")
	local Research = h:shared("Config/Research")
	local Grid = h:shared("Logic/Grid")
	local Economy = h:shared("Logic/Economy")
	local p = h:join("Bot", 1)
	h:advance(1)
	local colony = h:serverModule("Services/ColonyService").get(p)
	local data = colony.data
	local started = h.time

	local function income(def)
		return if def.material then def.rate / 10 * Materials.byId[def.material].price else 0
	end
	-- Tile map of the plot: nil = not owned, "" = free, otherwise a building uid. Rebuilt when the layout changes.
	local tiles, freeSpots, sites, layout = {}, {}, {}, ""
	local function survey()
		local count = 0
		for _ in data.buildings do
			count += 1
		end
		for _ in data.land do
			count += 1
		end
		local key = `{data.nextUid} {count}`
		if key == layout then
			return
		end
		tiles, freeSpots, sites, layout = {}, {}, {}, key
		for z = 0, 63 do
			for x = 0, 63 do
				tiles[z * 64 + x] = if data.land[Grid.chunkKey(x, z)] then "" else nil
			end
		end
		for uid, b in data.buildings do
			local size = Buildings.get(b.id).size
			for z = b.z, b.z + size[2] - 1 do
				for x = b.x, b.x + size[1] - 1 do
					tiles[z * 64 + x] = uid
				end
			end
		end
	end
	-- Calls visit(uid or "") for each tile of a footprint; false when it leaves the land or visit objects.
	local function footprint(x, z, w, d, visit)
		if x + w > 64 or z + d > 64 then
			return false
		end
		for tz = z, z + d - 1 do
			for tx = x, x + w - 1 do
				local tile = tiles[tz * 64 + tx]
				if not tile or not visit(tile) then
					return false
				end
			end
		end
		return true
	end
	local function isFree(tile)
		return tile == ""
	end
	local function spot(def)
		survey()
		local w, d = def.size[1], def.size[2]
		local key = w * 100 + d
		if freeSpots[key] == nil then
			freeSpots[key] = false
			for z = 0, 62, 2 do
				for x = 0, 62, 2 do
					if not freeSpots[key] and footprint(x, z, w, d, isFree) then
						freeSpots[key] = { x, z }
					end
				end
			end
		end
		local found = freeSpots[key]
		if found then
			return found[1], found[2]
		end
		return nil
	end
	-- Cheapest place to clear for a bigger forager. Homes and specials stay.
	local function clearing(def)
		survey()
		local w, d = def.size[1], def.size[2]
		local key = w * 100 + d
		if sites[key] == nil then
			local best = false
			for z = 0, 62, 2 do
				for x = 0, 62, 2 do
					local lost, uids = 0, {}
					local ok = footprint(x, z, w, d, function(uid)
						if uid ~= "" and not table.find(uids, uid) then
							local other = data.buildings[uid]
							lost += if other.built and Buildings.get(other.id).material
								then income(Buildings.get(other.id))
								else math.huge
							table.insert(uids, uid)
						end
						return lost < (if best then best.lost else math.huge)
					end)
					if ok and #uids > 0 then
						best = { x = x, z = z, uids = uids, lost = lost }
					end
				end
			end
			sites[key] = best
		end
		return sites[key]
	end
	local function landOption()
		for cz = 0, 7 do
			for cx = 0, 7 do
				if Grid.canBuyChunk(data.land, cx, cz) then
					return cx, cz, Grid.chunkPrice(data.land, 1)
				end
			end
		end
		return nil
	end
	local log = { firstBuy = nil, bought = 0, longestWait = 0, marks = {}, reach = {} }
	local lastBuy = 0

	local function place(def)
		local x, z = spot(def)
		return x ~= nil and (h:request(p, "Place", def.id, x, z, 0))
	end
	local function buy(def, site)
		if not h:request(p, "BuyItem", def.id, 1) then
			return false
		end
		local at = h.time - started
		log.firstBuy = log.firstBuy or at
		if at < 600 then
			log.bought += 1
			log.longestWait = math.max(log.longestWait, at - lastBuy)
		end
		lastBuy = at
		if site then
			h:request(p, "Place", def.id, site.x, site.z, 0)
		else
			place(def)
		end
		return true
	end

	local WANTED = { digger_den = true, granary = true, scent_marker_work = true }
	local LEARN = {
		"forage_1",
		"crowd_1",
		"dig_1",
		"trade_1",
		"luck_1",
		"crates_1",
		"forage_2",
		"crowd_2",
		"cheap_land",
		"trade_2",
		"dig_2",
	}

	-- Returns true when it did something and wants to go again right away.
	local function decide(rate)
		for id, n in data.inventory do -- anything bought but not yet placed
			local def = Buildings.get(id)
			if n > 0 and def.kind ~= "decor" and place(def) then
				return true
			end
		end
		for _, id in LEARN do
			local def = Research.byId[id]
			if
				not data.research.done[id]
				and not data.research.active[id]
				and next(data.research.active) == nil
				and def.cost < data.sugar * 0.5
			then
				if h:request(p, "StartResearch", id) then
					return true
				end
			end
		end
		if #data.digQueue >= data.derived.diggers + 3 then
			return false
		end
		local jobs, homes, housed = {}, {}, 0
		for uid, b in data.buildings do
			local def = Buildings.get(b.id)
			if def.material then
				table.insert(jobs, { uid = uid, income = income(def), built = b.built })
			elseif def.workers then
				housed += def.workers
				table.insert(homes, { uid = uid, workers = def.workers, built = b.built })
			end
		end
		table.sort(jobs, function(a, b)
			return a.income < b.income
		end)
		table.sort(homes, function(a, b)
			return a.workers < b.workers
		end)
		-- Every option scored in seconds of payback; the best one within two minutes' income wins, saving up if needed.
		local cap = data.derived.workerCap
		local workers = math.min(housed, cap)
		local cx, cz, landPrice = landOption()
		local average = rate / math.max(1, #jobs)
		local best = { score = math.huge }
		local function consider(score, cost, run)
			if score < best.score and cost <= data.sugar + rate * 120 then
				best = { score = score, cost = cost, run = run }
			end
		end
		for _, item in data.shop.items do
			local def = Buildings.get(item.id)
			if item.stock < 1 or def.cost <= 0 or Economy.room(data, def) < 1 then
				continue
			end
			local fits = spot(def) ~= nil
			local area = def.size[1] * def.size[2]
			local land = if fits then 0 elseif cx then landPrice * area / 64 else math.huge
			local function add()
				if fits then
					return buy(def)
				end
				return (h:request(p, "BuyLand", cx, cz))
			end
			local function swaps(old)
				if not old or not old.built then
					return false
				end
				local size = Buildings.get(data.buildings[old.uid].id).size
				return fits or (size[1] >= def.size[1] and size[2] >= def.size[2])
			end
			local price = if fits then def.cost else math.max(def.cost, landPrice or math.huge)
			if WANTED[def.id] then
				if def.cost < data.sugar * 0.7 then
					consider(1, price, add)
				end
			elseif def.workers and housed < cap then
				local extra = math.min(def.workers, cap - housed)
				if #jobs >= workers then
					consider((def.cost + land) / (extra * math.max(1.8, average)), price, add)
				end
				if swaps(homes[1]) and def.workers > homes[1].workers and #jobs >= workers then
					local gain = (def.workers - homes[1].workers) * math.max(1.8, average)
					consider(def.cost / gain, def.cost, function()
						return h:request(p, "SellBuilding", homes[1].uid) and buy(def)
					end)
				end
			elseif def.material then
				if #jobs < workers then
					consider((def.cost + land) / income(def), price, add)
				end
				local site = def.cost <= data.sugar + rate * 120 and clearing(def)
				if site and income(def) > site.lost then
					consider(def.cost / (income(def) - site.lost), def.cost, function()
						for _, uid in site.uids do
							h:request(p, "SellBuilding", uid)
						end
						return buy(def, site)
					end)
				end
				if #jobs >= workers and income(def) > jobs[1].income and (fits or cx) then
					consider((def.cost + land) / (income(def) - jobs[1].income), price, function()
						return (not fits or h:request(p, "SellBuilding", jobs[1].uid)) and add()
					end)
				end
			end
		end
		if best.run and best.cost <= data.sugar then
			return best.run()
		end
		return false
	end

	-- The war side is switched off here, so its sale bonus is fed in on a modest schedule:
	-- camps and garrisons first, a Dew Well later. Extra workers are left out.
	local conquests = { { 5, 0.05 }, { 10, 0.15 }, { 18, 0.05 }, { 22, 0.15 }, { 32, 0.15 }, { 45, 0.2 } }
	local captured = 0

	local cheapest = {} -- cheapest forager of each rarity
	for _, def in Buildings.list do
		if def.kind == "forager" then
			cheapest[def.rarity] = math.min(cheapest[def.rarity] or math.huge, def.cost)
		end
	end

	local mark = 1
	while mark <= #MARKS do
		if h.time - started >= MARKS[mark] * 60 then
			local foragers, rate, best = 0, 0, ""
			local top = -1
			for uid, o in data.derived.output do
				local def = Buildings.get(data.buildings[uid].id)
				foragers += 1
				rate += o.rate * Materials.byId[def.material].price * data.derived.incomeMult
				if def.order > top and def.kind == "forager" then
					top, best = def.order, def.id
				end
			end
			local n, chunks = 0, 0
			for _ in data.buildings do
				n += 1
			end
			for _ in data.land do
				chunks += 1
			end
			log.marks[MARKS[mark]] =
				{ sugar = data.sugar, rate = rate, buildings = n, workers = data.derived.workers }
			print(
				string.format(
					"  bot %2d min: sugar %-11.0f income/s %-9.1f buildings %-3d workers %-3d/%d staffed %-3d best %s, land %d, digging %d",
					MARKS[mark],
					data.sugar,
					rate,
					n,
					data.derived.workers,
					data.derived.workerCap,
					foragers,
					best,
					chunks,
					#data.digQueue
				)
			)
			mark += 1
		end
		local bonus = 0
		for _, c in conquests do
			if h.time - started >= c[1] * 60 then
				bonus += c[2]
			end
		end
		if bonus ~= captured then
			captured = bonus
			colony:setSource("territories", { { stat = "income", op = "pct", value = bonus } })
		end
		h:request(p, "CollectAll")
		h:request(p, "Sell")
		local rate = 0
		for uid, o in data.derived.output do
			rate += o.rate * Materials.byId[Buildings.get(data.buildings[uid].id).material].price * data.derived.incomeMult
		end
		for rarity, cost in cheapest do
			if rate * 180 >= cost and not log.reach[rarity] then
				log.reach[rarity] = (h.time - started) / 60
			end
		end
		for _ = 1, 6 do
			if not decide(rate) then
				break
			end
		end
		h:advance(if h.time - started < 600 then 5 else 20, 1)
	end
	h:assertClean()
	return log
end

return {
	["a greedy player meets the pacing targets"] = function(t)
		local log = play(3)
		local parts = {}
		for _, rarity in { "Uncommon", "Rare", "Epic" } do
			table.insert(parts, string.format("%s %.1f min", rarity, log.reach[rarity] or math.huge))
		end
		print(
			`  forager within 3 minutes of income: {table.concat(parts, ", ")}; bought in 10 min: {log.bought}`
		)
		t.ok(log.firstBuy < 10, "first purchase within seconds")
		t.ok(log.bought >= 20, "a purchase about every 30 s early on")
		t.ok(log.longestWait <= 90, "never a long wait early on")
		local rare, epic = log.reach.Rare or math.huge, log.reach.Epic or 90
		t.ok(rare > 10 and rare < 28, "Rare around 15-25 minutes")
		t.ok(epic > 40, "Epic not before 40 minutes")
		t.ok(log.marks[60].rate * 600 > 1e6, "Epic in sight after an hour")
	end,
}
