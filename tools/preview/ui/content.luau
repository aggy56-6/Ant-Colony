-- Shots that go through every sentence, name and number the game has, one frame each or a whole list at once: for
-- `render.mjs --check`. Only drawn when asked for by name ("all_").
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Words = require("../../../tests/support/words")

local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local V3 = roblox.Vector3

local function sources()
	local files = {}
	local function walk(dir)
		for _, entry in fs.readDir(dir) do
			local path = dir .. "/" .. entry
			if fs.isDir(path) then
				walk(path)
			else
				table.insert(files, path)
			end
		end
	end
	walk("src")
	return files
end

local function client(w, path)
	return w.h:find(CLIENT .. path, w.env)
end
local function shared(w, path)
	return w.h:shared(path, w.env)
end

-- As far as a colony can get, under the longest names.
local function rich(me, world, h, shared_)
	local lots = Words.LOTS
	me.sugar, me.amber = lots, 9999999
	me.identity.name = Words.COLONY
	me.settings.pin4, me.inventory.golden_vault = "golden_vault", 88
	local d = me.derived
	d.workers, d.workerCap, d.jobs, d.employed = 1888, 1888, 2888, 1888
	d.soldiers, d.soldierCap, d.diggers, d.diggersBusy = 888, 888, 88, 88
	d.conquered, d.conquerCap, d.power, d.storageCap = 37, 38, lots, lots
	d.friendBoost, d.incomeMult = 0.5, 88.8
	for _, m in shared_("Config/Materials").list do
		me.materials[m.id], d.carry[m.id] = lots, lots * 1.0001
	end
	for _, out in d.output do
		out.rate, out.cap = lots, lots
	end
	me.boosts = { sugar = h.epoch + 88000, speed = h.epoch + 88000, dig = h.epoch + 88000 }
	for _, plot in world.plots do
		if plot.owner then
			plot.name, plot.ownerName = Words.COLONY, Words.PLAYER
		end
	end
	for _, row in world.leaders do
		row.name, row.sugar, row.kills, row.conquered, row.soldiers = Words.PLAYER, lots, lots, 37, 888
	end
	me.armies["1"].name = "Commander's Red Tide"
	me.armies["2"].name = "Commander's Red Tide"
	for _, slot in me.quests.slots do
		slot.progress = 0
	end
end
-- Shop and stash hold everything there is.
local function stocked(me, world, h, shared_)
	rich(me, world, h, shared_)
	me.shop.items, world.nightMarket.items, me.inventory = {}, {}, {}
	me.derived.queenSlots, me.derived.craftSlots = 3, 3
	for i, def in shared_("Config/Buildings").list do
		me.inventory[def.id] = 88
		me.index[def.id] = true
		if def.amber then
			table.insert(world.nightMarket.items, { id = def.id, amber = def.amber, stock = 88 })
		else
			table.insert(me.shop.items, { id = def.id, stock = if i % 3 == 0 then 0 else 88 })
		end
	end
	for _, def in shared_("Config/Research").list do
		me.research.done[def.id] = true
	end
	for _, queen in shared_("Config/Queens").list do
		me.queens.owned[queen.id], me.queens.met[queen.id] = 5, true
	end
end

local function opens(name, detail)
	return function(w)
		w.Bridge.open:Fire(name, detail)
	end
end
-- `list(w)` is worked out once; `each(w, item)` shows one of them.
local function film(name, list, each, tweak, first)
	local items
	return {
		name,
		first or function() end,
		tweak or rich,
		{
			function(w)
				items = list(w)
				return #items
			end,
			function(w, i)
				each(w, items[i], i)
			end,
			0.3,
		},
	}
end
local function configured(path, key)
	return function(w)
		return shared(w, "Config/" .. path)[key or "list"]
	end
end

