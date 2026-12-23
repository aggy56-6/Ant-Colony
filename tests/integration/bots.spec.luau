-- Wild colonies: when they come and go, whom they leave alone, and that nothing takes them for players.
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h.studio = options and options.studio or false
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Armies = h:serverModule("Services/ArmyService"),
		Buildings = h:serverModule("Services/BuildingService"),
		Bots = h:serverModule("Services/BotService"),
		Bus = h:serverModule("Bus"),
		World = h:serverModule("World"),
		Config = h:shared("Config/Bots"),
		Game = h:shared("Config/Game"),
		Defs = h:shared("Config/Buildings"),
		Grid = h:shared("Logic/Grid"),
	}
	-- options.grown: past the tutorial and the protection
	function g.join(id, grown)
		local p = h:join("P" .. id, id)
		h:advance(1)
		local colony = g.Colonies.get(p)
		if grown then
			h:settle(p)
			colony.data.protectedUntil = 0
			g.World.set({ "territories", "twig_" .. colony.slot, "protectedUntil" }, h.epoch)
		end
		h:request(p, "Ready")
		return colony, p
	end
	function g.give(colony, ids)
		for _, id in ids do
			local x, z = g.Grid.nearestFree(
				g.Defs.byId,
				colony.data.land,
				colony.data.buildings,
				g.Defs.get(id),
				20,
				14,
				0
			)
			g.Buildings.addItem(colony, id, 1)
			assert(h:request(colony.player, "Place", id, x, z, 0))
		end
		g.Buildings.finishDigging(colony)
	end
	function g.wild()
		local list = {}
		for _, c in g.Colonies.everyone() do
			if c.wild then
				table.insert(list, c)
			end
		end
		table.sort(list, function(a, b)
			return #a.id < #b.id or (#a.id == #b.id and a.id < b.id)
		end)
		return list
	end
	function g.heldBy(id)
		local n = 0
		for _, land in g.World.root.territories do
			n += if land.owner == id then 1 else 0
		end
		return n
	end
	function g.soldiers(test)
		local n = 0
		for _, u in g.Units.sim.units do
			n += if u.alive and test(u) then 1 else 0
		end
		return n
	end
	return g
end
local function isWild(u)
	return u.owner:find("^wild_") ~= nil
end

