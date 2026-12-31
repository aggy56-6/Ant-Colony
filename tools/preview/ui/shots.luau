-- lune run tools/preview/ui/shots <out.json> [name patterns, comma separated] [WxH[t], comma separated, or "all"] [bare]
-- t = a touch screen; bare = without 3D pictures, for `render.mjs <out.json> --check`
-- Boots the real UI controllers on made-up state and exports one tree per screen.
-- Then: node tools/preview/ui/render.mjs <out.json> <out dir>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Harness = require("../../../tests/harness")
local arrange = require("../../../tests/support/layout")
local fake = require("./state")
local visit = require("./tree")(Harness)

local out, filter, only = process.args[1], process.args[2] or "", process.args[3]
local bare = process.args[4] == "bare"
local ALL =
	"1920x1080,1366x768,1100x620,960x540,1024x768t,844x390t,812x375t,667x375t,390x844t,375x667t,360x800t" -- the ones without t include small Studio windows
local SIZES = {}
for w, h, touch in (if only == "all" then ALL else only or "1920x1080,812x375t"):gmatch("(%d+)x(%d+)(t?)") do
	table.insert(SIZES, { tonumber(w), tonumber(h), touch == "t" })
end

local function screen(name, detail)
	return function(w)
		w.Bridge.open:Fire(name, detail)
	end
end
-- The same with every Robux product created
local function live(name, detail)
	return screen(name, detail)
end
local function boosted(me, _, h)
	me.boosts = { sugar = h.epoch + 700, dig = h.epoch + 3000 }
end
-- New here, like the neighbour on plot 3
local function sheltered(me, world, h)
	me.derived.protectedUntil = h.epoch + h.time + 1890
	for _, slot in { "1", "3" } do
		local safe = me.derived.protectedUntil + (tonumber(slot) - 1) * 400
		world.plots[slot].protectedUntil = safe
		for _, kind in { "home_", "twig_", "pebble_" } do
			world.territories[kind .. slot].protectedUntil = safe
		end
	end
end
local function raining(_, world, h)
	world.event = { id = "shower", endsAt = h.epoch + h.time + 40, nextAt = 0 }
	world.rain = {
		goal = 1080,
		total = 842,
		top = {
			{ id = "4", name = "Commander_Longshanks", tokens = 1410 },
			{ id = "1", name = "Maple", tokens = 1284 },
			{ id = "3", name = "pixelbee", tokens = 975 },
		},
	}
end
-- A supercolony with every role, run by the player
local function belong(me, _, h, shared)
	local Logic = shared("Logic/Supercolony")
	local now = h.epoch + h.time
	local doc = Logic.found(
		"9-1",
		"OAK",
		"Order of the Oak",
		5,
		"acorn",
		"1",
		{ name = "Maple", strength = 940, seq = 0 },
		now
	)
	for i, name in { "Rowan_22", "pixelbee", "KoalaKing", "Commander_Longshanks", "Fern" } do
		Logic.join(doc, tostring(i + 1), { name = name, strength = 100 * i, seq = 0 }, now + i, now + i)
		doc.members[tostring(i + 1)].trophies = 420 - i * 60
		doc.members[tostring(i + 1)].donated = 10 ^ (i + 2) * 3
	end
	doc.members["2"].role = "council"
	doc.requests["8"] = { name = "Bramble", strength = 1320, seq = 0, at = now }
	doc.trophies, doc.funds = 1284, 18400000
	doc.research = { stores = 2, digging = 1 }
	for i, quest in shared("Config/Supercolony").quests(Logic.week(now)) do
		doc.week.progress[quest.id] = if i <= 4 then quest.target else quest.target * 0.36
	end
	doc.members["1"].helped = doc.week.id
	me.supercolony.id = doc.id
	me.supercolony.outbox =
		{ { seq = 1, sealed = false, sugar = 25000, trophies = 0, week = doc.week.id, quests = {} } }
	me.derived.supercolony = doc
end
-- And so many of the yard's other colonies in another one
local function facing(count)
	return function(me, world, h, shared)
		belong(me, world, h, shared)
		world.allies = {}
		world.plots["4"].owner, world.plots["4"].ownerName = "4", "Commander_Longshanks"
		world.plots["4"].name, world.plots["4"].color, world.plots["4"].emblem = "Fourth", 3, "leaf"
		world.leaders["4"] = table.clone(world.leaders["3"])
		me.supercolony.day = (h.epoch + h.time) // 86400
		local crests = {
			{ "3", "BEE", "Not Actually Bees", 7, "crown" },
			{ "2", "MOSS", "Mossy Union", 3, "leaf" },
			{ "4", "ZAP", "Thunder Mandibles", 4, "sun" },
			{ "5", "WEE", "Tiny But Many", 2, "drop" },
		}
		for i = 1, count do
			local c = crests[i]
			world.plots[c[1]].tag = c[2]
			world.plots[c[1]].crest = { name = c[3], color = c[4], emblem = c[5] }
		end
		me.supercolony.victims = { ["3"] = 7, ["2"] = 15 }
		me.supercolony.won, me.supercolony.extra = 9, 4
		if count == 1 then
			world.boss = { unit = "boss_mantis", name = "The Old Mantis", hp = 7000, maxHp = 10000 }
		elseif count == 4 then
			world.leaders["4"].soldiers = 0
			world.allies = { ["1"] = { ["5"] = true }, ["5"] = { ["1"] = true } }
		end
	end
end
local function rivals(w, tab)
	local rows = {}
	for i, r in
		{
			{ "ZAP", "Thunder Mandibles", 4, "sun", 128400, 50, 50 },
			{ "MOSS", "Mossy Union", 3, "leaf", 45210, 27, 30 },
			{ "BEE", "Not Actually Bees", 7, "crown", 9120, 12, 20 },
			{ "OAK", "Order of the Oak", 5, "acorn", 1284, 6, 20 },
			{ "WEE", "Tiny But Many", 2, "drop", 88, 3, 15 },
		}
	do
		rows[i] = {
			id = if r[1] == "OAK" then "9-1" else "g" .. i,
			tag = r[1],
			name = r[2],
			color = r[3],
			emblem = r[4],
			trophies = r[5],
			members = r[6],
			size = r[7],
			open = i % 2 == 1,
			minStrength = if i == 2 then 5000 else 0,
		}
	end
	w.h:env("server").spawn(function()
		w.h:shared("Net").handle("BrowseSupercolonies", function()
			return true, { yard = { rows[4] }, top = rows }
		end)
	end)
	w.Bridge.open:Fire("supercolony", tab or "find")
end
local function trophies(w)
	rivals(w, "trophies")
end

-- Everything up to a price learnt, this much Sugar, and perhaps something on the way
local function learnt(upTo, sugar, active)
	return function(me, _, h, shared)
		me.research = { done = {}, active = {}, queue = {} }
		me.sugar = sugar
		me.derived.researchSlots = 2
		for _, def in shared("Config/Research").list do
			if def.id == active then
				me.research.active[active] = h.epoch + h.time + def.time * 0.4
			elseif def.cost <= upTo then
				me.research.done[def.id] = true
			end
		end
	end
end
-- A nest from as far away as the zoom goes
local function overview(tab)
	return function(w)
		w.Bridge.open:Fire("research", tab)
		w.h:advance(2, 1 / 30)
		w.h:fire(w.player.PlayerGui.Windows:FindFirstChild("Dismiss", true), "Activated")
		for _ = 1, 6 do
			w.h:fire(w.player.PlayerGui.Windows:FindFirstChild("ZoomOut", true), "Activated")
			w.h:advance(0.4, 1 / 30)
		end
	end
end

-- The middle of the first visible button with this name or text, for pointer events
local function find(player, layer, text)
	for _, d in player.PlayerGui:FindFirstChild(layer, true):GetDescendants() do
		if
			(d:IsA("TextButton") and d.Name == text)
			or (d:IsA("TextLabel") and (d.Text == text or d.Text:find(text .. " [", 1, true) == 1))
		then
			return if d:IsA("TextButton") then d else d:FindFirstAncestorWhichIsA("TextButton") or d.Parent
		end
	end
	error("nothing called " .. text)
end

-- A colony at a part of the tutorial, and the controller that guides it
local function fresh(part)
	return function(me, world)
		me.sugar, me.amber, me.settings, me.claims = 500, 0, {}, {}
		me.buildings = { ["1"] = me.buildings["1"], ["2"] = me.buildings["2"] }
		me.inventory = { crumb_pile = 2, sentry_mound = 1 }
		me.research, me.materials, me.armies =
			{ done = {}, active = {}, queue = {} }, {}, { ["1"] = { name = "Army 1" } }
		me.stats = { play = 60 }
		me.boosts, me.derived.output = {}, {}
		world.nightMarket.open, world.event.id = false, nil
		for _, t in world.territories do
			t.owner = nil
		end
		if part >= 3 then
			me.inventory.crumb_pile = 1
			me.buildings["3"] =
				{ id = "crumb_pile", x = 28, z = 4, rot = 0, built = true, stored = 0, lastTick = 0 }
			me.derived.output["3"] = { rate = 0.6, cap = 120, crew = 2, jobs = 2 }
			me.derived.jobs, me.derived.employed, me.derived.workers = 2, 2, 4
			me.materials = { crumbs = 40 }
		end
		if part >= 4 then
			me.materials, me.stats.earn = {}, 120
		end
		if part >= 7 then
			me.claims.welcome, me.inventory, me.derived.soldiers = true, { sentry_mound = 1 }, 2
			me.buildings["4"] = me.buildings["3"]
			me.buildings["5"] =
				{ id = "soldier_den", x = 20, z = 4, rot = 0, built = true, stored = 0, lastTick = 0 }
		end
	end
