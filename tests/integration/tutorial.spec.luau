-- The first minutes: the opening film, then a player who only ever does what the arrow shows, on a phone.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local arrange = require("../support/layout")
local stall = require("../support/stall")
local PHONE = roblox.Vector2.new(812, 375)
local Enum = roblox.Enum

local LOADING = 3 -- seconds the loading screen stays at least
local function boot(options)
	options = options or {}
	options.viewport = options.viewport or PHONE
	options.fresh = true
	local h = Harness.new(options)
	h:service("UserInputService")._props.TouchEnabled = true
	h:service("UserInputService")._props.MouseEnabled = false
	h:service("UserInputService")._props.KeyboardEnabled = false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Jimmy", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	if options.before then
		options.before(colony, h, p)
	end
	h:runScripts("client", p)
	h:advance(0.2)
	if not options.loading then
		h:advance(LOADING + 0.2, 1 / 30) -- it is fading now, and the film or the tutorial has begun
	end
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	return {
		h = h,
		player = p,
		colony = colony,
		gui = p.PlayerGui,
		camera = h:service("Workspace").CurrentCamera,
		State = client("State"),
		Bridge = client("Bridge"),
		Guide = client("UI/Guide"),
		Facts = client("UI/Facts"),
	}
end
local function button(root, text)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == text then
			return d:FindFirstAncestorWhichIsA("TextButton")
		end
	end
	return nil
end
local function step(w)
	return w.Facts.tutorial(w.State.me, w.State.world, "1")
end
-- Does what the screen asks for right now, the way an obedient player would. Returns what was pressed.
local function obey(w)
	local h, now = w.h, step(w)
	local dialog = w.gui.Overlay:FindFirstChild("Dialog", true)
	if dialog then
		h:fire(button(dialog, "Great!"), "Activated")
		return "dialog"
	elseif now.answer then
		local card = w.Guide.find("answer:" .. now.answer)
		if card then
			h:fire(card, "Activated")
		end
		return "answer"
	elseif now.hold then
		h:fire(w.Guide.find("action"), "MouseButton1Down")
		return "hold"
	elseif now.show then
		h:fire(w.Guide.find("action"), "Activated")
		return "action"
	elseif w.Guide.aimed then
		local name = w.Guide.aimed
		h:fire(w.Guide.find(name), "Activated")
		return name
	elseif now.key == "collect" then
		local bubble = w.gui:FindFirstChild("Collect", true)
		if bubble then
			h:fire(bubble, "Activated")
		end
		return "label"
	elseif now.open and not w.gui.Windows.Root:FindFirstChild("Panel") then
		return stall(h, h:env("client", w.player), w.player) and "stall"
	end
	return nil
