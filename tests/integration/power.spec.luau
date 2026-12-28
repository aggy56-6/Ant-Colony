-- Power: the leaderboard shows it, and the Ant Games open with it, once and for good.
local Harness = require("../harness")
local stall = require("../support/stall")

local function boot(before)
	local h = Harness.new({ bots = false, seed = 4 })
	h:runScripts("server")
	h:advance(0.1)
	local w = { h = h }
	w.Config = h:shared("Config/Minigames")
	function w.come()
		w.p = h:join("Ann", 101)
		h:advance(1)
		w.colony = h:serverModule("Services/ColonyService").get(w.p)
		w.data = w.colony.data
	end
	w.come()
	w.data.settings.tutorial, w.data.stats.play = 100, 1000
	if before then
		before(w)
	end
	function w.start(id)
		w.p.Character:PivotTo(
			w.p.Character:GetPivot().Rotation + h:shared("Config/Territories").MOUND.Position
		)
		h:advance(2)
		return h:request(w.p, "GameStart", id or "ant_race")
	end
	-- `count` barracks that stand
	function w.barracks(count)
		for i = 1, count do
			w.colony:set({ "inventory", "soldier_den" }, 1)
			local Buildings, Grid = h:shared("Config/Buildings"), h:shared("Logic/Grid")
			local def = Buildings.get("soldier_den")
			local x, z = Grid.nearestFree(Buildings.byId, w.data.land, w.data.buildings, def, 44, 14, 0, 40)
			local ok, uid = h:request(w.p, "Place", "soldier_den", x, z, 0)
			assert(ok, uid)
			h:advance(1.1)
		end
		h:serverModule("Services/BuildingService").finishDigging(w.colony)
		h:advance(1)
	end
	function w.client()
		h:runScripts("client", w.p)
		h:advance(0.5)
		local env = h:env("client", w.p)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
	end
	return w
end
local function said(gui, text)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextLabel") and d.Text:find(text, 1, true) then
			return d
		end
	end
	return nil
end
-- Whether this text comes up within some seconds.
local function comes(w, text, seconds)
	for _ = 1, seconds * 2 do
		if said(w.p.PlayerGui, text) then
			return true
		end
		w.h:advance(0.5, 1 / 10)
	end
	return false
end

return {
	["the server refuses below the number, opens at it, and stays open without soldiers"] = function(t)
		local w = boot()
		w.barracks(3)
		local power = w.data.derived.power
		t.ok(power > 0 and power < w.Config.POWER, `{power}`)
		t.eq(w.data.stats.power, power)
		local ok, why = w.start()
		t.eq(ok, false)
		t.ok(why:find(`{w.Config.POWER} Power`, 1, true), why)
		w.colony:set({ "queens", "owned" }, { nettle = 1 })
		t.eq((w.h:request(w.p, "TrialStart", "nettle")), false, "nor the fight")
		w.colony:set({ "stats", "power" }, w.Config.POWER - 1)
		t.eq((w.start()), false, "one is missing")
		w.colony:set({ "stats", "power" }, w.Config.POWER)
		t.ok((w.start()), "exactly enough")
		for uid in table.clone(w.data.buildings) do
			w.h:request(w.p, "SellBuilding", uid)
			w.h:advance(0.6)
		end
		w.h:advance(1)
		t.ok(w.data.derived.power < w.Config.POWER)
		t.eq(w.data.stats.power, w.Config.POWER, "the most ever")
		w.h:advance(w.Config.byId.ant_race.cooldown, 10)
		t.ok((w.start()), "still open")
		w.h:assertClean()
	end,

	["whoever has played a game before, or comes back with a strong army, is let in"] = function(t)
		for name, before in
			{
				small = function(w)
					w.data.minigames.best.leaf_catch = 20
				end,
				fight = function(w)
					w.data.trial.score = 120
				end,
			}
		do
			local w = boot(before)
			t.ok((w.start()), name)
		end
		local w = boot()
		w.barracks(6)
		w.data.stats.power = nil -- a save from before it was counted
		w.h:leave(w.p)
		w.h:advance(5)
		w.come()
		t.ok(w.data.stats.power >= w.Config.POWER, "counted on arrival")
		w.client()
		t.eq(comes(w, "unlocked!", 20), false, "and that is no news")
		t.ok((w.start()))
		w.h:assertClean()
	end,

	["the menu says how far one is and leads to barracks; reaching it is told once"] = function(t)
		local w = boot()
		w.barracks(1)
		w.data.settings.tips = false
		local Bridge = w.client()
		local power = w.data.derived.power
		w.h:advance(4)
		Bridge.open:Fire("games")
		w.h:advance(1)
		local windows = w.p.PlayerGui.Windows
		t.ok(said(windows, `Reach {w.Config.POWER} Power to play!`))
		t.ok(said(windows, `{power} / {w.Config.POWER} Power`))
		t.eq(said(windows, "Get a queen"), nil, "one thing at a time")
		local opened = {}
		Bridge.open:Connect(function(name, tab)
			table.insert(opened, `{name}/{tab}`)
		end)
		w.h:fire(windows:FindFirstChild("Goal", true):FindFirstChild("Glint", true), "Activated")
		w.h:advance(1.5)
		t.eq(opened, { "nil/nil" }, "it leads to the shop's stall")
		stall(w.h, w.h:env("client", w.p), w.p)
		t.eq(opened[2], "shop/barracks", "which opens at the barracks")
		w.h:advance(1)
		Bridge.open:Fire(nil)
		t.eq(comes(w, "Ant Games are ready", 10), false, "nobody is sent there yet")
		w.colony:set({ "stats", "power" }, w.Config.POWER)
		t.ok(comes(w, "Ant Games unlocked!", 30))
		t.eq(comes(w, "Ant Games are ready", 40), false, "not twice")
		w.h:assertClean()
	end,

	["the leaderboard has a column for Power"] = function(t)
		local w = boot()
		w.barracks(2)
		w.client()
		w.h:advance(3)
		local board = w.p.PlayerGui.Hud.Root.Hud.Ranking.Panel
		t.ok(said(board, "Power"))
		t.eq(said(board, "Army"), nil)
		t.ok(said(board.Rows.Row1, tostring(w.data.derived.power)))
		w.h:assertClean()
	end,

	["the goal after the first queen is that Power, and pays"] = function(t)
		local w = boot()
		w.colony:set({ "claims", "goal_learn_1" }, true)
		w.colony:set({ "claims", "goal_foragers_4" }, true)
		for _, id in { "capture_2", "queen_1" } do
			w.colony:set({ "claims", "goal_" .. id }, true)
		end
		w.h:advance(1)
		t.eq((w.h:request(w.p, "ClaimGoal", "power")), false)
		w.colony:set({ "stats", "power" }, w.Config.POWER)
		w.h:advance(1)
		t.ok((w.h:request(w.p, "ClaimGoal", "power")))
		w.h:assertClean()
	end,
}
