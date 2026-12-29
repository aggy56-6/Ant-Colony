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
local Marks = require(UI.Marks)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Common = require(script.Parent.Common)

local function total(perk: Config.Perk, level: number): string
	return if perk.op == "pct" then `+{math.round(perk.step * level * 100)}%` else `+{perk.step * level}`
end

local function list(page: Frame, doc: Types.Supercolony, width: number)
	local leads = Common.rank() >= 2
	local _, note, funds = Art.section("", nil, { Parent = page })
	funds.Text = `{Format.short(doc.funds)} shared Sugar`
	note.Text = if leads then "You may spend it" else "The council decides"
	local upright = View.upright -- what it does may take two lines
	local picture = View.touch + 34
	local rowHeight = if upright then picture + 24 else picture
	local taken = if upright then 176 else 216 -- by the button
	local lift = if upright then 18 else 0
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
		Parent = page,
	}, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	for i, perk in Config.perks do
		local level = doc.research[perk.id] or 0
		local cost = perk.costs[level + 1]
		local left = picture + 14
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.fromOffset(width - 16, rowHeight),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		}, {
			Art.hole(perk.icon, picture, rowHeight) :: GuiObject,
			Ui.fit(perk.name, 28, {
				Position = UDim2.new(0, left, 0.5, -40 - lift),
				Size = UDim2.new(1, -left - taken, 0, 32),
			}) :: GuiObject,
			Ui.fit(if level > 0 then `{perk.desc} per level, now {total(perk, level)}` else perk.desc, 21, {
				TextColor3 = if level > 0 then Theme.good else Theme.textDim,
				Position = UDim2.new(0, left, 0.5, -7 - lift),
				Size = UDim2.new(1, -left - taken, 0, if upright then 50 else 25),
			}),
		})
		local pips = Ui.frame({
			Position = UDim2.new(0, left + 2, 0.5, if upright then 36 else 22),
			Size = UDim2.fromOffset(300, 14),
			Parent = card,
		}, { Ui.list("x", 8) })
		for n = 1, #perk.costs do
			Ui.frame({
				LayoutOrder = n,
				Size = UDim2.fromOffset(44, 13),
				BackgroundColor3 = if n <= level then Theme.light else Theme.paperEdge,
				Parent = pips,
			})
		end
		local buy = Ui.button(if cost then Format.short(cost) else "Complete", "bark", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(taken - 30, View.touch),
			TextSize = 26,
			Parent = card,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
				Bridge.toast:Fire("good", `Everyone learned {perk.name}!`)
			end, "BuySupercolonyPerk", perk.id, level + 1)
		end, if cost then Marks.at("sugar", 28) else nil)
		buy.setTint("dew")
		buy.setEnabled(leads and cost ~= nil)
	end
end

return function(ctx: Window.Context)
	Common.pages(ctx, function(page, doc)
		if doc then
			list(page, doc, ctx.width)
		else
			Common.empty(ctx, page, "research", "A clan shares perks that make every member stronger.")
		end
	end)
end
