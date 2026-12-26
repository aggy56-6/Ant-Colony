--!strict
-- "The Ant Games are ready!", "Your group gift is ready!": a small dark card over the ground, where tips appear too,
-- with the way there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Minigames = require(ReplicatedStorage.Shared.Config.Minigames)
local Clock = require(ReplicatedStorage.Shared.Util.Clock)
local Actions = require(script.Parent.Actions)
local Bridge = require(script.Parent.Parent.Bridge)
local State = require(script.Parent.Parent.State)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Notice = { leave: () -> () }
export type News = {
	name: string,
	title: string,
	hint: string,
	prize: string,
	icon: string,
	tone: string,
	travel: (Ui.Button?, (() -> ())?) -> (), -- the way there
}
local GamesNotice = {}
local LEAVE = 0.18

-- How many runs are to be had now, and whether that is everything there is for this player.
function GamesNotice.ready(): (number, boolean)
	if not Minigames.unlocked(State.me) then
		return 0, false
	end
	local open, all = Minigames.runs(State.me.minigames.ready, State.me.queens.owned, Clock.now())
	return open, open == all
end

-- Takes the avatar to the mound and opens the menu there.
function GamesNotice.travel(button: Ui.Button?, arrived: (() -> ())?)
	Actions.send(button, function()
		Bridge.sound:Fire("travel")
		Bridge.open:Fire("games")
		if arrived then
			arrived()
		end
	end, "Teleport", "trial")
end

GamesNotice.GAMES = {
	name = "GamesNotice",
	title = `The {Minigames.NAME} are ready!`,
	hint = "Play and win prizes!",
	prize = "Then spin the wheel!",
	icon = "trial",
	tone = "honey",
	travel = GamesNotice.travel,
} :: News
GamesNotice.OPENED = {
	name = "OpenedNotice",
	title = `{Minigames.NAME} unlocked!`,
	hint = `You have {Minigames.POWER} Power!`,
	prize = "Play and win prizes!",
	icon = "trial",
	tone = "honey",
	travel = GamesNotice.travel,
} :: News
GamesNotice.GIFT = {
	name = "GiftNotice",
	title = "Your group gift is ready!",
	hint = "It waits beside your gate.",
	prize = "Free, every 30 minutes!",
	icon = "gift",
	tone = "berry",
	travel = function(button, arrived)
		Actions.send(button, function()
			Bridge.sound:Fire("travel")
			Bridge.open:Fire(nil)
			if arrived then
				arrived()
			end
		end, "Teleport", "gift")
	end,
} :: News

function GamesNotice.show(layer: Frame, news: News, done: () -> ()): Notice
	local compact = View.compact
	local tall = if compact then 82 else 98
	local wide = if compact then 520 else 600
	local cross = if compact then View.touch else 44 -- the area to tap; the mark itself is small
	local go = if compact then 156 else 184
	local root = Ui.frame({
		Name = news.name,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, View.dock),
		Size = UDim2.fromOffset(wide, tall),
	})
	local pop = Instance.new("UIScale")
	pop.Parent = root
	local left = tall + 14
	local prize = Ui.label(news.prize, 20, {
		Name = "Prize",
		Position = UDim2.fromOffset(left, tall / 2 + 17),
		Size = UDim2.new(1, -left - go - cross - 8, 0, 26),
		TextColor3 = Theme.amber,
		Visible = not compact, -- two lines are enough there
		ZIndex = 3,
	})
	local plate = Ui.frame({
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	}, {
		Ui.slab(Theme.ink, 7) :: any,
		Ui.slab(Theme.tones.plum.lip, 5, { -- the hole the host stands in
			Name = "Den",
			Position = UDim2.fromOffset(5, 5),
			Size = UDim2.fromOffset(tall - 4, tall - 10),
		}),
		Ui.fit(news.title, 27, {
			Name = "Title",
			Position = UDim2.fromOffset(left, tall / 2 - (if compact then 34 else 43)),
			Size = UDim2.new(1, -left - go - cross - 8, 0, 34),
			ZIndex = 3,
		}),
		Ui.fit(news.hint, 21, {
			Name = "Hint",
			Position = UDim2.fromOffset(left, tall / 2 + (if compact then 2 else -10)),
			Size = UDim2.new(1, -left - go - cross - 8, 0, 26),
			TextColor3 = Theme.white,
			ZIndex = 3,
		}),
		prize,
	})
	-- the host, or the present, looks out over the edge
	local size = tall + 22
	Icons.view(news.icon, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0, tall / 2 + 2, 1, -2),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
		Parent = plate,
	}, 0.08)
	local spring = Motion.spring(root, 1, 2.8, 0.5, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	local gone = false
	local function leave()
		if gone then
			return
		end
		gone = true
		if Motion.still() then
			root:Destroy()
			return
		end
		spring.to(0)
		task.delay(LEAVE, function()
			root:Destroy()
		end)
	end
	Ui.button("Teleport", "leaf", {
		Name = "Go",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -cross + 2, 0.5, 0),
		Size = UDim2.fromOffset(go, if compact then View.touch else 56),
		TextSize = 29,
		ZIndex = 3,
		Parent = plate,
	}, function(button)
		news.travel(button, done)
	end)
	local close, mark = Ui.pressable({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(cross, cross),
		ZIndex = 3,
		Parent = plate,
	}, done)
	Ui.label("x", 26, {
		Size = UDim2.fromScale(1, 0.92),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = mark,
	})
	close.ZIndex = 4
	root.Parent = layer
	Motion.arrive(root, Vector2.new(0, 140))
	spring.set(0.6)
	spring.to(1)
	return { leave = leave }
end
return GamesNotice
