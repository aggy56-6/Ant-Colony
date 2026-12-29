--!strict
-- The Instinct Tree: three nests to wander through, one per tab. The nest itself lives in UI/Tree; this ties it to its
-- card, the queue and the buttons.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Bridge = require(UI.Parent.Bridge)
local Research = require(Shared.Config.Research)
local Theme = require(UI.Theme)
local Card = require(UI.Tree.Card)
local Controls = require(UI.Tree.Controls)
local Line = require(UI.Tree.Line)
local Nest = require(UI.Tree.Nest)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Worlds = require(UI.Tree.Worlds)

local BLEED = 8 -- the nest reaches this far into the body's padding
local FRAME = 7 -- thick enough to cover the corners, which are cut off square

local function build(ctx: Window.Context)
	local width, height = ctx.width + BLEED * 2, ctx.height + BLEED * 2
	local stage = Ui.frame({
		Name = "Stage",
		Position = UDim2.fromOffset(-BLEED, -BLEED),
		Size = UDim2.fromOffset(width, height),
		Parent = ctx.body,
	})
	local asked: string? = if ctx.detail and Research.byId[ctx.detail] then ctx.detail else nil
	local start = if asked and Research.byId[asked].branch == ctx.tab then asked else Nest.useful(ctx.tab)

	local overlays: { GuiObject } = {}
	local world = Worlds.list[ctx.tab]
	local upright = View.upright
	local nest: Nest.Nest
	local card: Card.Card
	local function low(): number -- what the card covers at the foot
		return if upright and card.root.Visible then card.root.Size.Y.Offset + 12 else 0
	end
	local chosen: string? = start
	local function choose(id: string?)
		chosen = id
		nest.select(id)
		card.show(id)
		nest.canvas.inset(if id and not upright then card.width + 12 else 0, low())
		if id then
			nest.look(id)
			card.focus()
		end
	end
	local function visit(id: string) -- wherever it is
		if Research.byId[id].branch == ctx.tab then
			choose(id)
		else
			Bridge.open:Fire("research", id)
		end
	end

	card = Card.new(stage, ctx.tab, visit, function()
		local held = GuiService.SelectedObject :: GuiObject?
		choose(nil)
		local button = nest.button(start)
		if held and button and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
			GuiService.SelectedObject = button
		end
	end, if upright then width - 24 else nil)
	if upright then -- so the nest knows how tall it is
		card.show(start)
	end
	nest = Nest.new({
		parent = stage,
		width = width,
		height = height,
		inset = if upright then 0 else card.width + 12,
		low = low(),
		trove = ctx.trove,
		later = ctx.later,
		branch = ctx.tab,
		start = start,
		covered = function(at)
			for _, f in overlays do
				if not f.Visible or not Ui.over(f, at) then
					continue
				elseif f.BackgroundTransparency < 1 then
					return true
				end
				for _, child in f:GetChildren() do -- the gaps between these are the tree's
					if child:IsA("GuiObject") and Ui.over(child :: GuiObject, at) then
						return true
					end
				end
			end
			return false
		end,
		picked = function(id)
			if id ~= chosen then
				choose(id)
			end
		end,
	})
	Ui.frame({ -- the frame of the picture
		Name = "Frame",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		Parent = stage,
	}, {
		Ui.stroke(FRAME, world.deep:Lerp(Theme.ink, 0.45)),
	})

	local controls = Controls.new(stage, nest.canvas, function()
		nest.home()
	end, upright, world.tone.lip)

	local line = Line.new(stage, ctx.tab, View.touch + 20, visit)
	overlays = { card.root, controls, line.strip, line.busy }

	nest.select(start)
	card.show(start)
	local function refresh()
		nest.refresh()
		card.refresh()
		line.refresh()
		if upright then -- the learning at the left, these at the right
			controls.AnchorPoint = Vector2.new(1, 0)
			controls.Position = UDim2.new(1, -12, 0, Line.top(line.strip))
			nest.canvas.inset(0, low())
		end
	end
	ctx.observe("me.research", refresh)
	ctx.observe("me.derived.researchSlots", refresh)
	ctx.observe("me.sugar", refresh)
	ctx.tick(function()
		nest.tick()
		card.tick()
		line.tick()
	end)
end

local function tab(id: string, label: string, icon: string): Window.Tab
	return {
		id = id,
		label = label,
		icon = icon,
		tint = Worlds.list[id].tone.light,
		note = {
			path = "me.research",
			text = function()
				local done, all = Nest.count(id)
				return `{done}/{all}`
			end,
		},
		done = function()
			local done, all = Nest.count(id)
			return done / math.max(all, 1)
		end,
	}
end

return {
	title = "Skills",
	icon = "research",
	width = 1340,
	height = 800,
	bare = true,
	tabs = {
		tab("Foraging", "Goods", "m:leaves"),
		tab("Swarm", "Army", "soldier"),
		tab("Colony", "Colony", "home"),
	},
	tabOf = function(detail)
		local def = Research.byId[detail]
		return if def then def.branch else nil
	end,
	build = build,
} :: Window.Screen
