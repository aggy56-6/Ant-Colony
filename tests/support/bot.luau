-- A sensible, greedy player for pacing tests and tools/pacing: collects, sells, and always goes for the purchase that
-- pays for itself soonest. It ignores queens, Amber, quests, crafting, markers and passes, so real players do a bit better.
-- The war side is switched off; what holding land is worth is fed in on a modest schedule instead.
local Harness = require("../harness")

local WAR = {
	"RivalService", -- a war of its own
	"UnitService",
	"ProtectionService", -- it needs the units
	"RaidService",
	"SpoilsService",
	"TerritoryService",
	"LandService",
	"ArmyService",
	"EventService",
	"BotService",
	"WorldService",
	"LeaderboardService",
	"DevService",
	"AdminService",
	"TrialService", -- it copies the army
	"SpellService", -- it strikes soldiers
}
-- Minutes into a visit, sale bonus, workers: camps and garrisons first, a Dew Well and a Stump Fort later.
local CONQUESTS = {
	{ 5, 0.05, 10 },
	{ 10, 0.15, 20 },
	{ 18, 0.05, 10 },
	{ 22, 0.15, 20 },
	{ 32, 0.15, 30 },
	{ 45, 0.2, 40 },
}
local ESSENTIALS = { digger_den = true, granary = true }
local SKIP_RESEARCH = { Swarm = true } -- bought on the side by a real player, for small change

local Bot = {}

