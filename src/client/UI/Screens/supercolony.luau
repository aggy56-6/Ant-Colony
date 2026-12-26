--!strict
local UI = script.Parent.Parent
local Window = require(UI.Window)
local Tabs = UI.Supercolony

local builders: { [string]: (Window.Context) -> () } = {
	home = require(Tabs.Home),
	trophies = require(Tabs.Trophies),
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
		{ id = "home", label = "Council", icon = "supercolony" },
		{ id = "trophies", label = "Trophies", icon = "trophy" },
		{ id = "members", label = "Members", icon = "worker" },
		{ id = "perks", label = "Perks", icon = "research" },
		{ id = "quests", label = "Quests", icon = "gift" },
		{ id = "find", label = "Rankings", icon = "queens" },
	},
	build = function(ctx: Window.Context)
		builders[ctx.tab](ctx)
	end,
} :: Window.Screen
