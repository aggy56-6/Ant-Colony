-- New-player protection: how long it lasts, what it covers for both sides, and that it can't be abused.
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h.studio = options and options.studio or false
	h:runScripts("server")
	h:advance(0.1)
	h:shared("Config/Bots").MAX = 0
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Territory = h:serverModule("Services/TerritoryService"),
		Protection = h:serverModule("Services/ProtectionService"),
		World = h:serverModule("World"),
		Bus = h:serverModule("Bus"),
		SECONDS = h:shared("Config/Game").PROTECTION.SECONDS,
	}
	local uid = 500
	-- `how`: "new" is done with the tutorial, "learning" isn't, "old" has no protection left. `dens` = barracks it gets.
	function g.join(id, how, dens)
		local p = h:join("P" .. id, id)
		h:advance(0.5)
		local colony = g.Colonies.get(p)
		if how ~= "learning" then
			h:settle(p)
		end
		if how == "old" then
			colony.data.protection = 0
		end
		h:request(p, "Ready")
		colony.heard = {}
		local toast = colony.toast
		colony.toast = function(self, kind, text)
			table.insert(self.heard, text)
			toast(self, kind, text)
		end
		for _ = 1, dens or 0 do
			uid += 1
			colony.data.buildings[tostring(uid)] = {
				id = "bullet_den",
				x = 16 + (uid * 9) % 24,
				z = 2,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			}
		end
		g.Bus.buildingsChanged:Fire(colony)
		h:advance(1.6)
		return colony, p
	end
	function g.land(id)
		return g.World.root.territories[id]
	end
	function g.send(colony, id, defy)
		return h:request(colony.player, "SendArmy", "1", id, defy)
	end
	function g.heard(colony, words)
		local n = 0
		for _, text in colony.heard do
			n += if text:find(words, 1, true) then 1 else 0
		end
		return n
	end
	function g.falls(id, owner, seconds)
		for _ = 1, seconds do
			if g.land(id).owner == owner then
				return true
			end
			h:advance(1)
		end
		return false
	end
	-- counts soldiers of players that players killed
	g.duels = 0
	g.Units.onDied(function(u, killer)
		if killer and g.Colonies.byId(u.owner) and g.Colonies.byId(killer) then
			g.duels += 1
		end
	end)
	-- puts a colony's soldiers somewhere, whatever orders would allow
	function g.plant(colony, id)
		local zone = g.Units.sim.zones[id]
		for _, u in g.Units.sim.units do
			if u.owner == colony.id then
				u.x, u.z = zone.x + u.seat, zone.z
				g.Units.sim:order(u, zone)
			end
		end
	end
	return g
end

