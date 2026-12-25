--!strict
-- What a prestige asks: which one building goes into the permanent stash. Fills a window's body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Permanent = require(Shared.Logic.Permanent)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

local GAP = 14
local HEAD = 40
local WIDEST = 190 -- of a tile

local KeepPicker = {}

-- False when nothing is left to choose; the prestige then goes on without a question.
function KeepPicker.needed(): boolean
	return #Permanent.choices(State.me) > 0
end

-- `onPick` gets a building id, or Permanent.NOTHING once the player confirmed that; both go to the `Prestige` request as
-- they are. nil = there was nothing to choose. `onBack` adds a button that leads away from here.
function KeepPicker.build(ctx: Window.Context, onPick: (id: string?) -> (), onBack: (() -> ())?)
	local choices = Permanent.choices(State.me)
	if #choices == 0 then
		onPick(nil)
		return
	end
	local foot = View.touch + 12
	Ui.title("Pick 1 building to keep for ever!", 34, "gold", {
		Size = UDim2.new(1, 0, 0, HEAD),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	}, 4)
	local columns = math.max(3, math.ceil((ctx.width - 14 + GAP) / (WIDEST + GAP)))
	local cell = math.floor((ctx.width - 30 - GAP * (columns - 1)) / columns)
	local tall = cell + 8
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, HEAD + 4),
		Size = UDim2.new(1, 0, 1, -HEAD - foot - 8),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, tall), GAP), Ui.pad(8, 6, 14, 8) })

	local picked: string? = nil
	local marks: { [string]: (boolean) -> () } = {}
	local keep: Ui.Button
	local function pick(id: string)
		if picked and marks[picked] then
			marks[picked](false)
		end
		picked = id
		marks[id](true)
		keep.setEnabled(true)
		keep.setText(`Keep {Buildings.get(id).name}`)
	end

	local function tile(order: number, choice: Permanent.Choice)
		local def = Buildings.get(choice.id)
		local color = Cards.tint(def.rarity)
		local _, body = Ui.pressable({ Name = def.id, LayoutOrder = order, Parent = grid }, function()
			pick(def.id)
		end)
		local edge = Ui.stroke(3.5) :: UIStroke
		local face = Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(16),
			edge,
			Ui.gloss(Ui.shade(color, 0.42), color, Ui.shade(color, -0.4)),
			Art.rim(16, 3, 0.25) :: any,
			Model3D.building(def.id, Cards.colonyColor(), {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = UDim2.fromOffset(cell * 0.84, cell * 0.84),
			}, { zoom = 1.08 }),
			Kinds.tag(def, cell - 50, { Position = UDim2.fromOffset(5, 5), ZIndex = 3 }),
		})
		local words = math.max(24, Ui.room(def.name, cell - 14) + 2)
		Ui.fit(def.name, 21, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 5, 1, -5),
			Size = UDim2.new(1, -10, 0, words),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = face,
		}, 2.5)
		local tick = Icons.at("yes", 46, {
			Name = "Picked",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 6, 0, -8),
			Visible = false,
			ZIndex = 5,
			Parent = face,
		})
		local size = Instance.new("UIScale")
		size.Parent = face
		local spring = Motion.spring(face, 1, 2.6, 0.5, function(value)
			size.Scale = value
		end)
		marks[def.id] = function(on: boolean)
			tick.Visible = on
			edge.Color = if on then Theme.white else Theme.ink
			edge.Thickness = if on then 6 else 3.5
			spring.to(if on then 1.05 else 1)
		end
		if choice.id == picked then
			marks[def.id](true)
		end
	end
	local rows = math.ceil((ctx.height - HEAD - foot) / (tall + GAP))
	for i, choice in choices do
		if i <= rows * columns then
			tile(i, choice)
		else -- starts out of sight
			ctx.later(function()
				tile(i, choice)
			end)
		end
	end

	local bar = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, View.touch),
		Parent = ctx.body,
	}, { Ui.list("x", 12, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local side = if View.compact then 170 else 180
	if onBack then
		Ui.button("Back", "bark", {
			LayoutOrder = 1,
			Size = UDim2.fromOffset(if View.compact then 130 else 140, View.touch),
			Parent = bar,
		}, onBack)
	end
	Ui.button("Keep nothing", "berry", {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(side, View.touch),
		TextSize = 23,
		Parent = bar,
	}, function()
		Bridge.ask:Fire({
			title = "Keep nothing?",
			icon = "stash",
			text = "You may keep one building for free. Do you really want none?",
			yes = "Keep nothing",
			tone = "berry",
			onYes = function()
				onPick(Permanent.NOTHING)
			end,
		})
	end)
	keep = Ui.button("Pick one", "leaf", {
		LayoutOrder = 3,
		Size = UDim2.fromOffset(math.min(460, ctx.width - side - (if onBack then 166 else 12)), View.touch),
		TextSize = 28,
		Parent = bar,
	}, function()
		if picked then
			onPick(picked)
		end
	end)
	keep.setEnabled(false)
end
return KeepPicker
