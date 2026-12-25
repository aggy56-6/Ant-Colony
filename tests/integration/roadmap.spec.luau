-- The roadmap of prestige: what each level costs and gives, queen eggs, and the film that must always end.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local Enum = roblox.Enum

local function boot(options)
	local h = Harness.new(options)
	h.policy = options and options.policy or h.policy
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
local function again(h, p, c)
	c:set(
		{ "stats", "earn" },
		c.data.prestige.earned + h:shared("Logic/Prestige").need(c.data.prestige.level) * 1.1
	)
	local ok, why = h:request(p, "Prestige", "none")
	assert(ok, why)
	h:advance(1.2)
end
local function court(c)
	c.data.buildings["900"] =
		{ id = "queens_court", x = 34, z = 34, rot = 0, built = true, stored = 0, lastTick = 0 }
end

-- A player with the real client who has bought a few buildings, right after a prestige
local function film(options)
	options = options or {}
	local h = Harness.new({ bots = false, motion = not options.still })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Ann", 7)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local c = h:serverModule("Services/ColonyService").get(p)
	local w = {
		h = h,
		player = p,
		colony = c,
		gui = p.PlayerGui,
		camera = h:service("Workspace").CurrentCamera,
		client = function(path)
			return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, h:env("client", p))
		end,
	}
	h:advance(3, 1 / 30)
	if options.before then
		options.before(w)
	end
	again(h, p, c)
	return w
end
local function restored(t, w, why)
	t.eq(w.gui:FindFirstChild("Cutscene"), nil, why)
	t.ok(w.camera.CameraType ~= Enum.CameraType.Scriptable, why)
	for _, name in { "Hud", "Windows", "Overlay" } do
		t.eq(w.gui[name].Enabled, true, why)
	end
	t.eq(w.h:service("Workspace"):FindFirstChild("Cutscene"), nil, why)
	t.eq(w.h:service("Lighting"):FindFirstChild("PrestigeFilm"), nil, why)
end

