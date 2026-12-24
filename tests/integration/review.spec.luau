-- Regressions for defects found while reviewing the server. One test per defect.
local serde = require("@lune/serde")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h, h:serverModule("Services/ColonyService")
end
local function join(h, id)
	local p = h:join("P" .. id, id)
	h:advance(1)
	return p, h:serverModule("Services/ColonyService").get(p)
end
local function record(h, id)
	return serde.decode("json", h.stores[h:shared("Config/Game").DATASTORE]["p_" .. id])
end
local function write(h, id, value)
	h.stores[h:shared("Config/Game").DATASTORE]["p_" .. id] = serde.encode("json", value)
end
local nextUid = 500
local function build(h, colony, id, x, z)
	nextUid += 1
	local uid = tostring(nextUid)
	colony:set({ "buildings", uid }, {
		id = id,
		x = x,
		z = z,
		rot = 0,
		built = true,
		stored = 0,
		lastTick = h.epoch + h.time,
		worker = false,
	})
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	return uid
end
local function soldiers(h, id)
	local list = {}
	for _, u in h:serverModule("Services/UnitService").sim.units do
		if u.alive and u.owner == id then
			table.insert(list, u)
		end
	end
	return list
end
-- Counts server patches by path, for one player
local function patchCounter(h, player)
	local Net = h:shared("Net")
	local fire, seen = Net.fire, {}
	Net.fire = function(p, name, kind, mine, shared, ...)
		if p == player and name == "State" and kind == "patch" then
			for _, list in { mine or {}, shared or {} } do
				for _, patch in list do
					local key = table.concat(patch.p, "/")
					seen[key] = (seen[key] or 0) + 1
				end
			end
		end
		return fire(p, name, kind, mine, shared, ...)
	end
	return seen
end

