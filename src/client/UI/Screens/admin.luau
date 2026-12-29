--!strict
-- The owner's console, opened from Settings. It only sends wishes: AdminService checks every one of them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Events = require(Shared.Config.Events)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Popups = require(UI.Popups)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 10
local chosen: number? = nil -- user id, kept while the window is closed

local function me(): Player
	return Players.LocalPlayer :: Player
end
local function target(): Player
	return (if chosen then Players:GetPlayerByUserId(chosen :: any) :: any else nil) or me()
end

local function ask(button: Ui.Button?, what: string, detail: string?)
	Actions.send(button, function(text)
		Bridge.sound:Fire("reward")
		Bridge.toast:Fire("good", if type(text) == "string" then text else "Done")
	end, "Admin", what, tostring(target().UserId), detail)
end

-- What each wish is about
local PICTURES: { [string]: string } = {
	sugar = "sugar",
	amber = "amber",
	item = "shovel",
	land = "flag",
	learn = "research",
	rush = "shovel",
	drop = "amber",
	games = "trophy",
	prestige = "prestige",
	shield = "shield",
	bots = "swarm",
	fresh = "no",
	reset = "no",
	spectate = "night",
	visit = "speed",
	bring = "worker",
	kick = "no",
	ban = "lock",
	say = "home",
	sayall = "supercolony",
}
local EVENTS: { [string]: string } = {
	rain = "dew",
	bloom = "flower",
	drought = "event",
	termites = "mandibles",
	mantis = "soldier",
	wasps = "swarm",
	digging = "shovel",
	lucky = "shop",
	helpers = "worker",
	sugar = "sugar",
	shower = "amber",
}
local function pictured(button: Ui.Button, icon: string, tone: string?)
	Art.face(button, icon, tone, 38).setTint(tone or Art.toneOf(icon))
end

local function sheet(ctx: Window.Context): ScrollingFrame
	return Ui.scroll({ Parent = ctx.body }, { Ui.list("y", GAP), Ui.pad(4, 8, 8, 4) })
end

-- As many buttons side by side as fit.
local function buttons(
	ctx: Window.Context,
	parent: Instance,
	order: number,
	count: number,
	least: number
): Frame
	local room = ctx.width - 44
	local across = math.max(2, math.floor((room + GAP) / (least + GAP)))
	local rows = math.ceil(count / across)
	return Ui.frame({
		LayoutOrder = order,
		Size = UDim2.new(1, -4, 0, rows * (View.touch + GAP)),
		Parent = parent,
	}, { Ui.grid(UDim2.fromOffset(math.floor((room + GAP) / across) - GAP, View.touch), GAP) })
end

local function confirm(text: string, yes: string, go: () -> ())
	local overlay = me():FindFirstChild("PlayerGui") :: any
	Popups.confirm(overlay.Overlay.Root, {
		title = "Are you sure?",
		text = text,
		icon = "settings",
		yes = yes,
		tone = "berry",
		onYes = go,
	})
end