return {
	["every level is dearer than the last, and ten bring something of their own"] = function(t)
		local h = boot()
		local Prestige, Config = h:shared("Logic/Prestige"), h:shared("Config/Prestige")
		for level = 1, 40 do
			t.ok(Prestige.need(level) > Prestige.need(level - 1), level)
		end
		t.eq(#Config.ROADMAP, 10)
		t.eq(#Config.NEEDS, 10)
		for level, reward in Config.ROADMAP do
			t.ok(#Prestige.prizes(level) > 0, level)
			for id in reward.buildings or {} do
				local def = t.ok(h:shared("Config/Buildings").byId[id], id)
				t.ok(Prestige.always(def), id .. " stays for ever")
				t.ok(not def.shop, id)
			end
			for kind in reward.eggs or {} do
				t.ok(h:shared("Config/Eggs").byId[kind], kind)
			end
		end
		t.eq(#Prestige.prizes(11), 0)
	end,

	["each level's reward comes once and lasts"] = function(t)
		local h, Colonies = boot({ fresh = true })
		local p, c = join(h, Colonies, "A", 1)
		local d = c.data
		for level = 1, 12 do
			again(h, p, c)
			t.eq(d.prestige.level, level)
			t.eq(d.prestige.paid, math.min(level, 10))
		end
		t.eq(d.eggs, { silver = 1, golden = 2, diamond = 1 })
		for _, reward in h:shared("Config/Prestige").ROADMAP do
			for id, count in reward.buildings or {} do
				t.eq(d.inventory[id], count, id)
			end
		end
		h:assertClean()
		local h2, Colonies2 = boot({ fresh = true, stores = h.stores, epoch = h.epoch + h.time + 4000 })
		local _, back = join(h2, Colonies2, "A", 1)
		t.eq(back.data.eggs, { silver = 1, golden = 2, diamond = 1 }, "not again")
		t.eq(back.data.inventory.ember_garden, 1)
		h2:assertClean()
	end,

	["who had prestige before the roadmap gets what they missed, once"] = function(t)
		local h, Colonies = boot({ fresh = true })
		local p, c = join(h, Colonies, "A", 1)
		c.data.prestige = { level = 4, earned = 0, built = 0 } -- as it was saved then
		c.data.eggs = nil
		h:leave(p)
		h:advance(2)
		for _ = 1, 2 do
			h, Colonies = boot({ fresh = true, stores = h.stores, epoch = h.epoch + h.time + 4000 })
			p, c = join(h, Colonies, "A", 1)
			t.eq(c.data.prestige.paid, 4)
			t.eq(c.data.eggs, { silver = 1, golden = 1 })
			t.eq(c.data.inventory.ember_garden, 1)
			t.eq(c.data.inventory.ashwing_roost, 1)
			h:leave(p)
			h:advance(2)
		end
		h:assertClean()
	end,

	["an egg never holds less than it says, and its chances add up"] = function(t)
		local h = boot()
		local Court, Queens = h:shared("Logic/Court"), h:shared("Config/Queens")
		local order = h:shared("Config/Rarity").order
		for kind, egg in h:shared("Config/Eggs").byId do
			local total = 0
			for id, chance in Court.eggChances(egg.least, 3) do
				total += chance
				local fits = table.find(order, Queens.byId[id].rarity) >= table.find(order, egg.least)
				t.eq(chance > 0, fits, `{kind}: {id}`)
			end
			t.near(total, 1, 1e-9)
		end
	end,

	["hatching: wants an egg and a court, leaves invites alone, and pays no more than a sale"] = function(t)
		local h, Colonies = boot({ policy = { ArePaidRandomItemsRestricted = true } })
		local p, c = join(h, Colonies, "A", 1)
		local d = c.data
		t.eq(d.derived.noInvites, true)
		local Queens = h:shared("Config/Queens")
		t.ok(not (h:request(p, "HatchEgg", "silver")), "no egg")
		t.ok(not (h:request(p, "HatchEgg", "wooden")), "no such egg")
		h:advance(1.1)
		c:set({ "eggs", "golden" }, 3)
		d.buildings = {}
		local ok, why = h:request(p, "HatchEgg", "golden")
		t.ok(not ok and why:find("Court"), why)
		t.eq(d.eggs.golden, 3)
		court(c)
		local rolls, free, amber = d.queens.rolls, d.queens.freeRollUsed, d.amber
		-- invites are not allowed here, but nobody can buy an egg
		t.ok(not (h:request(p, "RollQueen")))
		d.queens.owned, d.queens.equipped, d.queens.pending = {}, {}, nil
		h:advance(1.1)
		local result
		ok, result = h:request(p, "HatchEgg", "golden")
		t.ok(ok, tostring(result))
		t.eq(result.egg, "golden")
		t.eq(d.queens.owned[result.id], 1)
		t.eq(d.eggs.golden, 2)
		t.eq(d.amber, amber)

		-- one who is here already asks; one with every level pays at once
		for _, queen in Queens.list do
			d.queens.owned[queen.id] = 1
		end
		h:advance(1.1)
		ok, result = h:request(p, "HatchEgg", "golden")
		local worth = Queens.sell[Queens.byId[result.id].rarity]
		t.ok(ok and result.duplicate and not result.full)
		t.eq(d.queens.pending, { id = result.id, refund = worth })
		t.ok(h:request(p, "AnswerQueen", false))
		t.eq(d.amber, amber + worth)
		for _, queen in Queens.list do
			d.queens.owned[queen.id] = Queens.LEVELS
		end
		h:advance(1.1)
		amber = d.amber
		ok, result = h:request(p, "HatchEgg", "golden")
		t.ok(ok and result.full)
		t.eq(d.amber, amber + Queens.sell[Queens.byId[result.id].rarity])
		t.eq(d.eggs.golden, nil)
		t.eq(d.queens.rolls, rolls, "Royal Favour does not move")
		t.eq(d.queens.freeRollUsed, free)
		h:assertClean()
	end,

	["the film plays, hides nothing for good, and ends on the reward"] = function(t)
		local w = film()
		t.ok(w.gui:FindFirstChild("Cutscene"), "playing")
		t.eq(w.gui.Hud.Enabled, false)
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		t.eq(w.client("State").me.prestige.level, 1, "the server did not wait")
		w.h:advance(10, 1 / 30)
		restored(t, w, "over")
		local seen = false
		for _, d in w.gui.Overlay:GetDescendants() do
			seen = seen or d:IsA("TextLabel") and d.Text == "Silver Queen Egg"
		end
		t.ok(seen, "the reward is named")
		w.h:assertClean()
	end,

	["the film gives everything back when skipped, after a death and after an error"] = function(t)
		local w = film()
		w.h:input(Enum.KeyCode.Space, "Begin")
		w.h:advance(2, 1 / 30)
		restored(t, w, "skipped")

		w = film()
		w.player.Character:Destroy()
		w.camera.CameraType = Enum.CameraType.Custom
		w.h:advance(10, 1 / 30)
		restored(t, w, "died")

		for _, broken in { "view", "stage" } do
			w = film({
				before = function(it)
					it.client("World/PrestigeFilm")[broken] = function()
						error("broken on purpose")
					end
				end,
			})
			w.h:advance(2, 1 / 30)
			restored(t, w, broken .. " failed")
		end
	end,

	["less motion: a fade, no film"] = function(t)
		local w = film({ still = true })
		t.eq(w.gui:FindFirstChild("Cutscene"), nil)
		t.eq(w.gui.Hud.Enabled, true)
		w.h:advance(4, 1 / 30)
		t.eq(w.gui.Overlay:FindFirstChild("Ascend", true), nil)
		restored(t, w, "over")
		w.h:assertClean()
	end,
}
