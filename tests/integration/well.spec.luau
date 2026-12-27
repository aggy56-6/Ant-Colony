-- The wishing well: what a coin costs, whom its luck reaches, and the view of whoever makes a wish.
local Harness = require("../harness")

local function boot(options)
	options = options or {}
	options.bots = false
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	h:settle(p)
	local c = h:serverModule("Services/ColonyService").get(p)
	c:set({ "settings", "tutorial" }, 100)
	c:set({ "sugar" }, 1e6)
	c:set({ "amber" }, 100)
	local CFrame = h:env("server").genv.CFrame
	p.Character:PivotTo(
		h:shared("Config/Territories").MARKET * h:shared("Config/Well").SPOT * CFrame.new(0, 3, -14)
	)
	return p, c
end
local function throw(h, p, currency)
	h:advance(0.3)
	return h:request(p, "ThrowCoin", currency or "sugar")
end
-- to a few seconds after the next restock
local function restock(h)
	local every = h:shared("Config/Game").SHOP_RESTOCK
	local now = h.epoch + h.time
	h:advance((now // every + 1) * every - now + 2)
end

return {
	["Sugar coins get dearer and dearer until the restock, Amber ones never"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Config, World = h:shared("Config/Well"), h:serverModule("World")
		restock(h)
		c:set({ "sugar" }, 1e6)
		local paid = {}
		for i = 1, 8 do
			local before = c.data.sugar
			t.ok(throw(h, p))
			paid[i] = before - c.data.sugar
		end
		t.near(paid[1], 1e6 * Config.SUGAR.purse[1], 1e6 * 0.002)
		for i = 2, 8 do
			t.near(paid[i] / paid[i - 1], Config.SUGAR.grows, 0.02)
		end
		t.eq(World.root.well.coins, 8)
		t.eq(World.root.well.name, "A")
		for _ = 1, 3 do
			local before = c.data.amber
			t.ok(throw(h, p, "amber"))
			t.eq(before - c.data.amber, Config.AMBER)
		end
		t.eq(World.root.well.coins, 11)
		t.eq(c.data.well.thrown, 8, "Amber does not make Sugar dearer")
		-- spending the Sugar elsewhere does not make the next coin cheaper
		local price = h:shared("Logic/Well").price(c.data, h.epoch + h.time)
		c:set({ "sugar" }, 0)
		t.eq(h:shared("Logic/Well").price(c.data, h.epoch + h.time), price)
		t.eq(throw(h, p), false)
		restock(h)
		t.eq(World.root.well.coins, 0)
		c:set({ "sugar" }, 1e6)
		t.ok(h:shared("Logic/Well").price(c.data, h.epoch + h.time) < price / 2, "it starts over")
		h:assertClean()
	end,

	["the first coin is always within reach, and a prestige forgets the old price"] = function(t)
		local h = boot()
		local Well, Economy = h:shared("Logic/Well"), h:shared("Logic/Economy")
		local p, c = join(h, "A", 1)
		restock(h)
		local real, hourly = Economy.hourly, 5e12
		Economy.hourly = function()
			return hourly
		end
		c:set({ "sugar" }, 1e12)
		t.ok(throw(h, p))
		t.eq(c.data.well.base, 1e12 * h:shared("Config/Well").SUGAR.purse[2])
		local fresh = h:serverModule("Data/Rebirth").changes(c.data, h.epoch + h.time, nil).well
		t.eq(fresh, { round = 0, thrown = 0, base = 0 })
		c:set({ "well" }, fresh)
		local rule = h:shared("Config/Well").SUGAR
		for _, purse in { 1e5, 3e8, 1e12 } do
			for _, income in { 0, 1e6, 1e9, purse * 4 } do
				hourly = income
				c:set({ "sugar" }, purse)
				local price = Well.price(c.data, h.epoch + h.time)
				if income <= purse * 5 then
					t.ok(price <= purse * rule.purse[2] + 1, `{price} of {purse}`)
				end
				t.ok(price >= purse * rule.purse[1] and price >= income * rule.floor)
			end
		end
		Economy.hourly = real
	end,

	["leaving and coming back changes no price"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		restock(h)
		for _ = 1, 4 do
			t.ok(throw(h, p))
		end
		local well = h:shared("Net/Patch").clone(c.data.well)
		h:leave(p)
		h:advance(5)
		local _, again = join(h, "A", 1)
		t.eq(again.data.well, well)
		t.eq(h:serverModule("World").root.well.coins, 4, "and its coins stay in the well")
	end,

	["the next restock is luckier for everybody, once"] = function(t)
		local h = boot()
		local Stock, Well = h:shared("Logic/Stock"), h:shared("Logic/Well")
		local seen, real = {}, Stock.restock
		Stock.restock = function(data, luck, slots, steps, random, boost)
			table.insert(seen, boost or 0)
			return real(data, luck, slots, steps, random, boost)
		end
		local p = join(h, "A", 1)
		join(h, "B", 2)
		restock(h)
		table.clear(seen)
		for _ = 1, 5 do
			t.ok(throw(h, p))
		end
		restock(h)
		t.eq(seen, { Well.luck(5), Well.luck(5) })
		table.clear(seen)
		restock(h)
		t.eq(seen, { 0, 0 })
	end,

	["a coin helps a little, many help less each, and even the luckiest gain"] = function(t)
		local h = boot()
		local Stock, Well = h:shared("Logic/Stock"), h:shared("Logic/Well")
		t.eq(Well.luck(0), 0)
		t.ok(Well.luck(1) > 0.1 and Well.luck(1) < 0.2)
		t.near(Well.luck(10), 1, 1e-6, "ten coins double the chances")
		t.ok(Well.luck(20) - Well.luck(10) < Well.luck(10))
		t.ok(Well.luck(100000) <= 3, "there is a limit")
		for _, luck in { 1, 5, 1000 } do
			local plain = Stock.chance("Mythic", 5, luck)
			t.near(Stock.chance("Mythic", 5, luck, Well.luck(10)) / plain, 1 + Well.luck(10), 1e-6)
			t.ok(Stock.chance("Mythic", 5, luck, 1) < 0.5, "no promise")
		end
	end,

	["not from afar, not while learning, and Amber not where luck may not be sold"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "settings", "tutorial" }, 3)
		t.eq(throw(h, p), false)
		c:set({ "settings", "tutorial" }, 100)
		t.eq(throw(h, p, "gold"), false)
		c:derive("noInvites", true)
		local amber = c.data.amber
		t.eq(throw(h, p, "amber"), false)
		t.eq(c.data.amber, amber)
		t.ok(throw(h, p))
		p.Character:PivotTo(h:env("server").genv.CFrame.new(0, 4, 0))
		t.eq(throw(h, p), false)
		h:assertClean()
	end,

	["the camera goes to the water, coins fly, and everything is given back"] = function(t)
		local h = boot({ motion = true })
		local p, c = join(h, "A", 1)
		h:runScripts("client", p)
		h:advance(2)
		local env = h:env("client", p)
		local camera = h:service("Workspace").CurrentCamera
		local WishingWell = h:find("StarterPlayer/StarterPlayerScripts/Client/World/WishingWell", env)
		local at = h:shared("Config/Territories").MARKET * h:shared("Config/Well").SPOT
		WishingWell.open()
		h:advance(1.5, 1 / 30)
		local card = t.ok(p.PlayerGui:FindFirstChild("WellCard"))
		t.eq(p.PlayerGui.Hud.Enabled, false)
		local calm = (camera.CFrame.Position - at.Position).Magnitude
		t.ok(calm < 32, `{calm} studs from the well`)
		local sugar = c.data.sugar
		for _ = 1, 4 do
			h:fire(card:FindFirstChild("Sugar", true), "Activated")
			h:advance(0.35, 1 / 30)
		end
		t.ok(c.data.sugar < sugar)
		t.eq(h:serverModule("World").root.well.coins, 4)
		t.ok((camera.CFrame.Position - at.Position).Magnitude < calm - 2, "it is drawn in")
		h:advance(0.5, 1 / 30)
		t.eq(card:FindFirstChild("Luck", true).Text, "+50%")
		h:fire(card:FindFirstChild("Leave", true), "Activated")
		h:advance(1, 1 / 30)
		t.eq(p.PlayerGui:FindFirstChild("WellCard"), nil)
		t.eq(p.PlayerGui.Hud.Enabled, true)
		t.eq(camera.CameraType.Name, "Custom")
		-- a teleport in the middle of it lets go as well
		WishingWell.open()
		h:advance(1, 1 / 30)
		p.Character:PivotTo(env.genv.CFrame.new(0, 4, 0))
		h:advance(0.2, 1 / 30)
		t.eq(p.PlayerGui:FindFirstChild("WellCard"), nil)
		t.eq(p.PlayerGui.Hud.Enabled, true)
		h:assertClean()
	end,
}