-- Signs from the world, laid out flat: `draw(parent)` fills a box of the given size in pixels.
local function flat(w, boxes)
	local new = w.env.genv.Instance.new
	local gui = new("ScreenGui")
	gui.Name = "World"
	gui.DisplayOrder = 50
	local all = new("ScrollingFrame") -- more than a small screen holds
	all.BackgroundTransparency = 1
	all.Size = roblox.UDim2.fromScale(1, 1)
	all.CanvasSize = roblox.UDim2.fromOffset(3000, 3000)
	all.Parent = gui
	local x, y, tall = 10, 10, 0
	for _, b in boxes do
		if x + b[1] > w.h.viewport.X then
			x, y, tall = 10, y + tall + 10, 0
		end
		local box = new("Frame")
		box.BackgroundTransparency = if b[4] then 0 else 1
		box.BackgroundColor3 = b[4] or roblox.Color3.new()
		box.Size = roblox.UDim2.fromOffset(b[1], b[2])
		box.Position = roblox.UDim2.fromOffset(x, y)
		b[3](box)
		box.Parent = all
		x += b[1] + 10
		tall = math.max(tall, b[2])
	end
	w.player.PlayerGui.Hud.Enabled = false
	gui.Parent = w.player.PlayerGui
end
local function contents(gui)
	return function(box)
		for _, child in gui:GetChildren() do
			child.Parent = box
		end
	end
end

