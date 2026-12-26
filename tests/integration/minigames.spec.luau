-- The Ant Games on the server and a whole visit on the player's side: cooldowns, the replay, the wheel and its limits.
local Harness = require("../harness")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

local function setup()
	local h = Harness.new({ bots = false, seed = 4 })
	h:runScripts("server")
	h:advance(0.1)
	local w = { h = h }
	w.Config, w.Wheel = h:shared("Config/Minigames"), h:shared("Logic/Wheel")
	w.Service = h:serverModule("Services/MinigameService")
	function w.come()
		w.p = h:join("Ann", 101)
		h:advance(1)
		w.colony = h:serverModule("Services/ColonyService").get(w.p)
		h:settle(w.p)
		w.colony:set({ "settings", "tutorial" }, 100)
		w.p.Character:PivotTo(
			w.p.Character:GetPivot().Rotation + h:shared("Config/Territories").MOUND.Position
		)
		h:advance(1)
	end
	w.come()
	function w.start(id)
		h:advance(2)
		return h:request(w.p, "GameStart", id)
	end
	function w.send(run, from, count, byte)
		local bytes = buffer.create(count)
		buffer.fill(bytes, 0, byte or 0)
		return h:request(w.p, "GameMoves", run.id, from, bytes)
	end
	-- Plays without steering until it is over.
	function w.toEnd(run)
		local at = 0
		for _ = 1, 1000 do
			h:advance(0.5, 0.1)
			local ok, answer = w.send(run, at, 15)
			assert(ok, answer)
			if answer.outcome then
				return answer.outcome
			end
			at = answer.played
		end
		error("it never ended")
	end
	-- Puts a spin of a tier in front of the player, on the first slice of a kind.
	function w.earn(tier, kind)
		local slices = w.Wheel.slices(w.colony.data, tier, w.Config.AMBER_PER_DAY, math.random)
		for i, slice in slices do
			if slice.kind == kind then
				w.colony:set(
					{ "minigames", "spin" },
					{ game = "ant_race", tier = tier, slices = slices, index = i }
				)
				return slice
			end
		end
		error("no " .. kind)
	end
	return w
end

