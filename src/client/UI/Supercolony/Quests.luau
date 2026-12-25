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
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local TONES = { "dew", "honey", "berry", "plum" }

-- Returns the line under the bar, which counts down.
local function chest(
	page: Frame,
	doc: Types.Supercolony,
	width: number,
	height: number,
	blocked: string?
): TextLabel
	local xp = math.min(Logic.xp(doc, Clock.now()), Config.CHEST_XP)
	local left = height + 6
	local card = Art.banner({
		width = width - 6,
		height = height,
		tone = "plum",
		lightAt = Vector2.new(height / 2 / width, 0.5),
		flow = if blocked then "gold" else "rainbow",
	})
	card.Position = UDim2.fromOffset(3, 3)
	card.Parent = page
	local gift = Icons.at("gift", height - 8, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		ZIndex = 4,
		Parent = card,
	})
	if not blocked then
		Motion.rattle(gift)
	end
	Ui.title(`Weekly chest: {Config.CHEST_AMBER} Amber each`, 30, "gold", {
		Position = UDim2.new(0, left, 0.5, -48),
		Size = UDim2.new(1, -left - 200, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
		Parent = card,
	}, 3)
	Ui.bar(Theme.tones.honey.face, {
		Position = UDim2.new(0, left, 0.5, -10),
		Size = UDim2.new(1, -left - 200, 0, 28),
		ZIndex = 4,
		Parent = card,
	}, 20).set(xp / Config.CHEST_XP, `{Format.commas(xp)} / {Format.commas(Config.CHEST_XP)} XP`)
	Ui.button("Open", "honey", {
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
		FontFace = Theme.body,
		TextColor3 = Theme.white,
		Position = UDim2.new(0, left, 0.5, 22),
		Size = UDim2.new(1, -left - 200, 0, 24),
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
	}, { Ui.list("y", 9), Ui.pad(4, 8, 8, 4) })
	local rowHeight = View.touch + 28
	for i, quest in Config.quests(week) do
		local progress = if doc.week.id == week then doc.week.progress[quest.id] or 0 else 0
		local done = progress >= quest.target
		local function amount(n: number): string -- time is counted in seconds, which nobody reads
			return if quest.metric == "play" then `{math.floor(n / 360) / 10} hours` else Format.short(n)
		end
		local target = amount(quest.target)
		local tone = Theme.tones[if done then "leaf" else TONES[(i - 1) % #TONES + 1]]
		local left = rowHeight + 14
		local bar = Ui.bar(tone.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -11),
			Size = UDim2.new(1, -left - 180, 0, 26),
		}, 19)
		bar.set(progress / quest.target, if done then "Done!" else `{amount(progress)} / {target}`)
		Art.row(
			tone.face,
			width - 16,
			rowHeight,
			Icons.view(
				if done then "yes" else "quests",
				{ Size = UDim2.fromOffset(rowHeight - 16, rowHeight - 16) },
				0.06
			),
			{ LayoutOrder = if done then 100 + i else i, Parent = listing },
			{
				Ui.fit(string.format(quest.text, target), 26, {
					Position = UDim2.fromOffset(left, 9),
					Size = UDim2.new(1, -left - 180, 0, 29),
				}, 2.5) :: GuiObject,
				bar.root,
				Ui.fit(`+{Format.commas(quest.xp)} XP`, 28, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -16, 0.5, 0),
					Size = UDim2.fromOffset(150, 32),
					TextXAlignment = Enum.TextXAlignment.Right,
					TextColor3 = if done then Theme.good else Theme.tones.honey.light,
				}, 3),
			}
		)
	end
end

return function(ctx: Window.Context)
	local note: TextLabel? = nil
	local blocked: string? = nil
	Common.pages(ctx, function(page, doc)
		note = nil
		if doc then
			local height = View.touch + 60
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