end
-- A new colony whose first soldiers have hatched
local function soldiersReady(colony, h)
	colony.data.stats.play, colony.data.stats.earn = 60, 200
	colony.data.claims.welcome, colony.data.settings.tutorial = true, 20
	for i, id in { "crumb_pile", "egg_chamber", "soldier_den" } do
		colony:set({ "buildings", tostring(700 + i) }, {
			id = id,
			x = 28,
			z = i * 10 - 8,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
	end
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	h:advance(25)
end
local function film(w)
	return w.gui:FindFirstChild("Cutscene") ~= nil
end
return {
	["the film plays once for a new colony and hands over to the game"] = function(t)
		local w = boot({ motion = true })
		t.ok(film(w), "playing")
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		t.eq(w.gui.Hud.Enabled, false, "nothing in front of it")
		local from = w.camera.CFrame.Position
		w.h:advance(4, 1 / 30)
		t.ok((w.camera.CFrame.Position - from).Magnitude > 100, "the camera travels")
		t.ok(film(w), "still going")
		w.h:advance(4.5, 1 / 30)
		t.eq(film(w), false, "over within eight and a half seconds")
		t.eq(w.camera.CameraType, Enum.CameraType.Custom)
		t.eq(w.gui.Hud.Enabled, true)
		t.eq(w.h:service("Workspace"):FindFirstChild("Cutscene"), nil, "its ants are gone")
		w.h:assertClean()
	end,

	["the film can be skipped at any moment"] = function(t)
		for _, at in { 0, 1.5, 5 } do
			for _, how in { "button", "key" } do
				local w = boot({ motion = true })
				w.h:advance(at, 1 / 30)
				if how == "button" then
					w.h:fire(t.ok(button(w.gui.Cutscene, "Skip Intro"), "a Skip button"), "Activated")
				else
					w.h:input(Enum.KeyCode.Space, "Begin")
				end
				w.h:advance(0.45, 1 / 30) -- the bars close first
				t.eq(w.gui.Hud.Enabled, true, `{how} at {at}`)
				t.eq(w.camera.CameraType, Enum.CameraType.Custom)
				w.h:advance(1.2, 1 / 30)
				t.eq(film(w), false)
				w.h:assertClean()
			end
		end
	end,

	["no film for someone who has played, or who asked for less motion"] = function(t)
		local w = boot({
			motion = true,
			before = function(colony)
				colony.data.stats.play = 60
			end,
		})
		t.eq(film(w), false, "played before")
		w.h:advance(1)
		t.ok(w.Facts.tutorial(w.State.me, w.State.world, "1"), "but the tutorial goes on")
		t.eq(film(boot({ motion = false })), false, "reduced motion")
		local settled = boot({
			motion = true,
			before = function(_, h, p)
				h:settle(p)
			end,
		})
		t.eq(film(settled), false)
		t.eq(settled.gui:FindFirstChild("Guide"), nil, "no arrows either")
	end,

	["doing only what the light shows leads through the whole tutorial"] = function(t)
		local w = boot({ motion = true })
		local h, me = w.h, w.State.me
		h:fire(button(w.gui.Cutscene, "Skip Intro"), "Activated")
		h:advance(0.5, 1 / 30)
		local started = h.time
		local reached, order, sold = {}, {}, {}
		local key, stuck, watched = nil, 0, 0
		while h.time - started < 240 do
			local now = step(w)
			if not now then
				break
			end
			if now.key ~= key then
				key, stuck = now.key, 0
				reached[key] = h.time - started
				table.insert(order, string.format("%s %.0fs", key, reached[key]))
			end
			if key ~= "gift" and not me.claims.welcome then
				t.eq(w.gui.Overlay:FindFirstChild("Dialog", true), nil, "nothing pops up before the gift")
			end
			local pressed = obey(w)
			if key == "march" and pressed == "action" then
				watched += 1
			end
			if key == "sell" then
				table.insert(sold, pressed)
			end
			h:advance(1.5, 1 / 20) -- a moment to find the next thing
			stuck += 1
			t.ok(stuck < 40, `stuck at {key}`)
		end
		print("  " .. table.concat(order, ", "))
		t.ok(reached.done, "finished")
		t.eq(watched, 1, "watches the fight, from the first press to the end")
		t.eq(sold[1], "sell", "to the market first")
		t.ok(table.find(sold, "stall"), "the player opens the stall")
		t.eq(sold[#sold], "sellAll", "and sold at the merchant")
		for _, met in
			{
				"still",
				"placeChamber",
				"whichArmy",
				"barracks",
				"hatch",
				"camp",
				"learn_conquered",
				"buyNext",
				"power",
			}
		do
			t.ok(reached[met], `meets {met}`)
		end
		t.ok(reached.still < 15, "the first forager stands still at once")
		t.ok(reached.gift < 45, "first sale")
		t.ok(reached.camp < 100, "first army")
		t.ok(reached.done < 200, "all of it")
		t.eq(me.settings.tutorial, 100, "and it stays finished")
		t.eq(w.colony.data.stats.capture, 1)
		t.eq(w.camera.CameraType, Enum.CameraType.Custom, "the view is the player's again")
		t.ok(w.colony.data.derived.soldiers >= 2, "nobody died")
		h:advance(4)
		t.eq(w.gui:FindFirstChild("Guide"), nil)
		t.eq(w.gui:FindFirstChild("BeaconArrow"), nil)
		t.ok(w.gui.Hud.Root.Hud.Goal.Visible, "a goal takes over")
		t.ok(w.gui.Hud.Root.Hud.Wall.Visible, "with the first menus")
		t.ok(w.gui.Hud.Root.Hud.Ranking.Visible, "the leaderboard stays, with the Power it told of")
		t.eq(w.gui.Hud.Root.Hud.Message.Visible, false, "the rest comes later")
		h:assertClean()
	end,

	["the first fight is watched from above, and nobody gets stuck in it"] = function(t)
		local w = boot({
			before = soldiersReady,
		})
		local h = w.h
		local env = h:env("client", w.player)
		local function client(path)
			return h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/" .. path, env)
		end
		local Placement, Camera, Units =
			client("PlacementController"), client("CameraController"), client("UnitRenderer")
		local mode, kind = Placement.mode, w.camera.CameraType
		local function words()
			return w.gui.Guide.Root:FindFirstChild("Words", true).Text
		end
		local function act()
			t.eq(w.Guide.aimed, "action", "it is lit")
			h:fire(w.Guide.find("action"), "Activated")
		end
		local function down(what)
			h:advance(1)
			t.eq(mode(), nil, what)
			t.eq(w.camera.CameraType, kind, what)
			t.eq(w.gui.Hud.Enabled, true, what)
			t.eq(w.player.Character.HumanoidRootPart.Anchored, false, what)
		end
		local function up()
			act()
			h:advance(0.7, 1 / 30)
			t.eq(mode(), "watch")
			local at = Units.own("1")[1].position
			t.ok((Camera.focus() - at).Magnitude < 40, "on the soldiers at once")
		end
		t.eq(step(w).key, "camp")
		act()
		h:advance(1.2)
		t.eq(step(w).key, "march")
		t.ok(button(w.gui.Guide, "Watch!"))
		up()
		t.eq(words(), "There they go! Later, queens cast spells from up here.")
		for _, other in { "watch:spell", "watch:next", "watch:retreat" } do
			t.eq(w.Guide.find(other), nil, other)
		end
		h:input(Enum.KeyCode.R, "Begin")
		h:advance(0.5)
		t.eq(w.colony.data.armies["1"].target, "twig_1", "no retreat by accident")
		-- stops early: it is offered again
		h:fire(t.ok(w.Guide.find("watch:stop")), "Activated")
		down("stopped")
		up()
		-- a new body
		w.player:LoadCharacter()
		down("new body")
		-- they fall: the next ones hatch and go by themselves
		up()
		local sim = h:serverModule("Services/UnitService").sim
		for _, u in table.clone(sim.units) do
			if u.owner == w.colony.id then
				sim:remove(u)
			end
		end
		h:advance(0.5)
		t.eq(step(w).key, "hatch")
		for _ = 1, 40 do
			h:advance(1)
			if step(w).key == "march" then
				break
			end
		end
		t.eq(step(w).key, "march")
		h:advance(0.3)
		if mode() ~= "watch" then
			up()
		end
		local won = false
		for _ = 1, 100 do
			h:advance(1)
			if step(w).key ~= "march" and step(w).key ~= "hatch" then
				break
			elseif mode() == nil and step(w).key == "march" and w.Guide.aimed == "action" then
				up()
			end
			won = won or mode() == "watch" and words() == "You won! Your flag goes up."
		end
		t.ok(won, "sees the flag go up")
		t.eq(step(w).key, "learn_conquered")
		down("taken")
		h:assertClean()
	end,

	["skipping the tutorial from above brings the view down"] = function(t)
		local w = boot({
			before = soldiersReady,
		})
		local kind = w.camera.CameraType
		for _ = 1, 2 do
			w.h:fire(t.ok(w.Guide.find("action")), "Activated")
			w.h:advance(1.2)
		end
		t.eq(w.gui.Hud.Enabled, false, "watching")
		for _, text in { "Skip tutorial", "Really skip?" } do
			w.h:fire(t.ok(button(w.gui.Guide, text), text), "Activated")
			w.h:advance(0.5)
		end
		w.h:advance(1)
		t.eq(step(w), nil)
		t.eq(w.gui.Hud.Enabled, true)
		t.eq(w.camera.CameraType, kind)
		w.h:assertClean()
	end,

	["new parts of the interface wait their turn, and the rest comes with the first goals"] = function(t)
		local w = boot()
		w.h:advance(1)
		local hud = w.gui.Hud.Root.Hud
		for _, name in { "Travel", "Wall", "Ranking", "Gifts", "Message", "Goal" } do
			t.eq(hud[name].Visible, false, name)
		end
		t.ok(hud.Wallet.Visible and hud.Hotbar.Visible)
		w.Bridge.cancel:Fire()
		w.h:advance(0.4)
		w.h:fire(t.ok(button(w.gui.Guide.Root, "Skip tutorial")), "Activated")
		w.h:advance(0.5)
		t.eq(hud.Wall.Visible, false, "asks first")
		w.h:fire(t.ok(button(w.gui.Guide.Root, "Really skip?")), "Activated")
		w.h:advance(1)
		t.eq(w.gui.Guide.Root:FindFirstChild("Hint"), nil)
		t.eq(w.gui.Guide.Root:FindFirstChild("Skip"), nil)
		local function menus()
			local names = {}
			for _, name in { "Shop", "Quests", "Skills", "Prestige" } do
				if hud.Wall:FindFirstChild(name, true).Visible then
					table.insert(names, name)
				end
			end
			return table.concat(names, " ")
		end
		for _, name in { "Travel", "Wall", "Gifts", "Goal", "Ranking" } do
			t.eq(hud[name].Visible, true, name)
		end
		t.eq(hud.Message.Visible, false, "Message waits")
		t.eq(menus(), "Shop Quests")
		w.colony:set({ "claims", "goal_foragers_4" }, true)
		w.h:advance(0.6)
		t.eq(menus(), "Shop Quests Skills Prestige", "which the next goal is about, and what it is all for")
		w.colony:set({ "stats", "play" }, 720)
		w.h:advance(0.6)
		t.eq(menus(), "Shop Quests Skills Prestige")
		w.h:fire(hud:FindFirstChild("MoreButton", true), "Activated")
		t.ok(hud:FindFirstChild("Allies", true), "the rest is behind one button")
		t.ok(hud:FindFirstChild("MoreLand", true), "on a phone the shovel too")
		t.ok(hud.Ranking.Visible and hud.Message.Visible)
	end,

	["the first digs are quick, the first haul is ready, and only the first"] = function(t)
		local w = boot()
		local h, data = w.h, w.colony.data
		local function place(id, x, z)
			local ok, uid = h:request(w.player, "Place", id, x, z, 0)
			t.ok(ok, uid)
			return data.buildings[uid], uid
		end
		local pile, uid = place("crumb_pile", 28, 2)
		h:advance(1.3)
		t.ok(pile.built)
		t.eq(pile.stored, 0, "nobody works there yet")
		t.eq(data.derived.output[uid].rate, 0)
		place("egg_chamber", 28, 12)
		h:advance(1.3)
		t.near(pile.stored, 40, 2)
		t.ok(h:request(w.player, "Collect", uid))
		w.colony:set({ "inventory", "crumb_pile" }, 1)
		local second = place("crumb_pile", 34, 2)
		h:advance(1.3)
		t.ok(second.built)
		t.ok(second.stored < 2, "starts empty")
		w.colony:set({ "inventory", "crumb_pile" }, 3)
		place("crumb_pile", 40, 2)
		place("crumb_pile", 46, 2)
		h:advance(1.3)
		local sixth = place("crumb_pile", 34, 12)
		h:advance(0.5)
		t.ok(sixth.work > 5, "from here on digging takes its time: the catalogue's, shared by five diggers")
		t.eq(sixth.built, false)
	end,

	["the welcome gift comes once, and goals pay in order and once"] = function(t)
		local w = boot()
		local h, data = w.h, w.colony.data
		t.ok(h:request(w.player, "ClaimWelcome"))
		t.eq(data.inventory.soldier_den, 1)
		t.eq(data.amber, 25)
		t.ok(data.boosts.sugar, "double sugar")
		h:advance(2)
		t.eq(h:request(w.player, "ClaimWelcome"), false)
		t.eq(data.amber, 25)

		local Goals = h:shared("Config/Goals")
		local first = Goals.current(data)
		t.eq(h:request(w.player, "ClaimGoal", first.id), false, "not there yet")
		for i = 1, 4 do
			w.colony:set({ "buildings", "g" .. i }, {
				id = "crumb_pile",
				x = 16 + i * 5,
				z = 16,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
		h:advance(1)
		t.eq(h:request(w.player, "ClaimGoal", Goals.list[2].id), false, "one at a time")
		h:advance(1)
		t.ok(h:request(w.player, "ClaimGoal", first.id))
		t.eq(data.amber, 25 + first.amber)
		h:advance(1)
		t.eq(h:request(w.player, "ClaimGoal", first.id), false, "once")
		t.eq(Goals.current(data).id, Goals.list[2].id)
		-- a supercolony costs more Amber than anyone has by then, so that goal steps aside
		local mine = table.clone(data)
		mine.claims, mine.supercolony = {}, {}
		for _, goal in Goals.list do
			if goal.id == "clan" then
				break
			end
			mine.claims[Goals.claimKey(goal.id)] = true
		end
		t.eq(Goals.current(mine).id, "tinker")
		mine.supercolony = { id = "x" }
		t.eq(Goals.current(mine).id, "clan", "ready to claim once in one")
		mine.supercolony = {}
		for _, goal in Goals.list do
			mine.claims[Goals.claimKey(goal.id)] = goal.id ~= "clan" or nil
		end
		t.eq(Goals.current(mine).id, "clan", "last of all")
	end,

	["every goal opens a real screen and can be read for any colony"] = function(t)
		local w = boot()
		local Goals = w.h:shared("Config/Goals")
		local seen = {}
		for _, goal in Goals.list do
			t.ok(not seen[goal.id], goal.id)
			seen[goal.id] = true
			t.eq(type(goal.have(w.colony.data)), "number", goal.id)
			if goal.open == "land" then
				continue -- not a screen: the goal starts land mode, see land.spec
			end
			w.Bridge.open:Fire(goal.open, goal.tab)
			w.h:advance(0.1)
			t.ok(w.gui.Windows.Root:FindFirstChild("Panel"), `{goal.id} opens {goal.open}`)
			w.Bridge.open:Fire(nil)
			w.h:advance(0.1)
		end
		w.h:assertClean()
	end,

	["the funnel hears of each step once"] = function(t)
		local w = boot({
			before = function(_, h)
				h.funnel = {}
			end,
		})
		local h = w.h
		h:request(w.player, "Place", "crumb_pile", 28, 2, 0)
		h:request(w.player, "Place", "egg_chamber", 28, 12, 0)
		h:advance(1.5)
		h:request(w.player, "CollectAll")
		h:request(w.player, "Sell")
		h:advance(20)
		h:request(w.player, "CollectAll")
		h:request(w.player, "Sell")
		h:advance(0.5)
		t.eq(h.funnel, { "1 joined", "2 placed_forager", "3 collected", "4 sold" })
	end,
	["stashing the first forager while it is dug takes the tutorial one step back, not off its rails"] = function(
		t
	)
		local h = Harness.new({ fresh = true })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("New", 5)
		h:advance(1)
		local c = h:serverModule("Services/ColonyService").get(p)
		local root = h:serverModule("World").root
		local Facts = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Facts", h:env("client", p))
		local function step()
			return Facts.tutorial(c.data, root, c.slot).key
		end
		t.eq(step(), "place")
		for _ = 1, 3 do
			local ok, uid = h:request(p, "Place", "crumb_pile", 28, 2, 0)
			t.ok(ok, uid)
			t.eq(step(), "dig")
			t.ok(h:request(p, "PickUp", uid))
			t.eq(step(), "place")
		end
		h:request(p, "Place", "crumb_pile", 28, 2, 0)
		h:advance(2)
		t.eq(step(), "still")
		local _, home = h:request(p, "Place", "egg_chamber", 28, 12, 0)
		h:advance(2)
		t.eq(step(), "collect")
		t.ok(h:request(p, "PickUp", home))
		t.eq(step(), "still", "and asks again")
		h:assertClean()
	end,

	["the loading screen stays long enough to read, however fast the game is there"] = function(t)
		for _, know in { false, true } do
			local w = boot({
				loading = true,
				motion = true,
				before = function(_, h, p)
					if know then
						h:settle(p)
					end
				end,
			})
			local h = w.h
			local scene = t.ok(w.gui:FindFirstChild("Loading"))
			t.eq(w.player:GetAttribute("ClientReady"), true)
			h:advance(1, 1 / 30)
			h:input(Enum.UserInputType.Touch, "Begin")
			h:input(Enum.UserInputType.Touch, "End")
			h:advance(1.2, 1 / 30)
			if know then
				t.eq(w.gui:FindFirstChild("Loading"), nil, "who knows the game may tap")
			else
				t.eq(w.player:GetAttribute("Entering"), nil, "a new player reads first")
				t.ok(scene.CanvasGroup.GroupTransparency == 0)
				t.eq(film(w), true, "the film waits behind it")
				local at = w.camera.CFrame
				h:advance(0.5, 1 / 30)
				t.eq(w.camera.CFrame, at, "on its first picture")
				h:advance(2.5, 1 / 30)
				t.eq(w.gui:FindFirstChild("Loading"), nil)
				t.ok(film(w))
			end
			h:assertClean()
		end
	end,

	["a game that never loads does not keep the loading screen for ever"] = function(t)
		local h = Harness.new({ fresh = true })
		local p = h:join("New", 5)
		h:env("client", p)
		h:_spawn(h:env("client", p).load(h:service("ReplicatedFirst"):FindFirstChild("Loading", true)))
		h:advance(30, 0.1)
		t.ok(p.PlayerGui:FindFirstChild("Loading"), "still trying")
		h:advance(12, 0.1)
		t.eq(p.PlayerGui:FindFirstChild("Loading"), nil)
		h:assertClean()
	end,

	["at every step the thing to press is there, lit, and never under the dark"] = function(t)
		for _, size in { PHONE, roblox.Vector2.new(667, 375), roblox.Vector2.new(1920, 1080) } do
			local w = boot({ viewport = size })
			local h = w.h
			local lit, last, waited = {}, "", 0
			while step(w) and waited < 160 do
				local now = step(w)
				arrange(h, w.player)
				h:advance(0.3, 1 / 20)
				arrange(h, w.player) -- the card and the light have moved
				now = step(w)
				if not now then
					break
				end
				local guide = w.gui.Guide.Root
				local target = if w.Guide.aimed
					then w.Guide.find(w.Guide.aimed)
					elseif now.answer then w.Guide.find("answer:" .. now.answer)
					elseif now.hold then w.Guide.find("action")
					else nil
				local skip = button(guide, "Skip tutorial")
				local watched = { skip }
				if target then
					table.insert(watched, w.Guide.looks(target))
					lit[now.key] = true
				end
				for _, thing in watched do
					local at, room = thing.AbsolutePosition, thing.AbsoluteSize
					local x, y = at.X + room.X / 2, at.Y + room.Y / 2
					t.ok(
						x > 0 and y > 0 and x < size.X and y < size.Y,
						`{now.key}: {thing.Name} is on the screen at {x}, {y}`
					)
					if thing == skip or guide.Hint:IsAncestorOf(thing) or guide.Kinds:IsAncestorOf(thing) then
						continue -- over the dark
					end
					for _, dark in guide:GetChildren() do
						if dark.Name == "Dark" and dark.Visible then
							local p, s = dark.AbsolutePosition, dark.AbsoluteSize
							t.ok(
								not (x > p.X and x < p.X + s.X and y > p.Y and y < p.Y + s.Y),
								`{now.key}: the dark lies on {thing.Name}`
							)
						end
					end
					local hint = guide.Hint
					local p, s = hint.AbsolutePosition, hint.AbsoluteSize
					t.ok(
						not hint.Visible or not (x > p.X and x < p.X + s.X and y > p.Y and y < p.Y + s.Y),
						`{now.key}: the card lies on {thing.Name}`
					)
				end
				if now.key ~= last then
					last, waited = now.key, 0
				end
				obey(w)
				h:advance(1.2, 1 / 20)
				waited += 1
				t.ok(waited < 40, `stuck at {now.key}`)
			end
			for _, key in
				{ "place", "still", "placeChamber", "sell", "gift", "whichArmy", "barracks", "camp" }
			do
				t.ok(lit[key], `{key} shows what to press`)
			end
			for _, key in { "learn_conquered", "buyNext", "placeNext", "done" } do
				t.ok(lit[key], `{key} shows what to press`)
			end
			h:assertClean()
		end
	end,

	["a wrong answer explains itself, and after two the right one is pointed out"] = function(t)
		local w = boot()
		local h = w.h
		h:request(w.player, "Place", "crumb_pile", 28, 2, 0)
		h:advance(2)
		t.eq(step(w).key, "still")
		local words = w.gui.Guide.Root.Hint.Plate.Words
		local ask = words.Text
		h:fire(w.Guide.find("answer:barracks"), "Activated")
		h:advance(0.5)
		t.ok(words.Text ~= ask and words.Text:find("Soldiers"), words.Text)
		t.eq(step(w).key, "still", "and nothing has moved on")
		t.eq(w.Guide.aimed, nil)
		h:fire(w.Guide.find("answer:forager"), "Activated")
		h:advance(0.5)
		t.eq(w.Guide.aimed, "answer:chamber")
		h:fire(w.Guide.find("answer:chamber"), "Activated")
		h:advance(1.6)
		t.eq(step(w).key, "placeChamber")
		h:assertClean()
	end,

	["the camera looks at the first building closely, and lets go of whoever walks"] = function(t)
		local w = boot({
			motion = true,
			before = function(colony)
				colony.data.stats.play = 60
			end,
		})
		local h = w.h
		h:request(w.player, "Place", "crumb_pile", 28, 2, 0)
		h:advance(4, 1 / 30)
		t.eq(step(w).key, "still")
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		local humanoid = w.player.Character:FindFirstChildOfClass("Humanoid")
		humanoid.MoveDirection = roblox.Vector3.new(0, 0, 1)
		h:advance(0.7, 1 / 30)
		t.eq(w.camera.CameraType, Enum.CameraType.Custom)
		humanoid.MoveDirection = roblox.Vector3.zero
		h:advance(2, 1 / 30)
		t.eq(w.camera.CameraType, Enum.CameraType.Custom, "and does not take it again")
		h:assertClean()
	end,

	["the last button wants to be held, or pressed three times"] = function(t)
		for _, how in { "hold", "press" } do
			local w = boot({
				before = function(colony)
					colony.data.stats.play = 60
				end,
			})
			local h = w.h
			w.Facts.tutorial = function(me)
				return (me.settings.tutorial or 0) < 100
						and {
							key = "done",
							part = 8,
							icon = "queens",
							text = "x",
							action = "Hold",
							hold = true,
							lesson = 100,
						}
					or nil
			end
			h:advance(0.5)
			local action = w.Guide.find("action")
			local function press(seconds)
				h:fire(action, "MouseButton1Down")
				h:advance(seconds, 1 / 30)
				h:fire(action, "MouseButton1Up")
				h:fire(action, "Activated")
				h:advance(0.5)
			end
			press(0.2)
			t.eq(w.colony.data.settings.tutorial, nil, "a tap is not enough")
			if how == "hold" then
				press(1.3)
			else
				press(0.1)
				press(0.1)
			end
			t.eq(w.colony.data.settings.tutorial, 100, how)
			h:assertClean()
		end
	end,

	["leaving at any step and coming back goes on with the same step"] = function(t)
		local stores = {}
		local now = 1767225600
		local h, p, c, Facts
		local function open()
			h = Harness.new({ fresh = true, stores = stores, epoch = now })
			h:runScripts("server")
			h:advance(0.1)
			p = h:join("New", 5)
			h:advance(1)
			c = h:serverModule("Services/ColonyService").get(p)
			Facts = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Facts", h:env("client", p))
		end
		local function key()
			local s = Facts.tutorial(c.data, h:serverModule("World").root, c.slot)
			return s and s.key
		end
		local function again(expected)
			t.eq(key(), expected)
			h:shutdown()
			now += 3600
			open()
			t.eq(key(), expected, "after coming back")
		end
		local function ok(...)
			local fine, why = h:request(p, ...)
			t.ok(fine, `{(...)}: {why}`)
			h:advance(2)
		end
		open()
		again("place")
		ok("Place", "crumb_pile", 28, 2, 0)
		again("still")
		ok("SetSetting", "tutorial", 10)
		again("placeChamber")
		ok("Place", "egg_chamber", 28, 12, 0)
		again("collect")
		ok("CollectAll")
		again("sell")
		ok("Teleport", "sell")
		ok("Sell")
		again("gift")
		ok("ClaimWelcome")
		again("whichArmy")
		ok("SetSetting", "tutorial", 20)
		again("barracks")
		ok("Place", "soldier_den", 36, 12, 0)
		h:advance(25)
		t.eq(key(), "camp")
		ok("SendArmy", "1", "twig_" .. c.slot)
		t.eq(key(), "march")
		h:advance(90)
		again("learn_conquered")
		ok("SetSetting", "tutorial", 30)
		-- land is only held while one is here, so the workers it sent are gone: no talk of free ones
		t.eq(key(), "buyNext")
		t.ok(
			Facts.tutorial(c.data, h:serverModule("World").root, c.slot).text
				:find("1 worker has no job", 1, true)
		)
		h:assertClean()
	end,

	["a beginner with nothing left is given one, and nobody else"] = function(t)
		local w = boot()
		local h, data = w.h, w.colony.data
		local function ask(kind)
			h:advance(1.1)
			return (h:request(w.player, "TutorialGive", kind))
		end
		t.eq(ask("forager"), false, "has one")
		w.colony:set({ "inventory", "crumb_pile" }, nil)
		h:advance(0.3)
		t.eq(step(w).key, "buyForager")
		t.eq(ask("forager"), false, "can buy one")
		w.colony:set({ "sugar" }, 20)
		h:advance(0.5)
		t.eq(step(w).key, "give")
		t.eq(w.Guide.aimed, "action")
		h:fire(w.Guide.find("action"), "Activated")
		h:advance(0.5)
		t.eq(data.inventory.crumb_pile, 1)
		t.eq(step(w).key, "place")
		t.eq(ask("nonsense"), false)
		w.colony:set({ "inventory" }, {})
		t.ok(ask("chamber"))
		t.ok(ask("barracks"))
		t.eq(ask("barracks"), false, "two soldiers are enough")
		w.colony:set({ "inventory" }, {})
		w.colony:set({ "settings", "tutorial" }, 100)
		t.eq(ask("forager"), false)
		h:assertClean()
	end,
}
