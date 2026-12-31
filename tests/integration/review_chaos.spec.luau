-- Six players on one server doing thousands of random things, sensible and not, while DataStores hiccup and people come
-- and go, sometimes so many of them that wild colonies move in and have to leave again. After every batch the rules that must never break are checked.
--   CHAOS_MINUTES=60 CHAOS_SEED=7 lune run tests/run review_chaos    for a longer or different run
local process = require("@lune/process")
local serde = require("@lune/serde")
local Harness = require("../harness")

local SEATS = 6
local BATCH = 2 -- virtual seconds between invariant checks

local function run(t, minutes, seed)
	local h = Harness.new({ seed = seed })
	math.randomseed(seed)
	local rng = {
		NextNumber = function(_, a, b)
			return (a or 0) + math.random() * ((b or 1) - (a or 0))
		end,
		NextInteger = function(_, a, b)
			return math.random(a, b)
		end,
	}
	h:runScripts("server")
	h:advance(0.1)
	local Colonies = h:serverModule("Services/ColonyService")
	local World = h:serverModule("World")
	local Units = h:serverModule("Services/UnitService")
	local Events = h:serverModule("Services/EventService")
	local BuildingService = h:serverModule("Services/BuildingService")
	local Buildings = h:shared("Config/Buildings")
	local Grid = h:shared("Logic/Grid")
	local store = h.stores[h:shared("Config/Game").DATASTORE]
	local Materials = h:shared("Config/Materials")
	local Research = h:shared("Config/Research")
	local Queens = h:shared("Config/Queens")
	local Recipes = h:shared("Config/Recipes")
	local Palette = h:shared("Config/Palette")
	local Territories = h:shared("Config/Territories")
	local remotes = h:service("ReplicatedStorage"):FindFirstChild("Remotes")

	local function pick(list)
		return list[rng:NextInteger(1, #list)]
	end
	local function chance(p)
		return rng:NextNumber() < p
	end
	local function anyKey(map)
		local keys = {}
		for k in map do
			table.insert(keys, k)
		end
		table.sort(keys)
		return if #keys > 0 then pick(keys) else nil
	end

	local seats = {} -- [i] = { player, id, away }
	local owned = {} -- [user id][building id] = copies this colony should have, placed or not
	local left = {} -- [user id] = data as it was when they left, until the save has been compared with it
	local calls, accepted, visits, compared = 0, 0, 0, 0
	local crowd = SEATS -- how many people want to be here at the moment
	local clashes = {} -- wild id -> batches in a player's colour
	local settlers, crowdEndsAt = {}, 0
	local spells = 0 -- how often the crowd has changed
	local Bots = h:shared("Config/Bots")
	local roomSince, lastWild = nil, 0 -- since when there has been room for another wild colony

	-- Placing and picking up only move an item between the bag and the plot, so the total must stay. Any other change
	-- to the bag, and every sold building, changes the total.
	local moving = false
	local function expect(id, item, n)
		local total = (owned[id][item] or 0) + n
		owned[id][item] = if total ~= 0 then total else nil
	end
	local addItem = BuildingService.addItem
	BuildingService.addItem = function(colony, item, n, gift)
		addItem(colony, item, n, gift)
		if not moving then
			expect(colony.id, item, n)
		end
	end

	local census
	local function request(i, name, ...)
		local player = seats[i].player
		local args = table.pack(...)
		calls += 1
		local colony = Colonies.get(player)
		local selling = name == "SellBuilding" and colony and colony.data.buildings[args[1]]
		moving = name == "Place" or name == "PickUp"
		h:_spawn(function()
			h.callingPlayer = player
			local ok = remotes:FindFirstChild(name):InvokeServer(table.unpack(args, 1, args.n))
			if ok then
				accepted += 1
				if selling then
					expect(colony.id, selling.id, -1)
				elseif name == "Prestige" then
					owned[colony.id] = census(colony.data)
				end
			end
		end)
		moving = false
	end

	function census(data)
		local out = {}
		for id, n in data.inventory do
			out[id] = (out[id] or 0) + n
		end
		for _, b in data.buildings do
			out[b.id] = (out[b.id] or 0) + 1
		end
		return out
	end

	local function join(i)
		local seat = seats[i]
		seat.player = h:join("P" .. seat.id, tonumber(seat.id))
		seat.away = false
		visits += 1
	end

	local JUNK = { 0 / 0, math.huge, -1, "", "x", {}, true, 1e9, "home_1", ("z"):rep(200) }
	local TARGETS = { "outpost_1", "outpost_2", "nowhere" }
	for _, def in Territories.list do
		table.insert(TARGETS, def.id)
	end
	local MATERIALS, RESEARCH, QUEENS = {}, {}, {}
	for _, m in Materials.list do
		table.insert(MATERIALS, m.id)
	end
	for _, r in Research.list do
		table.insert(RESEARCH, r.id)
	end
	local Challenges, Hourly = h:shared("Config/Challenges"), h:shared("Config/Hourly")
	local CHALLENGES, CHALLENGE_STEPS = {}, 0
	for _, c in Challenges.list do
		table.insert(CHALLENGES, c.id)
		CHALLENGE_STEPS = math.max(CHALLENGE_STEPS, #c.steps)
	end
	for _, q in Queens.list do
		table.insert(QUEENS, q.id)
	end

	local trialRuns, gameRuns = {}, {} -- [seat] = run id
	local Prestige = h:shared("Logic/Prestige")
	local Permanent = h:shared("Logic/Permanent")
	local actions = {
		Prestige = function(i, data)
			if chance(0.05) then
				data.stats.earn = data.prestige.earned + Prestige.need(data.prestige.level)
			end
			request(i, "Prestige", if chance(0.2) then "none" else anyKey(data.inventory))
		end,
		Place = function(i, data)
			local id = anyKey(data.inventory) or "crumb_pile"
			if chance(0.5) then
				request(
					i,
					"Place",
					id,
					rng:NextInteger(20, 74),
					rng:NextInteger(0, 40),
					rng:NextInteger(0, 3)
				)
				return
			end
			local def = Buildings.get(id)
			for _ = 1, 30 do -- mostly look for a spot that works
				local x, z, rot = rng:NextInteger(24, 70), rng:NextInteger(0, 36), rng:NextInteger(0, 3)
				if not Grid.blocked(Buildings.byId, data.land, data.buildings, def, x, z, rot) then
					request(i, "Place", id, x, z, rot)
					request(i, "Place", id, x, z, rot) -- double click
					return
				end
			end
		end,
		Move = function(i, data)
			request(
				i,
				"Move",
				anyKey(data.buildings) or "9",
				rng:NextInteger(24, 70),
				rng:NextInteger(0, 36),
				rng:NextInteger(0, 3)
			)
		end,
		PickUp = function(i, data)
			request(i, "PickUp", anyKey(data.buildings) or "9")
		end,
		SellBuilding = function(i, data)
			if chance(0.3) then
				request(i, "SellBuilding", anyKey(data.buildings) or "9")
			end
		end,
		SellItem = function(i, data)
			if chance(0.3) then
				request(i, "SellItem", anyKey(data.inventory) or "crumb_pile", rng:NextInteger(1, 3))
			end
		end,
		PrioritizeDig = function(i, data)
			request(i, "PrioritizeDig", if #data.digQueue > 0 then pick(data.digQueue) else "1")
		end,
		BuyLand = function(i)
			request(i, "BuyLand", rng:NextInteger(0, 7), rng:NextInteger(0, 7))
		end,
		Collect = function(i, data)
			request(i, "Collect", anyKey(data.buildings) or "9")
		end,
		CollectAll = function(i)
			request(i, "CollectAll")
		end,
		Sell = function(i)
			request(i, "Sell", if chance(0.5) then pick(MATERIALS) else nil)
		end,
		BuyItem = function(i, data)
			for _ = 1, 3 do
				if #data.shop.items > 0 then
					request(i, "BuyItem", pick(data.shop.items).id, rng:NextInteger(1, 3))
				end
			end
		end,
		BuyNightItem = function(i)
			local items = World.root.nightMarket.items
			request(i, "BuyNightItem", if #items > 0 then pick(items).id else "snail_shell")
		end,
		SetAutoBuy = function(i, data)
			request(
				i,
				"SetAutoBuy",
				if #data.shop.items > 0 then pick(data.shop.items).id else "x",
				chance(0.7)
			)
		end,
		StartResearch = function(i)
			request(i, "StartResearch", pick(RESEARCH))
		end,
		QueueResearch = function(i)
			request(i, "QueueResearch", pick(RESEARCH), chance(0.8))
		end,
		FocusDig = function(i, data)
			request(i, "FocusDig", if #data.digQueue > 0 then pick(data.digQueue) else "1")
		end,
		RollQueen = function(i)
			request(i, "RollQueen")
			request(i, "RollQueen")
		end,
		AnswerQueen = function(i)
			request(i, "AnswerQueen", chance(0.5))
		end,
		SellQueen = function(i, data)
			request(i, "SellQueen", anyKey(data.queens.owned) or pick(QUEENS))
		end,
		EquipQueen = function(i, data)
			request(i, "EquipQueen", anyKey(data.queens.owned) or pick(QUEENS), chance(0.6))
		end,
		Craft = function(i)
			request(i, "Craft", pick(Recipes.list).id)
		end,
		ClaimCraft = function(i)
			request(i, "ClaimCraft", pick({ "1", "2", "3" }))
			request(i, "ClaimCraft", "1")
		end,
		UnlockCraftTier = function(i)
			request(i, "UnlockCraftTier", rng:NextInteger(2, 3))
		end,
		ClaimQuest = function(i)
			local n = rng:NextInteger(1, 6)
			request(i, "ClaimQuest", n)
			request(i, "ClaimQuest", n)
		end,
		ClaimQuestTier = function(i)
			request(i, "ClaimQuestTier")
		end,
		ClaimHourly = function(i, data)
			local n = rng:NextInteger(1, 3)
			if chance(0.3) and data.hourly.slots[n] then -- random play rarely finishes one
				data.hourly.slots[n].progress = data.hourly.slots[n].target
			end
			request(i, "ClaimHourly", n)
			request(i, "ClaimHourly", n)
		end,
		ClaimHourlyBonus = function(i)
			request(i, "ClaimHourlyBonus")
			request(i, "ClaimHourlyBonus")
		end,
		ClaimChallenges = function(i)
			request(i, "ClaimChallenges", if chance(0.5) then pick(CHALLENGES) else nil)
		end,
		TakeDrop = function(i, data)
			local drop, body = data.derived.drop, seats[i].player.Character
			if drop and body and chance(0.6) then
				body:PivotTo(
					h:serverModule("Services/BonusService").place(Colonies.get(seats[i].player), drop)
				)
			end
			request(i, "TakeDrop", if drop then drop.id else "1")
			request(i, "TakeDrop", if drop then drop.id else "1")
		end,
		TrialStart = function(i)
			local body = seats[i].player.Character
			if body and chance(0.7) then
				body:PivotTo(body:GetPivot().Rotation + Territories.MOUND.Position)
			end
			if chance(0.3) then
				h:serverModule("Services/MinigameService").rest(Colonies.get(seats[i].player))
			end
			local player = seats[i].player
			if chance(0.5) then
				Colonies.get(player):set({ "queens", "owned", "nettle" }, 1)
			end
			calls += 1
			h:_spawn(function()
				h.callingPlayer = player
				local ok, started = remotes.TrialStart:InvokeServer("nettle")
				if ok then
					accepted += 1
					trialRuns[i] = started.id
				end
			end)
		end,
		TrialMoves = function(i)
			local fight = h:serverModule("Services/TrialService").peek(Colonies.get(seats[i].player))
			for _ = 1, 3 do -- sometimes sense, sometimes not
				local bytes = buffer.create(rng:NextInteger(0, 120))
				local direction = rng:NextInteger(0, 32)
				for n = 0, buffer.len(bytes) - 1 do
					buffer.writeu8(bytes, n, if chance(0.02) then rng:NextInteger(0, 255) else direction)
				end
				if fight and fight.phase == "choose" and buffer.len(bytes) > 0 then
					buffer.writeu8(bytes, 0, 241)
				end
				local from = if fight and chance(0.9)
					then fight.tick + fight.wave - fight.entry.start -- every tick was an input, and every choice
					else rng:NextInteger(0, 500)
				request(i, "TrialMoves", trialRuns[i] or "1", from, bytes, 0)
			end
		end,
		TrialStop = function(i)
			if chance(0.3) then
				request(i, "TrialStop", trialRuns[i] or "1")
			end
		end,
		GameStart = function(i)
			local player = seats[i].player
			local body = player.Character
			if body and chance(0.7) then
				body:PivotTo(body:GetPivot().Rotation + Territories.MOUND.Position)
			end
			calls += 1
			local id = pick({ "ant_race", "leaf_catch", "tunnel_dash", "last_ant", "nope" })
			h:_spawn(function()
				h.callingPlayer = player
				local ok, started = remotes.GameStart:InvokeServer(id)
				if ok then
					accepted += 1
					gameRuns[i] = started.id
				end
			end)
		end,
		GameMoves = function(i)
			local run = h:serverModule("Services/MinigameService").peek(Colonies.get(seats[i].player))
			local bytes = buffer.create(rng:NextInteger(0, 120))
			for n = 0, buffer.len(bytes) - 1 do
				buffer.writeu8(
					bytes,
					n,
					if chance(0.002) then rng:NextInteger(0, 255) else rng:NextInteger(0, 7)
				)
			end
			local from = if run and chance(0.9) then run.played else rng:NextInteger(0, 500)
			request(i, "GameMoves", gameRuns[i] or "1", from, bytes)
		end,
		GameStop = function(i)
			if chance(0.3) then
				request(i, "GameStop", gameRuns[i] or "1")
			end
		end,
		SpinWheel = function(i)
			request(i, "SpinWheel")
		end,
		RedeemCode = function(i)
			request(i, "RedeemCode", pick({ "FIRSTDIG", "sugarrush", "nope" }))
		end,
		ClaimAway = function(i)
			request(i, "ClaimAway")
		end,
		ClaimWelcome = function(i)
			request(i, "ClaimWelcome")
		end,
		GiveUpTerritory = function(i, data)
			local held = {}
			for id, land in World.root.territories do
				if land.owner == seats[i].id then
					table.insert(held, id)
				end
			end
			if chance(0.3) then
				request(i, "GiveUpTerritory", if #held > 0 and chance(0.8) then pick(held) else pick(TARGETS))
			end
		end,
		TakeLandBack = function(i)
			request(i, "TakeLandBack", chance(0.8))
		end,
		TakeGranary = function(i)
			request(i, "TakeGranary")
		end,
		SendArmy = function(i)
			request(
				i,
				"SendArmy",
				tostring(rng:NextInteger(0, 5)),
				if chance(0.8) then pick(TARGETS) else nil
			)
		end,
		Defend = function(i)
			request(i, "Defend", pick(TARGETS))
		end,
		AssignBarracks = function(i, data)
			request(i, "AssignBarracks", anyKey(data.buildings) or "1", tostring(rng:NextInteger(0, 5)))
		end,
		QueueConquest = function(i)
			request(i, "QueueConquest", "1", { pick(TARGETS), pick(TARGETS), pick(TARGETS) })
		end,
		RenameArmy = function(i)
			request(i, "RenameArmy", "1", pick({ "badword", "Reds", " " }))
		end,
		RequestAlly = function(i)
			request(i, "RequestAlly", tostring(100 + rng:NextInteger(1, SEATS)))
		end,
		BreakAlly = function(i)
			request(i, "BreakAlly", tostring(100 + rng:NextInteger(1, SEATS)))
		end,
		SendMaterials = function(i, data)
			request(
				i,
				"SendMaterials",
				tostring(100 + rng:NextInteger(1, SEATS)),
				anyKey(data.materials) or "crumbs",
				rng:NextInteger(1, 500)
			)
		end,
		SetIdentity = function(i, data)
			request(i, "SetIdentity", data.identity.name, rng:NextInteger(1, 10), pick(Palette.emblems))
		end,
		SetSetting = function(i)
			request(i, "SetSetting", pick({ "autoSellAt", "music", "junk" }), rng:NextNumber(0, 2))
		end,
		Teleport = function(i)
			request(i, "Teleport", pick({ "home", "shop", "picnic" }))
		end,
		Ready = function(i)
			request(i, "Ready")
		end,
		Track = function(i)
			local what = {
				"premium",
				"walking",
				"tutorial_done",
				"tutorial_dig",
				"phone",
				"amber_15",
				"swift",
				"junk",
			}
			request(i, "Track", pick({ "device", "doing", "offer" }), pick(what))
		end,
		Junk = function(i)
			local names = {}
			for _, r in remotes:GetChildren() do
				if r:IsA("RemoteFunction") then
					table.insert(names, r.Name)
				end
			end
			table.sort(names)
			request(i, pick(names), pick(JUNK), pick(JUNK), pick(JUNK))
		end,
	}
	local names = {}
	for name in actions do
		table.insert(names, name)
	end
	table.sort(names)

	-- Something for every system to chew on, given on the first visit.
	local function endow(colony)
		local data = colony.data
		colony:give("sugar", pick({ 1000, 1e5, 1e7, 1e9 }))
		colony:give("amber", 1500)
		for _, r in { "tinkering", "royal_court", "auto_buy", "army_2", "war_table", "auto_conquer", "dig_1" } do
			colony:set({ "research", "done", r }, true)
		end
		colony:set({ "materials" }, { pollen = 3000, honeydew = 5000, bricks = 9000, crumbs = 200 })
		for cz = 3, 5 do
			for cx = 2, 5 do
				data.land[`{cx},{cz}`] = true
			end
		end
		for _, id in
			{
				"soldier_den",
				"soldier_den",
				"spitter_den",
				"thorn_wall",
				"granary",
				"digger_den",
				"queens_court",
				"tinker_burrow",
				"market_runner",
				"swap_post",
				"scent_marker_work",
				"honeypot_vault",
				"mutation_pool",
				"amber_seep",
				"nursery",
				"nursery",
				"clover",
			}
		do
			if Buildings.byId[id] then
				BuildingService.addItem(colony, id, 1)
			end
		end
	end

	local function finite(v, path)
		if type(v) == "number" then
			if v ~= v or math.abs(v) == math.huge then
				error(`{path} is {v}`)
			end
		elseif type(v) == "table" then
			for k, item in v do
				finite(item, path .. "." .. tostring(k))
			end
		end
	end

	local Economy = h:shared("Logic/Economy")
	local Production = h:shared("Logic/Production")
	-- Everything of one kind a colony has, against its limit. A forager stashed or sold lowers that, and what there is
	-- by then stays; `had` remembers it, so that nothing comes on top.
	local had = {}
	local function check()
		h:assertClean() -- first: an error halfway through a request explains whatever else is wrong
		local held, present, slots = {}, {}, {}
		local wild, people = 0, #h:service("Players"):GetPlayers()
		for id, c in Colonies.everyone() do
			local data, who = c.data, "colony " .. c.id
			t.eq(id, c.id)
			present[c.id] = true
			if c.wild then
				wild += 1
				settlers[c.id] = true
				t.ok(
					not Colonies.byId(id) and not World.root.leaders[id] and not World.root.allies[id],
					who .. " passes for a player"
				)
				t.ok(not store["p_" .. id], who .. " was saved")
				t.ok(
					next(data.stats) == nil and next(data.claims) == nil and #data.quests.slots == 0,
					who .. " was counted"
				)
				t.eq(World.root.plots[c.slot].wild, true)
				for _, other in Colonies.all() do
					-- people pick colours at any time; wild colonies change theirs a moment later
					if other.data.identity.color == data.identity.color then
						clashes[id] = (clashes[id] or 0) + 1
						t.ok(clashes[id] < 3, who .. " keeps wearing a player's colour")
					end
				end
			else
				t.ok(c.player.Parent, who .. " belongs to someone who left")
				t.ok(Colonies.byId(id) == c, who .. " can be found")
			end
			t.eq(World.root.plots[c.slot].owner, id, "owner of plot " .. c.slot)
			t.ok(not slots[c.slot], "two colonies on slot " .. c.slot)
			slots[c.slot] = true
			finite(data, who)
			t.ok(
				data.trial.today <= h:shared("Config/Trial").PER_DAY,
				who .. " was paid too much for the fights"
			)
			t.ok(
				data.minigames.today <= h:shared("Config/Minigames").AMBER_PER_DAY,
				who .. " won too much Amber on the wheel"
			)
			t.ok(data.sugar >= 0 and data.amber >= 0, who .. " is in debt")
			for id, copies in data.queens.owned do
				t.ok(copies >= 1 and copies <= Queens.LEVELS, `{who} has {copies} of {id}`)
			end
			for _, id in data.queens.equipped do
				t.ok(data.queens.owned[id], `{who} crowned {id}, who isn't there`)
			end
			for id, n in data.inventory do
				t.ok(n > 0 and n % 1 == 0, `{who} has {n} {id}`)
			end
			for id, n in data.materials do
				t.ok(n > 0 and n % 1 == 0, `{who} has {n} {id}`)
			end
			if not c.wild then
				local owns = census(data)
				for id, n in data.kept do
					t.ok(n >= 1 and n <= (owns[id] or 0), `{who} keeps {n} {id}`)
				end
				for id in owns do
					local copies = Permanent.copies(data, id)
					t.ok(
						copies.placed <= copies.count and copies.stashed + copies.placed == copies.count,
						`{who}: a permanent {id} is nowhere`
					)
				end
				for id, n in data.dug do
					local most = data.inventory[id] or 0
					for _, b in data.buildings do
						most += if b.id == id and b.built then 1 else 0
					end
					t.ok(n >= 1 and n <= most, `{who} has dug {n} {id}`)
				end
				for uid, b in data.buildings do
					for id, n in b.goods or {} do
						t.ok(n > 0 and n % 1 == 0, `{who}: granary {uid} has {n} {id}`)
					end
				end
				local total = Production.waiting(data.buildings, data.derived.output, h.epoch + h.time)
				for id, n in data.materials do
					total[id] = (total[id] or 0) + n
				end
				local before = had[c.id] or {}
				had[c.id] = { total = total, limits = {} }
				for id, n in total do
					local limit = Economy.limit(data.derived.carry, id)
					local most = math.max(limit, before.total and before.total[id] or math.huge)
					-- the limit may have been higher in between
					most = math.max(most, before.limits and before.limits[id] or 0)
					had[c.id].limits[id] = limit
					t.ok(n <= most, `{who} has {n} {id} with room for {most}`)
				end
			end
			if c.wild then
				t.eq(#data.hourly.slots, 0, who .. " has hourly quests")
				t.ok(next(data.challenges.best) == nil and data.derived.drop == nil, who .. " takes part")
			end
			t.ok(#data.hourly.slots <= Hourly.COUNT, who .. " hourly quests")
			for _, slot in data.hourly.slots do
				t.ok(slot.progress >= 0 and slot.progress <= slot.target, who .. " hourly progress")
				t.ok(not slot.claimed or slot.progress == slot.target, who .. " was paid too early")
			end
			t.ok(data.bonus.drops <= h:shared("Config/Bonus").drops.perDay, who .. " drops")
			for id, steps in data.challenges.claimed do
				t.ok(steps >= 1 and steps <= CHALLENGE_STEPS, `{who} claimed {steps} of {id}`)
				t.ok(steps <= Challenges.reached(data, Challenges.byId[id]), `{who} was paid for {id}`)
			end
			local have, off = census(data), {}
			local should = owned[c.id] or {}
			if not c.wild then
				for item in table.clone(have) do
					should[item] = should[item] or 0
				end
			end
			for id, n in should do
				if (have[id] or 0) ~= n then
					table.insert(off, `{id}: has {have[id] or 0}, should have {n}`)
				end
			end
			t.ok(#off == 0, `{who} buildings: {table.concat(off, "; ")}`)
			local queued = {}
			for _, uid in data.digQueue do
				t.ok(not queued[uid], who .. " digs one site twice")
				queued[uid] = true
				t.ok(data.buildings[uid] and not data.buildings[uid].built, who .. " digs nothing")
			end
			local mirror = World.root.plots[c.slot].buildings
			for uid, b in data.buildings do
				local problem = Grid.blocked(
					Buildings.byId,
					data.land,
					data.buildings,
					Buildings.get(b.id),
					b.x,
					b.z,
					b.rot,
					uid
				)
				t.ok(not problem, `{who} building {uid}: {problem}`)
				t.ok(b.stored >= 0, who .. " stores less than nothing")
				t.ok(b.built or queued[uid], `{who} forgot to dig {uid}`)
				t.ok(
					mirror[uid] and mirror[uid].x == b.x and mirror[uid].built == b.built,
					who .. " mirror is stale"
				)
			end
			for uid in mirror do
				t.ok(data.buildings[uid], who .. " shows a building that is gone")
			end
			for uid in data.derived.output do
				t.ok(data.buildings[uid] and data.buildings[uid].built, who .. " output from nowhere")
			end
			local crew = 0
			for uid, o in data.derived.output do
				crew += o.crew
				t.ok(o.crew <= o.jobs, who .. " crowds a forager")
				t.eq(mirror[uid].crew, o.crew, who .. " shows the wrong crew")
			end
			t.eq(crew, data.derived.employed)
			t.ok(crew <= data.derived.workers, who .. " works more ants than it has")
			t.ok(not data.digFocus or queued[data.digFocus], who .. " digs at a finished building")
			for _, id in data.research.queue do
				t.ok(not data.research.done[id] and not data.research.active[id], who .. " learns twice")
			end
		end
		t.ok(wild <= math.max(0, SEATS - 1 - people), `{wild} wild colonies crowd {people} people`)
		local settled = false
		for _, c in Colonies.all() do
			settled = settled or (c.ready and not c.wild)
		end
		if
			not settled
			or wild ~= lastWild
			or wild >= math.clamp(SEATS - Bots.FREE_PLOTS - people, 0, Bots.MAX)
		then
			roomSince = nil
		else
			roomSince = roomSince or h.time
			local waited = h.time - roomSince
			t.ok(waited <= Bots.ARRIVAL_GAP[2] + 5, `room for a wild colony for {waited} s and none came`)
		end
		lastWild = wild
		for slot, plot in World.root.plots do
			t.ok(
				slots[slot] or (not plot.owner and next(plot.buildings) == nil),
				"somebody's things are left on " .. slot
			)
		end
		local soldiers = {}
		for _, u in Units.sim.units do
			if u.alive and u.player and not u.keeper then
				soldiers[u.owner] = (soldiers[u.owner] or 0) + 1
			end
		end
		for id, n in soldiers do
			local c = Colonies.resident(id)
			t.ok(c, "soldiers of someone who left")
			t.ok(n <= c.data.derived.soldierCap, `colony {id} has {n} soldiers`)
		end
		for id, land in World.root.territories do
			t.ok(land.progress >= 0 and land.progress <= 1, id .. " progress")
			if land.owner then
				t.ok(present[land.owner], id .. " is held by someone who left")
				held[land.owner] = (held[land.owner] or 0) + 1
			end
		end
		for id, n in held do
			local c = Colonies.resident(id)
			t.ok(n <= c.data.derived.conquerCap, `colony {id} holds {n}`)
			t.eq(c.data.derived.conquered, n, "conquered count")
			if not c.wild then
				for place in c.data.landBack.held do
					t.eq(World.root.territories[place].owner, id, `{place} is remembered as theirs`)
					n -= 1
				end
				t.eq(n, 0, "every place they hold is remembered")
			end
		end
		for a, set in World.root.allies do
			for b in set do
				t.ok(present[a] and present[b] and World.areAllies(b, a), "one-sided or stale alliance")
			end
		end
	end

	for i = 1, SEATS do
		local id = tostring(100 + i)
		seats[i] = { id = id, away = true }
		owned[id] = {}
		join(i)
	end
	h:advance(2)
	for i = 1, SEATS do
		local c = Colonies.get(seats[i].player)
		owned[seats[i].id] = census(c.data)
		endow(c)
		c.data.stats.power = h:shared("Config/Minigames").POWER -- the Ant Games are open
		if i % 2 == 1 then -- fair game for wild colonies
			c.data.settings.tutorial, c.data.protection = 100, 0
		end
		h:request(seats[i].player, "Ready")
	end

	local function leave(i)
		local seat = seats[i]
		local c = Colonies.get(seat.player)
		h:leave(seat.player)
		seat.away = true
		if c then
			local copy = table.clone(c.data)
			copy.derived = nil
			left[seat.id] = serde.encode("json", copy)
		end
	end
	local function compareSaves()
		for id, text in left do
			local record = serde.decode("json", store["p_" .. id])
			-- Released, or already loaded by the next visit, which leaves `by` empty until it saves.
			if record.lock == nil or (Colonies.byId(id) and record.by == nil) then
				local was = serde.decode("json", text)
				was.lastSeen, record.data.lastSeen = 0, 0
				t.eq(record.data, was, "save of " .. id)
				left[id] = nil
				compared += 1
			end
		end
	end

	local started = h.time
	while h.time - started < minutes * 60 do
		for i, seat in seats do
			local c = not seat.away and Colonies.get(seat.player)
			if c then
				for _ = 1, rng:NextInteger(2, 6) do
					actions[pick(names)](i, c.data)
				end
			end
		end
		if chance(0.05) then
			h.dataStoreFails = rng:NextInteger(1, 3)
		end
		if h.time >= crowdEndsAt then
			spells += 1
			if spells % 4 == 2 then -- quiet for long enough that wild colonies fill the yard, in every run
				crowd = rng:NextInteger(1, 2)
				crowdEndsAt = h.time + Bots.MAX * Bots.ARRIVAL_GAP[2] + 60
			else
				crowd = if chance(0.35) then SEATS else rng:NextInteger(1, 4)
				crowdEndsAt = h.time + rng:NextInteger(120, 420)
			end
		end
		local i = rng:NextInteger(1, SEATS)
		local seat = seats[i]
		if i > crowd then
			if not seat.away and Colonies.get(seat.player) then
				leave(i)
			end
		elseif seat.away then
			join(i)
			if chance(0.3) then
				leave(i) -- gone again before the save has loaded
			end
		elseif chance(0.08) and Colonies.get(seat.player) then
			leave(i)
			if chance(0.5) then
				join(i) -- straight back in, while the last save is still on its way
			end
		end
		if chance(0.01) then
			Events.begin(pick({ "rain", "termites", "mantis", "drought" }))
		elseif chance(0.02) then
			Events.finish()
		end
		h:advance(BATCH, 0.1)
		check()
		compareSaves()
		for _, s in seats do
			s.away = s.away or h.kicked[s.player] ~= nil
		end
	end
	local arrived = 0
	for _ in settlers do
		arrived += 1
	end
	return calls, accepted, visits, compared, arrived
end

return {
	["six players do anything at all and nothing breaks"] = function(t)
		local minutes = tonumber(process.env.CHAOS_MINUTES) or 20
		local calls, accepted, visits, compared, arrived =
			run(t, minutes, tonumber(process.env.CHAOS_SEED) or 1)
		print(
			`  chaos: {calls} requests, {accepted} accepted, {visits} visits, {compared} saves compared, {arrived} wild colonies`
		)
		t.ok(accepted > calls / 20, "the requests are not all nonsense")
		t.ok(compared > 3, "saves were compared")
		-- the quiet spell leaves room for three
		t.ok(arrived > math.min(2, minutes // 10), "wild colonies came and went")
	end,
}
