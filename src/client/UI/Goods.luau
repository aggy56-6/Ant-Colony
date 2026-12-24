--!strict
-- The stash card: a slim strip with the goods the player carries, how full it is and what they are worth. Goods at
-- their limit say so, and the card changes colour. It only shows: selling happens at the Market Log.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Goods = { root: TextButton, show: (boolean) -> () }
type Slot = { root: Frame, count: TextLabel, have: number, full: boolean, pop: Motion.Spring }

local TILE, GAP, PAD = 46, 4, 8
local MORE, WORTH = 36, 172
local FULL = Color3.fromRGB(255, 146, 138)
local DEEP = Color3.fromRGB(96, 14, 30) -- the card with no room for anything
local Goods = {}

function Goods.mount(trove: Trove.Trove): Goods
	local most = if View.compact then 2 else 4
	local root, body = Ui.pressable({
		Name = "Goods",
		Size = UDim2.fromOffset(300, math.max(TILE + 10, if View.compact then View.touch else 0)),
		Visible = false,
	}, function()
		local more = Facts.raises(State.me, "goods.carry")
		Bridge.toast:Fire(
			"info",
			if Facts.stash(State.me).level ~= "ok"
				then `Tap Sell at the top to go to the market. {if more
					then `Learn {more.name}`
					else "Dig more foragers"} to have room for more!`
				else "Sell your goods at the Market Log. Tap Sell at the top to go there!"
		)
	end)
	local edge = Ui.stroke(2.5, Theme.white, 0.65) :: UIStroke
	local shelf = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, TILE + 10),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.4,
		Parent = body,
	}, { Ui.corner(18), edge, Ui.pad(5, PAD), Ui.list("x", GAP) })
	local more: TextLabel? = nil -- "+3" kinds that found no place, once there are any
	local worth = Ui.label("", 21, {
		Name = "Worth",
		Position = UDim2.fromOffset(28, 24),
		Size = UDim2.new(1, -30, 0, 24),
		TextColor3 = Theme.sugar,
	}, 2.5)
	local fill = Ui.frame(
		{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.level.ok },
		{ Ui.corner(8) }
	)
	local held = Ui.label("", 19, {
		Name = "Held",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2.5)
	Ui.frame({
		LayoutOrder = 100,
		Size = UDim2.fromOffset(WORTH, TILE),
		Parent = shelf,
	}, {
		Ui.frame(
			{ Name = "Stores", Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Theme.soilDark },
			{ Ui.corner(8), fill, held }
		) :: GuiObject,
		Icons.at("sugar", 24, { Position = UDim2.fromOffset(0, 23) }) :: GuiObject,
		worth,
	})

	local slots: { [string]: Slot } = {}
	local function newSlot(def: Types.MaterialDef): Slot
		local count = Ui.fit("", 19, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 2),
			Size = UDim2.new(1, 0, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}, 2.5)
		local scale = Instance.new("UIScale")
		local tile = Ui.frame({
			Name = def.id,
			LayoutOrder = -def.order,
			Size = UDim2.fromOffset(TILE, TILE),
			Parent = shelf,
		}, {
			scale :: any,
			Icons.view("m:" .. def.id, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.84, 0.84),
				ZIndex = 3,
			}),
			count,
		})
		return {
			root = tile,
			count = count,
			have = 0,
			full = false,
			pop = Motion.spring(tile, 1, 3, 0.35, function(value)
				scale.Scale = math.max(0.6, value)
			end),
		}
	end

	local wanted, any = false, false
	local level = "ok"
	local dirty = true
	local function paint()
		dirty = false
		local list = Facts.goods(State.me)
		any = #list > 0
		local shown: { [string]: boolean } = {}
		for i, def in list do
			if i > most then
				break
			end
			shown[def.id] = true
			local slot = slots[def.id] or newSlot(def)
			slots[def.id] = slot
			local have = State.me.materials[def.id]
			local full = Facts.carried(State.me, def.id).level == "full"
			if have ~= slot.have or full ~= slot.full then
				slot.count.Text = if full then "FULL" else Format.short(have)
				slot.count.TextColor3 = if full then FULL else Theme.white
				if have > slot.have or full and not slot.full then
					slot.pop.kick(4)
				end
				slot.have, slot.full = have, full
			end
		end
		for id, slot in slots do
			if not shown[id] then
				slot.root:Destroy()
				slots[id] = nil
			end
		end
		local extra = #list - most
		if extra > 0 and not more then
			more = Ui.label("", 21, {
				LayoutOrder = 99,
				Size = UDim2.fromOffset(MORE, TILE),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = shelf,
			}, 2.5)
		end
		if more then
			more.Visible = extra > 0
			more.Text = `+{extra}`
		end
		worth.Text = `Worth {Format.short(Facts.stockValue(State.me, State.world.market.prices))}`
		local stash = Facts.stash(State.me)
		held.Text = stash.text
		fill.Size = UDim2.fromScale(stash.share, 1)
		fill.BackgroundColor3 = Theme.level[stash.level]
		local calm = stash.level == "ok"
		edge.Color = if calm then Theme.white else Theme.level[stash.level]
		edge.Transparency, edge.Thickness = if calm then 0.65 else 0, if calm then 2.5 else 4
		shelf.BackgroundColor3 = if stash.level == "full" then DEEP else Theme.ink
		shelf.BackgroundTransparency = if calm then 0.4 else 0.2
		if stash.level ~= level then
			if not calm then
				for _, slot in slots do
					slot.pop.kick(4)
				end
			end
			level = stash.level
		end
		root.Size = UDim2.fromOffset(
			math.min(#list, most) * (TILE + GAP) + (if extra > 0 then MORE + GAP else 0) + WORTH + PAD * 2,
			root.Size.Y.Offset
		)
	end
	-- Goods come in many times a second; four times is enough to read.
	local function changed()
		dirty = true
	end
	trove:add(State.observe("me.materials", changed))
	trove:add(State.observe("world.market", changed))
	trove:add(State.observe("me.derived", changed))
	return {
		root = root,
		show = function(on)
			if on and not wanted then
				dirty = true
			end
			wanted = on
			if on and dirty then
				paint()
			end
			root.Visible = wanted and any
		end,
	}
end
return Goods
