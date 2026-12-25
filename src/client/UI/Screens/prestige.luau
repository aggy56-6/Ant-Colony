--!strict
-- Starting over by choice: how far it is, what stays, what goes and what the next level gives. The button wants to be held,
-- and then asks once more.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Config = require(Shared.Config.Prestige)
local Prestige = require(Shared.Logic.Prestige)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local KeepPicker = require(UI.KeepPicker)
local Lesson = require(UI.Lesson)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 12
local HEAD = 46 -- the title of a column
type Line = { icon: string, text: string }

local function kept(): { Line }
	local gifts = 0
	for _, count in Prestige.stays(State.me) do
		gifts += count
	end
	return {
		{ icon = "research", text = "All your skills" },
		{ icon = "queens", text = "Queens and crowns" },
		{ icon = "amber", text = "Amber and boosts" },
		{ icon = "robux", text = "Passes, badges, clan" },
		{ icon = "stash", text = `Paid and gift buildings: {gifts}` },
	}
end
local LOST: { Line } = {
	{ icon = "sugar", text = "Sugar and goods" },
	{ icon = "home", text = "All other buildings" },
	{ icon = "shovel", text = "Land you bought" },
	{ icon = "soldier", text = "Soldiers and forts" },
	{ icon = "craft", text = "Workshop and its levels" },
}

local function build(ctx: Window.Context)
	local foot = View.touch + 10
	local top = if View.compact then 78 else 96
	local height = ctx.height - top - foot - GAP
	local wide = math.floor((ctx.width - GAP * 2) * 0.36)
	local side = math.floor((ctx.width - GAP * 2 - wide) / 2)

	local title = Ui.title("", 34, "gold", {
		Size = UDim2.new(1, 0, 0, 38),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	}, 4)
	local bar = Ui.bar(Theme.tones.honey.face, {
		Name = "Way",
		Position = UDim2.fromOffset(6, 40),
		Size = UDim2.new(1, -12, 0, top - 40 - GAP),
		Parent = ctx.body,
	}, 24)

	local function column(name: string, tone: string, x: number, width: number): Frame
		local card =
			Art.banner({ width = width, height = height, tone = tone, lightAt = Vector2.new(0.5, 0.4) })
		card.Position = UDim2.fromOffset(x, top)
		card.Parent = ctx.body
		Ui.fit(name, 30, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, HEAD - 8),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 3.5)
		return card
	end
	local function lines(card: Frame, list: { Line }, width: number)
		local step = math.floor((height - HEAD - 8) / #list)
		local size = math.min(step - 4, 52)
		for i, line in list do
			local y = HEAD + (i - 1) * step
			Icons.at(line.icon, size, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(10, y + step / 2),
				ZIndex = 4,
				Parent = card,
			})
			Ui.fit(line.text, 24, {
				Position = UDim2.fromOffset(size + 18, y),
				Size = UDim2.fromOffset(width - size - 28, step),
				TextWrapped = true,
				ZIndex = 4,
				Parent = card,
			}, 3)
		end
	end
	lines(column("You keep", "leaf", 0, side), kept(), side)
	lines(column("Starts over", "berry", side + GAP, side), LOST, side)

	local level = State.me.prestige.level
	local gain = column(`Prestige {level + 1}`, "plum", (side + GAP) * 2, wide)
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.floor((height - HEAD - 8) / #now)
	local pic = math.min(step - 2, 46)
	for i, perk in now do
		local y = HEAD + (i - 1) * step
		Icons.at(perk.icon, pic, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(10, y + step / 2),
			ZIndex = 4,
			Parent = gain,
		})
		local left = pic + 18
		local room = wide - left - 12
		local function cell(text: string, x: number, width: number, color: Color3, right: boolean)
			Ui.fit(text, 23, {
				Position = UDim2.fromOffset(left + x, y),
				Size = UDim2.fromOffset(width, step),
				TextColor3 = color,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				ZIndex = 4,
				Parent = gain,
			}, 3)
		end
		cell(perk.name, 0, room * 0.5, Theme.white, false)
		cell(perk.value, room * 0.5, room * 0.2, Theme.textDim, true)
		cell("→", room * 0.71, room * 0.08, Theme.textDim, true)
		cell(next[i].value, room * 0.79, room * 0.21, Theme.good, true)
	end

	local function ask(keep: string?)
		Bridge.ask:Fire({
			title = "Prestige now?",
			icon = "prestige",
			text = "Your Sugar, land and buildings start over. This can't be undone!",
			yes = "Prestige!",
			tone = "honey",
			onYes = function()
				Actions.send(nil, nil, "Prestige", keep)
			end,
		})
	end
	local button: Ui.Button? = nil
	local shown: boolean? = nil
	local function paint()
		local me = State.me
		local earned, need = Prestige.earned(me), Prestige.need(me.prestige.level)
		local ready = Prestige.ready(me)
		title.Text = if ready
			then "Your colony is ready to prestige!"
			else `Sell goods for {Format.short(need)} Sugar`
		bar.set(earned / need, `{Format.short(math.min(earned, need))} / {Format.short(need)}`)
		if ready == shown then
			return
		end
		shown = ready
		if button then
			button.root:Destroy()
		end
		local made = Ui.button(if ready then "Hold to prestige" else "Not yet", "honey", {
			Name = if ready then "Glint" else "Wait",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(420, View.touch),
			TextSize = 32,
			Parent = ctx.body,
		}, function() end)
		made.setEnabled(ready)
		button = made
		if ready then
			local hold: (boolean) -> ()
			hold = Lesson.holding(made, function()
				if KeepPicker.needed() then
					Ui.clear(ctx.body) -- `shown` stays, so nothing is drawn over the picker
					KeepPicker.build(ctx, ask, function()
						ctx.select(ctx.tab)
					end)
					return
				end
				ask()
				shown = nil -- a fresh button, should they say no
				paint()
			end, Config.HOLD)
			hold(true)
		end
	end
	ctx.observe("me.stats.earn", paint)
end

return {
	title = "Prestige",
	icon = "prestige",
	width = 1100,
	height = 660,
	build = build,
} :: Window.Screen