return {
	film("all_steps", function(w)
		return Words.steps(function(path)
			return shared(w, path)
		end, client(w, "UI/Facts"))
	end, function(w, step)
		local layer = w.player.PlayerGui.Overlay.Root
		for _, name in { "Hint", "Kinds", "Skip" } do
			local old = layer:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
		local nothing = function() end
		local card = client(w, "UI/Lesson").mount(
			layer,
			{ act = nothing, answer = nothing, skip = nothing },
			{ "Skip tutorial", "Really skip?" },
			4,
			false
		)
		card.show(step, "touch")
		card.place("low")
	end, function(me)
		me.settings.tutorial = 0
	end),
	film("all_tips", configured("Tips"), function(w, tip)
		local layer = w.player.PlayerGui.Overlay.Root
		for _, old in layer:GetChildren() do
			if old.Name == "Tip" then
				old:Destroy()
			end
		end
		local TipCard = client(w, "UI/TipCard")
		local touch = w.h:service("UserInputService").TouchEnabled
		local kind = if touch then "touch" elseif tip.text.gamepad then "gamepad" else "mouse"
		if tip.text[kind] then
			TipCard.show(layer, tip, kind, function() end)
		end
	end),
	film("all_toasts", function()
		return Words.toasts(sources(), fs.readFile)
	end, function(w, text)
		w.Bridge.toast:Fire("reward", text)
	end),
	film("all_goals", configured("Goals"), function(w, goal)
		local Goals = shared(w, "Config/Goals")
		w.State.me.claims = {}
		for _, def in Goals.list do
			if def.id == goal.id then
				break
			end
			w.State.me.claims[Goals.claimKey(def.id)] = true
		end
		w.State.me.claims.welcome = true
		w.State.me.derived.rival = if goal.id == "rival"
			then { name = "Gravelback", slot = "2", fresh = false, late = false }
			else nil
	end),
	film("all_events", configured("Events"), function(w, event)
		w.State.world.event = { id = event.id, endsAt = w.h.epoch + 80000, nextAt = w.h.epoch + 80000 }
	end),
	film("all_buildings", configured("Buildings"), function(w, def, i)
		w.Bridge.selected:Fire(nil)
		local uid = "x" .. i
		w.State.me.buildings[uid] = {
			id = def.id,
			x = 1,
			z = 1,
			rot = 0,
			built = true,
			stored = 1e15,
			lastTick = 0,
			mutation = if def.material then "dewkissed" else nil,
			goods = if def.tag == "storage" then { crumbs = 1e17, honeydew = 1e17, berry = 1e17 } else nil,
		}
		if def.material then
			w.State.me.derived.output[uid] = { rate = 1e15, cap = Words.LOTS, crew = i % 3, jobs = 88 }
		end
		w.Bridge.selected:Fire(uid)
	end),
	film("all_sites", configured("Buildings"), function(w, def, i)
		if i > 3 then
			return
		end
		w.Bridge.selected:Fire(nil)
		local uid = "y" .. i
		w.State.me.buildings[uid] =
			{ id = def.id, x = 1, z = 1, rot = 0, built = false, doneAt = 1e10, lastTick = 0, work = 1e9 }
		w.State.me.digFocus = if i == 2 then uid else nil
		w.Bridge.selected:Fire(uid)
	end),
	film("all_research", configured("Research"), function(w, def, i)
		w.State.me.research = {
			done = {},
			active = if i % 4 == 0 then { [def.id] = 1e10 } else {},
			queue = if i % 4 == 1 then { def.id } else {},
		}
		w.State.me.sugar = if i % 2 == 0 then 0 else 1e18
		if i % 4 == 3 then
			for _, id in def.requires do
				w.State.me.research.done[id] = true
			end
		end
		w.Bridge.open:Fire("research", def.id)
	end),
	film("all_territories", function(w)
		local list, kinds = {}, {}
		for _, def in shared(w, "Config/Territories").list do
			kinds[def.kind] = (kinds[def.kind] or 0) + 1
			if kinds[def.kind] <= 3 then
				table.insert(list, { id = def.id, owner = ({ nil, "1", "2" })[kinds[def.kind]] })
			end
		end
		return list
	end, function(w, t)
		w.State.world.territories[t.id].owner = t.owner
		w.Bridge.open:Fire("colony", t.id)
	end),
	{ "all_queens_court", opens("queens"), stocked },
	{
		"all_travel", -- on the way to the place with the longest name
		function(w)
			local longest = ""
			for _, def in shared(w, "Config/Territories").list do
				longest = if #def.name > #longest then def.name else longest
			end
			w.h:env("server").spawn(function()
				w.h:shared("Net").handle("Visit", function()
					coroutine.yield() -- never there
					return false, ""
				end)
			end)
			w.env.spawn(client(w, "UI/Travel").to, { setBusy = function() end }, "home_2", longest, "event")
		end,
		rich,
		moving = true, -- without motion there is no sheet
	},
	film("all_reveals", configured("Queens"), function(w, queen)
		local Reveal = client(w, "UI/Reveal")
		local layer = w.player.PlayerGui.Overlay.Root
		for _, old in layer:GetChildren() do
			if old:IsA("TextButton") then
				old:Destroy()
			end
		end
		w.env.spawn(Reveal.play, layer, {
			id = queen.id,
			duplicate = true,
			level = 5,
			amber = shared(w, "Logic/Court").refund(queen, 125),
			full = queen.rarity == "Common",
		})
		for _, shade in layer:GetChildren() do
			if shade:IsA("TextButton") then
				w.h:fire(shade, "Activated")
			end
		end
	end),
	film("all_queens", configured("Queens"), function(w, queen)
		w.Bridge.open:Fire(nil)
		w.Bridge.open:Fire("queens", "queens")
		w.h:advance(0.3)
		for _, d in w.player.PlayerGui.Windows:GetDescendants() do
			if d:IsA("TextButton") and d.Name == queen.id then
				w.h:fire(d, "Activated")
			end
		end
	end, stocked),
	film("all_index", configured("Buildings"), function(w, def)
		for _, d in w.player.PlayerGui.Windows:GetDescendants() do
			if d:IsA("TextButton") and d.Name == def.id then
				w.h:fire(d, "Activated")
			end
		end
	end, stocked, opens("index")),
	film("all_packs", function(w)
		local list = {}
		for _, product in shared(w, "Config/Shop").products do
			if product.group == "bundle" then
				table.insert(list, product.key)
			end
		end
		for day = 1, #shared(w, "Config/Daily").days do
			table.insert(list, day)
		end
		return list
	end, function(w, what)
		for _, old in w.player.PlayerGui.Overlay.Root:GetChildren() do
			if old:IsA("TextButton") then
				old:Destroy()
			end
		end
		if type(what) == "string" then
			w.effect("purchase", what)
		else
			local Daily = shared(w, "Config/Daily")
			local day = Daily.days[what]
			w.Bridge.daily:Fire(what, {
				sugar = if day.building then nil else Words.LOTS,
				amber = day.amber,
				buildings = if day.building then { [day.building] = 1 } else nil,
			})
		end
	end),
	film("all_bars", function(w)
		return { shared(w, "Config/Buildings").byId.golden_vault, {}, { spell = true } }
	end, function(w, def, i)
		local ContextBar = client(w, "World/ContextBar")
		if def.spell then
			w.Bridge.cancel:Fire()
			ContextBar.show("mode", "Unseen Strike: 188 enemies in the circle", {
				{ text = "Cast here", key = "E", pad = "A", tone = "leaf", run = function() end },
				{ text = "Cancel", key = "Q", pad = "B", tone = "berry", run = function() end },
			})
		elseif i % 2 == 1 then
			w.placement().Init()
			w.Bridge.place:Fire(def.id)
		else
			ContextBar.show("overhead", "Tap a territory to give orders", {
				{ text = "Leave", key = "V", pad = "B", tone = "berry", run = function() end },
			})
		end
	end),
	film("all_questions", function()
		return {
			{
				"Remove building?",
				"Golden Honeypot Vault is permanent! You lose it for good and get only 999.9Qa Sugar.",
				"Remove",
				tone = "berry",
				picture = true,
			},
			{
				"Remove buildings?",
				"999 x Golden Honeypot Vault, and one is permanent! You lose them for good and get only 999.9Qa Sugar.",
				"Remove",
				tone = "berry",
				picture = true,
				check = "Don't ask again for 30 minutes",
			},
			{
				"Stash it?",
				"It isn't finished yet. Digging starts over the next time you place it.",
				"Stash",
			},
			{ "Sell Primordia?", "She gives up her crown and leaves for 9999 Amber.", "Sell" },
			{ "Sell Primordia?", "One copy goes for 9999 Amber. She drops to level 4.", "Sell" },
			{
				"End your protection?",
				"This attacks another player, so your protection ends for good. Then everyone can attack you too.",
				"Attack!",
			},
			{
				"You're protected",
				"Players can't attack you, your base or the camp and garrison in front of it. It only counts down while you play.",
				"Give it up",
			},
			{
				"Are you sure?",
				"Other players can attack you at once, and you can't get it back.",
				"Give it up",
			},
			{
				"Not enough workers!",
				"Golden Honeypot Vault needs workers, and you have 9999 too few. It would take them from your other foragers. Build a chamber first!",
				"Get a chamber",
				no = "Place anyway",
			},
			{
				"No room left!",
				"Your land has no free spot for Golden Honeypot Vault. Buy more land, or stash something you don't need.",
				"More Land",
			},
			{
				"Too strong for you!",
				"Your power is 99.9Qa, Hollow Acorn Camp has 999.9Qa. Your ants will not win there yet.",
				"Attack anyway",
				no = "Stay home",
				tone = "berry",
			},
			{
				"The Old Mantis",
				"It sits at The Picnic, in the middle of the yard. Get soldiers, then send them there. Everybody who helps wins Amber!",
				"Get soldiers",
			},
			{ "Dig further?", "Claim this patch of ground for 999.9Qa Sugar?", "Claim it" },
		}
	end, function(w, q)
		w.Bridge.ask:Fire({
			title = q[1],
			icon = "stash",
			text = q[2],
			yes = q[3],
			no = q.no,
			tone = q.tone,
			check = q.check,
			picture = if q.picture then function() end else nil,
			onYes = function() end,
		})
	end),
	{ "all_hud", function() end, rich },
	{
		"all_hud_owner",
		function() end,
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.derived.admin = true
		end,
	},
	{
		"all_hud_full",
		function(w)
			w.Bridge.toast:Fire("bad", "No room for any more goods. Sell them at the market!")
		end,
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.derived.carry = table.clone(me.materials)
		end,
	},
	{
		"all_ranking",
		function(w)
			for _, d in w.player.PlayerGui.Hud:GetDescendants() do
				if d.Name == "RankingButton" and w.h:service("UserInputService").TouchEnabled then
					w.h:fire(d, "Activated")
				end
			end
		end,
		rich,
	},
	{
		"all_boss",
		function() end,
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			world.event.id, world.event.endsAt = "termites", world.event.nextAt
			world.boss = { unit = "boss_mantis", name = "The Old Mantis", hp = 61, maxHp = 100 }
			me.derived.bossShare = { share = 0.888, amber = 60 }
		end,
	},
	{ "all_shop_foragers", opens("shop", "foragers"), stocked },
	{ "all_shop_chambers", opens("shop", "chambers"), stocked },
	{ "all_shop_barracks", opens("shop", "barracks"), stocked },
	{ "all_shop_special", opens("shop", "special"), stocked },
	{ "all_shop_decor", opens("shop", "decor"), stocked },
	{
		"all_shop_locked",
		opens("shop", "barracks"),
		function(me, world, h, shared_)
			stocked(me, world, h, shared_)
			me.sugar, me.research.done = 0, {}
		end,
	},
	{ "all_night", opens("nightMarket"), stocked },
	{ "all_stash", opens("inventory"), stocked },
	{ "all_sell", opens("sell"), rich },
	{ "all_sell_buildings", opens("sell", "buildings"), stocked },
	{ "all_sell_auto", opens("sell", "auto"), rich },
	{ "all_armies", opens("colony", "armies"), rich },
	{ "all_land", opens("colony", "land"), rich },
	film("all_spells", configured("Queens"), function(w, queen, i)
		w.State.me.queens.equipped = { queen.id }
		w.State.me.spells.readyAt = if i % 2 == 0 then w.h.epoch + w.h.time + 239 else 0
		w.Bridge.open:Fire(nil)
		w.h:advance(0.3)
		w.Bridge.open:Fire("colony", "spells")
	end),
	{ "all_digs", opens("colony", "digs"), rich },
	{ "all_craft", opens("craft"), stocked },
	{ "all_allies", opens("allies"), rich },
	{ "all_allies_send", opens("allies", "send"), rich },
	{ "all_settings", opens("settings"), rich },
	{
		"all_admin_player",
		opens("admin", "player"),
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.derived.admin = true
		end,
	},
	{
		"all_admin_server",
		opens("admin", "server"),
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.derived.admin = true
		end,
	},
	{ "all_premium_deals", opens("premium", "deals"), rich },
	{
		"all_quests",
		opens("quests"),
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.quests.slots = {}
			for i, def in shared_("Config/Quests").list do
				me.quests.slots[i] = { id = def.id, progress = i % 3 * def.target / 2, claimed = i % 6 == 2 }
			end
		end,
	},
	{
		"all_hourly",
		opens("quests", "hourly"),
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			me.hourly.slots = {}
			for i, def in shared_("Config/Hourly").list do
				local arg = if def.text:find("%%s.*%%s") then "dream" else nil
				me.hourly.slots[i] =
					{ id = def.id, arg = arg, target = 1e17, progress = i % 3 * 4e16, claimed = i % 4 == 1 }
			end
		end,
	},
	{
		"all_challenges",
		opens("quests", "challenges"),
		function(me, world, h, shared_)
			rich(me, world, h, shared_)
			for i, c in shared_("Config/Challenges").list do
				me.challenges.claimed[c.id] = i % #c.steps
			end
		end,
	},
	{
		"all_offline",
		function(w)
			w.welcome({
				seconds = 310000,
				goods = { dream = 1e17, honeydew = 1e17, crumbs = 1e17 },
				sugar = 1e17,
				built = { golden_vault = 88, bullet_den = 88 },
				starting = 88,
				research = { "auto_conquer", "tinkering" },
				amber = 88888,
				quests = 88,
				limit = 28800,
			})
		end,
		rich,
	},
	{
		"all_notes", -- a boss, somebody asking to be an ally, an invitation
		function(w)
			w.effect(
				"bossDefeated",
				{ unit = "boss_mantis", share = 0.888, amber = 88888, first = 35, sugar = 1e17 }
			)
			w.effect("allyRequest", { from = "2" })
		end,
		rich,
	},
	{
		"all_signs", -- the world's signs, near and as far away as they show
		function(w)
			local rgb = roblox.Color3.fromRGB
			local boxes = {}
			local Signs = client(w, "World/HomeSigns")
			for _, size in { 210, 110 } do
				table.insert(boxes, {
					size,
					size,
					function(box)
						Signs.draw(box, {
							id = 1,
							name = Words.PLAYER,
							username = Words.PLAYER:lower(),
							color = rgb(226, 72, 60),
							mine = size > 200,
						})
					end,
				})
			end
			local Labels = client(w, "World/Labels")
			for _, id in { "golden_vault", "granary" } do
				local def = shared(w, "Config/Buildings").byId[id]
				for _, wide in { 300, 100 } do
					local label = Labels.forager(V3.zero, def, function() end)
					label.set("999.9Qa/999.9Qa", 0.8, "near")
					label.key("E")
					if def.material then
						label.crew(0, 88)
					end
					table.insert(boxes, { wide, wide * label.gui.Size.Y.Scale / 8, contents(label.gui) })
				end
			end
			local dig = Labels.dig(V3.zero)
			dig.set("Waiting for a digger", 0.5, "ok")
			table.insert(boxes, { 220, 220 * 1.9 / 9, contents(dig.gui) })
			local draw = client(w, "World/Keepers/NightSign").draw
			table.insert(boxes, {
				240,
				80,
				function(box)
					draw(box)(true, 80000)
				end,
			})
			local Territory = client(w, "World/TerritoryLabel")
			for _, t in
				{
					{ Words.COLONY, `Held by {Words.PLAYER}`, `{Words.PLAYER} is taking it` },
					{ "The Fallen Picnic", "Nightmare, 88 guarding", "Your flag is going up" },
				}
			do
				local label = Territory.new(V3.zero, function() end, nil)
				label.set({
					title = t[1],
					holder = t[2],
					gives = "+15 workers  +20% sales  +5% research",
					bar = t[3],
					fill = 0.5,
				})
				label.fade(1, true)
				local gui = w.player.PlayerGui:FindFirstChild("TerritorySign")
				gui.Name = "Taken"
				table.insert(boxes, { gui.Size.X.Offset, gui.Size.Y.Offset, contents(gui) })
			end
			flat(w, boxes)
		end,
		rich,
	},
	{
		"all_boards", -- what stands on the boards at the Market Log, at the size it is drawn there
		function(w)
			local Boards = client(w, "World/Boards")
			local new = w.env.genv.Instance.new
			local boxes = {}
			for name, size in { prices = { 960, 720 }, leaders = { 900, 780 } } do
				local part = new("Part")
				part.Parent = w.h:service("Workspace")
				Boards[name](part)
				table.insert(boxes, {
					size[1],
					size[2],
					contents(part:FindFirstChild("Face")),
					roblox.Color3.fromRGB(70, 52, 44), -- as in Models/World/Market
				})
			end
			flat(w, boxes)
		end,
		rich,
	},
}