return {
	["a quick rejoin waits for the last save, even while DataStores fail"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, 1)
		c:give("amber", 40)
		h.dataStoreFails = 2
		h:leave(p)
		local p2 = h:join("P1", 1)
		h:advance(0.4)
		t.eq(Colonies.get(p2), nil, "still waiting")
		h:advance(5)
		t.eq(Colonies.get(p2).data.amber, 40)
		h:assertClean()
	end,
	["a last save that keeps failing is handed back on return, and stored later if the player stays away"] = function(
		t
	)
		local h = boot()
		for id = 1, 2 do -- a first visit each, so both are on record
			h:leave((join(h, id)))
		end
		h:advance(5)
		local a, colony = join(h, 1)
		local b, other = join(h, 2)
		colony:set({ "sugar" }, 4321)
		other:set({ "sugar" }, 8765)
		h.dataStoreFails = math.huge
		h:leave(a)
		h:leave(b)
		h:advance(40) -- longer than the server tries at first
		t.ok(record(h, 1).data.sugar ~= 4321, "nothing got through")
		h.dataStoreFails = 0
		local _, again = join(h, 1)
		t.ok(again.data.sugar >= 4321, "the visit was not lost")
		h:advance(30)
		t.eq(record(h, 2).data.sugar, 8765, "stored without the player")
		t.eq(record(h, 2).lock, nil, "and let go")
	end,
	["a last save that failed never replaces what another server saved since"] = function(t)
		local h = boot()
		h:leave((join(h, 1)))
		h:advance(5)
		local a, colony = join(h, 1)
		colony:set({ "sugar" }, 4321)
		h.dataStoreFails = math.huge
		h:leave(a)
		h:advance(40)
		local newer = record(h, 1)
		newer.data.sugar, newer.lock, newer.by = 9999, nil, "elsewhere:1"
		write(h, 1, newer)
		h.dataStoreFails = 0
		h:advance(60)
		t.eq(record(h, 1).data.sugar, 9999)
		local _, again = join(h, 1)
		t.ok(again.data.sugar >= 9999, "the newer save wins")
	end,
	["leaving during the load gives the save back, and the next visit is not robbed of its lock"] = function(
		t
	)
		local h, Colonies = boot()
		local p, c = join(h, 1)
		c:give("amber", 7)
		h:leave(p)
		h:advance(1)
		local p2 = h:join("P1", 1)
		h:leave(p2)
		local p3 = h:join("P1", 1)
		h:advance(3)
		Colonies.get(p3):give("amber", 1)
		h:leave(p3)
		h:advance(1)
		t.eq(record(h, 1).data.amber, 8)
		t.eq(record(h, 1).lock, nil)
		h:assertClean()
	end,
	["a server that lost the profile neither saves over it nor lets the player go on"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, 1)
		c:give("amber", 999)
		-- frozen for longer than the lock lives: another server loaded, played and left
		write(h, 1, { data = { version = 1, amber = 5 } })
		h:env("server").spawn(function()
			Colonies.save(c)
		end)
		h:advance(1)
		t.eq(record(h, 1).data.amber, 5)
		t.ok(h.kicked[p], "kicked instead of playing on for nothing")
		h:assertClean()
	end,
	["NaN or infinity never replaces a good save"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, 1)
		c:give("amber", 5)
		local ok
		h:env("server").spawn(function()
			Colonies.save(c)
		end)
		h:advance(1)
		c.data.sugar = math.huge
		c.data.stats.kill = 0 / 0
		h:env("server").spawn(function()
			ok = Colonies.save(c)
		end)
		h:advance(1)
		t.eq(ok, false, "a receipt must not count this as stored")
		h:leave(p)
		h:advance(1)
		t.eq(record(h, 1).data.amber, 5)
		t.eq(record(h, 1).data.sugar, 500)
		t.eq(record(h, 1).lock, nil, "and the lock is still dropped")
		t.eq(pcall(c.give, c, "sugar", math.huge), false)
	end,
	["an old save missing nested fields is filled in without refunding the starter kit"] = function(t)
		local h = boot()
		local p, c = join(h, 1)
		h:leave(p)
		h:advance(1)
		local old = record(h, 1)
		old.data.queens = { owned = { breeze = 1, clove = 12 } }
		old.data.quests = { day = 0, slots = {} }
		old.data.research = { done = { bite_1 = true } }
		old.data.shop = { items = { { id = "retired_thing", stock = 2 } } }
		old.data.inventory = {}
		write(h, 1, old)
		p, c = join(h, 1)
		t.eq(c.data.queens.owned.breeze, 1)
		t.eq(c.data.queens.owned.clove, 5, "copies become levels")
		t.eq(c.data.queens.met, { breeze = true, clove = true })
		t.eq(c.data.queens.equipped, {})
		t.eq(c.data.queens.freeRollUsed, false)
		t.eq(c.data.quests.completed, 0)
		t.eq(c.data.research.active, {})
		t.eq(c.data.inventory, {})
		t.eq(h:request(p, "BuyItem", "retired_thing", 1), false)
		h:advance(5)
		h:assertClean()
	end,
	["a save from a newer version is refused and left alone"] = function(t)
		local h, Colonies = boot()
		join(h, 2)
		write(h, 1, { data = { version = 99, amber = 3 } })
		local p = join(h, 1)
		t.ok(h.kicked[p])
		t.eq(Colonies.get(p), nil)
		t.eq(record(h, 1).data, { version = 99, amber = 3 })
		t.eq(record(h, 1).lock, nil, "other servers can open it")
		h:assertClean()
	end,
	["shutdown releases players who were still loading"] = function(t)
		local h, Colonies = boot()
		local _, c = join(h, 1)
		c:give("amber", 11)
		h:join("P2", 2)
		for _, close in h.closers do -- nobody has been removed yet, unlike h:shutdown()
			h:_spawn(close)
		end
		h:advance(5)
		t.eq(record(h, 1).data.amber, 11)
		t.eq(record(h, 1).lock, nil)
		t.eq(record(h, 2).lock, nil)
		t.eq(next(Colonies.all()), nil)
		h:assertClean()
	end,
	["Studio without DataStores: the player who is already there still gets a working colony"] = function(t)
		local h = Harness.new()
		h.studio = true
		h.dataStoreFails = math.huge
		local p = h:join("P1", 1)
		h:runScripts("server")
		h:advance(2)
		local c = h:serverModule("Services/ColonyService").get(p)
		t.eq(c.data.derived.workers, 8, "production saw the join")
		t.ok(#c.data.shop.items > 0, "the shop too")
		t.ok(h:request(p, "Place", "crumb_pile", 28, 2, 0))
		h:assertClean()
		-- a live server must not hand out empty colonies instead
		local live = Harness.new()
		live.dataStoreFails = math.huge
		live:runScripts("server")
		local q = live:join("P1", 1)
		live:advance(90, 0.5)
		t.ok(live.kicked[q])
	end,
	["a long dig queue is not resent whenever it grows"] = function(t)
		local h = boot()
		local p, c = join(h, 1)
		c:set({ "inventory", "clay_flats" }, 9)
		for cx = 0, 7 do
			for cz = 0, 7 do
				c.data.land[`{cx},{cz}`] = true
			end
		end
		h:request(p, "Ready")
		local first
		for i = 1, 7 do
			local _, uid = h:request(p, "Place", "clay_flats", (i - 1) * 8, 40, 0)
			first = first or uid
		end
		h:advance(0.3)
		local seen = patchCounter(h, p)
		t.ok(h:request(p, "Place", "clay_flats", 64, 40, 0))
		h:advance(0.3)
		t.eq(seen["buildings/" .. first], nil, "its countdown did not change")
		local n = 0
		for _ in seen do
			n += 1
		end
		t.ok(n > 0 and n < 8, `{n} patches for one new site`)
		h:assertClean()
	end,
	["a new colour does not resend the plot"] = function(t)
		local h = boot()
		local p = join(h, 1)
		h:request(p, "Ready")
		h:advance(0.3)
		local seen = patchCounter(h, p)
		t.ok(h:request(p, "SetIdentity", "P1's Mound", 7, "star"))
		h:advance(0.3)
		t.eq(seen["plots/1"], nil)
		t.eq(seen["plots/1/color"], 1)
		h:assertClean()
	end,
	["moving a building does not reload the thorn towers"] = function(t)
		local h = boot()
		local p, c = join(h, 1)
		local tower = build(h, c, "thorn_wall", 20, 2)
		local turret = h:serverModule("Services/UnitService").sim.turrets
		turret["1:" .. tower].readyAt = 1e6
		t.ok(h:request(p, "Move", tower, 32, 2, 0))
		t.eq(turret["1:" .. tower].readyAt, 1e6)
		h:assertClean()
	end,
	["a crown worn only to hatch soldiers or grab land gives nothing lasting"] = function(t)
		local h = boot()
		local p, c = join(h, 1)
		local Territory = h:serverModule("Services/TerritoryService")
		local World = h:serverModule("World")
		c.data.queens.owned = { obsidian = 1, mirage = 1 }
		for i = 0, 16 do
			build(h, c, "soldier_den", 16 + (i % 5) * 6, (i // 5) * 6)
		end
		h:request(p, "EquipQueen", "obsidian", true)
		h:advance(30)
		t.eq(#soldiers(h, "1"), 32)
		h:request(p, "EquipQueen", "obsidian", false)
		t.eq(#soldiers(h, "1"), 20)
		t.eq(c.data.derived.soldierCap, 20)

		h:request(p, "EquipQueen", "mirage", true)
		t.eq(c.data.derived.conquerCap, 12)
		for i = 1, 6 do
			World.set({ "territories", "twig_" .. i, "owner" }, "1")
			World.set({ "territories", "pebble_" .. i, "owner" }, "1")
		end
		World.set({ "territories", "pebble_6", "owner" }, nil)
		h:request(p, "EquipQueen", "mirage", false)
		t.eq(Territory.countHeld("1"), 7)
		t.eq(c.data.derived.conquered, 7)
		t.eq(World.root.territories.pebble_1.owner, "1", "the best land is kept")
		h:assertClean()
	end,
	["a mutated barracks hatches stronger, marked soldiers"] = function(t)
		local h = boot()
		local p, c = join(h, 1)
		h:request(p, "Ready")
		local uid = build(h, c, "soldier_den", 20, 2)
		h:advance(12)
		local before = soldiers(h, "1")[1].maxHp
		local Net, Codec = h:shared("Net"), h:shared("Net/UnitCodec")
		local flags = {}
		local fire = Net.fire
		Net.fire = function(player, name, spawns, ...)
			if name == "Units" and spawns then
				for _, s in Codec.decodeSpawns(spawns) do
					if s.slot == 1 then
						table.insert(flags, s.flags)
					end
				end
			end
			return fire(player, name, spawns, ...)
		end
		h:serverModule("Services/BuildingService").setMutation(c, uid, "gilded")
		h:advance(1)
		t.eq(flags, { 1, 1 }, "clients are told about the living ones")
		t.near(soldiers(h, "1")[1].maxHp, before * 1.2, 0.01)
		build(h, c, "mutation_pool", 26, 2)
		local other = build(h, c, "soldier_den", 20, 12)
		h:shared("Config/Buildings").get("mutation_pool").aura.pct = 1
		h:advance(61)
		t.ok(c.data.buildings[other].mutation, "pools reach barracks")
		h:assertClean()
	end,
}
