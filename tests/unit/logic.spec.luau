local fs = require("@lune/fs")
local Harness = require("../harness")
local h = Harness.new()
local Modifiers = h:shared("Logic/Modifiers")
local Grid = h:shared("Logic/Grid")
local Patch = h:shared("Net/Patch")
local Codec = h:shared("Net/UnitCodec")
local Format = h:shared("Util/Format")
local Pick = h:shared("Logic/Pick")
local Buildings = h:shared("Config/Buildings")
local Game = h:shared("Config/Game")
local Research = h:shared("Config/Research")
local Units = h:shared("Config/Units")
local Territories = h:shared("Config/Territories")
local Recipes = h:shared("Config/Recipes")
local Materials = h:shared("Config/Materials")
local Quests = h:shared("Config/Quests")
local Shop = h:shared("Config/Shop")
local Queens = h:shared("Config/Queens")
local Events = h:shared("Config/Events")

local land = {}
for _, k in Game.START_CHUNKS do
	land[k] = true
end

return {
	["modifiers stack add, pct, mult and tags"] = function(t)
		local r = Modifiers.resolve({
			a = {
				{ stat = "unit.damage", op = "pct", value = 0.1 },
				{ stat = "unit.damage:heavy", op = "pct", value = 0.2 },
			},
			b = {
				{ stat = "unit.damage", op = "add", value = 1 },
				{ stat = "unit.damage", op = "mult", value = 2 },
			},
		})
		t.eq(Modifiers.get(r, "unit.damage", nil, 9), 10 * 1.1 * 2)
		t.eq(Modifiers.get(r, "unit.damage", "heavy", 9), 10 * 1.3 * 2)
		t.eq(Modifiers.get({}, "soldiers.cap"), 20)
	end,
	["grid placement rules"] = function(t)
		local def = Buildings.get("nursery") -- 6x4
		t.eq(Grid.blocked(Buildings.byId, land, {}, def, 24, 0, 0), nil)
		t.ok(Grid.blocked(Buildings.byId, land, {}, def, 23, 0, 0), "off land")
		t.ok(Grid.blocked(Buildings.byId, land, {}, def, 67, 0, 0), "too wide")
		t.eq(Grid.blocked(Buildings.byId, land, {}, def, 67, 0, 1), nil, "rotated fits")
		local placed = { a = { id = "nursery", x = 28, z = 4, rot = 0 } }
		t.ok(Grid.blocked(Buildings.byId, land, placed, def, 33, 7, 0), "overlap")
		t.eq(Grid.blocked(Buildings.byId, land, placed, def, 34, 4, 0), nil, "touching is fine")
		t.eq(Grid.blocked(Buildings.byId, land, placed, def, 29, 4, 0, "a"), nil, "moving itself")
		for rot = 0, 3 do
			local cf = Grid.localCFrame(def, 20, 4, rot)
			local x, z = Grid.tileAt(def, rot, cf.Position)
			t.eq({ x, z }, { 20, 4 }, "tileAt inverts localCFrame")
		end
	end,
	["land chunks must touch"] = function(t)
		t.eq(Grid.canBuyChunk(land, 1, 0), true)
		t.eq(Grid.canBuyChunk(land, 0, 0), false)
		t.eq(Grid.canBuyChunk(land, 2, 0), false)
		t.eq(Grid.chunkPrice(land), Game.LAND_BASE_COST)
	end,
	["patches replicate and coalesce"] = function(t)
		local w = Patch.writer({ a = { b = 1 }, list = {} })
		local client = Patch.clone(w.root)
		w:set({ "a", "b" }, 2)
		w:set({ "a", "b" }, 3)
		w:set({ "list", "x" }, { n = 1 })
		w:set({ "list", "x", "n" }, 5)
		w:set({ "a", "gone" }, nil)
		local patches = w:flush()
		for _, p in patches do
			Patch.apply(client, p)
		end
		t.eq(client, w.root)
		t.eq(#patches, 3)
		t.eq(w:flush(), nil)
	end,
	["unit packets round-trip and fit"] = function(t)
		local list = {}
		for i = 1, Codec.MAX_MOVES do
			table.insert(list, { nid = i, x = -900 + i, z = 12.5, hp = 1, yaw = math.pi })
		end
		local b = Codec.encodeMoves(70000, list)
		t.ok(buffer.len(b) <= 900)
		local seq, out = Codec.decodeMoves(b)
		t.eq(seq, 70000 % 65536)
		t.eq(out[3], list[3])
		local s = { nid = 9, def = 3, slot = 6, army = 4, x = 1, z = -2, hp = 1, flags = 1 }
		t.eq(Codec.decodeSpawns(Codec.encodeSpawns({ s }))[1], s)
		-- "elite" has a bit of its own beside "mutated" and every status, and all of them fit in the byte
		local sum = 1 + Codec.ELITE
		for _, bit in Codec.STATUS do
			sum += 2 * bit
		end
		t.eq(sum, 63)
		t.eq(Codec.decodeDeaths(Codec.encodeDeaths({ 5, 65535 })), { 5, 65535 })
		t.eq(Codec.decodeShots(Codec.encodeShots({ { from = 1, to = 2 } })), { { from = 1, to = 2 } })
	end,
	["number formatting"] = function(t)
		t.eq(Format.short(999), "999")
		t.eq(Format.short(1234), "1.23K")
		t.eq(Format.short(999999), "999K")
		t.eq(Format.short(1e6), "1M")
		t.eq(Format.short(2.5e10), "25B")
		t.eq(Format.short(3.3), "3.3")
		t.eq(Format.commas(1234567), "1,234,567")
		t.eq(Format.time(65), "1:05")
		t.eq(Format.time(3725), "1h 2m")
	end,
	["weighted pick"] = function(t)
		local w = function(x)
			return x
		end
		t.eq(Pick.weighted({ 1, 3 }, w, 0.2), 1)
		t.eq(Pick.weighted({ 1, 3 }, w, 0.3), 3)
		t.eq(Pick.weighted({ 0, 0 }, w, 0.5), nil)
		t.eq(Pick.weighted({ 1, 0 }, w, 1), 1)
	end,
	["catalogue references resolve"] = function(t)
		local stats = Game.BASE
		local function checkMods(owner, mods)
			for _, m in mods do
				local stat = string.split(m.stat, ":")[1]
				t.ok(stats[stat], `{owner}: unknown stat {m.stat}`)
			end
		end
		for _, b in Buildings.list do
			if b.requires then
				t.ok(Research.byId[b.requires], b.id .. " requires unknown research")
			end
			if b.unit then
				t.ok(Units.byId[b.unit], b.id .. " spawns unknown unit")
			end
			if b.material then
				t.ok(Materials.byId[b.material], b.id .. " makes unknown material")
			end
			checkMods(b.id, b.modifiers or {})
		end
		for _, r in Research.list do
			for _, req in r.requires do
				t.ok(Research.byId[req], r.id .. " requires " .. req)
			end
			for _, u in r.unlocks do
				t.ok(u:find("^feature:") or Buildings.byId[u], r.id .. " unlocks " .. u)
			end
			checkMods(r.id, r.modifiers)
		end
		for _, r in Recipes.list do
			t.ok(Buildings.byId[r.gives])
			for m in r.materials do
				t.ok(Materials.byId[m], r.id .. " needs " .. m)
			end
			for b in r.buildings do
				t.ok(Buildings.byId[b], r.id .. " needs " .. b)
			end
		end
		for _, k in Territories.kinds do
			for _, d in k.defenders do
				t.ok(Units.byId[d.unit])
			end
			for _, wave in k.reinforcements do
				for _, d in wave.units do
					t.ok(Units.byId[d.unit])
				end
			end
		end
		for _, tier in Quests.tiers do
			t.ok(tier.amber or Buildings.byId[tier.building])
		end
		local sold = {}
		for _, shelf in Shop.nightMarket.shelves do
			t.ok(#shelf.rows >= shelf.slots)
			for _, row in shelf.rows do
				t.ok(not sold[row[1]], row[1] .. " is on two shelves")
				sold[row[1]] = true
				t.ok(Buildings.byId[row[1]], row[1])
				t.ok(Buildings.byId[row[1]].amber, row[1] .. " has no amber price")
			end
		end
		for _, b in Buildings.list do
			t.ok(not b.amber or b.shop or sold[b.id], b.id .. " costs Amber but nobody sells it")
			if b.kind == "barracks" and not b.shop then
				t.ok(Units.powers[b.unit], b.unit .. " can do nothing special")
			end
		end
		for _, p in Shop.passes do
			checkMods(p.key, p.modifiers)
		end
		local single = {} -- what one building of a rarity costs
		for _, p in Shop.products do
			if p.grant.building then
				single[p.grant.building] = p.robux
			end
		end
		for _, p in Shop.products do
			if p.group == "bundle" then
				local apart = 0
				t.ok(next(p.grant.buildings or {}), p.key .. " holds nothing to look at")
				for id, count in p.grant.buildings do
					local def = Buildings.byId[id]
					t.ok(def.shop and not def.requires, `{id} in {p.key} is no use on the first day`)
					t.ok(def.tag ~= "mutate", `{p.key} sells a chance`)
					t.ok(p.once or not def.limit or def.limit >= 8, `{id} in {p.key} can't be placed twice`)
					apart += single[def.rarity] * count
				end
				t.ok(p.once or apart <= p.robux, `{p.key} undercuts single buildings: {apart} for {p.robux}`)
			end
		end
		local boosts, rarities = {}, {}
		local ids = require("../../src/shared/Config/ProductIds").products
		local source = fs.readFile("src/shared/Config/Shop.luau")
		for _, b in Shop.boosts do
			checkMods(b.key, b.modifiers)
			boosts[b.key] = true
		end
		for _, p in Shop.products do
			-- the harness empties the ids, so the source says whether each product takes its own
			t.ok(ids[p.key], p.key .. " has no line in ProductIds")
			local own = `key = "{p.key}",%s+id = Ids%.products%.{p.key},`
			t.ok(source:find(own), p.key .. " takes the id of another product")
			for key in p.grant.boosts or {} do
				t.ok(boosts[key], p.key)
			end
			for id in p.grant.buildings or {} do
				t.ok(Buildings.byId[id], p.key)
			end
			rarities[p.grant.building or ""] = true
		end
		for _, b in Buildings.list do
			t.ok(not b.shop or rarities[b.rarity], b.id .. " has no Robux price")
		end
		for _, q in Queens.list do
			checkMods(q.id, q.modifiers)
		end
		for _, e in Events.list do
			checkMods(e.id, e.modifiers)
			t.ok(not e.boss or Units.byId[e.boss])
		end
		local total = 0
		for rarity, percent in Queens.chance do
			total += percent
			t.ok(#Queens.byRarity[rarity] > 0, rarity)
		end
		t.near(total, 100, 1e-6, "queen odds total 100%")
		for _, s in Game.START_BUILDINGS do
			t.eq(Grid.blocked(Buildings.byId, land, {}, Buildings.get(s.id), s.x, s.z, s.rot), nil)
		end
	end,
	["territories do not overlap and plots face the centre"] = function(t)
		for i, a in Territories.list do
			for j, b in Territories.list do
				if i < j then
					t.ok(
						(a.position - b.position).Magnitude > a.radius + b.radius,
						a.id .. " overlaps " .. b.id
					)
				end
			end
		end
		for slot = 1, 6 do
			local cf = Territories.plotCFrame(slot)
			t.near(cf.LookVector:Dot(-cf.Position.Unit), 1, 1e-3)
			local twig = Territories.byId["twig_" .. slot]
			t.ok((cf.Position - twig.position).Magnitude < 210, "front outpost is in front of its plot")
		end
	end,
}
