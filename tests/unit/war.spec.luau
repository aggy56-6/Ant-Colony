local Harness = require("../harness")
local h = Harness.new()
local Combat = h:serverModule("Sim/Combat")
local Units = h:shared("Config/Units")
local Territories = h:shared("Config/Territories")
local Barracks = h:shared("Config/Barracks")

local function setup(allies)
	local sim = Combat.new(allies or {})
	local nid = 0
	local function add(owner, unit, x, z, goal, extra)
		nid += 1
		local def = Units.byId[unit]
		local spec = {
			nid = nid,
			owner = owner,
			player = owner ~= "neutral",
			slot = 1,
			def = def,
			stats = { hp = def.hp, damage = def.damage, range = def.range, speed = def.speed },
			x = x,
			z = z,
			seat = nid,
			goal = goal,
		}
		for k, v in extra or {} do
			spec[k] = v
		end
		return sim:spawn(spec)
	end
	local function run(seconds, each)
		for _ = 1, seconds * 10 do
			sim:step(0.1)
			if each then
				each()
			end
		end
	end
	return sim, add, run
end
local function living(sim, owner)
	local n = 0
	for _, u in sim.units do
		n += if u.alive and u.owner == owner then 1 else 0
	end
	return n
end
-- Army strength it takes to beat a neutral garrison, with no reinforcements
local function siege(kind, army)
	local sim, add, run = setup()
	local zone = sim:addZone("z", 0, 0, 30)
	for _, row in Territories.kinds[kind].defenders do
		for i = 1, row.count do
			add("neutral", row.unit, i * 3, 0, zone, { guard = true })
		end
	end
	for unit, count in army do
		for i = 1, count do
			add("a", unit, i % 5 * 4 - 8, -90 - i // 5 * 4, zone)
		end
	end
	run(60)
	return living(sim, "neutral") == 0
end

return {
	["marchers detour around garrisons and arrive"] = function(t)
		local sim, add, run = setup()
		local block = sim:addZone("block", 0, 0, 30)
		local goal = sim:addZone("goal", 0, 200, 30)
		for i = 1, 4 do
			add("neutral", "spitter", i * 3, 0, block, { guard = true })
		end
		local squad = {}
		for i = 1, 5 do
			squad[i] = add("a", "soldier", i, -150, goal)
		end
		run(40)
		for _, u in squad do
			t.eq(u.hp, u.maxHp, "untouched")
			t.eq(u.zone, goal)
		end
		t.eq(living(sim, "neutral"), 4)
	end,
	["guards chase intruders no further than their leash, then return and heal"] = function(t)
		local sim, add, run = setup()
		local zone = sim:addZone("z", 0, 0, 30)
		local guard = add("neutral", "bullet_ant", 0, 0, zone, { guard = true, seat = 0 })
		local runner = add("a", "dragonfly", 10, 0, zone)
		run(3)
		t.ok(guard.hp < guard.maxHp, "hurt")
		sim:remove(runner)
		local bait = add("a", "ground_beetle", 20, 0, nil)
		bait.homeX, bait.homeZ = 300, 0
		local furthest = 0
		sim:order(bait, nil)
		run(25, function()
			furthest = math.max(furthest, math.sqrt(guard.x ^ 2 + guard.z ^ 2))
		end)
		t.ok(furthest < zone.region + 5, "leashed")
		t.ok(guard.alive and guard.x ^ 2 + guard.z ^ 2 < 50, "back at its post")
		t.eq(guard.hp, guard.maxHp, "healed")
	end,
	["allies and sheltered colonies are never hit, even by splash"] = function(t)
		local sim, add, run = setup({ a = { b = true }, b = { a = true } })
		local zone = sim:addZone("z", 0, 0, 30)
		local friend = add("b", "velvet_ant", 20, 1, zone)
		add("a", "stag_beetle", 16, 0, zone)
		local guard = add("neutral", "bullet_ant", 21, 0, zone, { guard = true })
		run(1)
		t.ok(guard.hp < guard.maxHp, "the blow landed")
		t.ok(friend.maxHp - friend.hp <= 95, "only the guard's own sting hurt the ally")

		local sim2, add2, run2 = setup()
		local camp = sim2:addZone("camp", 0, 0, 28)
		camp.safeFor = "a"
		local sentry = add2("neutral", "worker_guard", 2, 0, camp, { guard = true })
		local newcomer = add2("a", "medic", 5, 0, camp)
		run2(1)
		local bully = add2("b", "stag_beetle", 0, 4, camp)
		run2(10)
		t.eq(sentry.hp, sentry.maxHp, "strangers can't clear the camp")
		t.eq(bully.hp, bully.maxHp, "and are ignored in return")
		t.ok(newcomer.hp > 400, "only the guard's own bites hurt the newcomer")
		camp.safeFor = nil
		run2(10)
		t.ok(not sentry.alive and not newcomer.alive, "fair game afterwards")
	end,
	["air, ground and velvet targeting rules"] = function(t)
		local sim, add, run = setup()
		local zone = sim:addZone("z", 0, 0, 40)
		local flier = add("a", "wasp", 0, 0, zone)
		local walker = add("b", "soldier", 5, 0, zone)
		run(0.5)
		t.ok(walker.hp < walker.maxHp and flier.hp == flier.maxHp, "soldiers can't reach a flier")
		sim:remove(walker)
		local velvet = add("b", "velvet_ant", 5, 0, zone)
		run(5)
		t.eq(velvet.hp, velvet.maxHp, "fliers can't target velvet ants")
	end,
	["projectiles take time; medics heal; drummers extend reach once"] = function(t)
		local sim, add, run = setup()
		local zone = sim:addZone("z", 0, 0, 40)
		local target = add("b", "tarantula", 30, 0, nil)
		add("a", "spitter", 0, 0, zone)
		run(0.4)
		t.eq(target.hp, target.maxHp, "still in the air")
		run(1)
		t.ok(target.hp < target.maxHp)

		local sim2, add2, run2 = setup()
		local hurt = add2("a", "stag_beetle", 0, 0, nil)
		hurt.hp = 1000
		hurt.foughtAt = 1e9 -- no resting
		add2("a", "medic", 4, 0, nil)
		run2(3)
		t.ok(hurt.hp >= 1000 + 2 * Units.byId.medic.heal, "healed")
		local archer = add2("a", "spitter", 10, 0, nil)
		add2("a", "drummer", 10, 5, nil)
		add2("a", "drummer", 14, 5, nil)
		run2(3)
		-- 34 studs of reach becomes 39.1, not 44.2
		local far = add2("b", "tarantula", archer.x + 34 * 1.15 + 1.3 + 5 - 0.5, archer.z, nil)
		far.speed, far.damage = 0, 0
		archer.target = far
		archer.speed = 0
		run2(2)
		t.ok(far.hp < far.maxHp, "one drum is heard")
		local further = add2("b", "tarantula", archer.x + 34 * 1.3 + 1.3 + 5 - 0.5, archer.z, nil)
		sim2:remove(far)
		run2(1) -- what is in the air splashes
		further.hp = further.maxHp
		further.speed = 0
		archer.target = further
		run2(2)
		t.eq(further.hp, further.maxHp, "two drums don't stack")
	end,
	["thorn towers strike raiders, spare friends, and earn the kill"] = function(t)
		local sim, add, run = setup({ a = { b = true }, b = { a = true } })
		sim.turrets.x = { owner = "a", x = 0, z = 0, damage = 80, range = 48, cooldown = 1, readyAt = 0 }
		local killer
		sim.onDeath = function(_, by)
			killer = by
		end
		local friend = add("b", "medic", 5, 0, nil)
		local raider = add("c", "medic", 20, 0, nil)
		run(9)
		t.ok(not raider.alive)
		t.eq(killer, "a")
		t.eq(friend.hp, friend.maxHp)
	end,
	["a packed army spreads out"] = function(t)
		local sim, add, run = setup()
		local zone = sim:addZone("z", 0, 0, 40)
		for i = 1, 30 do
			add("a", "bullet_ant", 0, 0, zone)
		end
		run(15)
		local overlaps = 0
		for i, u in sim.units do
			for j = i + 1, #sim.units do
				local v = sim.units[j]
				if math.sqrt((u.x - v.x) ^ 2 + (u.z - v.z) ^ 2) < (u.radius + v.radius) * 0.7 then
					overlaps += 1
				end
			end
		end
		t.ok(overlaps <= 3, `{overlaps} pairs overlap badly`)
	end,
	["460 units tick inside the budget"] = function(t)
		local sim, add, run = setup()
		for _, d in Territories.list do
			local zone = sim:addZone(d.id, d.position.X, d.position.Z, d.radius)
			for _, row in Territories.kinds[d.kind].defenders do
				for i = 1, row.count do
					add("neutral", row.unit, zone.x + i * 3, zone.z, zone, { guard = true })
				end
			end
		end
		local mix =
			{ "soldier", "spitter", "bullet_ant", "flying_ant", "venom_adept", "wasp", "medic", "drummer" }
		for p = 1, 6 do
			for i = 1, 38 do
				add(
					"p" .. p,
					mix[i % #mix + 1],
					100 * math.cos(p) + i % 6 * 4,
					100 * math.sin(p) + i // 6 * 4,
					sim.zones.picnic
				)
			end
		end
		t.ok(#sim.units > 450)
		local ticks, start = 0, os.clock()
		run(8, function()
			ticks += 1
		end)
		local ms = (os.clock() - start) / ticks * 1000
		t.ok(ms < 5, `{ms} ms per tick`)
	end,
	["the first rungs of the ladder are climbable"] = function(t)
		t.eq(siege("TwigCamp", { worker_guard = 1 }), false, "the starting sentry alone")
		t.eq(siege("TwigCamp", { worker_guard = 1, soldier = 4 }), true, "plus $1500 of Soldier Dens")
		t.eq(siege("PebbleGarrison", { worker_guard = 1, soldier = 4 }), false, "too early")
		t.eq(
			siege("PebbleGarrison", { worker_guard = 1, soldier = 4, ground_beetle = 4 }),
			true,
			"about $17k"
		)
		t.eq(siege("StumpFort", { soldier = 4, spitter = 2, ground_beetle = 4 }), false, "needs a real army")
		-- a player never sees a pricier barracks hatch a weaker soldier
		local best, last = 0, nil
		for _, b in Barracks do
			if b.shop then
				local u = Units.byId[b.unit]
				local power = u.hp * u.damage / u.cooldown
				if u.class ~= "artillery" and u.class ~= "flying" and u.projectile ~= "spit" then
					t.ok(power > best, `{b.unit} is weaker than {last}`)
					best, last = power, b.unit
				end
			end
		end
	end,
	["shop barracks fill every rarity the way the owner asked, and cost more as they get rarer"] = function(
		t
	)
		local count, last = {}, 0
		for _, b in Barracks do
			if b.shop then
				count[b.rarity] = (count[b.rarity] or 0) + 1
				t.ok(b.cost > last, b.id .. " is out of price order")
				last = b.cost
			end
		end
		for rarity, n in
			{ Common = 2, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 4, Mythic = 4, Secret = 2 }
		do
			t.eq(count[rarity], n, rarity)
		end
	end,
}
