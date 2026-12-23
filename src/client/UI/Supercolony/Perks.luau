--!strict
-- Shared research, paid from the shared Sugar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local Config = require(Shared.Config.Supercolony)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local TONES = { "leaf", "honey", "berry", "dew", "plum" }

local function total(perk: Config.Perk, level: number): string
	return if perk.op == "pct" then `+{math.round(perk.step * level * 100)}%` else `+{perk.step * level}`
end

local function list(page: Frame, doc: Types.Supercolony, width: number)
	local leads = Common.rank() >= 2
	local _, note, funds = Art.section("", Theme.tones.leaf.face, { Parent = page })
	funds.Text = `{Format.short(doc.funds)} shared Sugar`
	note.Text = if leads then "You may spend it" else "The council decides"
	local rowHeight = View.touch + 34
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
		Parent = page,
	}, { Ui.list("y", 10), Ui.pad(4, 8, 8, 4) })
	for i, perk in Config.perks do
		local level = doc.research[perk.id] or 0
		local cost = perk.costs[level + 1]
		local left = rowHeight + 14
		local card = Art.row(
			Theme.tones[TONES[(i - 1) % #TONES + 1]].face,
			width - 16,
			rowHeight,
			Icons.view(perk.icon, { Size = UDim2.fromOffset(rowHeight - 18, rowHeight - 18) }, 0.06),
			{ LayoutOrder = i, Parent = listing },
			{
				Ui.fit(perk.name, 28, {
					Position = UDim2.new(0, left, 0.5, -40),
					Size = UDim2.new(1, -left - 216, 0, 32),
				}, 3) :: GuiObject,
				Ui.fit(
					if level > 0 then `{perk.desc} per level, now {total(perk, level)}` else perk.desc,
					21,
					{
						FontFace = Theme.body,
						TextColor3 = if level > 0 then Theme.good else Theme.textDim,
						Position = UDim2.new(0, left, 0.5, -7),
						Size = UDim2.new(1, -left - 216, 0, 25),
					}
				),
			}
		)
		local pips = Ui.frame({
			Position = UDim2.new(0, left + 2, 0.5, 22),
			Size = UDim2.fromOffset(300, 14),
			Parent = card,
		}, { Ui.list("x", 8) })
		for n = 1, #perk.costs do
			Ui.frame({
				LayoutOrder = n,
				Size = UDim2.fromOffset(44, 13),
				BackgroundColor3 = Theme.white,
				Parent = pips,
			}, {
				Ui.round(),
				Ui.stroke(2.5),
				if n <= level
					then Ui.gloss(Theme.tones.leaf.light, Theme.tones.leaf.face)
					else Ui.gradient(Theme.soilDark, Theme.soilDark),
			})
		end
		Ui.button(if cost then Format.short(cost) else "Complete", "leaf", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(186, View.touch),
			TextSize = 26,
			Parent = card,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
				Bridge.toast:Fire("good", `Everyone learned {perk.name}!`)
			end, "BuySupercolonyPerk", perk.id, level + 1)
		end, if cost then Icons.at("sugar", 36) else nil).setEnabled(leads and cost ~= nil)
	end
end

return function(ctx: Window.Context)
	Common.pages(ctx, function(page, doc)
		if doc then
			list(page, doc, ctx.width)
		else
			Common.empty(ctx, page, "research", "A supercolony shares perks that make every member stronger.")
		end
	end)
end