end
-- So far on the way to the prestige after `level`
local function rising(share, level)
	return function(me, _, _, shared)
		me.prestige.level = level
		me.stats.earn = shared("Logic/Prestige").need(level) * share
	end
end
-- The real layout happens in the browser, after this; what an arrow points at needs its place already now.
local function locate(w, target)
	arrange(w.h, w.player)
	local at, size = target.AbsolutePosition, target.AbsoluteSize
	for _, d in w.player.PlayerGui:GetDescendants() do
		d._props.AbsolutePosition, d._props.AbsoluteSize = nil, nil
	end
	target._props.AbsolutePosition, target._props.AbsoluteSize = at, size
end
-- The tutorial when the goods are to be sold: at home, or already before the merchant
local function toStall(there)
	return function(w)
		if there then
			local body = w.env.genv.Instance.new("Model")
			body.Parent = w.h:service("Workspace")
			w.player.Character = body
			local Kiosks = w.h:shared("Config/Kiosks", w.env)
			w.player.Character:PivotTo(Kiosks.stand(Kiosks.byId.sell, 1))
		end
		local controller = w.tutorial()
		w.env.spawn(controller.Start)
		w.h:advance(4, 1 / 30)
		local target = w.guide().find("sell")
		if target and not there then
			locate(w, target)
		end
	end
end
local function small(w)
	return w.h:find("StarterPlayer/StarterPlayerScripts/Client/UI/View", w.env).compact
end
local function touch(w)
	return w.h:service("UserInputService").TouchEnabled
end

-- A tip comes up after what the player did (`deeds`). `mark` = the button it points at, if this device has it
local function tip(deeds, mark)
	return function(w)
		local Tips = w.h:shared("Config/Tips", w.env)
		Tips.FIRST, Tips.SHOW = 1, 60
		local input = w.h:service("UserInputService")._props
		input.MouseEnabled = not input.TouchEnabled
		local controller = w.tips()
		w.env.spawn(controller.Init)
		w.env.spawn(controller.Start)
		for name, times in deeds do
			for _ = 1, times do
				w.Bridge.did:Fire(name)
			end
		end
		w.h:advance(3, 1 / 30)
		w.h:advance(1.5, 1 / 30)
		local target = mark and w.guide().find(mark)
		if target then
			locate(w, target)
		end
	end
end
-- The card that suggests a pass
local function offer(key)
	return function(w)
		local Cards = w.h:shared("Config/PassCards", w.env)
		Cards.PLAYED, Cards.FIRST, Cards.EARLY, Cards.CALM, Cards.SHOW = 0, 0, 0, 0, 60
		for _, card in Cards.list do
			card.ready = function()
				return card.pass == key
			end
		end
		local controller = w.offers()
		w.env.spawn(controller.Init)
		w.env.spawn(controller.Start)
		w.h:advance(3, 1 / 30)
	end
end
-- Nobody fights, and of all tips only this one is new
local function only(id)
	return function(me, world, _, shared)
		world.territories.pebble_1.capturer = nil
		me.settings.tipsShown = ""
		for _, t in shared("Config/Tips").list do
			me.settings.tipsShown ..= if t.id == id then "" else t.code
		end
	end
end

local function due(shared, id)
	for _, t in shared("Config/Tips").list do
		if t.id == id then
			t.ready = function()
				return true
			end
		end
	end
end

-- A beginner's army at its first fort, and the cards about it
local function storming(me, world)
	me.stats.capture, me.stats["capture:TwigCamp"] = 1, 1
	me.armies["1"].target = "pebble_1"
	me.derived.power = 12
	world.raids, world.event = {}, { nextAt = 0 }
	local fort = world.territories.pebble_1
	fort.owner, fort.capturer, fort.progress, fort.contested = nil, "1", 0.4, true
end
local function warLesson(effect, retreat)
	return function(w)
		local war = w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/WarController", w.env)
		w.env.spawn(war.Init)
		w.env.spawn(war.Start)
		w.h:advance(0.5, 1 / 30)
		w.effect(effect, { territory = "pebble_1", x = 0, z = -300, left = 1, count = 3, unit = "soldier" })
		w.h:advance(2, 1 / 30)
		if retreat then
			w.h:fire(w.guide().find("action"), "Activated")
		end
	end
end

-- The goal under the top buttons: which one, folded or not, and how far along `n` 0..1 the player is
local function goal(id, small, n)
	return function(me, _, _, shared)
		me.settings.goalSmall = small
		local Goals = shared("Config/Goals")
		for _, def in Goals.list do
			if def.id == id then
				local have = math.floor(def.need * n)
				def.have = function()
					return have
				end
				break
			end
			me.claims[Goals.claimKey(def.id)] = true
		end
	end
end

-- The loading screen `at` seconds after it began, on the player's "first" visit, by "day" or by "night".
local function loading(name, visit, at)
	return {
		name,
		function(w)
			w.h:shared("Net", w.env)
			w.player:SetAttribute("Visit", visit)
			w.player:SetAttribute("ClientReady", true)
			w.env.spawn(w.env.load(w.h:service("ReplicatedFirst"):FindFirstChild("Loading", true)))
			w.h:advance(at, 1 / 30)
		end,
		exact = true,
	}
end

