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
	local room = ctx.width - 24
	local across = math.max(2, math.floor((room + GAP) / (least + GAP)))
	local rows = math.ceil(count / across)
	return Ui.frame({
		LayoutOrder = order,
		Size = UDim2.new(1, -4, 0, rows * (View.touch + GAP)),
		Parent = parent,
	}, { Ui.grid(UDim2.fromOffset(math.floor((room + GAP) / across) - GAP, View.touch), GAP) })
end

-- A box to type in, with buttons that send what it says.
local function line(
	ctx: Window.Context,
	parent: Instance,
	order: number,
	hint: string,
	sends: { { text: string, tone: string, what: string } }
)
	local wide = 190
	local row = Ui.frame({ LayoutOrder = order, Size = UDim2.new(1, -4, 0, View.touch), Parent = parent })
	local box = Ui.input(hint, { Size = UDim2.new(1, -#sends * (wide + GAP), 1, 0), Parent = row })
	for i, send in sends do
		Ui.button(send.text, send.tone, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -(#sends - i) * (wide + GAP), 0, 0),
			Size = UDim2.new(0, wide, 1, 0),
			Parent = row,
		}, function(button)
			if box.Text == "" then
				button.shake()
				return
			end
			ask(button, send.what, box.Text)
		end)
	end
end

local function player(ctx: Window.Context)
	local list = sheet(ctx)
	local here = Players:GetPlayers() :: { any }
	local names = buttons(ctx, list, 1, #here, 230)
	for i, one in here do
		local on = one == target()
		Ui.button(if one == me() then "Me" else one.DisplayName, if on then "leaf" else "bark", {
			Name = "Player_" .. one.UserId,
			LayoutOrder = i,
			Parent = names,
		}, function()
			chosen = one.UserId
			Bridge.open:Fire("admin", "player")
		end)
	end
	line(ctx, list, 2, "How much? 500, 20k, 5m", {
		{ text = "Give Sugar", tone = "honey", what = "sugar" },
		{ text = "Give Amber", tone = "honey", what = "amber" },
	})
	line(ctx, list, 3, "Building, like Seed Mill", { { text = "Give it", tone = "honey", what = "item" } })
	local mine = target() == me()
	local all: { { text: string, tone: string, what: string, detail: string?, sure: string? } } = {
		{ text = "All land", tone = "leaf", what = "land" },
		{ text = "All skills", tone = "leaf", what = "learn" },
		{ text = "Instant digging", tone = "leaf", what = "rush" },
		{ text = "Drop Amber", tone = "leaf", what = "drop" },
		{ text = "Games ready", tone = "leaf", what = "games" },
		{
			text = "Prestige",
			tone = "berry",
			what = "prestige",
			sure = "The plot, the Sugar and the soldiers start over. Rewards for it are kept.",
		},
		{ text = "Shield 30 min", tone = "dew", what = "shield", detail = "30" },
		{ text = "Shield off", tone = "dew", what = "shield", detail = "off" },
		{ text = "Raid", tone = "plum", what = "bots", detail = "raid" },
		{ text = "Big raid", tone = "plum", what = "bots", detail = "push" },
	}
	if mine then
		table.insert(all, {
			text = "Start over",
			tone = "berry",
			what = "fresh",
			sure = "Your whole colony will be gone when you leave. This can't be undone!",
		})
	else
		table.insert(all, { text = "Go to them", tone = "dew", what = "visit" })
		table.insert(all, { text = "Bring here", tone = "dew", what = "bring" })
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
		Ui.button(one.text, one.tone, { Name = one.what, LayoutOrder = i, Parent = grid }, function(button)
			if not one.sure then
				ask(button, one.what, one.detail)
				return
			end
			local overlay = me():FindFirstChild("PlayerGui") :: any
			Popups.confirm(overlay.Overlay.Root, {
				title = "Are you sure?",
				text = one.sure,
				icon = "settings",
				yes = one.text,
				tone = "berry",
				onYes = function()
					ask(nil, one.what, one.detail)
				end,
			})
		end)
	end
end

local function server(ctx: Window.Context)
	local list = sheet(ctx)
	Ui.fit("Message", 28, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 32), Parent = list }, 3)
	line(ctx, list, 2, "What do you want to say?", {
		{ text = "This server", tone = "leaf", what = "say" },
		{ text = "All servers", tone = "berry", what = "sayall" },
	})
	Ui.fit("Start an event", 28, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 32), Parent = list }, 3)
	local events = buttons(ctx, list, 4, #Events.list + 1, 230)
	for i, def in Events.list do
		Ui.button(def.name, "honey", { Name = def.id, LayoutOrder = i, Parent = events }, function(button)
			ask(button, "event", def.id)
		end)
	end
	Ui.button("Stop event", "berry", { Name = "stop", LayoutOrder = 99, Parent = events }, function(button)
		ask(button, "event", "stop")
	end)
	Ui.fit("Wild colonies", 28, { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 32), Parent = list }, 3)
	local wild = buttons(ctx, list, 6, 5, 150)
	for i, one in { { "Automatic", "auto" }, { "None", "0" }, { "1", "1" }, { "2", "2" }, { "3", "3" } } do
		Ui.button(
			one[1],
			"plum",
			{ Name = "wild_" .. one[2], LayoutOrder = i, Parent = wild },
			function(button)
				ask(button, "bots", one[2])
			end
		)
	end
end

return {
	title = "Owner console",
	icon = "settings",
	width = 1080,
	tabs = {
		{ id = "player", label = "Players", icon = "worker", tone = "leaf", sign = "+" },
		{ id = "server", label = "Server", icon = "home", tone = "berry", sign = "•" },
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