-- A box to type in, with buttons that send what it says.
local function line(
	ctx: Window.Context,
	parent: Instance,
	order: number,
	hint: string,
	sends: { { text: string, tone: string, what: string, sure: ((string) -> string)? } }
)
	local wide = 190
	local under = View.upright and #sends > 1 -- the box needs the whole line then
	local tall = if under then View.touch * 2 + GAP else View.touch
	local row = Ui.frame({ LayoutOrder = order, Size = UDim2.new(1, -4, 0, tall), Parent = parent })
	local box = Ui.input(hint, {
		Size = UDim2.new(1, if under then 0 else -#sends * (wide + GAP), 0, View.touch),
		Parent = row,
	})
	for i, send in sends do
		local button = Ui.button(send.text, send.tone, {
			AnchorPoint = Vector2.new(1, 0),
			Position = if under
				then UDim2.new(i / #sends, 0, 0, View.touch + GAP)
				else UDim2.new(1, -(#sends - i) * (wide + GAP), 0, 0),
			Size = if under
				then UDim2.new(1 / #sends, if i > 1 then -GAP else 0, 0, View.touch)
				else UDim2.fromOffset(wide, View.touch),
			Parent = row,
		}, function(button)
			if box.Text == "" then
				button.shake()
				return
			end
			local typed = box.Text
			if send.sure then
				confirm(send.sure(typed), send.text, function()
					ask(button, send.what, typed)
				end)
			else
				ask(button, send.what, typed)
			end
		end)
		pictured(button, PICTURES[send.what])
	end
end

local function reset(ctx: Window.Context, list: Instance, order: number)
	Art.section("Make somebody a new player", nil, { LayoutOrder = order, Parent = list })
	line(ctx, list, order + 1, "Their username, here or not", {
		{
			text = "Reset",
			tone = "berry",
			what = "reset",
			sure = function(name)
				return `Everything {name} has will be gone, things bought with Robux too. This can't be undone!`
			end,
		},
	})
end

local function player(ctx: Window.Context)
	local list = sheet(ctx)
	local here = Players:GetPlayers() :: { any }
	local names = buttons(ctx, list, 1, #here, 230)
	for i, one in here do
		local on = one == target()
		local button = Ui.button(
			if one == me() then "Me" else one.DisplayName,
			if on then "leaf" else "bark",
			{
				Name = "Player_" .. one.UserId,
				LayoutOrder = i,
				Parent = names,
			},
			function()
				chosen = one.UserId
				Bridge.open:Fire("admin", "player")
			end
		)
		pictured(button, "worker")
	end
	line(ctx, list, 2, "How much? 500, 20k, 5m", {
		{ text = "Give Sugar", tone = "bark", what = "sugar" },
		{ text = "Give Amber", tone = "bark", what = "amber" },
	})
	line(ctx, list, 3, "Building, like Seed Mill", { { text = "Give it", tone = "bark", what = "item" } })
	local mine = target() == me()
	local all: { { text: string, tone: string, what: string, detail: string?, sure: string? } } = {
		{ text = "All land", tone = "bark", what = "land" },
		{ text = "All skills", tone = "bark", what = "learn" },
		{ text = "Instant digging", tone = "bark", what = "rush" },
		{ text = "Drop Amber", tone = "bark", what = "drop" },
		{ text = "Games ready", tone = "bark", what = "games" },
		{
			text = "Prestige",
			tone = "berry",
			what = "prestige",
			sure = "The plot, the Sugar and the soldiers start over. Rewards for it are kept.",
		},
		{ text = "Shield 30 min", tone = "bark", what = "shield", detail = "30" },
		{ text = "Shield off", tone = "bark", what = "shield", detail = "off" },
		{ text = "Raid", tone = "bark", what = "bots", detail = "raid" },
		{ text = "Big raid", tone = "bark", what = "bots", detail = "push" },
	}
	if mine then
		table.insert(all, {
			text = "Start over",
			tone = "berry",
			what = "fresh",
			sure = "Your whole colony will be gone when you leave. This can't be undone!",
		})
	else
		table.insert(all, 1, { text = "Watch screen", tone = "leaf", what = "spectate" })
		table.insert(all, { text = "Go to them", tone = "bark", what = "visit" })
		table.insert(all, { text = "Bring here", tone = "bark", what = "bring" })
		table.insert(all, {
			text = "Kick",
			tone = "berry",
			what = "kick",
			sure = `Remove {target().DisplayName} from this server? They can join again.`,
		})
		table.insert(all, {
			text = "Ban 7 days",
			tone = "berry",
			what = "ban",
			sure = `{target().DisplayName} won't be able to play for 7 days.`,
		})
	end
	local grid = buttons(ctx, list, 4, #all, 200)
	for i, one in all do
		local place: Ui.Props = { Name = one.what, LayoutOrder = i, Parent = grid }
		local wish = Ui.button(one.text, one.tone, place, function(button)
			if not one.sure then
				ask(button, one.what, one.detail)
				return
			end
			confirm(one.sure, one.text, function()
				ask(nil, one.what, one.detail)
			end)
		end)
		pictured(wish, PICTURES[one.what])
	end
	reset(ctx, list, 5)
end

local function server(ctx: Window.Context)
	local list = sheet(ctx)
	Art.section("Message", nil, { LayoutOrder = 1, Parent = list })
	line(ctx, list, 2, "What do you want to say?", {
		{ text = "This server", tone = "bark", what = "say" },
		{ text = "All servers", tone = "berry", what = "sayall" },
	})
	Art.section("Start an event", nil, { LayoutOrder = 3, Parent = list })
	local events = buttons(ctx, list, 4, #Events.list + 1, 230)
	for i, def in Events.list do
		local place: Ui.Props = { Name = def.id, LayoutOrder = i, Parent = events }
		local start = Ui.button(def.name, "bark", place, function(button)
			ask(button, "event", def.id)
		end)
		pictured(start, EVENTS[def.id] or "event")
	end
	local stop = Ui.button(
		"Stop event",
		"berry",
		{ Name = "stop", LayoutOrder = 99, Parent = events },
		function(button)
			ask(button, "event", "stop")
		end
	)
	pictured(stop, "no")
	Art.section("Wild colonies", nil, { LayoutOrder = 5, Parent = list })
	local wild = buttons(ctx, list, 6, 5, 150)
	for i, one in { { "Automatic", "auto" }, { "None", "0" }, { "1", "1" }, { "2", "2" }, { "3", "3" } } do
		local wild_ = Ui.button(
			one[1],
			"bark",
			{ Name = "wild_" .. one[2], LayoutOrder = i, Parent = wild },
			function(button)
				ask(button, "bots", one[2])
			end
		)
		pictured(wild_, "home", if i == 2 then "stone" else "berry")
	end
end

return {
	title = "Owner console",
	icon = "settings",
	width = 1080,
	tabs = {
		{ id = "player", label = "Players", icon = "worker" },
		{ id = "server", label = "Server", icon = "home" },
	},
	build = function(ctx: Window.Context)
		if not State.me.derived.admin then
			Ui.body("Only the owner of the game can use this.", 28, { Parent = ctx.body })
		elseif ctx.tab == "server" then
			server(ctx)
		else
			player(ctx)
		end
	end,
} :: Window.Screen