return {
	["counts play after the tutorial, and neither the tutorial nor time away"] = function(t)
		local g = boot()
		local me, p = g.join(1, "learning")
		g.h:advance(400, 0.25)
		t.eq(me.data.protection, g.SECONDS, "the tutorial holds the clock")
		t.eq(me.data.derived.protectedUntil, 0)
		t.eq(g.World.root.plots[me.slot].protectedUntil, 0)
		g.h:settle(p)
		g.h:advance(100, 0.25)
		t.near(me.data.protection, g.SECONDS - 100, 3)
		t.near(me.data.derived.protectedUntil, g.h.epoch + g.h.time + g.SECONDS - 100, 3)
		t.eq(g.heard(me, "Nobody can attack you for 50 min of play"), 1)
		g.h:leave(p)
		g.h:advance(5)
		g.h.epoch += 86400 * 3
		me = g.join(1, "new")
		t.near(me.data.protection, g.SECONDS - 102, 6, "three days away cost nothing")
		t.ok(g.Units.sim.shielded["1"])
		g.h:advance(20)
		t.eq(g.heard(me, "Nobody can attack you"), 0, "explained once")
		g.h:assertClean()
	end,

	["warns five minutes before the end, says when it is over, and stays over"] = function(t)
		local g = boot({ studio = true })
		local me, p = g.join(1, "new")
		g.h:serverModule("Services/DevService").run(p, "/shield 6")
		t.near(me.data.protection, 360, 1)
		g.h:advance(50, 0.25)
		t.eq(g.heard(me, "of protection left"), 0)
		g.h:advance(20, 0.25)
		t.eq(g.heard(me, "5 min of protection left"), 1)
		g.h:advance(280, 0.25)
		t.ok(g.Units.sim.shielded["1"])
		g.h:advance(20, 0.25)
		t.eq(g.heard(me, "Protection is over"), 1)
		t.eq(g.heard(me, "of protection left"), 1)
		t.eq(me.data.protection, 0)
		t.eq(me.data.derived.protectedUntil, nil)
		t.eq(g.Units.sim.shielded["1"], nil)
		for _, id in { "home_", "twig_", "pebble_" } do
			t.eq(g.land(id .. me.slot).protectedUntil, nil)
			t.eq(g.Units.sim.zones[id .. me.slot].safeFor, nil)
		end
		g.h:leave(p)
		g.h:advance(5)
		me = g.join(1, "new")
		t.eq(me.data.protection, 0, "rejoining brings nothing back")
		g.h:assertClean()
	end,

	["a tutorial left standing doesn't protect for ever"] = function(t)
		local g = boot()
		local me = g.join(1, "learning")
		me.data.stats.play = 3600
		g.h:advance(60)
		t.near(me.data.protection, g.SECONDS - 60, 3)
		g.h:assertClean()
	end,

	["old saves: established colonies get nothing, young ones the rest"] = function(t)
		local h = Harness.new()
		local Template = h:serverModule("Data/Template")
		local full = h:shared("Config/Game").PROTECTION.SECONDS
		local function upgraded(tutorial, play)
			local saved = Template.new(1000)
			saved.protection = nil
			saved.protectedUntil = 2800
			saved.settings.tutorial, saved.stats.play = tutorial, play
			local data = Template.upgrade(saved, 5000)
			t.eq(data.protectedUntil, nil)
			return data.protection
		end
		t.eq(upgraded(100, 90000), 0)
		t.eq(upgraded(100, 600), full - 600)
		t.eq(upgraded(20, 600), full)
		t.eq(upgraded(nil, nil), full)
		t.eq(upgraded(20, 90000), 0, "played for days without finishing the tutorial")
		local kept = Template.new(1000)
		kept.protection = 0
		t.eq(Template.upgrade(kept, 5000).protection, 0, "what a new save says stands")
	end,

	["the mound, camp and garrison next to the plot are closed to others, all else is open"] = function(t)
		local g = boot()
		local me = g.join(1, "new")
		local other = g.join(2, "old", 3)
		g.h:advance(15)
		local s = me.slot
		for _, id in { "home_" .. s, "twig_" .. s, "pebble_" .. s } do
			local ok, why = g.send(other, id)
			t.eq(ok, false, id)
			t.ok(why:find("New here: safe for %d+ min"), why)
			t.ok(g.land(id).protectedUntil)
			g.plant(other, id)
			g.h:advance(40)
			t.eq(g.land(id).owner, nil, id)
			t.eq(g.land(id).progress, 0, id)
		end
		for _, id in { "stump_" .. s, "dew_" .. s, "picnic", "twig_" .. other.slot, "twig_5" } do
			t.eq(g.send(other, id), true, id)
			t.eq(g.land(id).protectedUntil, nil)
		end
		t.eq(g.duels, 0)
		g.h:assertClean()
	end,

	["soldiers of protected and other colonies ignore each other everywhere, turrets too"] = function(t)
		local g = boot()
		local me = g.join(1, "new", 3)
		local other = g.join(2, "old", 3)
		g.h:advance(15)
		for _, id in { "home_" .. me.slot, "home_" .. other.slot, "twig_5" } do
			g.plant(me, id)
			g.plant(other, id)
			g.h:advance(15)
		end
		t.eq(g.duels, 0)
		local sim = g.Units.sim
		local at = sim.zones.twig_5
		g.plant(me, "twig_5")
		sim.turrets.test =
			{ owner = "2", x = at.x, z = at.z, damage = 1, range = 60, cooldown = 0.2, readyAt = 0 }
		local shots = 0
		local before = sim.onTurretShot
		sim.onTurretShot = function(key, target)
			if key == "test" then
				shots += if target.owner == "1" then 1 else 0
			else
				before(key, target)
			end
		end
		g.h:advance(5)
		t.eq(shots, 0)
		g.Protection.set(me, 0)
		for _ = 1, 30 do -- until the two armies have found each other
			g.h:advance(1)
			if shots > 0 and g.duels > 0 then
				break
			end
		end
		t.ok(shots > 0, "fair game afterwards")
		t.ok(g.duels > 0, "and for soldiers")
		sim.turrets.test = nil
		g.h:assertClean()
	end,

	["attacking a player is refused until the player agrees, and then ends it for good"] = function(t)
		local g = boot()
		local me = g.join(1, "new", 2)
		local other = g.join(2, "old")
		g.World.set({ "territories", "stump_2", "owner" }, "2")
		for _, id in { "home_" .. other.slot, "stump_2" } do
			local ok, why = g.send(me, id)
			t.eq(ok, false)
			t.eq(why, "Attacking a player ends your protection")
			t.ok(g.Units.sim.shielded["1"], "nothing ends by accident")
		end
		t.eq(g.send(me, "dew_4", true), true)
		t.ok(g.Units.sim.shielded["1"], "wild land is no attack")
		local third = g.join(3, "new")
		t.eq(g.send(me, "home_" .. third.slot, true), false, "someone else's protection stands")
		t.ok(g.Units.sim.shielded["1"], "and a refused march costs nothing")
		me.data.research.done.instinct_test = true
		t.eq(g.send(me, "stump_2", true), true)
		t.eq(me.data.protection, 0)
		t.eq(g.Units.sim.shielded["1"], nil)
		t.eq(me.data.armies["1"].target, "stump_2")
		t.eq(g.send(other, "home_" .. me.slot), true, "they may strike back")
		g.h:assertClean()
	end,

	["it can be given up by choice, once"] = function(t)
		local g = boot()
		local me, p = g.join(1, "new")
		t.eq(g.h:request(p, "EndProtection"), true)
		t.eq(me.data.protection, 0)
		t.eq(g.heard(me, "gave up your protection"), 1)
		g.h:advance(2)
		t.eq(g.h:request(p, "EndProtection"), false)
		g.h:assertClean()
	end,

	["protected soldiers can't block or win land that others fight for"] = function(t)
		local g = boot()
		local me = g.join(1, "new", 2)
		local other = g.join(2, "old", 6)
		g.h:advance(20)
		g.plant(me, "twig_5")
		g.plant(other, "twig_5")
		t.eq(g.send(me, "twig_5"), true)
		t.eq(g.send(other, "twig_5"), true)
		t.ok(g.falls("twig_5", "2", 90), "two colonies stand there, one counts")
		t.ok(g.heard(me, "your soldiers stand aside") >= 1)
		g.h:advance(1)
		t.eq(me.data.armies["1"].target, nil, "it is a player's now, so they come home")
		t.ok(g.Units.sim.shielded["1"])
		g.h:assertClean()
	end,

	["two protected colonies at one wild place don't block each other"] = function(t)
		local g = boot()
		local a, b = g.join(1, "new", 4), g.join(2, "new", 4)
		g.h:advance(20)
		for _, c in { a, b } do
			t.eq(g.send(c, "twig_5"), true)
			g.plant(c, "twig_5")
		end
		for _ = 1, 90 do
			g.h:advance(1)
			if g.land("twig_5").owner then
				break
			end
		end
		t.ok(g.land("twig_5").owner)
		t.eq(g.duels, 0)
		g.h:assertClean()
	end,

	["land further out that a protected colony holds can be fought over"] = function(t)
		local g = boot()
		local me = g.join(1, "new", 1)
		local other = g.join(2, "old", 6)
		g.h:advance(20)
		g.World.set({ "territories", "dew_4", "owner" }, "1")
		g.Units.sim.zones.dew_4.owner = "1"
		g.World.set({ "territories", "dew_4", "progress" }, 1)
		for _, u in g.Units.sim.units do
			if u.owner == "neutral" and u.goal.id == "dew_4" then
				g.Units.sim:remove(u)
			end
		end
		t.eq(g.send(me, "dew_4"), true)
		t.eq(g.send(other, "dew_4"), true)
		g.plant(me, "dew_4")
		g.plant(other, "dew_4")
		t.ok(g.falls("dew_4", "2", 400)) -- how long the fight goes back and forth is up to chance
		t.ok(g.duels > 0, "it was defended")
		t.ok(g.Units.sim.shielded["1"], "defending costs no protection")
		g.h:assertClean()
	end,

	["a garrison somebody holds stays theirs, the camp goes to the newcomer"] = function(t)
		local g = boot()
		local other = g.join(2, "old", 2)
		local slot
		for s = 1, 6 do
			slot = slot or (if g.Colonies.bySlot(tostring(s)) then nil else tostring(s))
		end
		for _, id in { "twig_", "pebble_" } do
			g.h:advance(20)
			t.eq(g.send(other, id .. slot), true)
			g.plant(other, id .. slot)
			t.ok(g.falls(id .. slot, "2", 200), id)
		end
		local me = g.join(1, "new")
		t.eq(me.slot, slot)
		t.eq(g.land("twig_" .. slot).owner, nil)
		t.ok(g.land("twig_" .. slot).protectedUntil)
		t.eq(g.land("pebble_" .. slot).owner, "2")
		t.eq(g.land("pebble_" .. slot).protectedUntil, nil)
		t.eq(g.h:request(other.player, "GiveUpTerritory", "pebble_" .. slot), true)
		g.h:advance(2)
		t.eq(g.land("pebble_" .. slot).protectedUntil, nil, "open until its garrison is back")
		g.h:advance(80)
		t.ok(g.land("pebble_" .. slot).protectedUntil)
		g.h:leave(me.player)
		g.h:advance(2)
		for _, id in { "twig_", "pebble_", "home_" } do
			t.eq(g.land(id .. slot).protectedUntil, nil)
			t.eq(g.Units.sim.zones[id .. slot].safeFor, nil)
		end
		g.h:assertClean()
	end,

	["protected medics and drummers don't serve in other people's wars"] = function(t)
		local g = boot()
		local Combat = g.h:serverModule("Sim/Combat")
		local Units = g.h:shared("Config/Units")
		local function healed(shielded)
			local sim = Combat.new({ a = { b = true }, b = { a = true } })
			sim.shielded = shielded
			local function add(nid, owner, unit, x)
				local def = Units.byId[unit]
				return sim:spawn({
					nid = nid,
					owner = owner,
					player = true,
					slot = 1,
					def = def,
					stats = { hp = def.hp, damage = def.damage, range = def.range, speed = def.speed },
					x = x,
					z = 0,
				})
			end
			add(1, "a", "medic", 0)
			local friend = add(2, "b", "stag_beetle", 5)
			friend.hp = friend.maxHp * 0.5
			sim:order(friend, sim:addZone("z", 5, 0, 30)) -- resting at home would heal it anyway
			for _ = 1, 50 do
				sim:step(0.1)
			end
			return friend.hp > friend.maxHp * 0.5
		end
		t.eq(healed({}), true)
		t.eq(healed({ a = true }), false)
		t.eq(healed({ b = true }), true, "friends may help the newcomer")
	end,

	["no trophies from or by a protected player, and their soldiers don't count for quests"] = function(t)
		local g = boot()
		local Super = g.h:serverModule("Services/SupercolonyService")
		t.ok(Super)
		local a, b = g.join(1, "old"), g.join(2, "old")
		g.h.studio = true
		for i, c in { a, b } do
			c:give("amber", 5000)
			c:give("sugar", 1e9)
			c.data.buildings["900"] = {
				id = "council_hill",
				x = 60,
				z = 60,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			}
			local ok, why = g.h:request(
				c.player,
				"FoundSupercolony",
				"Group " .. i,
				if i == 1 then "GRA" else "GRB",
				i,
				"sun"
			)
			t.ok(ok, tostring(why))
			g.h:advance(3)
		end
		local function won(winner, loser)
			local before = winner.data.supercolony.won
			g.Bus.unitKilled:Fire(winner, loser.id)
			g.Bus.conquered:Fire(winner, "dew_4", nil, 0)
			g.Bus.conquered:Fire(winner, "dew_5", loser.id, 9)
			return winner.data.supercolony.won - before
		end
		g.Protection.set(a, 600)
		t.eq(won(a, b), 0, "none for them")
		g.Protection.set(a, 0)
		g.Protection.set(b, 600)
		local duels = a.data.hourly.duels
		local before = a.data.supercolony.won
		g.Bus.unitKilled:Fire(a, "2")
		g.Bus.conquered:Fire(a, "dew_5", "2", 9)
		t.eq(a.data.supercolony.won, before, "none from them")
		t.eq(a.data.hourly.duels, duels)
		g.Protection.set(b, 0)
		t.ok(won(a, b) > 0, "as usual afterwards")
		g.h:assertClean()
	end,

	["nobody far stronger can take the camp a weak colony holds"] = function(t)
		local g = boot()
		local weak = g.join(1, "old", 1)
		local strong = g.join(2, "old", 1)
		local camp = "twig_" .. weak.slot
		g.h:advance(15)
		t.eq(g.send(weak, camp), true)
		t.ok(g.falls(camp, "1", 120))
		t.eq(g.send(strong, camp), true, "an even match")
		g.send(strong, nil)
		local strength = g.Units.strength
		g.Units.strength = function(colony)
			local s, air = strength(colony)
			return if colony == strong then s * 1000 else s, air
		end
		g.h:advance(6)
		local ok, why = g.send(strong, camp)
		t.eq(ok, false)
		t.ok(why:find("far weaker"))
		t.eq(g.send(strong, "home_" .. weak.slot), true, "all else is a fair target")
		t.eq(g.send(weak, "home_" .. strong.slot), true, "and the weak may try their luck")
		g.h:assertClean()
	end,

	["on screen: a badge while it lasts, a question before an attack, two before giving it up"] = function(t)
		local g = boot()
		local other = g.join(2, "old")
		local me, p = g.join(1, "new")
		g.h:runScripts("client", p)
		g.h:advance(2)
		local gui = p.PlayerGui
		local Bridge = g.h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", g.h:env("client", p))
		local function button(layer, text)
			for _, d in gui[layer]:GetDescendants() do
				if d.Name == text and d:IsA("TextButton") then
					return d
				elseif d:IsA("TextLabel") and d.Text == text then
					local b = d:FindFirstAncestorWhichIsA("TextButton")
					if b then
						return b
					end
				end
			end
			return nil
		end
		local function press(layer, text)
			g.h:fire(button(layer, text) or error("no button " .. text, 2), "Activated")
			g.h:advance(1)
		end
		local badge = button("Hud", "Protection")
		t.ok(badge)
		t.ok(badge.Visible and badge.Parent.Visible, "right after the tutorial, before the other menus")
		local shown = false
		for _, d in badge:GetDescendants() do
			shown = shown or (d:IsA("TextLabel") and d.Text:find("^%d%d min$") ~= nil)
		end
		t.ok(shown, "minutes left")
		press("Hud", "Protection")
		press("Overlay", "Cancel")
		press("Hud", "Protection")
		press("Overlay", "Give it up")
		t.ok(g.Units.sim.shielded["1"], "one tap too many costs nothing")
		press("Overlay", "Cancel")

		Bridge.open:Fire("colony", "home_" .. other.slot)
		g.h:advance(1)
		press("Windows", "Send Army 1")
		t.ok(g.Units.sim.shielded["1"], "asked first")
		press("Overlay", "Cancel")
		t.eq(me.data.armies["1"].target, nil)
		press("Windows", "Send Army 1")
		press("Overlay", "Attack!")
		t.eq(me.data.armies["1"].target, "home_" .. other.slot)
		t.eq(me.data.protection, 0)
		t.eq(button("Hud", "Protection"), nil, "the badge goes")
		g.h:assertClean()
	end,
}