-- name, action, state tweak, film: { frames, what happens at each frame, seconds between them }
local SHOTS = {
	loading("loading", "first", 1.4),
	loading("loading_early", "first", 0.3),
	loading("loading_late", "first", 2.95),
	loading("moonlight", "night", 1.4),
	loading("moonlight_early", "night", 0.3),
	loading("moonlight_late", "night", 2.95),
	{ "hud", function() end },
	{
		"hud_whole", -- everything there is, and a member among the colonies
		function() end,
		function(me, world)
			me.stats.play, me.stats.earn = 5000, 1.2e9
			world.plots["2"].member, world.plots["1"].member = true, true
		end,
	},
	{
		"hud_crowd", -- a grown player with everything on at once: owner, deliveries, offer, gift, and the games' news
		function(w)
			local notice =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/NoticeController", w.env)
			w.env.spawn(notice.Start)
		end,
		function(me, world, h)
			boosted(me, world, h)
			me.stats.play, me.stats.earn, me.settings.tutorial = 5000, 1.2e9, 100
			me.derived.admin, me.minigames.ready = true, {}
			me.derived.giftGroup, me.groupGift.readyAt, me.groupGift.count = 77, h.epoch + 900, 3
			me.spells.readyAt = 0
		end,
		bar = 210,
	},
	{
		"hud_more", -- behind "Help & More"
		function(w)
			w.h:fire(w.player.PlayerGui.Hud:FindFirstChild("MoreButton", true), "Activated")
		end,
		function(me, _, h)
			me.stats.play, me.stats.earn, me.settings.tutorial = 5000, 1.2e9, 100
			me.derived.admin = true
			me.crafting =
				{ { id = "crumb_pile", doneAt = h.epoch - 10 }, { id = "crumb_pile", doneAt = h.epoch - 5 } }
		end,
		bar = 210,
	},
	{
		"hud_attack", -- an army at home, and a place it can beat
		function() end,
		function(me)
			me.stats.play, me.settings.tutorial = 1000, 100
			for _, army in me.armies do
				army.target = nil
			end
		end,
		bar = 210,
	},
	{
		"hud_new", -- somebody who has just finished the tutorial
		function() end,
		function(me, world, h)
			sheltered(me, world, h)
			me.stats.play, me.stats.earn, me.settings.tutorial = 60, 900, 100
			me.buildings, me.research.done, me.queens.owned, me.queens.equipped = {}, {}, {}, {}
			me.sugar, me.amber = 640, 25
		end,
		bar = 210,
	},
	{
		"hud_chat", -- a grey box where Roblox's chat window opens, and its round buttons in the bar
		function(w)
			local new, size = w.env.genv.Instance.new, w.h:service("Workspace").CurrentCamera.ViewportSize
			w.h:service("StarterGui"):SetCore("ChatActive", true)
			local config = new("ChatWindowConfiguration")
			config.WidthScale = 1
			config._props.AbsoluteSize = roblox.Vector2.new(0, 0) -- Roblox has not told it yet
			config.Parent = w.h:service("TextChatService")
			w.h:advance(1, 1 / 30)
			local gui = new("ScreenGui")
			gui.DisplayOrder = 90
			local wide = math.min(size.X * 0.4, 475) * config.WidthScale
			for _, b in
				{
					{ 8, 62, wide, math.min(size.Y * 0.25, 275) + 102 },
					{ 12, 7, 44, 44 },
					{ 64, 7, 96, 44 },
				}
			do
				local box = new("Frame")
				box.BackgroundColor3 = roblox.Color3.fromRGB(25, 27, 29)
				box.BackgroundTransparency = 0.3
				box.Position = roblox.UDim2.fromOffset(b[1], b[2])
				box.Size = roblox.UDim2.fromOffset(b[3], b[4])
				box.Parent = gui
			end
			gui.Parent = w.player.PlayerGui
		end,
		function(me)
			me.settings.tutorial, me.stats.play = 100, 1e6
		end,
		bar = 164,
	},
	{
		"rain_card", -- the counter of the Amber Rain, just as a new wave begins
		function(w)
			local card = w.h:find("StarterPlayer/StarterPlayerScripts/Client/UI/RainCard", w.env)
			card.show(w.State.world.event.endsAt)
			w.h:advance(0.5)
			card.count(640, 17)
			w.h:shared("Config/Rain", w.env)
			w.h:advance(2, 1 / 30)
			w.env.spawn(function()
				w.env.genv.task.wait(1.5)
				card.shout("FINALE! Grab it all!")
			end)
		end,
		raining,
	},
	{
		"rain_result",
		function(w)
			w.effect("rainOver", {
				tokens = 640,
				amber = 16,
				bonus = 5,
				total = 4210,
				goal = 1080,
				top = w.State.world.rain.top,
			})
			w.h:advance(4, 1 / 30)
		end,
		raining,
	},
	{ "hud_protected", function() end, sheltered },
	{
		"hud_protected_card",
		function(w)
			w.h:fire(find(w.player, "Hud", "Protection"), "Activated")
		end,
		sheltered,
	},
	{ "colony_protected", screen("colony", "home_3"), sheltered },
	{
		"colony_protected_attack", -- asks before it ends the player's own protection
		function(w)
			w.Bridge.open:Fire("colony", "twig_2")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "Send Army 1"), "Activated")
		end,
		function(me, world, h)
			sheltered(me, world, h)
			world.allies = {}
			me.armies["1"].name, me.armies["1"].target = "Army 1", nil
		end,
	},
	{
		"hud_stores_near",
		function() end,
		function(me)
			me.materials.crumbs, me.materials.berry = 1800, 5400
		end,
	},
	{
		"hud_stores_full",
		function(w)
			w.Bridge.toast:Fire("bad", "No room for any more goods. Sell them at the market!")
		end,
		function(me)
			me.materials = table.clone(me.derived.carry)
			me.buildings["12"].goods.crumbs = 4804
		end,
	},
	{
		"land_tags", -- the sign and the price tags, laid out flat
		function(w)
			local client = "StarterPlayer/StarterPlayerScripts/Client/World/"
			local new = w.env.genv.Instance.new
			local shared = "ReplicatedStorage/Shared/"
			local plot = w.h:find(shared .. "Config/Territories", w.env).plotCFrame(1)
			local world = w.h:service("Workspace")
			local land = { ["2,0"] = true }
			w.h:find(client .. "LandPlates", w.env)(plot, world).refresh(land, 1500, 5000)
			local Grid = w.h:find(shared .. "Logic/Grid", w.env)
			local at = roblox.Vector3.new(60 - Grid.HALF, 0, 12 - Grid.HALF)
			w.h
				:find(client .. "LandSign", w.env)(world, function() end)
				.update(plot, plot * at, land, 1500, 5000)
			local gui = new("ScreenGui")
			local x = 0
			for _, name in { "LandTag", "LandSign" } do
				local tag = w.player.PlayerGui:FindFirstChild(name)
				local box = new("Frame")
				box.BackgroundTransparency = 1
				box.Position = roblox.UDim2.fromOffset(500 + x, 300)
				box.Size = roblox.UDim2.fromOffset(tag.Size.X.Scale * 24, tag.Size.Y.Scale * 24)
				box.Parent = gui
				for _, child in tag:GetChildren() do
					child.Parent = box
				end
				x += 450
			end
			gui.Parent = w.player.PlayerGui
		end,
	},
	{
		"placing",
		function(w)
			w.placement().Init()
			w.renderer().Start()
			w.Bridge.place:Fire("toadstool")
			w.h:advance(0.5)
		end,
	},
	{
		"foragers", -- the panels over foragers in their states, drawn flat
		function(w)
			local Labels = w.h:find("StarterPlayer/StarterPlayerScripts/Client/World/Labels", w.env)
			local byId = w.h:shared("Config/Buildings", w.env).byId
			local new = w.env.genv.Instance.new
			local gui = new("ScreenGui")
			gui.DisplayOrder = 50
			for i, s in
				{
					{ "crumb_pile", "36/720", 0.1, "ok", "E", { 2, 2 } },
					{ "leaf_station", "Full: sell Leaf Cuts", 1, "full", nil, { 1, 3 } },
					{ "honey_pot", "3.6K/4.2K", 0.86, "near", nil, { 4, 4 } },
					{ "elder_root", "Not working", 0, "ok", nil, { 0, 7 } },
					{ "granary", "3.2K", 0.4, "ok", "E" },
				}
			do
				local def = byId[s[1]] or byId.seed_mill
				local label = Labels.forager(roblox.Vector3.zero, def, function() end)
				label.set(s[2], s[3], s[4])
				label.key(s[5])
				if s[6] then
					label.crew(s[6][1], s[6][2])
				end
				local tall = label.gui.Size.Y.Scale / 8
				for j, scale in { 1, 0.42 } do
					local box = new("Frame")
					box.BackgroundTransparency = 1
					box.Size = roblox.UDim2.fromOffset(300 * scale, 300 * tall * scale)
					box.Position = roblox.UDim2.fromOffset(60 + (i - 1) * 330, if j == 1 then 420 else 590)
					box.Parent = gui
					for _, child in label.gui:GetChildren() do
						local copy = if j == 1 then child else child:Clone()
						copy.Parent = box
					end
				end
			end
			gui.Parent = w.player.PlayerGui
		end,
	},
	{
		"move_tags", -- move mode's plates and the countdown over a site, drawn flat
		function(w)
			local Labels = w.h:find("StarterPlayer/StarterPlayerScripts/Client/World/Labels", w.env)
			local byId = w.h:shared("Config/Buildings", w.env).byId
			local new = w.env.genv.Instance.new
			local gui = new("ScreenGui")
			gui.DisplayOrder = 50
			local function put(label, x, y, wide, tall)
				local box = new("Frame")
				box.BackgroundTransparency = 1
				box.Position, box.Size = roblox.UDim2.fromOffset(x, y), roblox.UDim2.fromOffset(wide, tall)
				box.Parent = gui
				for _, child in label.gui:GetChildren() do
					child.Parent = box
				end
			end
			local left = w.h:service("Workspace").CurrentCamera.ViewportSize.X * 0.16
			for i, id in { "crumb_pile", "honeypot_vault", "eclipse_hall" } do
				for j, form in { "dot", "plate", "full" } do
					local wide, tall = Labels.tagSize(form)
					local at = if j == 1 then 0 elseif j == 2 then 24 else 64
					put(
						Labels.tag(roblox.Vector3.zero, byId[id], form),
						left + (i - 1) * Labels.tagSize("full") * 1.08,
						90 + at * (wide / tall > 1 and tall / (if j == 2 then 40 else 72) or 1),
						wide,
						tall
					)
				end
			end
			for i, crew in { 0, 1, 5, 14 } do
				local dig = Labels.dig(roblox.Vector3.zero)
				dig.set(if crew == 0 then "In line" else "12:45", crew / 16, "ok")
				dig.crew(crew)
				put(dig, left + (i - 1) * 130, 250, 118, 25)
			end
			gui.Parent = w.player.PlayerGui
		end,
	},
	{
		"home_sign", -- where it stands on the screen right after arriving; give render.mjs the plot as --backdrop
		function(w)
			local Signs = w.h:find("StarterPlayer/StarterPlayerScripts/Client/World/HomeSigns", w.env)
			local new = w.env.genv.Instance.new
			local size = w.h:service("Workspace").CurrentCamera.ViewportSize
			local gui = new("ScreenGui")
			gui.DisplayOrder = 0
			local small = touch(w)
			local function sign(x, y, pixels, who)
				local box = new("Frame")
				box.BackgroundTransparency = 1
				box.AnchorPoint = roblox.Vector2.new(0.5, 1)
				box.Position = roblox.UDim2.fromScale(x, y)
				local side = pixels * math.clamp(size.Y / 900, 0.6, 1.5)
				box.Size = roblox.UDim2.fromOffset(side, side)
				box.Parent = gui
				Signs.draw(box, who)
			end
			local rgb = roblox.Color3.fromRGB
			sign(if small then 0.253 else 0.5, if small then 0.49 else 0.435, 210, {
				id = 1,
				name = "Maple",
				username = "maple_the_ant",
				color = rgb(226, 72, 60),
				mine = true,
			})
			sign(0.86, 0.42, 110, {
				id = 2,
				name = "Birch",
				username = "birch99",
				color = rgb(70, 140, 235),
				mine = false,
				safe = true,
			})
			gui.Parent = w.player.PlayerGui
		end,
	},
	{
		"wild_signs", -- the five levels of a wild colony, near and as small as they get
		function(w)
			local Signs = w.h:find("StarterPlayer/StarterPlayerScripts/Client/World/HomeSigns", w.env)
			local new = w.env.genv.Instance.new
			local gui = new("ScreenGui")
			for level, name in { "Amberjaw", "Mosscap", "Hollowroot", "Flintmaw", "Gravelback" } do
				for row, side in { 130, 84 } do
					local box = new("Frame")
					box.BackgroundTransparency = 1
					box.Position = roblox.UDim2.new((level - 0.5) / 5, -side / 2, 0.15 + (row - 1) * 0.4, 0)
					box.Size = roblox.UDim2.fromOffset(side, side)
					box.Parent = gui
					Signs.draw(box, {
						id = 0,
						name = name,
						color = w.h:shared("Config/Raids", w.env).rank(level).color,
						level = level,
					})
				end
			end
			gui.Parent = w.player.PlayerGui
		end,
	},
	{
		"notices", -- short, long and stacked ones over the full interface
		function(w)
			w.Bridge.toast:Fire("info", "Shop has restocked!")
			w.Bridge.toast:Fire("bad", "That's outside your land. Press G to buy more!")
			w.Bridge.toast:Fire("reward", "Sold for 1.2M Sugar")
			w.Bridge.toast:Fire("reward", "Sold for 1.2M Sugar")
		end,
	},
	{
		"hud_start",
		function(w)
			w.Bridge.toast:Fire("good", "Crumb Pile is in your Stash")
			w.Bridge.toast:Fire("bad", "Not enough Sugar")
		end,
		function(me, world)
			me.sugar, me.amber, me.settings = 500, 0, {}
			me.buildings = { ["1"] = me.buildings["1"], ["2"] = me.buildings["2"] }
			me.inventory = { crumb_pile = 2, sentry_mound = 1 }
			me.research = { done = {}, active = {}, queue = {} }
			world.nightMarket.open = false
		end,
	},
	-- the tutorial itself: walk.sh
	{ "goal_open", function() end, goal("power", false, 0.6) },
	{ "goal_long", function() end, goal("legendary", false, 0) },
	{ "goal_small", function() end, goal("power", true, 0.6) },
	{ "goal_small_most", function() end, goal("mythic", true, 0) },
	{ "goal_ready", function() end, goal("mythic", false, 1) },
	{ "goal_small_ready", function() end, goal("mythic", true, 1) },
	{ "goal_small_shop", screen("shop"), goal("power", true, 0.6) },
	{
		"hud_boss",
		function() end,
		function(_, world)
			world.event.id, world.event.endsAt = "mantis", world.event.nextAt
			world.boss = { unit = "boss_mantis", name = "The Old Mantis", hp = 61, maxHp = 100 }
		end,
	},
	{ "shop", screen("shop") },
	{ "shop_barracks", screen("shop", "barracks") },
	{
		"shop_wish",
		function(w)
			w.Bridge.open:Fire("shop", "foragers")
			w.h:advance(0.5)
			w.scroll("Windows", 1330)
		end,
	},
	{
		"shop_scrolled",
		function(w)
			w.Bridge.open:Fire("shop", "foragers")
			w.h:advance(0.5)
			w.scroll("Windows", 99999)
		end,
	},
	{
		"shop_rare",
		function(w)
			w.Bridge.open:Fire("shop", "barracks")
			w.h:advance(0.5)
			w.scroll("Windows", 99999)
		end,
	},
	{ "shop_chambers", screen("shop", "chambers") },
	{ "shop_special", screen("shop", "special") },
	{ "shop_decor", screen("shop", "decor") },
	{ "shop_first", screen("shop", "foragers"), fresh(3) },
	{
		"shop_jump", -- a tap on the way to a shelf
		function(w)
			w.Bridge.open:Fire("shop", "barracks")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "Jump_Common"), "Activated")
			w.h:advance(0.5, 1 / 30)
		end,
	},
	{
		"shop_saving", -- nothing on the shelves can be paid for
		screen("shop"),
		function(me)
			me.sugar = 90
		end,
	},
	{ "shop_codes", screen("shop", "codes") },
	{ "sell", screen("sell") },
	{ "sell_buildings", screen("sell", "buildings") },
	{
		"sell_auto",
		screen("sell", "auto"),
		function(me)
			me.passes.auto_sell = true
			me.settings.autoSellAt = 1.2
		end,
	},
	{ "inventory", screen("inventory") },
	{
		"inventory_new", -- somebody with three buildings
		screen("inventory"),
		function(me)
			me.inventory, me.kept, me.dug =
				{ crumb_pile = 2, egg_chamber = 1, soldier_den = 1 }, {}, { crumb_pile = 1 }
		end,
	},
	{
		"inventory_sell", -- a dear one asks first
		function(w)
			w.Bridge.open:Fire("inventory")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Tile_wasp_nest", "Pick"), "Activated")
			w.h:advance(0.2)
			for _, d in w.player.PlayerGui.Windows:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "Sell" then
					w.h:fire(d:FindFirstAncestorWhichIsA("TextButton"), "Activated")
					break
				end
			end
		end,
		function(me)
			me.settings.tutorial = 100
		end,
	},
	{
		"inventory_permanent",
		screen("inventory", "permanent"),
		function(me)
			me.inventory.spore_archive = 2
			me.inventory.moonwell, me.dug.moonwell = 1, 1
			me.buildings["6"].stays = true
			me.buildings["10"].stays = true
		end,
	},
	{
		"inventory_permanent_empty",
		screen("inventory", "permanent"),
		function(me)
			me.kept, me.inventory, me.buildings["8"] = {}, {}, nil
			me.buildings["7"] = nil
		end,
	},
	{ "colony_map", screen("colony", "pebble_1") },
	{ "colony_mine", screen("colony", "dew_1") }, -- land the player holds
	{
		"colony_spells",
		screen("colony", "spells"),
		function(me)
			me.queens.equipped, me.derived.queenSlots = { "marigold", "umbra" }, 2
		end,
	},
	{
		"colony_spells_none",
		screen("colony", "spells"),
		function(me)
			me.queens.owned, me.queens.equipped = {}, {}
		end,
	},
	{
		"spell_aim", -- from above: only its own bar is left
		function(w)
			w.placement().Init()
			w.player:LoadCharacter()
			w.h:advance(0.5)
			w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/SpellController", w.env).Init()
			w.Bridge.aim:Fire("umbra")
		end,
		function(me)
			me.queens.equipped = { "umbra" }
		end,
	},
	{
		"watch_army", -- the same view, over an army on its way
		function(w)
			w.placement().Init()
			w.player:LoadCharacter()
			w.h:advance(0.5)
			local function controller(name)
				return w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/" .. name, w.env)
			end
			local at = w.State.world.plots["1"] and roblox.Vector3.new(150, 0, 150)
			local soldiers = {}
			for i = 1, 7 do
				soldiers[i] = {
					nid = i,
					slot = 1,
					army = 1,
					position = at + roblox.Vector3.new(i * 3, 0, i % 3 * 3),
					def = {},
				}
			end
			controller("UnitRenderer").own = function(key)
				return if key == "1" or key == "2" then soldiers else {}
			end
			controller("UnitRenderer").get = function(nid)
				return soldiers[nid]
			end
			controller("WatchController").Init()
			w.Bridge.watch:Fire("1")
		end,
		function(me)
			me.armies["1"].target = "pebble_1"
			me.armies["2"] = me.armies["2"] or { name = "Army 2" }
			me.assign["5"] = "2"
		end,
	},
	{ "colony_wild", screen("colony", "stump_1") },
	{
		"colony_last", -- a wild colony that can be wiped out
		screen("colony", "home_6"),
		function(_, world)
			world.plots["6"].level, world.plots["6"].name = 5, "Wild Hollowroot V"
		end,
	},
	{
		"colony_whole", -- all of the yard
		screen("colony", "map"),
		nil,
		{
			2,
			function(w, i)
				if i == 1 then
					w.h:fire(find(w.player, "Windows", "Recenter"), "Activated")
				end
			end,
			1,
		},
	},
	{
		"colony_near", -- zoomed in
		screen("colony", "map"),
		nil,
		{
			2,
			function(w, i)
				if i <= 2 then
					w.h:fire(find(w.player, "Windows", "ZoomIn"), "Activated")
				end
			end,
			1,
		},
	},
	{
		"colony_go", -- on the way to a place
		screen("colony", "stump_1"),
		nil,
		{
			5,
			function(w, i)
				if i == 1 then
					w.h:fire(find(w.player, "Windows", "GoThere"), "Activated")
				end
			end,
			0.05,
		},
	},
	{ "colony_home", screen("colony", "home_1") }, -- the way back
	{ "colony_base", screen("colony", "home_2") }, -- somebody else's
	{
		"colony_picnic", -- guarded by the match of a late colony
		screen("colony", "picnic"),
		function(_, world, _, shared)
			local kind = shared("Config/Territories").kinds.Picnic
			local land = world.territories.picnic
			land.owner, land.guards = nil, shared("Logic/Lineup").garrison(kind, 256000, 0.2)
			land.defenders = 16
		end,
	},
	{
		"colony_full", -- someone else's land while there is no room for more
		screen("colony", "flower_2"),
		function(me)
			me.derived.conquerCap = 3
		end,
	},
	{
		"colony_left", -- given up a moment ago
		screen("colony", "stump_1"),
		function(me, _, h)
			me.derived.leftLand = { stump_1 = h.epoch + h.time + 272 }
		end,
	},
	{
		"reinforcements",
		function(w)
			w.h:shared("Net", w.h:env("server")).fire(w.player, "Effect", "reinforcements", {
				territory = "flower_1",
				x = 0,
				z = 0,
				left = 1,
				count = 6,
				unit = "hercules",
				elite = true,
			})
		end,
	},
	{ "colony_land", screen("colony", "land") },
	{
		"colony_land_full",
		screen("colony", "land"),
		function(me, world)
			me.derived.conquered, me.derived.conquerCap = 7, 7
			for _, id in { "stump_1", "flower_1", "home_3", "picnic" } do
				world.territories[id].owner = "1"
			end
			world.territories.stump_1.capturer = "2"
		end,
	},
	{
		"colony_giveup",
		function(w)
			w.Bridge.open:Fire("colony", "land")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "GiveUp"), "Activated")
		end,
	},
	{ "colony_armies", screen("colony", "armies") },
	{ "colony_digs", screen("colony", "digs") },
	{ "research", screen("research") },
	{ "research_early", screen("research", "Foraging"), learnt(8000, 4000) },
	{ "research_early_swarm", screen("research", "Swarm"), learnt(8000, 4000) },
	{ "research_early_colony", screen("research", "Colony"), learnt(12000, 16000) },
	{ "research_clover", screen("research", "clover_1"), learnt(90000, 6e6, "clover_1") },
	{ "research_clover_late", screen("research", "clover_2"), learnt(5e7, 6e8, "clover_2") },
	{ "research_perfume", screen("research", "perfume_1"), learnt(90000, 3e6, "perfume_1") },
	{ "research_perfume_late", screen("research", "perfume_2"), learnt(2e7, 6e8, "perfume_2") },
	{ "research_mid_foraging", screen("research", "auto_buy"), learnt(3e6, 6e6) },
	{ "research_mid_swarm", screen("research", "army_4"), learnt(90000, 3e5, "army_4") },
	{ "research_mid_colony", screen("research", "mind_2"), learnt(1e6, 3e6, "mind_2") },
	{ "research_late", screen("research", "unlock_frostweb"), learnt(5e9, 3e10, "unlock_frostweb") },
	{ "research_late_swarm", screen("research", "mantis_pact"), learnt(1e9, 6e9) },
	{ "research_late_colony", screen("research", "queen_slot"), learnt(1e9, 1e9) },
	{ "research_locked", screen("research", "tarantula_pact"), learnt(1e6, 6e9) },
	{ "research_map", overview("Foraging"), learnt(3e6, 6e6) },
	{ "research_map_swarm", overview("Swarm"), learnt(3e6, 6e6) },
	{ "research_map_colony", overview("Colony"), learnt(3e6, 6e6) },
	{
		"research_queue",
		screen("research", "swarm_2"),
		function(me)
			me.research.queue = { "swarm_2", "luck_2", "crowd_2" }
			me.sugar = 900
			me.derived.researchSlots = 2
		end,
	},
	{ -- the nest showing itself, then an instinct being learned: the light runs on to what it opens
		"research_film",
		function(w)
			w.env.spawn(w.State.Init)
			w.h:advance(0.1)
			w.Bridge.open:Fire("research", "bite_3")
		end,
		learnt(90000, 3e6, "bite_3"),
		{
			110,
			function(w, i)
				if i == 62 then
					local done = table.clone(w.State.me.research.done)
					done.bite_3 = true
					w.h:shared("Net").fire(w.player, "State", "patch", {
						{ p = { "research" }, v = { done = done, active = {}, queue = {} } },
					})
				end
			end,
		},
	},
	{
		"hud_ranking", -- the leaderboard unfolded, also on a phone
		function(w)
			if small(w) then
				w.h:fire(find(w.player, "Hud", "RankingButton"), "Activated")
			end
		end,
	},
	{ "queens", screen("queens") },
	{
		"queens_rarity",
		function(w)
			screen("queens")(w)
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "Uncommon"), "Activated")
		end,
	},
	{
		"queens_eggs",
		screen("queens", "eggs"),
		function(me)
			me.eggs = { silver = 1, golden = 2 }
		end,
	},
	{
		"queens_hatching",
		function(w)
			w.env.genv.task.delay(0.6, function() -- three seconds go by before the picture
				w.effect(
					"queenRoll",
					{ id = "aurora", duplicate = false, level = 1, amber = 0, full = false, egg = "golden" }
				)
			end)
		end,
		moving = true,
	},
	{ "queens_mine", screen("queens", "queens") },
	{
		"queens_reveal",
		function(w)
			w.effect("queenRoll", { id = "aurora", duplicate = false, level = 1, amber = 0, full = false })
			w.h:advance(5)
		end,
	},
	{
		"queens_again",
		function(w)
			w.effect("queenRoll", { id = "marigold", duplicate = true, level = 2, amber = 62, full = false })
			w.h:advance(5)
		end,
	},
	{
		"queens_waiting",
		screen("queens"),
		function(me)
			me.queens.pending = { id = "marigold", refund = 62 }
		end,
	},
	{ "craft", screen("craft") },
	{ "quests", screen("quests") },
	{
		"quests_more",
		function(w)
			w.Bridge.open:Fire("quests")
			w.h:advance(1)
			w.scroll("Windows", 420)
		end,
	},
	{ "quests_hourly", screen("quests", "hourly") },
	{
		"quests_hourly_done",
		screen("quests", "hourly"),
		function(me)
			for _, slot in me.hourly.slots do
				slot.progress, slot.claimed = slot.target, true
			end
		end,
	},
	{ "quests_challenges", screen("quests", "challenges") },
	{
		"quests_challenges_low",
		function(w)
			w.Bridge.open:Fire("quests", "challenges")
			w.h:advance(1)
			w.scroll("Windows", 700)
		end,
	},
	{ "settings", screen("settings") },
	{ "settings_flag", screen("settings", "colony") },
	{
		"settings_tips",
		screen("settings", "tips"),
		function(me)
			me.settings.tipsDone = "bcefhnq"
		end,
	},
	{ "tip_harvest", tip({ card = 3 }), only("harvest") },
	{
		"tip_tomorrow",
		tip({}),
		function(me, world, now, shared)
			only("tomorrow")(me, world, now, shared)
			due(shared, "tomorrow")
			me.daily.claimed = 1
		end,
	},
	{
		"tip_prestige",
		tip({}, "chip:prestige"),
		function(me, world, now, shared)
			only("prestige")(me, world, now, shared)
			due(shared, "prestige")
		end,
	},
	{ "tip_run", tip({ walked = 30 }, "run"), only("run") },
	{ "tip_home", tip({ ["Teleport:home"] = 2 }), only("home") },
	{
		"tip_line",
		tip({}, "menu:research"),
		only("line"),
	},
	{ "live_offer", offer("auto_collect"), only("") },
	{ "live_offer_long", offer("double_speed"), only("") },
	{
		"stall_plates", -- what stands over the counters of the market, for a keyboard and for a finger, laid out flat
		function(w)
			local client = "StarterPlayer/StarterPlayerScripts/Client/"
			local Stalls = w.h:find(client .. "World/Stalls", w.env)
			local new = w.env.genv.Instance.new
			local gui = new("ScreenGui")
			gui.Name = "Plates"
			gui.DisplayOrder = 30
			local zoom = new("UIScale")
			zoom.Scale = w.h:find(client .. "UI/View", w.env).scale
			zoom.Parent = gui
			for i, kiosk in w.h:shared("Config/Kiosks", w.env).list do
				for n = 1, 2 do
					local box = new("Frame")
					box.BackgroundTransparency = 1
					box.Position = roblox.UDim2.fromOffset(n * 420 - 160, 120 + i * 105 - 100)
					box.Size = roblox.UDim2.fromOffset(380, 92)
					box.Parent = gui
					Stalls.draw(box, kiosk.id, if n == 1 then "E" else nil)
				end
			end
			gui.Parent = w.player.PlayerGui
		end,
	},
	{ "tutorial_sell", toStall(false), fresh(3) },
	{ "tutorial_stall", toStall(true), fresh(3) },
	{ "premium_passes", live("premium", "passes") },
	{ "premium", screen("premium") },
	{ "premium_deals", live("premium", "deals") },
	{
		"premium_deals_low",
		function(w)
			w.Bridge.open:Fire("premium", "deals")
			w.h:advance(0.5)
			for _, d in w.player.PlayerGui.Windows:GetDescendants() do
				if d:IsA("ScrollingFrame") then
					d.CanvasPosition = roblox.Vector2.new(0, 560)
				end
			end
		end,
	},
	{ "premium_boosts", live("premium", "boosts"), boosted },
	{ "premium_sugar", live("premium", "sugar") },
	{ "premium_amber", live("premium", "amber") },
	{ "soon_sugar", screen("premium", "sugar") }, -- before the products have ids
	{ "soon_amber", screen("premium", "amber") },
	{ "live_shop_passes", live("shop", "passes") },
	{
		"live_shop_member", -- the subscriber's card with today's gift
		live("shop", "passes"),
		function(me)
			me.derived.member = true
		end,
	},
	{
		"live_shop_pass_found",
		live("shop", { pass = "double_sugar" }),
		function(me)
			me.passes.swift = true
		end,
	},
	{ "shop_robux", live("shop", "barracks") },
	{
		"shop_robux_auto", -- big cards with a price, Robux and Auto side by side
		function(w)
			w.Bridge.open:Fire("shop", "foragers")
			w.h:advance(0.5)
			w.scroll("Windows", 1000)
		end,
		function(me)
			me.research.done.auto_buy = true
		end,
	},
	{ "live_hud", function() end, boosted },
	{
		"film",
		function() end,
		nil,
		{
			160,
			function(w, i)
				local shop = find(w.player, "Hud", "Shop")
				if i == 6 then
					w.h:fire(shop, "MouseEnter")
				elseif i > 6 and i < 22 then
					local at = shop.AbsolutePosition
					w.h:fire(shop, "MouseMoved", at.X + (i - 6) / 16 * shop.AbsoluteSize.X, at.Y + 30)
				elseif i == 22 then
					w.h:fire(shop, "Activated")
				elseif i == 52 then
					w.h:fire(find(w.player, "Windows", "Chambers"), "Activated")
				elseif i == 84 then
					w.Bridge.open:Fire("premium", "sugar")
				elseif i == 118 then
					w.Bridge.open:Fire(nil)
				elseif i == 124 then
					w.effect("sale", { total = 100, tribute = 0, items = {} })
				end
			end,
		},
	},
	{
		"games_menu_new",
		screen("games"),
		function(me)
			me.queens.owned, me.minigames.ready = {}, {}
		end,
	},
	{
		"games_locked", -- too little Power yet
		screen("games"),
		function(me)
			me.queens.owned, me.minigames.ready, me.minigames.best, me.trial.score = {}, {}, {}, 0
			me.stats.power = 222
		end,
	},
	{
		"games_notice",
		function(w)
			local notice =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/NoticeController", w.env)
			w.env.spawn(notice.Start)
		end,
		function(me, world, h)
			boosted(me, world, h)
			me.minigames.ready, me.stats.play = {}, 4000
		end,
	},
	{
		"gift_notice",
		function(w)
			local notice =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/NoticeController", w.env)
			w.env.spawn(notice.Start)
		end,
		function(me, world, h)
			boosted(me, world, h)
			me.derived.giftGroup, me.groupGift.readyAt, me.groupGift.count = 77, 1, 3
		end,
	},
	{
		"well_card", -- making a wish
		function(w)
			local card = w.h:find("StarterPlayer/StarterPlayerScripts/Client/UI/WellCard", w.env)
			w.Bridge.cinema:Fire(true)
			card.show(function() end, function() end)
			w.h:advance(1, 1 / 30)
		end,
		function(me, world)
			me.settings.tutorial = 100
			world.well = { coins = 37, by = "3", name = "Commander_Longshanks" }
		end,
	},
	{
		"well_sign", -- as it hangs over the well, seen from the shop
		function(w)
			local well = w.h:find("StarterPlayer/StarterPlayerScripts/Client/World/WishingWell", w.env)
			w.Bridge.cinema:Fire(true)
			for i, coins in { 0, 10 } do
				local gui = w.env.genv.Instance.new("ScreenGui")
				local frame = w.env.genv.Instance.new("Frame")
				frame.Size = w.env.genv.UDim2.fromOffset(264, 75)
				frame.Position = w.env.genv.UDim2.fromOffset(40 + (i - 1) * 300, 90)
				frame.BackgroundTransparency = 1
				frame.Parent = gui
				well.draw(frame)(coins)
				gui.Name = "Sign" .. i
				gui.Parent = w.player.PlayerGui
			end
		end,
	},
	{
		"event_popup",
		function(w)
			local events =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/EventController", w.env)
			w.State.world.event = { endsAt = 0, nextAt = 0 }
			w.State.world.nightMarket.open = false
			w.env.spawn(events.Start)
			w.State.world.event = { id = "bloom", endsAt = w.h.epoch + w.h.time + 480, nextAt = 0 }
		end,
	},
	{
		"event_boss",
		function(w)
			local events =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/EventController", w.env)
			w.State.world.event = { endsAt = 0, nextAt = 0 }
			w.State.world.nightMarket.open = false
			w.env.spawn(events.Start)
			w.State.world.event = { id = "mantis", endsAt = w.h.epoch + w.h.time + 900, nextAt = 0 }
			w.State.world.boss = { unit = "boss_mantis", name = "The Old Mantis", hp = 900, maxHp = 1000 }
		end,
	},
	{
		"popup_rival",
		function(w)
			local events =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/EventController", w.env)
			w.State.world.event = { endsAt = 0, nextAt = 0 }
			w.State.world.nightMarket.open = false
			w.env.spawn(events.Start)
			w.State.me.derived.rival = { name = "Gravelback", slot = "2", fresh = true, late = false }
		end,
	},
	{
		"boss_share",
		function() end,
		function(me, world, h)
			world.event = { id = "mantis", endsAt = h.epoch + h.time + 400, nextAt = 0 }
			world.boss = { unit = "boss_mantis", name = "The Old Mantis", hp = 610, maxHp = 1000 }
			me.derived.bossShare = { share = 0.124, amber = 31 }
		end,
	},
	{
		"boss_won",
		function(w)
			w.effect(
				"bossDefeated",
				{ unit = "boss_mantis", share = 0.234, amber = 45, first = 35, sugar = 48000 }
			)
		end,
	},
	{
		"popup_rival_beaten",
		function(w)
			w.effect(
				"rivalBeaten",
				{ name = "Gravelback", sugar = 480000, amber = 40, building = "pebble_mine" }
			)
		end,
	},
	{
		"leaving", -- Roblox's own menu is open; the grey panel stands for it
		function(w)
			local controller =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/OfflineController", w.env)
			w.env.spawn(controller.Start)
			w.h:fire(w.h:service("GuiService"), "MenuOpened")
			local menu = w.env.genv.Instance.new("ScreenGui")
			menu.DisplayOrder, menu.Parent = 1001, w.player.PlayerGui
			local panel = w.env.genv.Instance.new("Frame")
			local size = w.h:service("Workspace").CurrentCamera.ViewportSize
			panel.Size = roblox.UDim2.fromOffset(math.min(820, size.X * 0.95), math.min(680, size.Y * 0.95))
			panel.AnchorPoint, panel.Position = roblox.Vector2.new(0.5, 0.5), roblox.UDim2.fromScale(0.5, 0.5)
			panel.BackgroundColor3, panel.Parent = roblox.Color3.fromRGB(38, 40, 46), menu
		end,
	},
	{
		"raid_card",
		function(w)
			local raid =
				w.h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/RaidController", w.env)
			w.env.spawn(raid.Start)
		end,
		function(_, world, h)
			world.raids = {
				["1"] = {
					place = "dew_1",
					victim = "1",
					by = "Amberjaw II",
					level = 2,
					slot = "2",
					big = true,
					arrives = h.epoch + h.time + 41,
				},
			}
		end,
	},
	{ "tutorial_wave", warLesson("reinforcements"), storming },
	{ "tutorial_beaten", warLesson("beaten"), storming },
	{ "tutorial_stronger", warLesson("beaten", true), storming },
	{ "live_research", live("research") },
	{ "nightMarket", screen("nightMarket") },
	{ "prestige", screen("prestige"), rising(0.62, 0) },
	{
		"prestige_pick",
		function(w)
			w.Bridge.open:Fire("prestige")
			w.h:advance(0.3, 1 / 30)
			w.h:fire(find(w.player, "Windows", "Prestige!"), "Activated")
			w.h:advance(0.5, 1 / 30)
			w.h:fire(find(w.player, "Windows", "wasp_nest"), "Activated")
			w.h:advance(0.5, 1 / 30)
		end,
		rising(1.2, 1),
	},
	{ "prestige_chip", function() end, rising(1.2, 0) },
	{ "prestige_ready", screen("prestige"), rising(1.2, 12) },
	{ "prestige_middle", screen("prestige"), rising(0.4, 4) },
	{ "prestige_late", screen("prestige", "changes"), rising(0.4, 9) },
	{
		"shop_better", -- a better forager is on its way
		screen("shop"),
		function(me)
			me.sugar, me.shop.tier = 8e6, 4
			me.shop.items = { { id = "crumb_pile", stock = 8 }, { id = "seed_cache", stock = 6 } }
		end,
	},
	{
		"admin",
		screen("admin"),
		function(me)
			me.derived.admin = true
		end,
	},
	{
		"admin_server",
		screen("admin", "server"),
		function(me)
			me.derived.admin = true
		end,
	},
	{
		"colony_next", -- everybody at home: the map says where to go
		screen("colony", "map"),
		function(me)
			for _, army in me.armies do
				army.target = nil
			end
		end,
	},
	{ "prestige_roadmap", screen("prestige", "roadmap"), rising(0.4, 2) },
	{ "prestige_changes", screen("prestige", "changes"), rising(0.4, 2) },
	{
		"prestige_confirm",
		function(w)
			w.Bridge.open:Fire("prestige")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "Prestige!"), "Activated")
			w.h:advance(0.5, 1 / 30)
			w.h:fire(find(w.player, "Windows", "wasp_nest"), "Activated")
			w.h:advance(0.3, 1 / 30)
			w.h:fire(find(w.player, "Windows", "Keep Wasp Nest"), "Activated")
		end,
		rising(1.2, 2),
	},
	{
		"prestige_done",
		function(w)
			w.effect("prestige", { from = 0, level = 1 })
			w.h:advance(10, 1 / 30)
		end,
		rising(0, 1),
	},
	{
		"prestige_film",
		function(w)
			w.effect("prestige", { from = 2, level = 3 })
			w.h:advance(3.6, 1 / 30)
		end,
		rising(0, 3),
		moving = true,
	},
	{ "allies", screen("allies") },
	{
		"allies_break",
		function(w)
			w.Bridge.open:Fire("allies")
			w.h:advance(0.5)
			w.h:fire(find(w.player, "Windows", "Break"), "Activated")
		end,
	},
	{ "supercolony", screen("supercolony"), belong },
	{ "supercolony_none", screen("supercolony") },
	{ "supercolony_trophies0", trophies, facing(0) },
	{ "supercolony_trophies1", trophies, facing(1) },
	{ "supercolony_trophies4", trophies, facing(4) },
	{ "supercolony_war", screen("colony", "home_3"), facing(4) },
	{
		"supercolony_notice",
		function(w)
			w.Bridge.toast:Fire("trophy", "+7 trophies for [OAK]!")
			w.Bridge.toast:Fire("info", "That's all from Rowan_22 today")
		end,
		belong,
	},
	{
		"supercolony_tip",
		tip({}, { mark = "menu:supercolony", { 16, 281, 126, 126 }, { 120, 60, 50, 50 } }),
		function(me, world, h, shared)
			facing(0)(me, world, h, shared)
			only("trophies")(me, world, h, shared)
		end,
	},
	{ "supercolony_members", screen("supercolony", "members"), belong },
	{ "supercolony_perks", screen("supercolony", "perks"), belong },
	{ "supercolony_quests", screen("supercolony", "quests"), belong },
	{ "supercolony_find", rivals },
	{ "gifts", screen("gifts") },
	{
		"gifts_ready",
		screen("gifts"),
		function(me)
			me.shop.tier = 2
			me.queens = { owned = {}, met = {}, equipped = {}, rolls = 0, freeRollUsed = false }
			me.playGifts.seconds = 3700
			me.playGifts.claimed["4"] = "-"
		end,
	},
	{
		"gifts_new", -- somebody on their first day
		screen("gifts"),
		function(me)
			me.shop.tier = 1
			me.queens = { owned = {}, met = {}, equipped = {}, rolls = 0, freeRollUsed = false }
			me.derived.output = {}
			me.playGifts.seconds, me.playGifts.claimed = 60, {}
		end,
	},
	{
		"hud_gift", -- a play gift to open
		function() end,
		function(me)
			me.stats.play, me.settings.tutorial = 1000, 100
			me.claims.welcome = true
			me.playGifts.seconds = 1500
		end,
	},
	{
		"hud_gift_wait",
		function() end,
		function(me, _, h)
			me.stats.play, me.settings.tutorial = 1000, 100
			me.claims.welcome = true
			me.daily = { day = h.epoch // 86400, claimed = 1 }
		end,
	},
	{
		"loot_gift",
		function(w)
			w.Bridge.playGift:Fire(3, { buildings = { fungus_garden = 1 } })
		end,
	},
	{
		"loot_egg",
		function(w)
			w.Bridge.playGift:Fire(6, { eggs = { silver = 1 } })
		end,
	},
	{
		"loot_boost",
		function(w)
			w.Bridge.playGift:Fire(4, { boosts = { sugar = 600 }, amber = 10 })
		end,
	},
	{ "daily", screen("daily") },
	{
		"daily_first",
		screen("daily"),
		function(me, _, h)
			me.daily = { day = h.epoch // 86400 - 1, claimed = 0 }
		end,
	},
	{
		"daily_wait",
		screen("daily"),
		function(me, _, h)
			me.daily = { day = h.epoch // 86400 - 0, claimed = 1 }
		end,
	},
	{
		"daily_star",
		screen("daily"),
		function(me, _, h)
			me.daily = { day = h.epoch // 86400 - 1, claimed = 1 }
		end,
	},
	{
		"daily_full",
		screen("daily"),
		function(me, _, h)
			me.daily = { day = h.epoch // 86400 - 1, claimed = 1 }
			me.inventory.peacock_stage = 3
			me.inventory.rainbow_falls = 1
		end,
	},
	{
		"daily_set", -- the Amber of a star day that is still to come
		screen("daily"),
		function(me, _, h)
			me.daily = { day = h.epoch // 86400 - 1, claimed = 2 }
			me.inventory.peacock_stage = 3
			me.inventory.rainbow_falls = 3
		end,
	},
	{
		"loot_full",
		function(w)
			w.Bridge.daily:Fire(1, { sugar = 1500 })
		end,
		function(me)
			me.inventory.peacock_stage = 3
		end,
	},
	{
		"loot_pack",
		function(w)
			w.effect("purchase", "starter_pack")
		end,
	},
	{
		"loot_star",
		function(w)
			w.Bridge.daily:Fire(2, { buildings = { peacock_stage = 1 } }, 1)
		end,
	},
	{
		"loot_day",
		function(w)
			w.Bridge.daily:Fire(1, { sugar = 1500 })
		end,
	},
	{
		"group_ask",
		function(w)
			w.Bridge.groupGift:Fire(nil)
		end,
		function(me)
			me.derived.giftGroup = 5
		end,
	},
	{
		"group_first",
		function(w)
			w.Bridge.groupGift:Fire({
				sugar = 48200,
				first = true,
				prizes = {
					{ amber = 75 },
					{ building = "pebble_mine" },
					{ boost = "sugar", seconds = 1800 },
				},
			})
		end,
	},
	{ "index", screen("index") },
	{
		"building_forager",
		function(w)
			w.Bridge.selected:Fire("4")
		end,
	},
	{
		"building_dig",
		function(w)
			w.Bridge.selected:Fire("10")
		end,
		function(me)
			me.digFocus = "10"
		end,
	},
	{
		"building_stash", -- half dug, so it asks first
		function(w)
			w.Bridge.selected:Fire("10")
			w.h:advance(0.3)
			w.h:fire(find(w.player, "Building", "Stash"), "Activated")
		end,
	},
	{
		"building_granary",
		function(w)
			w.Bridge.selected:Fire("12")
		end,
	},
	{
		"building_granary_full",
		function(w)
			w.Bridge.selected:Fire("12")
		end,
		function(me)
			me.buildings["12"].goods.crumbs = 4804
		end,
	},
	{
		"building_idle",
		function(w)
			w.Bridge.selected:Fire("3")
		end,
		function(me)
			me.derived.output["3"] = { rate = 0, cap = 0, crew = 0, jobs = 3 }
		end,
	},
	{
		"building_night", -- a barracks from the Night Market, with the line about its power
		function(w)
			w.Bridge.selected:Fire("7")
			w.h:advance(1)
		end,
		function(me)
			me.buildings["7"].id = "jewel_spire"
		end,
	},
	{
		"building_barracks",
		function(w)
			w.Bridge.selected:Fire("7")
		end,
		function(me)
			me.buildings["7"].stays = true
		end,
	},
	{
		"building_pool",
		function(w)
			w.Bridge.selected:Fire("30")
		end,
		function(me)
			me.buildings["30"] =
				{ id = "mutation_pool", x = 14, z = 12, rot = 0, built = true, stored = 0, lastTick = 0 }
		end,
	},
	{
		"building_near_pool", -- a forager that may still change
		function(w)
			w.Bridge.selected:Fire("4")
		end,
		function(me)
			me.buildings["4"].mutation = nil
			me.buildings["30"] =
				{ id = "mutation_pool", x = 14, z = 12, rot = 0, built = true, stored = 0, lastTick = 0 }
		end,
	},
	{
		"building_changed", -- a barracks with a mutation
		function(w)
			w.Bridge.selected:Fire("7")
		end,
		function(me)
			me.buildings["7"].mutation = "gilded"
		end,
	},
	{
		"popup_mutations",
		function(w)
			w.Bridge.mutations:Fire()
		end,
	},
	{
		"popup_mutated",
		function(w)
			w.effect("mutation", { uid = "4", mutation = "gilded", from = 0.6, to = 1.2 })
		end,
	},
	{
		"shop_pool",
		screen("shop", "special"),
		function(me)
			me.sugar = 1e9
			me.shop.items = { { id = "mutation_pool", stock = 1 }, { id = "thorn_wall", stock = 3 } }
		end,
	},
	{
		"shop_poolcard",
		function(w)
			w.Bridge.open:Fire("shop", "special")
			w.scroll("Windows", 1040)
		end,
		function(me)
			me.shop.items = { { id = "mutation_pool", stock = 1 }, { id = "thorn_wall", stock = 3 } }
		end,
	},
	{
		"popup_confirm",
		function(w)
			w.Bridge.selected:Fire("4")
			w.h:advance(1)
			w.h:fire(find(w.player, "Building", "SellBuilding"), "Activated")
		end,
	},
	{
		"popup_gift",
		function(w)
			w.Bridge.gift:Fire({
				amber = 25,
				buildings = { aphid_ranch = 1, sentry_mound = 2 },
				boosts = {},
			})
		end,
	},
	{
		"offline_rich",
		function(w)
			w.welcome({
				seconds = 31000,
				goods = { berry = 5200, honeydew = 1800, crumbs = 900 },
				sugar = 48000,
				built = { pebble_mine = 1, clay_flats = 2 },
				starting = 3,
				research = { "haul_1", "tinkering" },
				amber = 4,
				quests = 6,
				limit = 7200,
			})
		end,
	},
	{
		"land_back",
		function(w)
			w.State.me.derived.landBack = {
				free = 4,
				ends = 0,
				places = {
					{ id = "picnic", state = "boss" },
					{ id = "stump_1", state = "free" },
					{ id = "flower_2", state = "free" },
					{ id = "dew_2", state = "taken", by = "Commander_Longshanks" },
					{ id = "pebble_2", was = "pebble_5", state = "free" },
					{ id = "twig_1", state = "free" },
					{ id = "twig_4", state = "lost" },
				},
			}
			w.Bridge.landBack:Fire(function() end)
		end,
	},
	{
		"land_gone",
		function(w)
			w.State.me.derived.landBack = {
				free = 0,
				ends = 0,
				places = {
					{ id = "stump_1", state = "taken", by = "pixelbee" },
					{ id = "home_3", state = "home" },
				},
			}
			w.Bridge.landBack:Fire(function() end)
		end,
	},
	{
		"offline_one",
		function(w)
			w.welcome({ seconds = 1900, built = { mud_kiln = 1 }, starting = 1 })
		end,
		function(me)
			me.materials = {}
			me.daily = { day = 1e9, claimed = 0 }
		end,
	},
	{
		"offline_nothing",
		function(w)
			w.welcome({ seconds = 40 })
		end,
		function(me)
			me.materials = {}
		end,
	},
}

-- Last Ant Standing over a fight that is going on. `show(screen, state)` puts something on top.
local function trial(show)
	return function(w)
		local client = "StarterPlayer/StarterPlayerScripts/Client/"
		local Logic = w.h:shared("Logic/Trial", w.env)
		w.Bridge.play:Fire(true)
		w.env.spawn(function()
			local none = function() end
			local pressed =
				{ dash = none, pause = none, resume = none, leave = none, cast = none, choose = none }
			local view = w.h
				:find(client .. "Trial/Screen", w.env)
				.new(pressed, w.h:shared("Config/Trial", w.env).abilities.tempest)
			local ants = table.create(14, { unit = "soldier", role = "bite", hp = 100, damage = 5 })
			local s = Logic.new(3, { queen = "tempest", might = 1, start = 1, ants = ants })
			for i = 1, 4 do
				s.ants[i].down = true
			end
			s.wave, s.score, s.tick, s.kills = 6, 1840, 30 * 97, 61
			s.hero.hp, s.hero.dashAt, s.hero.castAt = 64, s.tick + 30, s.tick + 200
			s.ups = { jaws = 2, moon = 1, shell = 1, acid = 1, wide = 2 }
			view.update(s)
			show(view, s)
		end)
	end
end
local function door(w)
	w.h:find("StarterPlayer/StarterPlayerScripts/Client/Trial/Door", w.env).open(function() end)
end
-- What a run was worth. `spins`: the wheel has been turned, to slice `index`.
local function result(tier, index, spins)
	return function(w)
		local client = "StarterPlayer/StarterPlayerScripts/Client/"
		w.env.spawn(function()
			local me = w.h:find(client .. "State", w.env).me
			local layer = w.player.PlayerGui.Overlay.Root
			local dice = 0
			local slices = w.h:shared("Logic/Wheel", w.env).slices(me, math.max(1, tier), 40, function()
				dice = (dice + 0.37) % 1
				return dice
			end)
			w.h:find(client .. "Games/Result", w.env).show(layer, {
				game = "leaf_catch",
				score = if tier == 0 then 0 else tier * 95,
				tier = tier,
				record = tier == 5,
				unused = false,
				spin = if tier > 0
					then { game = "leaf_catch", tier = tier, slices = slices, index = index }
					else nil,
			}, function() end)
		end)
		w.h:advance(1.5)
		if spins then
			w.h:fire(w.player.PlayerGui.Overlay:FindFirstChild("SpinWheel", true), "Activated")
			w.h:advance(spins, 1 / 20)
		end
	end
end
local OUTCOME = {
	score = 3120,
	wave = 8,
	kills = 84,
	seconds = 171,
	amber = 24,
	record = true,
	full = false,
	unused = false,
}
for _, shot in
	{
		{ "trial_play", trial(function(view)
			view.news("bad", "Your Twig Camp is under attack!")
		end) },
		{
			"trial_wave",
			trial(function(view, s)
				view.banner(`Wave {s.wave}`, "Matriarch! Dash through her ring!")
			end),
		},
		{
			"trial_cards",
			trial(function(view, s)
				view.cards({ "jaws", "moon", "meal" }, s.ups)
			end),
		},
		{ "trial_pause", trial(function(view)
			view.paused()
		end) },
		{ "trial_door", door },
		{ "games_menu", screen("games") },
		{ "games_wheel", result(4, 6) },
		{ "games_turning", result(3, 5, 1.5) },
		{ "games_won", result(5, 2, 12) },
		{ "games_none", result(0, 1) },
		{
			"trial_lent",
			door,
			function(me)
				me.queens.owned, me.queens.equipped = {}, {}
			end,
		},
		{ "trial_result", trial(function(view)
			view.result(OUTCOME)
		end) },
	}
do
	table.insert(SHOTS, shot)
end
for _, shot in require("./content") do
	table.insert(SHOTS, shot)
end

local function wanted(name)
	for pattern in filter:gmatch("[^,]+") do
		if name:find(pattern) then
			return true
		end
	end
	return filter == ""
end

-- Boots the interface for one shot. `w.frame()` moves it on and says whether there was another one. `still`: without
-- idle motion, which takes a third of the time and leaves every word in the same place.
local function stage(shot, size, still)
	local h = Harness.new({
		loading = true,
		motion = not still or shot.moving == true,
		viewport = roblox.Vector2.new(size[1], size[2]),
	})
	local player = h:join("Maple", 1)
	local Net = h:shared("Net")
	h:env("server").spawn(function()
		Net.handle("Ready", function()
			return true
		end)
	end)
	local env = h:env("client", player)
	h:service("UserInputService")._props.TouchEnabled = size[3]
	h:service("UserInputService")._props.KeyboardEnabled = not size[3]
	-- how far Roblox's own buttons reach into its bar
	h:service("GuiService")._props.TopbarInset = roblox.Rect.new(shot.bar or 164, 0, size[1], 58)
	local client = "StarterPlayer/StarterPlayerScripts/Client/"
	local State = h:find(client .. "State", env)
	State.me, State.world = fake(h, function(path)
		return h:shared(path, env)
	end)
	if shot[3] then
		shot[3](State.me, State.world, h, function(path)
			return h:shared(path, env)
		end)
	end
	local name = shot[1]
	if
		name:find("^premium_")
		or name:find("live")
		or name == "film"
		or name:find("robux")
		or name:find("^all_shop")
	then
		local Shop = h:shared("Config/Shop", env)
		h.robux = {}
		for n, list in { Shop.passes, Shop.products } do
			for i, item in list do
				item.id = n * 1000 + i
				h.robux[item.id] = item.robux
			end
		end
	end
	local sheets = h:shared("Config/Pictures", env).sheets
	for i in sheets do
		sheets[i] = if sheets[i] > 0 then i else 0 -- the uploaded ones; the rest is drawn live, as in the game
	end
	State.ready = true
	local UI = h:find(client .. "Controllers/UIController", env)
	env.spawn(UI.Init)
	env.spawn(UI.Start)
	h:advance(0.5)
	local w = {
		h = h,
		player = player,
		env = env,
		scroll = function(layer, y)
			local list = player.PlayerGui[layer]:FindFirstChildWhichIsA("ScrollingFrame", true)
			list.CanvasPosition = roblox.Vector2.new(0, y)
		end,
		State = State,
		renderer = function()
			return h:find(client .. "Controllers/BuildingRenderer", env)
		end,
		placement = function()
			return h:find(client .. "Controllers/PlacementController", env)
		end,
		tutorial = function()
			return h:find(client .. "Controllers/TutorialController", env)
		end,
		offers = function()
			return h:find(client .. "Controllers/PassController", env)
		end,
		tips = function()
			return h:find(client .. "Controllers/TipsController", env)
		end,
		guide = function()
			return h:find(client .. "UI/Guide", env)
		end,
		Bridge = h:find(client .. "Bridge", env),
		welcome = function(summary)
			summary.goods = summary.goods or {}
			h:find(client .. "Controllers/UIController", env).welcome(summary)
		end,
		effect = function(name, data)
			env.spawn(function()
				h:shared("Net")
			end)
			Net.fire(player, "Effect", name, data)
		end,
	}
	shot[2](w)
	local film = shot[4]
	h:advance(if film or shot.exact then 0.02 else 3, 1 / 30)
	local count = if film then film[1] else 1
	local frames, at = if type(count) == "function" then count(w) else count, 0
	function w.frame()
		at += 1
		if film and at <= frames then
			film[2](w, at)
			h:advance(film[3] or 1 / 30, if film[3] then 0.05 else 1 / 60)
		end
		return at <= frames
	end
	return w
end

local function export()
	local shots, seen = {}, {}
	for _, size in SIZES do
		for _, shot in SHOTS do
			if not wanted(shot[1]) or filter == "" and shot[1]:find("^all_") and not bare then
				continue
			end
			local fine, w = pcall(stage, shot, size)
			if not fine then
				print(`{shot[1]}: {w}`)
				continue
			end
			local i = 0
			while w.frame() do
				i += 1
				local guis = {}
				for _, gui in w.player.PlayerGui:GetChildren() do
					if not gui:IsA("BillboardGui") then -- those belong in the world
						local tree = visit(gui, bare)
						local text = if bare then size[1] .. serde.encode("json", tree) else ""
						if not bare or not seen[text] then -- the interface behind a window is checked once
							seen[text] = true
							table.insert(guis, tree)
						end
					end
				end
				local name = if shot[4]
					then string.format("%s%03d_%d", shot[1], i, size[1])
					else `{shot[1]}_{size[1]}`
				table.insert(
					shots,
					{ name = name, width = size[1], height = size[2], touch = size[3], guis = guis }
				)
			end
			for _, e in w.h.errors do
				print(`{shot[1]}: {e}`)
			end
		end
	end
	fs.writeFile(out, serde.encode("json", shots))
	print(`{#shots} shots`)
end
if out and out:find("%.json$") then
	export()
end
return { list = SHOTS, stage = stage } -- for tests/integration/reading.spec
