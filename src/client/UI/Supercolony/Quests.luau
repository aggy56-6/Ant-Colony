--!strict
-- This week's shared quests and the chest they fill.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Config = require(Shared.Config.Supercolony)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local KINDS: { [string]: string } = {
	kill = "mandibles",
	build = "shovel",
	research = "research",
	donate = "sugar",
	craft = "craft",
	capture = "flag",
	play = "clock",
	bossDamage = "event",
}

-- Returns the line under the bar, which counts down.
local function chest(
	page: Frame,
	doc: Types.Supercolony,
	width: number,
	height: number,
	blocked: string?
): TextLabel
	local xp = math.min(Logic.xp(doc, Clock.now()), Config.CHEST_XP)
	local left = height + 14
	local card = Art.banner({ width = width - 10, height = height })
	card.Position = UDim2.fromOffset(5, 5)
	card.Parent = page
	Art.hole("gift", height, height, nil, { ZIndex = 4, Parent = card })
	Ui.fit(`Weekly chest: {Config.CHEST_AMBER} Amber each`, 30, {
		Position = UDim2.fromOffset(left, 8),
		Size = UDim2.new(1, -left - 200, 0, 36),
		TextColor3 = Theme.amber,
		ZIndex = 4,
		Parent = card,
	})
	Art.meter(if blocked then Theme.light else Theme.amber, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -14),
		Size = UDim2.new(1, -left - 200, 0, 34),
		ZIndex = 4,
		Parent = card,
	}, 20).set(xp / Config.CHEST_XP, `{Format.commas(xp)} / {Format.commas(Config.CHEST_XP)} XP`)
	Ui.button("Open", "leaf", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(164, View.touch + 4),
		TextSize = 28,
		ZIndex = 4,
		Parent = card,
	}, function(button)
		Actions.send(button, function(result: any)
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("reward", `+{result.amber} Amber`)
		end, "OpenSupercolonyChest")
	end).setEnabled(blocked == nil)
	return Ui.fit("", 20, {
		TextColor3 = Theme.textDim,
		Position = if View.upright then UDim2.fromOffset(left, 46) else UDim2.new(0, left, 1, -50),
		Size = UDim2.new(1, -left - (if View.upright then 200 else 420), 0, if View.upright then 46 else 25),
		ZIndex = 4,
		Parent = card,
	})
end

local function list(page: Frame, doc: Types.Supercolony, width: number, top: number)
	local week = Logic.week(Clock.now())
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = page,
	}, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local upright = View.upright -- two lines for what to do, and the prize beside the bar
	local rowHeight = View.touch + (if upright then 38 else 14)
	local edge = if upright then 140 else 190
	for i, quest in Config.quests(week) do
		local progress = if doc.week.id == week then doc.week.progress[quest.id] or 0 else 0
		local done = progress >= quest.target
		local function amount(n: number): string -- time is counted in seconds, which nobody reads
			return if quest.metric == "play" then `{math.floor(n / 360) / 10} hours` else Format.short(n)
		end
		local target = amount(quest.target)
		local left = rowHeight + 14
		local bar = Art.meter(if done then Theme.soilLight else Theme.light, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -12),
			Size = UDim2.new(1, -left - edge, 0, 34),
		}, 20)
		bar.set(progress / quest.target, if done then "Done!" else `{amount(progress)} / {target}`)
		Ui.card({
			LayoutOrder = if done then 100 + i else i,
			Size = UDim2.fromOffset(width - 16, rowHeight),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		}, {
			Art.hole(KINDS[quest.metric] or "quests", rowHeight, rowHeight, if done then "stone" else nil) :: GuiObject,
			Ui.fit(string.format(quest.text, target), 26, {
				Position = UDim2.fromOffset(left, 7),
				Size = if upright
					then UDim2.new(1, -left - 14, 0, rowHeight - 58)
					else UDim2.new(1, -left - 360, 0, 31),
				TextColor3 = if done then Theme.textDim else Theme.text,
			}) :: GuiObject,
			bar.root,
			Ui.fit(`+{Format.commas(quest.xp)} XP`, 28, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = if upright then UDim2.new(1, -14, 1, -29) else UDim2.new(1, -16, 0.5, 0),
				Size = UDim2.fromOffset(edge - 40 + (if upright then 14 else 0), 32),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = if done then Theme.textDim else Theme.amber,
			}),
		})
	end
end

return function(ctx: Window.Context)
	local note: TextLabel? = nil
	local blocked: string? = nil
	Common.pages(ctx, function(page, doc)
		note = nil
		if doc then
			local height = View.touch + (if View.upright then 76 else 36)
			blocked = Logic.chestBlocked(doc, Common.uid(), State.me.supercolony.chestWeek, Clock.now())
			note = chest(page, doc, ctx.width, height, blocked)
			list(page, doc, ctx.width, height + 14)
		else
			Common.empty(ctx, page, "gift", "Supercolonies fill a chest of Amber together every week.")
		end
	end)
	ctx.tick(function()
		if note then
			local now = Clock.now()
			note.Text = `{blocked or "Ready to open"}. New quests in {Format.time(Logic.weekEnds(now) - now)}`
		end
	end)
end
