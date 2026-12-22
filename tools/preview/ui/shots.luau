-- lune run tools/preview/ui/shots <out.json> [name patterns, comma separated] [WxH]
-- Boots the real UI controllers on made-up state and exports one tree per screen.
-- Then: node tools/preview/ui/render.mjs <out.json> <out dir>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Harness = require("../../../tests/harness")
local fake = require("./state")
local visit = require("./tree")(Harness)

local out, filter, only = process.args[1], process.args[2] or "", process.args[3]
local SIZES = { { 1920, 1080 }, { 812, 375 } }
if only then
	local w, h = only:match("(%d+)x(%d+)")
	SIZES = { { tonumber(w), tonumber(h) } }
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
	for i, name in { "Rowan_22", "pixelbee", "KoalaKing", "a_very_long_display_name", "Fern" } do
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
local function rivals(w)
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
			id = "g" .. i,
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
	w.Bridge.open:Fire("supercolony", "find")
end

-- The middle of the first visible button with this name or text, for pointer events
local function find(player, layer, text)
	for _, d in player.PlayerGui[layer]:GetDescendants() do
		if (d:IsA("TextButton") and d.Name == text) or (d:IsA("TextLabel") and d.Text == text) then
			return if d:IsA("TextButton") then d else d:FindFirstAncestorWhichIsA("TextButton") or d.Parent
		end
	end
	error("nothing called " .. text)
end

-- name, action, state tweak, film: { frames, what happens at each frame }
local SHOTS = {
	{
		"loading",
		function(w)
			w.h:shared("Net", w.env)
			w.env.spawn(w.env.load(w.h:service("ReplicatedFirst"):FindFirstChild("Loading", true)))
			w.h:advance(8, 1 / 30)
		end,
	},
	{ "hud", function() end },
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
			me.research = { done = {}, active = {} }
			world.nightMarket.open = false
		end,
	},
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
	{ "shop_codes", screen("shop", "codes") },
	{ "sell", screen("sell") },
	{
		"sell_auto",
		screen("sell", "auto"),
		function(me)
			me.passes.auto_sell = true
			me.settings.autoSellAt = 1.2
		end,
	},
	{ "inventory", screen("inventory") },
	{ "colony_map", screen("colony", "pebble_1") },
	{ "colony_armies", screen("colony", "armies") },
	{ "colony_digs", screen("colony", "digs") },
	{ "research", screen("research") },
	{ "research_swarm", screen("research", "Swarm") },
	{ "queens", screen("queens") },
	{ "queens_mine", screen("queens", "queens") },
	{
		"queens_reveal",
		function(w)
			w.effect("queenRoll", { id = "aurora", duplicate = false, amber = 0 })
			w.h:advance(5)
		end,
	},
	{ "craft", screen("craft") },
	{ "quests", screen("quests") },
	{ "settings", screen("settings") },
	{ "settings_flag", screen("settings", "colony") },
	{ "premium", screen("premium") },
	{ "premium_deals", live("premium", "deals") },
	{ "premium_boosts", live("premium", "boosts"), boosted },
	{ "premium_sugar", live("premium", "sugar") },
	{ "premium_amber", live("premium", "amber") },
	{ "premium_passes", live("premium", "passes") },
	{ "shop_robux", live("shop", "barracks") },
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
	{ "live_research", live("research") },
	{ "nightMarket", screen("nightMarket") },
	{ "allies", screen("allies") },
	{ "supercolony", screen("supercolony"), belong },
	{ "supercolony_none", screen("supercolony") },
	{ "supercolony_members", screen("supercolony", "members"), belong },
	{ "supercolony_perks", screen("supercolony", "perks"), belong },
	{ "supercolony_quests", screen("supercolony", "quests"), belong },
	{ "supercolony_find", rivals },
	{ "daily", screen("daily") },
	{ "index", screen("index") },
	{
		"building_forager",
		function(w)
			w.Bridge.selected:Fire("4")
		end,
	},
	{
		"building_barracks",
		function(w)
			w.Bridge.selected:Fire("7")
		end,
	},
	{
		"offline",
		function(w)
			w.effect("offline", {
				seconds = 5400,
				materials = { berry = 5200, honeydew = 1800 },
				waiting = { crumbs = 900 },
				built = { pebble_mine = 1 },
				research = { "swarm_1" },
				amber = 4,
			})
		end,
	},
}

local function wanted(name)
	for pattern in filter:gmatch("[^,]+") do
		if name:find(pattern) then
			return true
		end
	end
	return filter == ""
end

local shots = {}
for _, size in SIZES do
	for _, shot in SHOTS do
		if not wanted(shot[1]) then
			continue
		end
		local h = Harness.new({ motion = true, viewport = roblox.Vector2.new(size[1], size[2]) })
		local player = h:join("Maple", 1)
		local Net = h:shared("Net")
		h:env("server").spawn(function()
			Net.handle("Ready", function()
				return true
			end)
		end)
		local env = h:env("client", player)
		h:service("UserInputService")._props.TouchEnabled = size[1] < 1100
		h:service("UserInputService")._props.KeyboardEnabled = size[1] >= 1100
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
		if
			shot[1]:find("^premium_")
			or shot[1]:find("live")
			or shot[1] == "film"
			or shot[1]:find("robux")
		then
			local Shop = h:shared("Config/Shop", env)
			for _, list in { Shop.passes, Shop.products } do
				for _, item in list do
					item.id = 1
				end
			end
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
			Bridge = h:find(client .. "Bridge", env),
			effect = function(name, data)
				env.spawn(function()
					h:shared("Net")
				end)
				Net.fire(player, "Effect", name, data)
			end,
		}
		shot[2](w)
		h:advance(if shot[4] then 0.02 else 3, 1 / 30)
		for _, e in h.errors do
			print(`{shot[1]}: {e}`)
		end
		local film = shot[4]
		for i = 1, if film then film[1] else 1 do
			if film then
				film[2](w, i)
				h:advance(1 / 30, 1 / 60)
			end
			local guis = {}
			for _, gui in player.PlayerGui:GetChildren() do
				table.insert(guis, visit(gui))
			end
			local name = if film
				then string.format("%s%03d_%d", shot[1], i, size[1])
				else `{shot[1]}_{size[1]}`
			table.insert(shots, { name = name, width = size[1], height = size[2], guis = guis })
		end
	end
end
fs.writeFile(out, serde.encode("json", shots))
print(`{#shots} shots`)
