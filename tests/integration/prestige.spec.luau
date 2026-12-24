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
		c.data.shop.wish = "bullet_den"
		rich(h, c)
		local spawned = h.stores
		local ok, result = h:request(p, "Prestige")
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
		t.eq(d.inventory.bullet_den, nil)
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
		t.eq(d.derived.queenLuck, 1.15)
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

	["old saves keep their gifts and as many buildings as they made purchases"] = function(t)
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
		saved.receipts = { "a", "b" }
		saved.wishes = { Legendary = "spore_archive" }
		local paid = h:serverModule("Data/Template").upgrade(saved, 100)
		t.eq(
			paid.kept,
			{ soldier_den = 1, golden_vault = 2, spore_archive = 2, moonwell = 1, glowworm_den = 1 }
		)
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
		t.near(luck(4) / luck(3), 1.15, 1e-6)
		t.eq(luck(500), 10)
		local chances = h:shared("Logic/Court").chances(0, luck(500) * 1.75, {})
		local total, titans = 0, 0
		for id, chance in chances do
			total += chance
			titans += if h:shared("Config/Queens").byId[id].rarity == "Titan" then chance else 0
		end
		t.near(total, 1, 1e-6)
		t.ok(titans < 0.0005, "the rarest stay rare")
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
		t.ok(h:request(a, "Prestige"))
		h:advance(2)
		t.eq(cb.data.armies["1"].target, nil, "the new base is sheltered")
		for id, land in World.root.territories do
			t.ok(land.owner ~= ca.id, id)
		end
		h:assertClean()
	end,
}