local function boot(options)
	local h = Harness.new(options)
	local services = h:service("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
	for _, name in WAR do
		local module = services:FindFirstChild(name)
		if module then
			module:Destroy()
		end
	end
	h:runScripts("server")
	h:advance(0.1)
	return h
end

-- options.seed
-- options.visits   { { start, stop } } in hours on the clock; default: one endless visit
-- options.hours    when to stop, on the clock
-- options.marks    minutes on the clock at which onMark(row) is called
-- options.onMark
-- options.onStep   called with (harness, player, colony, seconds played in this visit) after every round of decisions
-- options.workers  false leaves out the workers that come with land
-- Returns { marks = { [minute] = row }, buys = { { at, played, kind, id, rarity, cost } }, reach, first, longest }
function Bot.play(options)
	local visits = options.visits or { { 0, options.hours } }
	local h = boot({ seed = options.seed })
	local Buildings = h:shared("Config/Buildings")
	local Materials = h:shared("Config/Materials")
	local Research = h:shared("Config/Research")
	local Grid = h:shared("Logic/Grid")
	local Economy = h:shared("Logic/Economy")

	local born = h.epoch + h.time
	local p, colony, data
	local loginAt, played, landWorkers, landIncome = 0, 0, 0, 0
	local function clock()
		return h.epoch + h.time - born
	end
	local function login()
		p = h:join("Bot", 1)
		h:advance(1)
		colony = h:serverModule("Services/ColonyService").get(p)
		data = colony.data
		loginAt, landWorkers, landIncome = clock(), 0, 0
	end
	local function sleepUntil(at)
		h:leave(p)
		h:advance(5)
		h:assertClean()
		h = boot({ stores = h.stores, seed = options.seed + 1, epoch = born + at })
		login()
	end
	login()

	local log = { marks = {}, buys = {}, reach = {}, first = {}, longest = 0, longestAt = 0 }
	local lastBuy = 0
	local rate = 0 -- sugar per second right now
	local function bought(kind, id, rarity, cost)
		local now = played + clock() - loginAt
		if #log.buys == 0 or cost >= rate * 20 or kind == "research" then
			if now - lastBuy > log.longest then
				log.longest, log.longestAt = now - lastBuy, now
			end
			lastBuy = now
		end
		table.insert(
			log.buys,
			{ at = clock(), played = now, kind = kind, id = id, rarity = rarity, cost = cost }
		)
		local first = `{rarity or ""} {kind}`
		log.first[first] = log.first[first] or { at = clock(), played = now, id = id }
	end

	local function income(def)
		return if def.material then def.rate / 10 * Materials.byId[def.material].price else 0
	end

	---------------------------------------------------------------- where things fit

	-- Tile map of the plot: nil = not owned, "" = free, otherwise a building uid. Rebuilt when the layout changes.
	local tiles, freeSpots, sites, layout = {}, {}, {}, ""
	local function survey()
		local count = 0
		for _ in data.buildings do
			count += 1
		end
		for _ in data.land do
			count += 100
		end
		local key = `{data.nextUid} {count}`
		if key == layout then
			return
		end
		tiles, freeSpots, sites, layout = {}, {}, {}, key
		for z = 0, 95 do
			for x = 0, 95 do
				tiles[z * 96 + x] = if data.land[Grid.chunkKey(x, z)] then "" else nil
			end
		end
		for uid, b in data.buildings do
			local size = Buildings.get(b.id).size
			for z = b.z, b.z + size[2] - 1 do
				for x = b.x, b.x + size[1] - 1 do
					tiles[z * 96 + x] = uid
				end
			end
		end
	end
	-- Calls visit(uid or "") for each tile of a footprint; false when it leaves the land or visit objects.
	local function footprint(x, z, w, d, visit)
		if x + w > 96 or z + d > 96 then
			return false
		end
		for tz = z, z + d - 1 do
			for tx = x, x + w - 1 do
				local tile = tiles[tz * 96 + tx]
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
			for z = 0, 94, 2 do
				for x = 0, 94, 2 do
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
	-- Cheapest place to clear for a bigger building. Unfinished sites and utility buildings stay; homes may only make
	-- way for better homes.
	local function clearing(def)
		survey()
		local w, d = def.size[1], def.size[2]
		local key = `{w} {d} {def.kind}`
		if sites[key] == nil then
			local best = false
			for z = 0, 94, 2 do
				for x = 0, 94, 2 do
					local lost, beds, uids = 0, 0, {}
					local ok = footprint(x, z, w, d, function(uid)
						if uid ~= "" and not table.find(uids, uid) then
							local other = data.buildings[uid]
							local old = Buildings.get(other.id)
							if other.built and old.material then
								lost += income(old)
							elseif other.built and old.workers and def.workers then
								beds += old.workers
							else
								lost = math.huge
							end
							table.insert(uids, uid)
						end
						return lost + beds < (if best then best.lost + best.beds else math.huge)
					end)
					if ok and #uids > 0 then
						best = { x = x, z = z, uids = uids, lost = lost, beds = beds }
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
					return cx, cz, Grid.chunkPrice(data.land, data.derived.landMult)
				end
			end
		end
		return nil
	end

	---------------------------------------------------------------- choices

	local function place(def)
		local x, z = spot(def)
		return x ~= nil and (h:request(p, "Place", def.id, x, z, 0))
	end
	local function buy(def, site)
		if not h:request(p, "BuyItem", def.id, 1) then
			return false
		end
		bought(def.kind, def.id, def.rarity, def.cost)
		if site then
			for _, uid in site.uids do
				h:request(p, "SellBuilding", uid)
			end
			h:request(p, "Place", def.id, site.x, site.z, 0)
		else
			place(def)
		end
		return true
	end
	local function buyLand(cx, cz, price)
		if h:request(p, "BuyLand", cx, cz) then
			bought("land", "land", nil, price)
			return true
		end
		return false
	end

	local LEARN = {}
	for _, def in Research.list do
		if not SKIP_RESEARCH[def.branch] then
			table.insert(LEARN, def)
		end
	end
	table.sort(LEARN, function(a, b)
		return a.cost < b.cost
	end)
	local function study()
		local running = 0
		for _ in data.research.active do
			running += 1
		end
		if running >= data.derived.researchSlots then
			return false
		end
		for _, def in LEARN do
			local open = not data.research.done[def.id] and not data.research.active[def.id]
			for _, id in def.requires do
				open = open and data.research.done[id] == true
			end
			if open and def.cost < data.sugar * 0.5 then
				if h:request(p, "StartResearch", def.id) then
					bought("research", def.id, nil, def.cost)
					return true
				end
			end
		end
		return false
	end

	-- Returns true when it did something and wants to go again right away.
	local function decide()
		for id, n in data.inventory do -- anything bought but not yet placed
			local def = Buildings.get(id)
			if n > 0 and def.kind ~= "decor" and place(def) then
				return true
			end
		end
		if study() then
			return true
		end
		if #data.digQueue >= data.derived.diggers + 6 then
			return false
		end
		local jobs, homes, housed, wanted = {}, {}, 0, 0
		for uid, b in data.buildings do
			local def = Buildings.get(b.id)
			if def.material then
				wanted += def.jobs
				table.insert(jobs, { uid = uid, each = income(def) / def.jobs, built = b.built })
			elseif def.workers then
				housed += def.workers
				table.insert(homes, { uid = uid, workers = def.workers, built = b.built })
			end
		end
		table.sort(jobs, function(a, b)
			return a.each < b.each
		end)
		table.sort(homes, function(a, b)
			return a.workers < b.workers
		end)
		-- Every option scored in seconds of payback; the best one the player is willing to save for wins.
		local patience = rate * math.clamp(played / 6, 120, 1800)
		local cap = data.derived.workerCap - landWorkers
		local workers = math.min(housed, cap) + landWorkers
		local cx, cz, landPrice = landOption()
		-- what one more worker, or one job of a better kind, brings in
		local average = math.max(0.9, rate / data.derived.incomeMult / math.max(1, data.derived.employed))
		local best = { score = math.huge }
		local function consider(score, cost, run)
			if score < best.score and cost <= data.sugar + patience then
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
			local land = if fits then 0 elseif cx then landPrice * area / 96 else math.huge
			local function add()
				if fits then
					return buy(def)
				end
				return buyLand(cx, cz, landPrice)
			end
			local price = if fits then def.cost else math.max(def.cost, landPrice or math.huge)
			local reachable = def.cost <= data.sugar + patience
			if ESSENTIALS[def.id] then
				if def.cost < data.sugar * 0.7 then
					consider(1, price, add)
				end
			elseif def.workers and wanted >= workers then
				if housed < cap then
					consider((def.cost + land) / (math.min(def.workers, cap - housed) * average), price, add)
				end
				-- Denser homes: more workers while the cap allows, otherwise room for foragers.
				local site = reachable and not fits and clearing(def)
				if site then
					local gain = math.min(def.workers - site.beds, cap - housed) * average - site.lost
					if gain > 0 then
						consider(def.cost / gain, def.cost, function()
							return buy(def, site)
						end)
					end
				end
			elseif def.material then
				if wanted < workers then
					local crew = math.min(1, (workers - wanted) / def.jobs)
					consider((def.cost + land) / (income(def) * crew), price, add)
				end
				local site = reachable and clearing(def)
				if site and income(def) > site.lost then
					consider(def.cost / (income(def) - site.lost), def.cost, function()
						return buy(def, site)
					end)
				end
				if
					wanted >= workers
					and #jobs > 0
					and income(def) / def.jobs > jobs[1].each
					and jobs[1].built
					and (fits or cx)
				then
					consider((def.cost + land) / (income(def) - jobs[1].each * def.jobs), price, function()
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

	---------------------------------------------------------------- the day

	local cheapest = {} -- cheapest forager of each rarity
	for _, def in Buildings.list do
		if def.kind == "forager" then
			cheapest[def.rarity] = math.min(cheapest[def.rarity] or math.huge, def.cost)
		end
	end

	local function holdLand()
		local bonus, workers = 0, 0
		for _, c in CONQUESTS do
			if clock() - loginAt >= c[1] * 60 then
				bonus += c[2]
				workers += c[3]
			end
		end
		if options.workers == false then
			workers = 0
		end
		if bonus ~= landIncome then
			landIncome, landWorkers = bonus, workers
			colony:setSource("territories", {
				{ stat = "income", op = "pct", value = bonus },
				{ stat = "workers.bonus", op = "add", value = workers },
			})
		end
	end
	local function measure()
		rate = 0
		for uid, o in data.derived.output do
			rate += o.rate * Materials.byId[Buildings.get(data.buildings[uid].id).material].price * data.derived.incomeMult
		end
		for rarity, cost in cheapest do
			if rate * 180 >= cost and not log.reach[rarity] then
				log.reach[rarity] = (played + clock() - loginAt) / 60
			end
		end
	end
	local function mark(minute)
		local top, best, foragers, count, chunks = -1, "", 0, 0, 0
		local units = 0
		for uid, o in data.derived.output do
			units += o.rate
			local def = Buildings.get(data.buildings[uid].id)
			foragers += o.crew
			if def.order > top and def.kind == "forager" then
				top, best = def.order, def.id
			end
		end
		for _ in data.buildings do
			count += 1
		end
		for _ in data.land do
			chunks += 1
		end
		local row = {
			minute = minute,
			played = (played + clock() - loginAt) / 60,
			sugar = data.sugar,
			rate = rate,
			buildings = count,
			workers = data.derived.workers,
			workerCap = data.derived.workerCap,
			staffed = foragers,
			best = best,
			units = units,
			land = chunks,
			digging = #data.digQueue,
		}
		log.marks[minute] = row
		if options.onMark then
			options.onMark(row)
		end
	end

	local nextMark = 1
	for i, visit in visits do
		if i > 1 then
			sleepUntil(visit[1] * 3600)
		end
		while clock() < math.min(visit[2], options.hours) * 3600 do
			while options.marks[nextMark] and clock() >= options.marks[nextMark] * 60 do
				measure()
				mark(options.marks[nextMark])
				nextMark += 1
			end
			holdLand()
			-- full stores take a few rounds, like after a night away
			for _ = 1, 40 do
				h:request(p, "CollectAll")
				if not h:request(p, "Sell") then
					break
				end
			end
			measure()
			for _ = 1, 6 do
				if not decide() then
					break
				end
			end
			if options.onStep then
				options.onStep(h, p, colony, clock() - loginAt)
			end
			local t = clock()
			if t < 600 then
				h:advance(5, 1)
			elseif t < 3600 then
				h:advance(20, 1)
			else
				h:advance(60, 5)
			end
		end
		played += clock() - loginAt
		loginAt = clock()
		while options.marks[nextMark] and i == #visits do
			mark(options.marks[nextMark])
			nextMark += 1
		end
	end
	h:assertClean()
	return log
end
return Bot