-- Nothing of any wild colony may be left once they are all gone.
local function noTrace(t, g, when)
	t.eq(#g.wild(), 0, when)
	t.eq(g.Bots.count(), 0, when)
	t.eq(g.soldiers(isWild), 0, "soldiers " .. when)
	t.eq(next(g.Units.sim.wild), nil, when)
	for id, land in g.World.root.territories do
		t.ok(not (land.owner or ""):find("wild"), `{id} still held {when}`)
		t.ok(not (land.capturer or ""):find("wild"), `{id} still being taken {when}`)
	end
	for slot, plot in g.World.root.plots do
		if plot.owner then
			t.ok(not plot.wild and not plot.owner:find("wild"), `plot {slot} {when}`)
		else
			t.eq(next(plot.buildings), nil, `buildings on {slot} {when}`)
			t.eq(next(plot.land), nil)
			t.eq(plot.name, nil)
		end
	end
end

return {
	["someone alone sees neighbours move in, dig, and take land"] = function(t)
		local g = boot()
		local me = g.join(1)
		g.h:advance(15)
		t.eq(#g.wild(), 0, "not in the first seconds")
		g.h:advance(40)
		t.eq(#g.wild(), 1)
		local first = g.wild()[1]
		local plot = g.World.root.plots[first.slot]
		t.eq(plot.wild, true)
		t.ok(plot.name:find("^Wild %a+ Colony$"), plot.name)
		t.eq(plot.ownerName, plot.name)
		t.ok(plot.color ~= me.data.identity.color and plot.emblem ~= me.data.identity.emblem)
		local sites, seen = 0, {}
		local took = false
		for _ = 1, 600 do
			g.h:advance(1)
			took = took or g.heldBy(first.id) >= 1
			for uid, b in g.World.root.plots[first.slot].buildings do
				if not b.built and not seen[uid] then
					seen[uid] = true
					sites += 1
				end
			end
		end
		t.ok(sites >= 5, "its digs can be watched")
		t.eq(#g.wild(), g.Config.MAX)
		for _, c in g.wild() do
			t.ok(c.data.derived.soldiers > 0, "soldiers hatched")
			local buildings = 0
			for uid, b in c.data.buildings do
				buildings += 1
				local def = g.Defs.get(b.id)
				t.eq(
					g.Grid.blocked(g.Defs.byId, c.data.land, c.data.buildings, def, b.x, b.z, b.rot, uid),
					nil,
					"stands where a player's could"
				)
			end
			t.ok(buildings >= 6 and buildings <= g.Config.MAX_BUILDINGS)
		end
		t.ok(took, "it took land; another wild colony may have it by now")
		local held = 0
		for _, c in g.wild() do
			held += g.heldBy(c.id)
		end
		t.ok(held >= 1, "and some of it is in their hands")
		t.ok(not g.Colonies.bySlot("1").wild and g.heldBy("1") == 0)
		g.h:assertClean()
	end,

	["plots are for people: six join, all get one at once, and every wild colony is gone without a trace"] = function(
		t
	)
		local g = boot()
		local _, watcher = g.join(1)
		-- the watcher's own copy of the yard and its soldiers, kept as a client would
		local State = g.h:shared("Net", g.h:env("client", watcher))
		local Patch, Codec = g.h:shared("Net/Patch"), g.h:shared("Net/UnitCodec")
		local mirror, alive = Patch.clone(g.World.root), {}
		State.on("State", function(kind, _, shared)
			for _, patch in if kind == "patch" and shared then shared else {} do
				Patch.apply(mirror, patch)
			end
		end)
		for _, u in g.Units.sim.units do
			alive[u.nid] = true
		end
		State.on("Units", function(spawns, deaths)
			for _, row in if spawns then Codec.decodeSpawns(spawns) else {} do
				alive[row.nid] = true
			end
			for _, nid in if deaths then Codec.decodeDeaths(deaths) else {} do
				alive[nid] = nil
			end
		end)
		g.h:advance(600)
		t.eq(#g.wild(), 3)
		t.ok(g.soldiers(isWild) > 5)
		local players = { watcher }
		for id = 2, 6 do
			local colony, p = g.join(id)
			t.ok(colony, `player {id} has a plot`)
			table.insert(players, p)
			t.eq(#g.wild(), math.min(3, g.Bots.room(id)), "with " .. id)
			local free = 0
			for slot = 1, 6 do
				free += if g.Colonies.bySlot(tostring(slot)) then 0 else 1
			end
			t.ok(free >= math.min(1, 6 - id), "a free plot for the next one")
		end
		noTrace(t, g, "in a full yard")
		g.h:advance(1)
		t.eq(mirror, g.World.root, "what clients believe")
		t.eq(
			g.soldiers(function(u)
				return not alive[u.nid]
			end),
			0
		)
		local count = 0
		for _ in alive do
			count += 1
		end
		t.eq(count, #g.Units.sim.units, "no ghosts on clients")
		g.h:advance(300)
		t.eq(#g.wild(), 0, "none in a full yard")
		-- and back again when people leave; nobody at all is no reason to play
		for i = 6, 3, -1 do
			g.h:leave(players[i])
		end
		g.h:advance(600)
		t.eq(#g.wild(), 3)
		g.h:leave(players[2])
		g.h:leave(players[1])
		g.h:advance(2)
		noTrace(t, g, "in an empty yard")
		g.h:assertClean()
	end,

	["joining in mid-battle takes the plot from under a fighting wild colony"] = function(t)
		local g = boot()
		local me, p = g.join(1, true)
		g.give(me, { "soldier_den", "soldier_den", "soldier_den" })
		g.Bots.set(3)
		g.h:advance(150)
		local foe = g.wild()[3]
		local camp = "twig_" .. foe.slot
		g.h:request(p, "SendArmy", "1", camp)
		g.Armies.send(foe, "1", camp)
		local fighting = false
		for _ = 1, 150 do
			g.h:advance(1)
			g.Armies.send(foe, "1", camp)
			for _, u in g.Units.sim.units do
				fighting = fighting or (u.owner == foe.id and u.target ~= nil and u.target.owner == me.id)
			end
			if fighting then
				break
			end
		end
		t.ok(fighting, "they fight")
		for id = 2, 6 do
			g.h:join("P" .. id, id) -- all in the same moment
		end
		noTrace(t, g, "the moment they joined")
		g.h:advance(1)
		local slots = {}
		for _, c in g.Colonies.all() do
			slots[c.slot] = true
		end
		for slot = 1, 6 do
			t.ok(slots[tostring(slot)], "everyone has a plot")
		end
		t.eq(next(g.h.kicked), nil)
		g.h:advance(60)
		g.h:assertClean()
	end,

	["the real client draws them, and forgets them when they go"] = function(t)
		local g = boot()
		local _, p = g.join(1, true)
		g.h:runScripts("client", p)
		g.Bots.set(3)
		g.h:advance(150)
		local function client(path)
			return g.h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, g.h:env("client", p))
		end
		local State = client("State")
		local describe = client("World/TerritoryLabel").describe
		local TerritoryView = client("World/TerritoryView")
		local function label(id)
			local def, pub = g.h:shared("Config/Territories").byId[id], State.world.territories[id]
			local goal = TerritoryView.goal(def, pub, State.world.plots)
			return describe(id, pub, goal, State.world.plots, g.h.epoch + g.h.time)
		end
		local foe = g.wild()[1]
		t.eq(label("home_" .. foe.slot).title, foe.displayName)
		t.eq(label("home_" .. foe.slot).holder, "No player here")
		local camp
		for id, land in State.world.territories do
			camp = if (land.owner or ""):find("wild") then id else camp
		end
		t.ok(label(t.ok(camp)).holder:find("^Held by Wild %a+ Colony$"))
		local plots = g.h:service("Workspace").Plots
		local function parts(slot)
			local n = 0
			for _, d in plots["Plot" .. slot]:GetDescendants() do
				n += if d:IsA("BasePart") then 1 else 0
			end
			return n
		end
		local slot = foe.slot
		t.ok(parts(slot) > 0)
		g.Bots.set(0)
		g.h:advance(2)
		t.eq(parts(slot), 0, "bare soil again")
		t.eq(label("home_" .. slot), nil)
		g.h:assertClean()
	end,

	["even a yard with no plot left makes room"] = function(t)
		local g = boot({ bots = false })
		g.join(1)
		for slot = 2, 6 do
			g.Colonies.addWild(
				"wild_x" .. slot,
				tostring(slot),
				{ name = "Wild", color = slot, emblem = "sun" }
			)
			g.h:advance(0.1)
		end
		local colony = g.join(2)
		t.ok(colony)
		t.eq(colony.slot, "6", "the newest one went")
		t.eq(#g.wild(), 4)
		t.eq(g.World.root.plots["6"].wild, nil)
		g.h:assertClean()
	end,

	["new players are never attacked, wherever they go"] = function(t)
		local g = boot({ seed = 4 })
		local a, pa = g.join(1)
		local b, pb = g.join(2)
		for _, c in { a, b } do
			g.h:settle(c.player) -- the tutorial is over, the protection is not
			g.give(c, { "soldier_den", "soldier_den", "soldier_den", "spitter_perch" })
		end
		local lost = 0
		g.Units.onDied(function(u, killer)
			local victim = g.Colonies.byId(u.owner)
			local land = u.zone and g.World.root.territories[u.zone.id]
			-- raiding a wild colony's land is a fight they chose
			if victim and killer and killer:find("wild") and not (u.goal and u.goal.owner == killer) then
				lost += 1
				print("  lost a soldier at", u.zone and u.zone.id, land and land.owner)
			end
		end)
		local flips = {}
		g.Bus.territoryChanged:Connect(function(id, _, old)
			if old == "1" or old == "2" then
				table.insert(flips, id)
			end
		end)
		local tour = { "twig_", "pebble_", "stump_", "dew_" }
		for round = 1, 13 do
			for i, p in { pa, pb } do
				local slot = (
					if round % 2 == 0 then g.Colonies.get(p).slot else tostring((round + i) % 6 + 1)
				)
				g.h:request(p, "SendArmy", "1", tour[round % 4 + 1] .. slot)
			end
			for _ = 1, 100 do
				g.h:advance(1)
				for _, c in g.wild() do
					local target = c.data.armies["1"].target
					local owner = target and g.World.root.territories[target].owner
					t.ok(owner ~= "1" and owner ~= "2", "marching on a new player")
				end
			end
		end
		t.eq(#g.wild(), 3)
		t.eq(lost, 0, "soldiers lost to colonies they left alone")
		t.eq(#flips, 0, "land lost: " .. table.concat(flips, " "))
		g.h:assertClean()
	end,

	["the first lesson's camp stays wild and free, however long it takes"] = function(t)
		local g = boot()
		local old = g.join(1)
		g.Bots.set(3)
		local slow
		-- the camp in front of the plot the newcomer gets is taken when they come
		local holder = g.wild()[1]
		local slot
		for s = 1, 6 do
			slot = slot or (if g.Colonies.bySlot(tostring(s)) then nil else tostring(s))
		end
		g.World.set({ "territories", "twig_" .. slot, "owner" }, holder.id)
		slow = g.join(2)
		t.eq(slow.slot, slot)
		local camp = "twig_" .. slot
		t.eq(g.World.root.territories[camp].owner, nil, "handed back")
		slow.data.protectedUntil = 0 -- someone who comes back after days, still in the tutorial
		old.data.protectedUntil = 0
		g.World.set({ "territories", camp, "protectedUntil" }, g.h.epoch)
		g.h:advance(60)
		for _ = 1, 600 do
			g.h:advance(1)
			t.eq(g.World.root.territories[camp].owner, nil)
			t.eq(g.World.root.territories[camp].defenders, 2, "its two guards wait for them")
		end
		g.h:assertClean()
	end,

	["raids on grown colonies come one at a time, with pauses, and never take the mound"] = function(t)
		local g = boot({ seed = 2 })
		local me, p = g.join(1, true)
		g.give(me, { "bullet_den", "beetle_stable", "soldier_den", "soldier_den" })
		g.h:advance(40)
		for _, id in { "twig_", "pebble_" } do
			g.h:request(p, "SendArmy", "1", id .. me.slot)
			g.h:advance(70)
		end
		t.eq(g.heldBy("1"), 2)
		g.h:request(p, "SendArmy", "1", nil)
		local sugar = me.data.sugar
		local raids, last, most = 0, nil, 0
		local since = -math.huge
		local had, goal = {}, {}
		for second = 1, 3000 do
			g.h:advance(1)
			if second % 60 == 0 then -- they win back what a raid took, as anyone would; nobody raids the landless
				local lost = nil
				for _, id in { "twig_" .. me.slot, "pebble_" .. me.slot } do
					lost = if g.World.root.territories[id].owner ~= "1" then id else lost
				end
				g.h:request(p, "SendArmy", "1", lost)
			end
			for id, land in g.World.root.territories do
				if land.owner and land.owner ~= "1" then
					had[land.owner .. id] = g.h.time -- answering an attack on what was its own is no raid
				end
			end
			local now = {}
			for _, c in g.wild() do
				local target = c.data.armies["1"].target
				local defends = target and (had[c.id .. target] or -math.huge) > g.h.time - 300
				local begins = target and g.World.root.territories[target].owner == "1" and not defends
				goal[c.id] = if begins or target == goal[c.id] then target else nil -- it lasts until they are called off
				if goal[c.id] then
					table.insert(now, c.id)
				end
			end
			most = math.max(most, #now)
			if now[1] and now[1] ~= last then
				raids += 1
				t.ok(g.h.time - since > 180, "a pause since the last raid")
			end
			if now[1] then
				since = g.h.time
			end
			last = now[1]
			t.eq(g.World.root.territories["home_1"].owner, nil)
		end
		t.ok(raids >= 2, `only {raids} raids in 50 minutes`)
		t.eq(most, 1, "never two at once")
		t.ok(me.data.sugar >= sugar, "nothing but land can be lost")
		local before = 0
		for _ in me.data.buildings do
			before += 1
		end
		t.eq(before, 6, "no building lost")
		g.h:assertClean()
	end,

	["nothing takes them for players"] = function(t)
		local g = boot()
		local me, p = g.join(1, true)
		local metrics = {}
		g.Bus.metric:Connect(function(c, name)
			metrics[c.id .. name] = true
		end)
		g.Bus.joined:Connect(function(c)
			t.ok(not c.wild)
		end)
		g.Bots.set(3)
		g.h:advance(300)
		local c = g.wild()[1]
		t.ok(c.data.derived.soldiers > 0)
		t.eq(g.Colonies.byId(c.id), nil)
		t.eq(g.World.root.leaders[c.id], nil)
		for _, request in
			{
				{ "RequestAlly", c.id },
				{ "BreakAlly", c.id },
				{ "SendMaterials", c.id, "crumbs", 1 },
				{ "InviteToSupercolony", c.id },
			}
		do
			t.eq(g.h:request(p, table.unpack(request)), false, request[1])
		end
		t.eq(next(g.World.root.allies), nil)
		for key in metrics do
			t.eq(key:find("wild"), nil, key)
		end
		t.eq(next(c.data.stats), nil)
		t.eq(#c.data.quests.slots, 0)
		-- a boss is sized by people's armies
		local dps = g.Units.yardStrength()
		t.near(dps, 0, 1e-6)
		t.ok(g.Units.strength(c) > 0)
		t.eq(me.data.derived.friendBoost, 0)
		-- a player may choose any colour; the wild colony changes
		t.eq(
			g.h:request(
				p,
				"SetIdentity",
				me.data.identity.name,
				c.data.identity.color,
				c.data.identity.emblem
			),
			true
		)
		g.h:advance(1)
		t.ok(g.World.root.plots[c.slot].color ~= me.data.identity.color)
		t.ok(g.World.root.plots[c.slot].emblem ~= me.data.identity.emblem)
		-- saves: only the player's, and not a request more than in a yard without wild colonies
		g.h:advance(300)
		local calls = g.h.dataStoreCalls
		g.h:shutdown()
		for _, store in g.h.stores do
			for key in store do
				t.ok(not tostring(key):find("wild"), key)
			end
		end
		local quiet = boot({ bots = false })
		quiet.join(1, true)
		quiet.h:advance(g.h.time - quiet.h.time)
		t.near(calls, quiet.h.dataStoreCalls, 1, "DataStore requests")
		g.h:assertClean()
	end,

	["the army the tutorial leaves you with beats a wild colony, for a bonus that can't be farmed"] = function(
		t
	)
		for seed = 1, 4 do
			local g = boot({ seed = seed })
			local me, p = g.join(1)
			g.h:settle(p)
			g.give(me, { "sentry_mound", "soldier_den" })
			g.h:advance(400)
			local foe = g.wild()[1]
			t.ok(g.heldBy(foe.id) > 0)
			local camp
			for id, land in g.World.root.territories do
				if land.owner == foe.id then
					camp = id
				end
			end
			-- its whole army is there and stays
			g.Armies.send(foe, "1", camp)
			g.h:advance(60)
			local sugar = me.data.sugar
			g.h:request(p, "SendArmy", "1", camp)
			local won = false
			for _ = 1, 360 do -- reinforcements hatch and follow on both sides
				g.h:advance(1)
				won = won or g.World.root.territories[camp].owner == "1"
			end
			t.ok(won, `seed {seed}: could not take {camp}`)
			t.ok(me.data.sugar >= sugar + g.Config.LAND_BONUS.floor, "spoils")
			sugar = me.data.sugar
			-- the same again straight away pays nothing
			for _ = 1, if seed == 1 then 20 else 0 do
				g.World.set({ "territories", camp, "owner" }, foe.id)
				g.Bus.territoryChanged:Fire(camp, nil, foe.id)
				g.Bus.territoryChanged:Fire(camp, "1", nil)
				g.h:advance(200, 0.25)
			end
			local paid = (me.data.sugar - sugar) / g.Config.LAND_BONUS.floor
			t.ok(paid <= 2 * g.Config.BONUS_PER_HOUR, `paid {paid} times`)
			t.ok(seed > 1 or paid >= 2, `paid {paid} times`)
			g.h:assertClean()
		end
	end,

	["strength follows the people present, up and down"] = function(t)
		local g = boot()
		local strong, p = g.join(1, true)
		g.give(strong, { "wasp_nest", "bombardier_pit", "venom_school" })
		g.Bots.set(3)
		g.h:advance(400)
		for _, c in g.wild() do
			t.ok(c.data.derived.soldiers > 0)
		end
		local high = g.Units.strength(g.wild()[1])
		local reference = g.Units.strength(strong)
		t.ok(high > reference * 0.4 and high < reference, `{high} against {reference}`)
		local weak = g.join(2)
		g.give(weak, { "sentry_mound", "soldier_den" })
		g.h:advance(100)
		local mine = g.Units.strength(weak)
		t.ok(g.Units.strength(g.wild()[1]) < mine, "one of them suits the newcomer")
		t.ok(g.Units.strength(g.wild()[2]) > mine, "another one is for the veteran")
		g.h:leave(p)
		g.h:advance(30)
		for _, u in g.Units.sim.units do
			t.ok(not (isWild(u) and u.air), "no fliers against somebody who can't reach them")
		end
		for _, c in g.wild() do
			t.ok(g.Units.strength(c) < mine * 1.2, "all of them once the veteran has gone")
		end
		g.h:assertClean()
	end,

	["a wild colony that loses its mound for good moves on"] = function(t)
		local g = boot()
		local me, p = g.join(1, true)
		g.give(me, { "venom_school", "bullet_den", "bullet_den" })
		g.Bots.set(1)
		g.h:advance(60)
		local foe = g.wild()[1]
		local home = "home_" .. foe.slot
		-- far stronger than it could be, or this would be a long siege
		me:setSource("test", {
			{ stat = "unit.damage", op = "mult", value = 20 },
			{ stat = "unit.hp", op = "mult", value = 20 },
		})
		local sugar = me.data.sugar
		g.h:request(p, "SendArmy", "1", home)
		g.h:advance(150)
		t.eq(g.World.root.territories[home].owner, "1")
		t.ok(me.data.sugar >= sugar + g.Config.MOUND_BONUS.floor)
		t.eq(me.data.stats.capture, 1, "counts like any capture")
		g.h:advance(g.Config.MOVED_ON + 5)
		t.eq(g.Colonies.resident(foe.id), nil)
		t.eq(g.World.root.territories[home].owner, nil)
		g.h:advance(150)
		t.eq(#g.wild(), 1, "somebody else moves in")
		g.h:assertClean()
	end,

	["/bots adds, removes and lets raids begin"] = function(t)
		local g = boot({ studio = true })
		local me, p = g.join(1)
		local Dev = g.h:serverModule("Services/DevService")
		Dev.run(p, "/bots add")
		t.eq(#g.wild(), 1)
		Dev.run(p, "/bots 3")
		t.eq(#g.wild(), 3)
		Dev.run(p, "/bots 6")
		t.eq(#g.wild(), 4, "a plot stays free")
		Dev.run(p, "/bots remove")
		t.eq(#g.wild(), 3)
		Dev.run(p, "/bots 0")
		g.h:advance(300)
		noTrace(t, g, "after /bots 0")
		Dev.run(p, "/bots auto")
		g.h:advance(200)
		t.ok(#g.wild() > 0)
		Dev.run(p, "/bots nonsense")
		Dev.run(p, "/bots raid")
		g.h:advance(1)
		t.eq(me.data.protectedUntil, 0)
		t.eq(g.Units.sim.calm["1"], nil)
		g.h:assertClean()
	end,

	["an hour and a half with players and wild colonies: no errors, leaks or runaway growth"] = function(t)
		local g = boot({ seed = 6 })
		local list = {}
		for id = 1, 2 do
			local c, p = g.join(id, id == 1)
			g.give(c, { "soldier_den", "soldier_den", "beetle_stable" })
			list[id] = p
		end
		local targets = {}
		for id in g.World.root.territories do
			table.insert(targets, id)
		end
		table.sort(targets)
		local peak = 0
		for minute = 1, 90 do
			for id, p in list do
				if minute % 3 == id then
					local pick = (minute * 7 + id * 13) % #targets + 1
					g.h:request(p, "SendArmy", "1", targets[pick])
				end
			end
			if minute == 40 then
				g.h:leave(list[2])
			elseif minute == 55 then
				local _, p = g.join(2)
				list[2] = p
			end
			g.h:advance(60)
			for _, c in g.wild() do
				local buildings, land = 0, 0
				for _ in c.data.buildings do
					buildings += 1
				end
				for _ in c.data.land do
					land += 1
				end
				t.ok(buildings <= g.Config.MAX_BUILDINGS + 4, `{buildings} buildings`)
				t.ok(land <= g.Config.MAX_CHUNKS)
				t.ok(c.data.derived.soldiers <= g.Config.SOLDIER_CAP)
				t.ok(g.heldBy(c.id) <= 6, `{c.id} holds {g.heldBy(c.id)}`)
			end
			peak = math.max(peak, #g.Units.sim.units)
			g.h:assertClean()
		end
		t.ok(#g.wild() > 0)
		t.ok(peak < 420, `{peak} units`)
		local present = 0
		for id in g.Units.sim.wild do
			present += 1
			t.ok(g.Colonies.resident(id), "forgotten colonies leave nothing behind")
		end
		t.eq(present, #g.wild())
	end,
}
