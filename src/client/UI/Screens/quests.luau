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
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local TONE = { Easy = "leaf", Medium = "dew", Hard = "berry", Insane = "plum" } :: { [string]: string }

local function build(ctx: Window.Context)
	local trackHeight = View.touch + 32
	local track = Ui.card({ Size = UDim2.new(1, 0, 0, trackHeight), Parent = ctx.body })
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
		Icons.at(if building then "gift" else "amber", 66, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Parent = track,
		})
		Ui.fit(if building then `Reward track: {building.name}` else `Reward track: {tier.amber} Amber`, 25, {
			Position = UDim2.fromOffset(90, 14),
			Size = UDim2.new(1, -270, 0, 28),
			Parent = track,
		})
		local bar = Ui.bar(Theme.tones.honey.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 90, 1, -13),
			Size = UDim2.new(1, -270, 0, 26),
			Parent = track,
		}, 19)
		bar.set(progress / size, `{math.min(progress, size)} / {size} quests`)
		Ui.button("Claim", "honey", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(150, View.touch + 4),
			TextSize = 27,
			Parent = track,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
				Bridge.toast:Fire(
					"reward",
					if building then `{building.name} is in your Stash` else `+{tier.amber} Amber`
				)
			end, "ClaimQuestTier")
		end).setEnabled(progress >= size)
	end

	local rowHeight = View.touch + 28
	local function paintRows()
		Ui.clear(listing)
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
			bar.set(slot.progress / def.target, `{Format.short(slot.progress)} / {Format.short(def.target)}`)
			local group = if slot.claimed then 200 elseif done then 0 else 100
			local row = Ui.card({
				LayoutOrder = group + i,
				Size = UDim2.new(1, -6, 0, rowHeight),
				Parent = listing,
			}, {
				Ui.frame({
					Size = UDim2.new(0, 100, 1, 0),
					BackgroundColor3 = Theme.white,
				}, {
					Ui.corner(16),
					Ui.gradient(tone.light, tone.face),
					Ui.fit(def.difficulty, 23, {
						Position = UDim2.fromOffset(6, 0),
						Size = UDim2.new(1, -12, 1, 0),
						TextXAlignment = Enum.TextXAlignment.Center,
					}, 2.5),
				}) :: GuiObject,
				Ui.fit(Facts.questText(def), 25, {
					Position = UDim2.fromOffset(116, 11),
					Size = UDim2.new(1, -396, 0, 28),
				}),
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
				}),
			})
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
	ctx.observe("me.quests", function()
		paintTrack()
		paintRows()
	end)
end

return { title = "Daily Quests", icon = "quests", width = 1040, build = build } :: Window.Screen
