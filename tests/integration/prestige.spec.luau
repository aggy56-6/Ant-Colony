-- Prestige: every saved field has a fate, what was paid for or given stays, and the new life works from its first second.
local fs = require("@lune/fs")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	h:shared("Config/Bots").MAX = 0
	return h, h:serverModule("Services/ColonyService")
end
local function join(h, Colonies, name, id)
	local p = h:join(name, id)
	h:advance(1)
	h:settle(p)
	h:request(p, "Ready")
	return p, Colonies.get(p)
end
local function rich(h, c)
	c:set({ "stats", "earn" }, h:shared("Logic/Prestige").need(c.data.prestige.level) * 1.1)
end
-- Dug up and put back at the same place; returns whether it stood at once
local function putBack(h, p, c, uid, x, z)
	local id = c.data.buildings[uid].id
	assert(h:request(p, "PickUp", uid))
	local ok, new = h:request(p, "Place", id, x, z, 0)
	assert(ok, tostring(new))
	return c.data.buildings[new].built, new
end
local function count(map)
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

return {
	["every field of the save has a fate"] = function(t)
		local h = boot()
		local fate = h:serverModule("Data/Rebirth").fate
		local body = fs.readFile("src/shared/Types.luau"):match("\nexport type Profile = {\n(.-)\n}\n")
		local named = {}
		for line in body:gmatch("[^\n]+") do
			local field = line:match("^\t(%w+): ")
			if field then
				named[field] = true
				t.ok(fate[field], `what happens to "{field}" at a prestige? Decide it in Data/Rebirth`)
			end
		end
		t.ok(count(named) > 30, "the type was read")
		for field in fate do
			t.ok(named[field], field .. " is no field any more")
		end
	end,

	["starts over, keeps what lasts, and is saved at once"] = function(t)
		local h, Colonies = boot({ fresh = true })
		local p, c = join(h, Colonies, "A", 1)
		local Units = h:serverModule("Services/UnitService")
		local World = h:serverModule("World")
		local Building = h:serverModule("Services/BuildingService")
		local d = c.data
		local function soldiers()
			local n = 0
			for _, u in Units.sim.units do
				n += if u.owner == c.id then 1 else 0
			end
			return n
		end
		t.ok(not (h:request(p, "Prestige")), "not earned yet")
		t.eq(d.prestige.level, 0)

		d.research.done.dig_1, d.research.active.dig_2 = true, h.epoch + h.time + 9999
		d.research.queue = { "luck_1" }
		d.queens.owned.honey, d.claims.welcome, d.claims.craftTier2 = 2, true, true
		d.protection = 0
		c:give("sugar", 5e9)
		c:give("amber", 77)
		d.materials.crumbs = 50
		d.land["1,1"] = true
		Building.addItem(c, "glowworm_den", 1, true) -- paid for
		Building.addItem(c, "glowworm_den", 2) -- bought with Sugar
		Building.addItem(c, "bolas_den", 1) -- of the Night Market
		Building.addItem(c, "spore_archive", 1)
		Building.addItem(c, "bullet_den", 1)
		t.ok(h:request(p, "Place", "bolas_den", 26, 2, 0))
		t.ok(h:request(p, "Place", "bullet_den", 26, 14, 0))
		h:advance(400, 1)
		t.ok(soldiers() > 0, "has soldiers")
		Building.finishDigging(c)
		c.data.shop.wish = "bullet_den"
		rich(h, c)
		local spawned = h.stores
		t.ok(not (h:request(p, "Prestige")), "there is something to choose")
		for _, id in { "honeypot_vault", "bolas_den", "x" } do -- not owned, stays anyway, no building
			h:advance(1.1)
			local ok, why = h:request(p, "Prestige", id)
			t.ok(not ok and why:find("keep"), why)
		end
		h:advance(1.1)
		t.eq(d.prestige.level, 0)
		local ok, result = h:request(p, "Prestige", "bullet_den")
		t.ok(ok, tostring(result))
		h:advance(2)

		t.eq(d.prestige.level, 1)
		t.eq(d.sugar, h:shared("Logic/Prestige").startSugar(1))
		t.eq(d.amber, 77)
		t.eq(next(d.buildings), nil)
		t.eq(next(d.materials), nil)
		t.eq(d.land["1,1"], nil)
		t.eq(d.inventory.glowworm_den, 1)
		t.eq(d.kept.glowworm_den, 1)
		t.eq(d.inventory.bolas_den, 1, "it stood in the yard and came along")
		t.eq(d.inventory.spore_archive, nil)
		t.eq(d.inventory.bullet_den, 1, "the one picked")
		t.eq(d.kept.bullet_den, 1)
		t.eq(d.dug, { bolas_den = 1, bullet_den = 1 }, "both were dug, the glowworms never")
		t.ok(d.inventory.crumb_pile >= 1 and d.inventory.egg_chamber >= 1 and d.inventory.soldier_den >= 1)
		t.ok(d.research.done.dig_1 and d.research.active.dig_2, "skills stay, learning goes on")
		t.eq(#d.research.queue, 0)
		t.eq(d.queens.owned.honey, 2)
		t.ok(d.claims.welcome and not d.claims.craftTier2)
		t.eq(d.settings.tutorial, 100)
		t.eq(d.shop.tier, 1)
		t.eq(d.shop.wish, "bullet_den")
		t.ok(#d.shop.items > 0, "the shop is open")
		t.eq(soldiers(), 0)
		t.eq(next(World.root.plots[c.slot].buildings), nil)
		t.eq(World.root.plots[c.slot].prestige, 1)
		t.near(d.protection, h:shared("Config/Prestige").SHELTER, 5)
		t.ok(not (h:request(p, "Prestige")), "not again right away")

		-- the new life: quick digs, workers, goods, a sale with the boost
		t.ok(h:request(p, "Place", "egg_chamber", 26, 2, 0))
		t.ok(h:request(p, "Place", "crumb_pile", 34, 2, 0))
		h:advance(8, 0.5)
		t.eq(#d.digQueue, 0, "the first digs are quick")
		h:advance(60, 1)
		h:request(p, "CollectAll")
		local before = d.sugar
		t.ok(h:request(p, "Sell"))
		t.ok(d.sugar > before)
		t.eq(d.derived.incomeMult, 1.25)
		t.eq(d.derived.queenLuck, 1.56)

		-- what was dug before stands at once, and is neither a dig nor one of the quick ones
		local builds = d.stats.build
		c:set({ "prestige", "built" }, builds - 100)
		local there, uid = h:request(p, "Place", "bolas_den", 26, 14, 0)
		t.ok(there, uid)
		t.ok(d.buildings[uid].built and #d.digQueue == 0, "at once")
		t.eq(d.stats.build, builds)
		there, uid = h:request(p, "Place", "glowworm_den", 38, 14, 0)
		t.ok(there, uid)
		t.ok(not d.buildings[uid].built, "never dug before")
		h:assertClean()

		-- after a crash the new colony is there
		local h2, Colonies2 = boot({ fresh = true, stores = spawned, epoch = h.epoch + h.time + 4000 })
		local _, again = join(h2, Colonies2, "A", 1)
		t.eq(again.data.prestige.level, 1)
		t.eq(again:stat("income"), 1.25)
		h2:assertClean()
	end,

	["selling a kept building gives it up, one bought with Sugar goes first"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, Colonies, "A", 1)
		local Building = h:serverModule("Services/BuildingService")
		Building.addItem(c, "bullet_den", 1, true)
		Building.addItem(c, "bullet_den", 1)
		t.ok(h:request(p, "SellItem", "bullet_den", 1))
		t.eq(c.data.kept.bullet_den, 1)
		t.ok(h:request(p, "SellItem", "bullet_den", 1))
		t.eq(c.data.kept.bullet_den, nil)
	end,

	["old saves keep their gifts, and nothing is guessed on top"] = function(t)
		local h = boot()
		local saved = h:serverModule("Data/Template").new(0)
		saved.kept, saved.prestige = nil, nil
		saved.inventory =
			{ glowworm_den = 3, moonwell = 1, golden_vault = 5, soldier_den = 4, spore_archive = 2 }
		saved.claims.welcome = true
		saved.daily.claimed = 15 -- twice round, so two vaults
		local plain = h:serverModule("Data/Template").upgrade(h:shared("Net/Patch").clone(saved), 100)
		t.eq(plain.kept, { soldier_den = 1, golden_vault = 2 })
		t.eq(plain.prestige.level, 0)
	end,

	["Mythics that were guessed into the permanent stash become ordinary ones"] = function(t)
		local h = boot()
		local Template, Permanent = h:serverModule("Data/Template"), h:shared("Logic/Permanent")
		local mythic = {}
		for _, def in h:shared("Config/Buildings").list do
			if def.rarity == "Mythic" and def.shop and not def.keep and #mythic < 3 then
				table.insert(mythic, def.id)
			end
		end
		local function save(level)
			local s = Template.new(0)
			s.version, s.prestige.level = 2, level
			s.inventory = { pebble_mine = 1, [mythic[1]] = 1, [mythic[2]] = 1 }
			s.buildings["9"] = {
				id = mythic[3],
				x = 1,
				z = 1,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				stays = true,
			}
			s.kept = { pebble_mine = 1, [mythic[1]] = 1, [mythic[2]] = 1, [mythic[3]] = 1 }
			s.dug = { [mythic[3]] = 1 }
			return s
		end
		local fresh = Template.upgrade(save(0), 100)
		t.eq(fresh.kept, { pebble_mine = 1 }, "a prize of the group's gift stays")
		t.eq(fresh.inventory[mythic[1]], 1, "nothing is taken away")
		t.eq(fresh.buildings["9"].stays, nil)
		t.eq(fresh.dug[mythic[3]], 1, "it stands finished")
		t.eq(Permanent.copies(fresh, mythic[3]).count, 0)
		local risen, left = Template.upgrade(save(1), 100), 0
		for _, id in mythic do
			left += risen.kept[id] or 0
		end
		t.eq(left, 1, "one prestige, one pick")
		local again = h:shared("Net/Patch").clone(risen)
		t.eq(Template.upgrade(again, 200).kept, risen.kept, "only once")
	end,

	["luck grows by multiplying and stays within bounds"] = function(t)
		local h = boot()
		local Prestige = h:shared("Logic/Prestige")
		local function luck(level)
			for _, m in Prestige.modifiers(level) do
				if m.stat == "queen.luck" then
					return m.value
				end
			end
			return 1
		end
		t.near(luck(4) / luck(3), 1.56, 1e-6)
		t.eq(luck(500), h:shared("Config/Prestige").QUEEN_LUCK.most)
		local chances = h:shared("Logic/Court").chances(0, luck(500) * 1.75, {})
		local total, titans = 0, 0
		for id, chance in chances do
			total += chance
			titans += if h:shared("Config/Queens").byId[id].rarity == "Titan" then chance else 0
		end
		t.near(total, 1, 1e-6)
		t.ok(titans < 0.02, "the rarest stay rare")
		t.ok(Prestige.need(1) > Prestige.need(0))
	end,

	["a wild yard and other players' soldiers see it as moving out and in"] = function(t)
		local h, Colonies = boot()
		local a, ca = join(h, Colonies, "A", 1)
		local _, cb = join(h, Colonies, "B", 2)
		local Territory = h:serverModule("Services/TerritoryService")
		local World = h:serverModule("World")
		ca.data.protection, cb.data.protection = 0, 0
		h:serverModule("Services/ProtectionService").set(ca, 0)
		h:serverModule("Services/ProtectionService").set(cb, 0)
		cb.data.armies["1"].target = "home_" .. ca.slot
		local _ = Territory
		rich(h, ca)
		t.ok(h:request(a, "Prestige", "none"))
		h:advance(2)
		t.eq(cb.data.armies["1"].target, nil, "the new base is sheltered")
		for id, land in World.root.territories do
			t.ok(land.owner ~= ca.id, id)
		end
		h:assertClean()
	end,

	["permanent: at once only for a copy that was finished before"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, Colonies, "A", 1)
		local Building = h:serverModule("Services/BuildingService")
		local Permanent = h:shared("Logic/Permanent")
		local d = c.data
		d.buildings, d.digQueue, d.inventory, d.kept, d.dug = {}, {}, {}, {}, {}
		d.stats.build = 100
		Building.addItem(c, "spore_archive", 2, true)
		Building.addItem(c, "spore_archive", 2)
		local function place(x, z)
			local ok, uid = h:request(p, "Place", "spore_archive", x, z, 0)
			t.ok(ok, uid)
			return uid, d.buildings[uid].built
		end

		local a, built = place(26, 2)
		t.ok(not built, "the first time it is dug")
		t.ok(d.buildings[a].stays, "a permanent copy goes first")
		built, a = putBack(h, p, c, a, 26, 2)
		t.ok(not built, "half a dig counts for nothing")
		t.eq(d.dug.spore_archive, nil)
		Building.finishDigging(c)
		t.eq(d.dug.spore_archive, 1)
		local builds = d.stats.build
		for _ = 1, 3 do
			built, a = putBack(h, p, c, a, 26, 2)
			t.ok(built, "dug before")
		end
		t.eq(d.stats.build, builds, "no quest counts it again")
		t.eq(d.dug.spore_archive, 1)

		local b, there = place(38, 2)
		t.ok(not there, "one was dug, not two")
		Building.finishDigging(c)
		t.eq(d.dug.spore_archive, 2)
		local o
		o, there = place(50, 2)
		t.ok(not there and not d.buildings[o].stays, "an ordinary one is dug the first time")
		Building.finishDigging(c)
		t.eq(d.dug.spore_archive, 3)
		built, o = putBack(h, p, c, o, 50, 2)
		t.ok(built and not d.buildings[o].stays, "and stands at once from then on")
		built = putBack(h, p, c, a, 26, 2)
		t.ok(built, "a permanent one still stands at once beside it")

		-- ordinary copies are sold first; then a permanent one takes its dig along
		t.eq(Permanent.copies(d, "spore_archive"), { count = 2, stashed = 0, placed = 2, ready = 0 })
		t.ok(not Permanent.loses(d, "spore_archive", 2) and Permanent.loses(d, "spore_archive", 3))
		t.ok(h:request(p, "SellItem", "spore_archive", 1))
		t.ok(h:request(p, "SellBuilding", b))
		t.eq(d.kept.spore_archive, 2)
		t.ok(d.buildings[o].stays, "the last ordinary one becomes the permanent one")
		t.ok(h:request(p, "SellBuilding", o))
		t.eq(d.kept.spore_archive, 1)
		t.eq(d.dug.spore_archive, 1, "a finished one sold takes its dig along")
		for uid in table.clone(d.buildings) do
			t.ok(h:request(p, "SellBuilding", uid))
		end
		t.eq(d.kept.spore_archive, nil)
		t.eq(d.dug.spore_archive, nil)
		Building.addItem(c, "spore_archive", 1, true)
		_, there = place(26, 2)
		t.ok(not there, "a new gift is dug like any other")
		h:advance(1)
		t.eq(h:request(p, "Prestige"), false)
		h:assertClean()
	end,

	["permanent: putting barracks back is no quicker way to a new soldier"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, Colonies, "A", 1)
		local Building = h:serverModule("Services/BuildingService")
		local force = h:serverModule("Services/UnitService").sim
		local d = c.data
		d.buildings, d.digQueue, d.inventory = {}, {}, {}
		local function soldiers()
			local n = 0
			for _, u in force.units do
				n += if u.owner == c.id then 1 else 0
			end
			return n
		end
		Building.addItem(c, "bullet_den", 1, true)
		local ok, uid = h:request(p, "Place", "bullet_den", 26, 14, 0)
		t.ok(ok, uid)
		Building.finishDigging(c)
		h:advance(2)
		t.ok(soldiers() > 0)
		local built = putBack(h, p, c, uid, 26, 14)
		t.ok(built)
		h:advance(2)
		t.eq(soldiers(), 0, "it hatches at its own pace")
		h:advance(h:shared("Config/Buildings").byId.bullet_den.spawnInterval + 1, 0.2)
		t.ok(soldiers() > 0)
	end,

	["permanent: old saves count what stands finished"] = function(t)
		local h = boot()
		local Template = h:serverModule("Data/Template")
		local saved = Template.new(0)
		saved.dug = nil
		saved.kept = { spore_archive = 1 }
		saved.inventory = {}
		local function b(id, built)
			return { id = id, x = 0, z = 0, rot = 0, built = built, stored = 0, lastTick = 0, worker = false }
		end
		saved.buildings = {
			["1"] = b("spore_archive", true),
			["2"] = b("spore_archive", true),
			["3"] = b("bolas_den", true),
			["4"] = b("moonwell", false),
		}
		local up = Template.upgrade(saved, 100)
		t.eq(up.dug, { spore_archive = 2, bolas_den = 1 })
		t.eq(up.everBuilt, { spore_archive = true, bolas_den = true })
		t.eq((up.buildings["1"].stays and 1 or 0) + (up.buildings["2"].stays and 1 or 0), 1)
	end,

	["once built, always built: every finished copy stands at once, and no other"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, Colonies, "A", 1)
		local Building = h:serverModule("Services/BuildingService")
		local d = c.data
		d.buildings, d.digQueue, d.inventory, d.kept, d.dug = {}, {}, {}, {}, {}
		d.stats.build = 100
		local function place(x)
			local ok, uid = h:request(p, "Place", "spore_archive", x, 2, 0)
			t.ok(ok, uid)
			return uid, d.buildings[uid].built
		end
		Building.addItem(c, "spore_archive", 1)
		local a, built = place(26)
		t.ok(not built)
		Building.finishDigging(c)
		local builds = d.stats.build
		t.ok(h:request(p, "PickUp", a))

		-- the finished one goes first, the new one beside it is dug
		Building.addItem(c, "spore_archive", 1)
		a, built = place(26)
		t.ok(built, "finished once")
		local b
		b, built = place(38)
		t.ok(not built, "never finished")
		t.eq(d.stats.build, builds, "no quest counts the first one again")

		-- a half dug one in the Stash is still a new one, and is what gets sold first
		t.ok(h:request(p, "PickUp", b))
		t.ok(h:request(p, "PickUp", a))
		t.eq(d.dug.spore_archive, 1)
		t.ok(h:request(p, "SellItem", "spore_archive", 1))
		t.eq(d.dug.spore_archive, 1, "the unfinished one was sold")
		a, built = place(26)
		t.ok(built)

		-- selling the finished one and buying another means digging
		Building.addItem(c, "spore_archive", 1)
		t.ok(h:request(p, "SellBuilding", a))
		t.eq(d.dug.spore_archive, nil)
		a, built = place(26)
		t.ok(not built, "sold while it stood")
		Building.finishDigging(c)
		t.ok(h:request(p, "PickUp", a))
		t.ok(h:request(p, "SellItem", "spore_archive", 1))
		Building.addItem(c, "spore_archive", 1)
		a, built = place(26)
		t.ok(not built, "sold out of the Stash")

		-- a prestige takes the ordinary ones, and what was finished with them
		Building.finishDigging(c)
		rich(h, c)
		t.ok(h:request(p, "Prestige", "none"))
		h:advance(2)
		t.eq(d.dug.spore_archive, nil)
		h:assertClean()
	end,

	["once built, always built: saves in which only permanent ones counted"] = function(t)
		local h = boot()
		local Template = h:serverModule("Data/Template")
		local saved = Template.new(0)
		local function b(id, done, stays)
			return {
				id = id,
				x = 0,
				z = 0,
				rot = 0,
				built = done,
				stored = 0,
				lastTick = 0,
				worker = false,
				stays = stays,
			}
		end
		saved.version = 3
		saved.kept, saved.dug = { spore_archive = 2 }, { spore_archive = 2, bolas_den = 1 }
		saved.inventory = { spore_archive = 1, crumb_pile = 3 } -- a permanent one that was finished
		saved.buildings = {
			["1"] = b("spore_archive", true, true),
			["2"] = b("spore_archive", true),
			["3"] = b("bolas_den", true),
			["4"] = b("crumb_pile", true),
			["5"] = b("crumb_pile", false),
		}
		local up = Template.upgrade(saved, 100)
		t.eq(up.dug, { spore_archive = 3, bolas_den = 1, crumb_pile = 1 })
		local again = h:shared("Net/Patch").clone(up)
		t.eq(Template.upgrade(again, 200).dug, up.dug, "only once")
	end,

	["the pick: one out of the Stash stands at once if it was ever finished"] = function(t)
		for _, finished in { true, false } do
			local h, Colonies = boot()
			local p, c = join(h, Colonies, "A", 1)
			local Building = h:serverModule("Services/BuildingService")
			local d = c.data
			d.buildings, d.digQueue = {}, {}
			c:set({ "settings", "tutorial" }, 100)
			Building.addItem(c, "spore_archive", 1)
			local ok, uid = h:request(p, "Place", "spore_archive", 26, 2, 0)
			t.ok(ok, uid)
			if finished then
				Building.finishDigging(c)
			end
			t.ok(h:request(p, "PickUp", uid))
			rich(h, c)
			t.ok(h:request(p, "Prestige", "spore_archive"))
			h:advance(2)
			t.eq(d.everBuilt.spore_archive, if finished then true else nil, "it is remembered for good")
			ok, uid = h:request(p, "Place", "spore_archive", 26, 2, 0)
			t.ok(ok, uid)
			t.eq(d.buildings[uid].built, finished)
			h:assertClean()
		end
	end,

	["the pick: ordinary buildings only, the best first"] = function(t)
		local h = boot()
		local Permanent = h:shared("Logic/Permanent")
		local d = h:serverModule("Data/Template").new(0)
		d.inventory = { crumb_pile = 3, bullet_den = 1, bolas_den = 1, spore_archive = 1 }
		d.kept = { spore_archive = 1 }
		d.buildings = {}
		local list = {}
		for i, choice in Permanent.choices(d) do
			list[i] = choice.id
		end
		t.eq(list, { "bullet_den", "crumb_pile" })
	end,
}