return {
	["Every game is complete"] = function(t)
		local w = setup()
		for _, game in w.Config.games do
			t.ok(game.cooldown >= 600 and game.seconds > 0 and #game.what <= 60, game.id)
			t.eq(#game.tiers, 5, game.id)
			for i = 2, 5 do
				t.ok(game.tiers[i] > game.tiers[i - 1], game.id .. " tiers rise")
			end
			if game.reward == "wheel" then
				local Logic = w.h:shared("Logic/Games/" .. game.id)
				local s = Logic.new(5)
				t.eq(Logic.done(s), false)
				t.eq(Logic.step(s, 255), false, "nonsense is refused")
				t.eq(Logic.step(s, 0), true)
				t.ok(w.h:find(CLIENT .. "Games/" .. game.id), game.id .. " can be shown")
			end
		end
		for tier, prizes in w.Config.wheels do
			local sum = 0
			for _, prize in prizes do
				sum += prize.chance
			end
			t.eq(#prizes, 8)
			t.eq(sum, 100, "chances of wheel " .. tier)
			local share = {}
			for _, prize in prizes do
				share[prize.kind] = (share[prize.kind] or 0) + prize.chance
			end
			t.ok(share.building <= 18 and share.sugar + share.amber >= 60, "a building is a treat " .. tier)
		end
	end,

	["One rest for three games, from the first tick, also while the player is away"] = function(t)
		local w = setup()
		local ok, run = w.start("ant_race")
		t.ok(ok, run)
		t.eq(w.p.Character.HumanoidRootPart.Anchored, true)
		-- out again before anything happened
		w.h:advance(1)
		local _, outcome = w.h:request(w.p, "GameStop", run.id)
		t.eq(outcome.unused, true)
		t.eq(w.p.Character.HumanoidRootPart.Anchored, false)
		ok, run = w.start("ant_race")
		t.ok(ok, run)
		w.h:advance(1)
		w.send(run, 0, 10)
		w.h:leave(w.p)
		w.h:advance(5)
		w.come()
		ok = w.start("ant_race")
		t.eq(ok, false, "after rejoining")
		t.eq((w.start("leaf_catch")), false, "and so do the others")
		t.eq((w.start("tunnel_dash")), false)
		w.colony:set({ "queens", "owned" }, { nettle = 1 })
		w.h:advance(2)
		t.ok((w.h:request(w.p, "TrialStart", "nettle")), "but not the fight")
		w.h:leave(w.p)
		w.h:advance(w.Config.byId.ant_race.cooldown, 10)
		w.come()
		t.ok((w.start("ant_race")), "it rested meanwhile")
		w.h:assertClean()
	end,

	["A save from when each game had its own rest waits for the longest of them"] = function(t)
		local w = setup()
		local now = w.h.epoch + w.h.time
		w.colony:set({ "minigames", "ready" }, { ant_race = now + 60, tunnel_dash = now + 600 })
		w.h:advance(100)
		t.eq((w.start("ant_race")), false)
		w.h:advance(520)
		t.ok((w.start("ant_race")))
		w.h:assertClean()
	end,

	["What counts as ready: one of the three, and the fight for whoever has a queen"] = function(t)
		local w = setup()
		local runs = w.Config.runs
		local queen = { nettle = 1 }
		local open, all = runs({}, {}, 100)
		t.eq(open, 1)
		t.eq(all, 1, "nobody is told of a game they can't play")
		open, all = runs({}, queen, 100)
		t.eq(open, 2)
		t.eq(all, 2)
		local soonest
		open, all, soonest = runs({ leaf_catch = 150, last_ant = 400 }, queen, 100)
		t.eq(open, 0)
		t.eq(soonest, 150)
	end,

	["Not in the tutorial, not from afar, one at a time"] = function(t)
		local w = setup()
		w.colony:set({ "settings", "tutorial" }, 40)
		t.eq((w.start("ant_race")), false)
		w.colony:set({ "settings", "tutorial" }, 100)
		t.eq((w.start("last_ant")), false, "that one has its own way in")
		t.eq((w.start("nope")), false)
		local at = w.p.Character:GetPivot()
		w.p.Character:PivotTo(at + at.UpVector * 4000)
		t.eq((w.start("ant_race")), false)
		w.p.Character:PivotTo(at)
		local _, first = w.start("ant_race")
		local ok = w.start("tunnel_dash")
		t.ok(ok)
		local _, answer = w.send(first, 0, 5)
		t.ok(answer.outcome, "the first ended")
		t.eq(w.p.Character.HumanoidRootPart.Anchored, true)
		w.h:advance(2)
		w.colony:set({ "queens", "owned" }, { nettle = 1 })
		t.ok((w.h:request(w.p, "TrialStart", "nettle")), "and so does this for the fight")
		t.eq(w.Service.peek(w.colony), nil)
		w.h:assertClean()
	end,

	["Only the server's replay counts, never faster than the clock"] = function(t)
		local w = setup()
		local _, run = w.start("leaf_catch")
		local ok, answer = w.send(run, 0, 120)
		t.ok(ok)
		t.ok(answer.played <= w.Config.AHEAD + 5, `{answer.played} ticks at once`)
		local at = answer.played
		_, answer = w.send(run, at + 50, 10)
		t.eq(answer.played, at, "skipped some")
		_, answer = w.send(run, 0, at)
		t.eq(answer.played, at, "the same again counts once")
		t.eq((w.send(run, at, 500)), false, "too much at once")
		w.h:advance(1)
		_, answer = w.send(run, at, 3, 255)
		t.ok(answer.outcome, "nonsense ends it")
		w.h:assertClean()
	end,

	["A finished run earns one spin, drawn before the wheel turns and paid once"] = function(t)
		local w = setup()
		local _, run = w.start("ant_race")
		local outcome = w.toEnd(run)
		t.eq(w.colony.data.minigames.spin ~= nil, outcome.tier > 0)
		local slice = w.earn(5, "building")
		local before = w.colony.data.inventory[slice.id] or 0
		w.h:advance(1)
		local ok, given = w.h:request(w.p, "SpinWheel")
		t.ok(ok, given)
		t.eq(given[1].id, slice.id)
		t.eq(w.colony.data.inventory[slice.id], before + 1)
		w.h:advance(1)
		t.eq((w.h:request(w.p, "SpinWheel")), false, "no second one")
		for _, kind in { "sugar", "amber", "boost" } do
			slice = w.earn(5, kind)
			before = w.colony.data[kind]
			w.h:advance(1)
			ok, given = w.h:request(w.p, "SpinWheel")
			t.ok(ok and #given == 1, kind)
			if kind == "boost" then
				t.ok(w.colony.data.boosts[slice.id])
			else
				t.eq(w.colony.data[kind], before + slice.amount)
			end
		end
		w.h:assertClean()
	end,

	["A spin nobody turned is paid at the next visit"] = function(t)
		local w = setup()
		local slice = w.earn(4, "sugar")
		local before = w.colony.data.sugar
		w.h:leave(w.p)
		w.h:advance(5)
		w.p = w.h:join("Ann", 101)
		w.h:advance(1)
		w.colony = w.h:serverModule("Services/ColonyService").get(w.p)
		w.h:request(w.p, "Ready")
		w.h:advance(1)
		t.eq(w.colony.data.minigames.spin, nil)
		t.ok(w.colony.data.sugar >= before + slice.amount)
		w.h:assertClean()
	end,

	["The wheel holds nothing beyond a limit, and no more Amber than the day allows"] = function(t)
		local w = setup()
		local Buildings, Economy = w.h:shared("Config/Buildings"), w.h:shared("Logic/Economy")
		local data = w.colony.data
		for _, def in Buildings.list do
			if def.limit and def.shop then
				w.colony:set({ "inventory", def.id }, def.limit)
			end
		end
		local dice = Random and Random.new(3) or nil
		local function roll()
			return if dice then dice:NextNumber() else math.random()
		end
		for tier = 1, 5 do
			for _ = 1, 60 do
				for _, slice in w.Wheel.slices(data, tier, 5, roll) do
					if slice.kind == "building" then
						local def = Buildings.get(slice.id)
						t.ok(Economy.room(data, def) > 0, slice.id .. " is at its limit")
						t.ok(Economy.unlocked(data, def), slice.id .. " is not known yet")
					elseif slice.kind == "amber" then
						t.ok(slice.amount <= 5)
					end
					t.ok(slice.amount > 0 and slice.amount % 1 == 0, slice.kind)
				end
			end
		end
		-- the limit was reached after the draw: Sugar instead
		local limited
		for _, def in Buildings.list do
			limited = limited or (def.limit and def.shop and def.cost > 0 and def)
		end
		w.colony:set({ "minigames", "spin" }, {
			game = "ant_race",
			tier = 1,
			index = 1,
			slices = { { kind = "building", chance = 100, amount = 1, id = limited.id } },
		})
		w.h:advance(1)
		local _, given = w.h:request(w.p, "SpinWheel")
		t.eq(given[1].kind, "sugar")
		t.eq(data.inventory[limited.id], limited.limit)
		w.h:assertClean()
	end,

	["Rarer buildings for whoever has rare ones, and for a better score"] = function(t)
		local w = setup()
		local data = w.colony.data
		t.eq(w.Wheel.rank(data), 2)
		local Buildings = w.h:shared("Config/Buildings")
		local n = 0
		for _, def in Buildings.list do
			if def.shop and def.rarity == "Epic" and n < 3 then
				n += 1
				w.colony:set({ "inventory", def.id }, 1)
			end
		end
		t.eq(w.Wheel.rank(data), 4)

		-- a Mythic player: Legendary, Mythic, and one Secret on every wheel
		n = 0
		for _, def in Buildings.list do
			if def.shop and def.rarity == "Mythic" and n < 3 then
				n += 1
				w.colony:set({ "inventory", def.id }, 1)
			end
		end
		local order = w.h:shared("Config/Rarity").order
		for tier = 1, 5 do
			for _ = 1, 40 do
				local rare = 0
				for _, slice in w.Wheel.slices(data, tier, 40, math.random) do
					if slice.kind == "building" then
						local rank = table.find(order, Buildings.get(slice.id).rarity)
						t.ok(rank >= 5 and rank <= 7, slice.id)
						rare += if rank == 7 then 1 else 0
					end
				end
				t.eq(rare, 1, "one from the tier above on wheel " .. tier)
			end
		end
	end,

	["A visit from the menu to the prize"] = function(t)
		local w = setup()
		w.h:runScripts("client", w.p)
		w.h:advance(2)
		local env = w.h:env("client", w.p)
		local Bridge = w.h:find(CLIENT .. "Bridge", env)
		local gui = w.p.PlayerGui
		local function press(where, name)
			local button = where:FindFirstChild(name, true)
			assert(button, "no button " .. name)
			w.h:fire(button, "Activated")
			w.h:advance(0.2, 1 / 30)
		end
		-- a game that runs by itself for three seconds
		local module = w.h:find(CLIENT .. "Games/ant_race", env)
		local stopped = false
		local host
		module.start = function(_, given)
			host = given
			return {
				stop = function()
					stopped = true
				end,
			}
		end
		Bridge.open:Fire("games")
		w.h:advance(1, 1 / 30)
		t.ok(
			gui.Windows:FindFirstChild("last_ant", true):FindFirstChild("Lock", true),
			"that one wants a queen"
		)
		press(gui.Windows:FindFirstChild("ant_race", true), "Glint")
		w.h:advance(1, 1 / 30)
		t.ok(host, "started")
		t.eq(gui.Hud.Enabled, false)
		for _ = 1, 60 do
			host.input(0)
			w.h:advance(1 / 30, 1 / 30)
		end
		w.h:input(env.genv.Enum.KeyCode.P, "Begin")
		w.h:advance(0.5, 1 / 30)
		t.eq(host.halted(), true, "paused")
		w.h:fire(gui.GameHost:FindFirstChild("Leave", true) or (function()
			for _, d in gui.GameHost:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "Leave" then
					return d:FindFirstAncestorWhichIsA("TextButton")
				end
			end
		end)(), "Activated")
		w.h:advance(2, 1 / 30)
		t.eq(w.Service.peek(w.colony), nil)
		t.ok(w.colony.data.minigames.ready.ant_race)
		if gui.GameHost:FindFirstChild("SpinWheel", true) then
			press(gui.GameHost, "SpinWheel")
			w.h:advance(7, 1 / 30)
			t.eq(w.colony.data.minigames.spin, nil)
			t.ok(gui.GameHost:FindFirstChild("Won", true))
		end
		press(gui.GameHost, "Glint")
		w.h:advance(2, 1 / 30)
		t.eq(gui:FindFirstChild("GameHost"), nil)
		t.eq(stopped, true)
		t.eq(gui.Hud.Enabled, true)
		t.eq(w.p.Character.HumanoidRootPart.Anchored, false)
		w.h:assertClean()
	end,
}
