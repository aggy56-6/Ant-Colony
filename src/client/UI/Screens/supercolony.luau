--!strict
local UI = script.Parent.Parent
local Window = require(UI.Window)
local Tabs = UI.Supercolony

local builders: { [string]: (Window.Context) -> () } = {
	home = require(Tabs.Home),
	members = require(Tabs.Members),
	perks = require(Tabs.Perks),
	quests = require(Tabs.Quests),
	find = require(Tabs.Find),
}

return {
	title = "Supercolony",
	icon = "supercolony",
	width = 1140,
	tabs = {
		{ id = "home", label = "Council", icon = "supercolony", tone = "plum" },
		{ id = "members", label = "Members", icon = "worker", tone = "honey" },
		{ id = "perks", label = "Perks", icon = "research", tone = "leaf" },
		{ id = "quests", label = "Quests", icon = "gift", tone = "berry" },
		{ id = "find", label = "Rankings", icon = "mandibles", tone = "dew" },
	},
	build = function(ctx: Window.Context)
		builders[ctx.tab](ctx)
	end,
} :: Window.Screen
