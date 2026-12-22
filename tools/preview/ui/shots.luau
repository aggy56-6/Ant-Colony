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
-- name, action, state tweak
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
	{ "premium_amber", screen("premium", "amber") },
	{ "nightMarket", screen("nightMarket") },
	{ "allies", screen("allies") },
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
			shot[3](State.me, State.world)
		end
		State.ready = true
		local UI = h:find(client .. "Controllers/UIController", env)
		env.spawn(UI.Init)
		env.spawn(UI.Start)
		h:advance(0.5)
		shot[2]({
			h = h,
			env = env,
			Bridge = h:find(client .. "Bridge", env),
			effect = function(name, data)
				env.spawn(function()
					h:shared("Net")
				end)
				Net.fire(player, "Effect", name, data)
			end,
		})
		h:advance(3, 1 / 30)
		for _, e in h.errors do
			print(`{shot[1]}: {e}`)
		end
		local guis = {}
		for _, gui in player.PlayerGui:GetChildren() do
			table.insert(guis, visit(gui))
		end
		table.insert(shots, { name = `{shot[1]}_{size[1]}`, width = size[1], height = size[2], guis = guis })
	end
end
fs.writeFile(out, serde.encode("json", shots))
print(`{#shots} shots`)
