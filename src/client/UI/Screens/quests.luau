--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Quests = require(Shared.Config.Quests)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local TONE = { Easy = "leaf", Medium = "dew", Hard = "berry", Insane = "plum" } :: { [string]: string }

local function build(ctx: Window.Context)
	local trackHeight = View.touch + 52
	local track = Ui.frame({ Size = UDim2.new(1, 0, 0, trackHeight), Parent = ctx.body })
	local reset = Ui.label("", 21, {
		Position = UDim2.fromOffset(4, trackHeight + 10),
		Size = UDim2.new(1, -8, 0, 24),
		TextColor3 = Theme.textDim,
		Parent = ctx.body,
	})
	ctx.tick(function()
		reset.Text = `New quests in {Format.time(86400 - Clock.now() % 86400)}`
	end)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, trackHeight + 40),
		Size = UDim2.new(1, 0, 1, -trackHeight - 40),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })

	local function paintTrack()
		Ui.clear(track)
		local quests = State.me.quests
		local size = Game.QUEST_TIER_SIZE
		local tier = Quests.tiers[quests.tierClaimed % #Quests.tiers + 1]
		local progress = quests.completed - quests.tierClaimed * size
		local building = if tier.building then Buildings.get(tier.building) else nil
		local ready = progress >= size
		local card = Art.banner({
			width = ctx.width - 4,
			height = trackHeight,
			tone = if building then "plum" else "honey",
			place = if building then "court" else "hoard",
			lightAt = Vector2.new(0.07, 0.5),
			flow = if ready then "rainbow" else "gold",
		})
		card.Position = UDim2.fromOffset(2, 2)
		card.Parent = track
		Motion.rattle(
			Icons.view(if building then "gift" else "amber", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.fromOffset(104, 104),
				ZIndex = 4,
				Parent = card,
			}, 0.08),
			if ready then 1.6 else 5
		)
		Ui.title(if building then building.name else `+{tier.amber} Amber`, 38, "gold", {
			Position = UDim2.fromOffset(126, 10),
			Size = UDim2.new(1, -310, 0, 42),
			ZIndex = 4,
			Parent = card,
		}, 4)
		local bar = Ui.bar(Theme.tones.leaf.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 126, 1, -14),
			Size = UDim2.new(1, -312, 0, 32),
			ZIndex = 4,
			Parent = card,
		}, 21)
		bar.set(progress / size, `{math.min(progress, size)} / {size} quests`)
		for step = 1, size do -- a bead for every quest on the way
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(step / size, 0.5),
				Size = UDim2.fromOffset(38, 38),
				BackgroundColor3 = Theme.white,
				ZIndex = 5,
				Parent = bar.root,
			}, {
				Ui.round(),
				Ui.stroke(3.5),
				Ui.gloss(
					Theme.tones[if step <= progress then "leaf" else "stone"].light,
					Theme.tones[if step <= progress then "leaf" else "stone"].face
				),
				Ui.fit(tostring(step), 22, {
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5),
			})
		end
		Ui.button("Claim", "leaf", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(140, View.touch + 4),
			TextSize = 27,
			ZIndex = 5,
			Parent = card,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
				Bridge.toast:Fire(
					"reward",
					if building then `{building.name} is in your Stash` else `+{tier.amber} Amber`
				)
			end, "ClaimQuestTier")
		end).setEnabled(ready)
	end

	local rowHeight = View.touch + 28
	local bars: { [number]: Ui.Bar } = {}
	local function paintBar(i: number)
		local slot = State.me.quests.slots[i]
		local target = Quests.byId[slot.id].target
		bars[i].set(slot.progress / target, `{Format.short(slot.progress)} / {Format.short(target)}`)
	end
	local function paintRows()
		Ui.clear(listing)
		table.clear(bars)
		for i, slot in State.me.quests.slots do
			local def = Quests.byId[slot.id]
			if not def then
				continue
			end
			local done = slot.progress >= def.target
			local tone = Theme.tones[TONE[def.difficulty]]
			local bar = Ui.bar(tone.face, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 116, 1, -12),
				Size = UDim2.new(1, -396, 0, 25),
			}, 18)
			bars[i] = bar
			paintBar(i)
			local group = if slot.claimed then 200 elseif done then 0 else 100
			local row = Ui.card({
				LayoutOrder = group + i,
				Size = UDim2.new(1, -6, 0, rowHeight),
				BackgroundColor3 = Theme.paper:Lerp(
					tone.lip,
					if done and not slot.claimed then 0.85 else 0.45
				),
				Parent = listing,
			}, {
				Ui.frame({
					Size = UDim2.new(0, 100, 1, 0),
					BackgroundColor3 = Theme.white,
				}, {
					Ui.corner(16),
					Ui.stroke(3),
					Ui.gloss(tone.light, tone.face),
					Art.rim(16, 3, 0.35) :: any,
					Ui.fit(def.difficulty, 23, {
						Position = UDim2.fromOffset(6, 0),
						Size = UDim2.new(1, -12, 1, 0),
						TextXAlignment = Enum.TextXAlignment.Center,
					}, 2.5),
				}) :: GuiObject,
				Ui.fit(Facts.questText(def), 25, {
					Position = UDim2.fromOffset(116, 11),
					Size = UDim2.new(1, -396, 0, 28),
				}, 2.5),
				bar.root,
				Icons.at(
					"amber",
					40,
					{ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -264, 0.5, 0) }
				),
				Ui.fit(tostring(def.amber), 28, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(1, -220, 0.5, 0),
					Size = UDim2.fromOffset(50, 30),
				}, 3),
			})
			Art.dress(row, tone.face, ctx.width - 14, rowHeight, {
				light = if done and not slot.claimed then Vector2.new(0.76, 0.5) else nil,
				sign = "•",
				rim = if done then 0.35 else 0.75,
			})
			if done and not slot.claimed then
				Motion.drift(row, 16, 4, 0.22)
			end
			local claim = Ui.button(
				if slot.claimed then "Claimed" elseif done then "Claim" else "Not yet",
				"leaf",
				{
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -11, 0.5, 0),
					Size = UDim2.fromOffset(150, View.touch),
					TextSize = 25,
					Parent = row,
				},
				function(button)
					Actions.send(button, function(result: any)
						Bridge.sound:Fire("reward")
						Bridge.toast:Fire("reward", `+{result.amber} Amber`)
					end, "ClaimQuest", i)
				end
			)
			claim.setEnabled(done and not slot.claimed)
		end
	end
	-- Progress ticks up several times a second in a fight. Rows are rebuilt only when a button on one changes, so a press
	-- is never lost to a rebuild.
	local trackShown, rowsShown = "", ""
	ctx.observe("me.quests", function()
		local quests = State.me.quests
		local trackNow = `{quests.completed}/{quests.tierClaimed}`
		if trackNow ~= trackShown then
			trackShown = trackNow
			paintTrack()
		end
		local rowsNow = ""
		for _, slot in quests.slots do
			local def = Quests.byId[slot.id]
			rowsNow ..= `{slot.id}/{slot.claimed}/{def ~= nil and slot.progress >= def.target};`
		end
		if rowsNow ~= rowsShown then
			rowsShown = rowsNow
			paintRows()
		else
			for i in bars do
				paintBar(i)
			end
		end
	end)
end

return { title = "Daily Quests", icon = "quests", width = 1040, build = build } :: Window.Screen
