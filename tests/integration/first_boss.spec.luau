-- Bosses for yards of newer players: a fight they can win, something for everyone who helped, and the first one in time.
local Harness = require("../harness")

local function boot(seed)
	local h = Harness.new({ seed = seed, bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Events = h:serverModule("Services/EventService"),
		Units = h:serverModule("Services/UnitService"),
		Bus = h:serverModule("Bus"),
		World = h:serverModule("World"),
		Config = h:shared("Config/Events"),
	}
	local uid = 500
	function g.join(id, play, barracks)
		local p = h:join("P" .. id, id)
		h:advance(0.5)
		h:settle(p)
		local colony = g.Colonies.get(p)
		colony.data.stats.play = play
		for i, den in barracks do
			uid += 1
			colony:set({ "buildings", tostring(uid) }, {
				id = den,
				x = 10 + i * 9,
				z = 2,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
		g.Bus.buildingsChanged:Fire(colony)
		h:request(p, "Ready")
		return colony, p
	end
	-- Seconds until the boss is down; nil if it left
	function g.fight(event, fighters)
		g.Events.begin(event)
		for second = 1, 905 do
			local outposts = g.World.root.event.outposts
			local target = if outposts and next(outposts) then next(outposts) else "picnic"
			for _, colony in fighters do
				if colony.data.armies["1"].target ~= target then
					h:request(colony.player, "SendArmy", "1", target)
				end
			end
			h:advance(1)
			if not g.World.root.event.id then
				return if (fighters[1].data.stats.boss or 0) > 0 then second else nil
			end
		end
		return nil
	end
	return g
end
local TUTORIAL = { "sentry_mound", "soldier_den" }
local GIANT = { "stag_arena", "stag_arena", "hornet_keep", "hornet_keep", "weevil_bastion", "antlion_pit" }

return {
	["what the tutorial leaves you with brings down a boss alone, and the first one pays more"] = function(t)
		for _, event in { "mantis", "wasps", "termites" } do
			local g = boot(3)
			local me = g.join(1, 1000, TUTORIAL)
			g.h:advance(40)
			local sugar = me.data.sugar
			local took = t.ok(g.fight(event, { me }), event .. " was too much")
			t.ok(took > 90 and took < 720, `{event} took {took} s`)
			t.ok(me.data.amber >= g.Config.bossShare.base + g.Config.firstBoss.amber)
			t.ok(me.data.sugar >= sugar + g.Config.firstBoss.floor)
			sugar = me.data.sugar
			local amber = me.data.amber
			t.ok(g.fight(event, { me }), "again")
			t.ok(me.data.amber - amber <= g.Config.bossAmber(1, 100) + 30, "the extra comes once")
			t.ok(me.data.sugar < sugar + g.Config.firstBoss.floor)
			g.h:assertClean()
		end
	end,

	["beside a giant army a small one still gets its share; who stayed at home gets nothing"] = function(t)
		local g = boot(4)
		local giant = g.join(1, 1e5, GIANT)
		local small, idle = g.join(2, 1000, TUTORIAL), g.join(3, 1000, TUTORIAL)
		giant.data.stats.boss = 5
		g.h:advance(60)
		t.ok(g.fight("mantis", { small, giant }))
		t.ok((small.data.stats.bossDamage or 0) < g.Units.yardStrength() * 60 * 0.02, "very little of it")
		local least = g.Config.bossShare.base + g.Config.firstBoss.amber
		t.ok(small.data.amber >= least and small.data.amber <= least + 3, small.data.amber)
		t.eq(giant.data.amber, 60, "as ever")
		t.eq(idle.data.amber, 0)
		g.h:assertClean()
	end,

	["the Amber follows the damage, nobody gets less than before, and a yard not much more"] = function(t)
		local Events = boot(1).Config
		local function before(share)
			return if share >= 0.35 then 60 elseif share >= 0.15 then 30 else 15
		end
		local last = 0
		for i = 0, 100 do
			local amber = Events.bossAmber(i / 100, 60)
			t.ok(amber >= before(i / 100) and amber >= last, `{i}%: {amber}`)
			last = amber
		end
		t.eq(last, 60)
		for _, n in { 1, 2, 3, 4, 5, 6 } do
			local all = n * Events.bossAmber(1 / n, 60)
			print(`  {n} equal armies: {all} Amber, was {n * before(1 / n)}`)
			t.ok(all <= 220)
		end
		t.eq(Events.bossAmber(0.03, 4.9), 0, "a token hit")
		t.eq(Events.bossAmber(0.001, 5), 15, "a small army")
	end,

	["a token hit earns nothing, hiding barracks does not help, and everyone sees their share"] = function(t)
		local g = boot(7)
		local me, p = g.join(1, 1e5, GIANT)
		local other = g.join(2, 1e5, GIANT)
		g.join(3, 1e5, GIANT)
		me.data.stats.boss, other.data.stats.boss = 1, 1
		g.h:advance(60)
		g.Events.begin("mantis")
		local boss
		for _, u in g.Units.sim.units do
			boss = if u.def.id == "boss_mantis" then u else boss
		end
		local own = g.Units.fierceness(me)
		boss.credit[me.id] = own * 4
		boss.credit[other.id] = boss.maxHp * 0.2
		g.h:advance(1)
		t.eq(me.data.derived.bossShare.amber, 0, "not enough yet")
		t.eq(other.data.derived.bossShare, { share = 0.2, amber = 41 })
		for uid in me.data.buildings do -- a smaller army from now on
			g.h:request(p, "PickUp", uid)
		end
		g.h:advance(1)
		boss.credit[me.id] += 1
		local amber, wins = me.data.amber, me.data.stats.boss
		local his = other.data.amber
		g.Units.sim:remove(boss)
		g.h:advance(1)
		t.eq(me.data.amber, amber)
		t.eq(me.data.stats.boss, wins, "no win either")
		t.eq(other.data.amber, his + 41)
		t.eq(other.data.derived.bossShare, nil, "over")
		g.h:assertClean()
	end,

	["with everyone else idle it gets tired, but only for somebody new"] = function(t)
		for _, wins in { 0, 1 } do
			local g = boot(5)
			local me = g.join(1, 1000, TUTORIAL)
			g.join(2, 1e5, GIANT)
			me.data.stats.boss = wins
			g.h:advance(60)
			g.fight("mantis", { me })
			t.eq(me.data.stats.boss, 1, if wins == 0 then "won in the end" else "as hard as ever")
			t.eq(me.data.amber > 0, wins == 0)
			g.h:assertClean()
		end
	end,

	["the boss of a strong yard is as big as ever"] = function(t)
		local g = boot(6)
		g.join(1, 1e5, GIANT)
		g.h:advance(60)
		local dps = g.Units.yardStrength()
		t.ok(dps > g.Config.boss.full)
		g.Events.begin("mantis")
		t.near(g.World.root.boss.maxHp, dps * 60, dps)
		local last = 0
		for d = 10, 1000, 10 do -- a stronger yard never gets a smaller one
			t.ok(d * g.Config.bossSeconds(d) > last)
			last = d * g.Config.bossSeconds(d)
		end
		g.h:assertClean()
	end,

	["a first boss comes before the 45th minute, once, whatever the dice say"] = function(t)
		for seed = 1, 4 do
			local g = boot(seed)
			local me = g.join(1, 0, {})
			local events, first, began = {}, nil, g.h.time
			g.Bus.eventStarted:Connect(function(id)
				table.insert(events, id)
				if g.Config.byId[id].boss and not first and g.h.time - began >= g.Config.firstBoss.MEETS then
					first = g.h.time - began
				end
			end)
			g.h:advance(2700, 1)
			t.ok(first, `seed {seed}: {table.concat(events, " ")}`)
			t.eq(me.data.stats.bossMet, 1, "met, though never hit")
			g.h:assertClean()
		end
	end,

	["nobody new, no more bosses than usual"] = function(t)
		local g = boot(2)
		local old = g.join(1, 1e5, {})
		old.data.stats.bossDamage = 10
		local bosses, all = 0, 0
		g.Bus.eventStarted:Connect(function(id)
			all += 1
			bosses += if g.Config.byId[id].boss then 1 else 0
			g.h:serverModule("World").set({ "event", "endsAt" }, 0)
		end)
		g.h:advance(40000, 1)
		t.ok(all > 60, all)
		t.ok(bosses / all < 0.42, `{bosses} of {all}`)
		t.eq(old.data.stats.bossMet, nil)
		g.h:assertClean()
	end,
}
