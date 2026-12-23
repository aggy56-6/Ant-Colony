--!strict
-- The goods bar: everything in the stores as inventory slots, and what it would sell for. It shows that foragers make
-- goods, and that goods only become Sugar once they are sold.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local State = require(script.Parent.Parent.State)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Art = require(script.Parent.Art)
local Facts = require(script.Parent.Facts)
local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Goods = { root: Frame, show: (boolean) -> () }
type Slot = { root: Frame, count: TextLabel, have: number, pop: Motion.Spring }

local TILE, GAP = 60, 6
local BUTTON = 176
local Goods = {}

function Goods.mount(trove: Trove.Trove, onSell: () -> ()): Goods
	local most = if View.compact then 4 else 7
	local root = Ui.frame({
		Name = "Goods",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(300, TILE + 14),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = 0.2,
		Visible = false,
	}, { Ui.corner(20), Ui.stroke(4), Art.rim(20, 3, 0.5, Theme.tones.honey.light) :: any })
	Ui.frame({
		Name = "Title",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(18, 5),
		Size = UDim2.fromOffset(158, 26),
		BackgroundColor3 = Theme.tones.honey.face,
		ZIndex = 6,
		Parent = root,
	}, {
		Ui.round(),
		Ui.stroke(3.5),
		Ui.fit("GOODS TO SELL", 19, {
			Position = UDim2.fromOffset(8, 2),
			Size = UDim2.new(1, -16, 1, -4),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2.5),
	})
	local shelf = Ui.frame({
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.new(1, -16, 1, -14),
		ZIndex = 2,
		Parent = root,
	}, { Ui.list("x", GAP) })
	local sell = Ui.button("", "leaf", {
		Name = "Glint",
		LayoutOrder = 100,
		Size = UDim2.fromOffset(BUTTON, TILE),
		TextSize = 27,
		Parent = shelf,
	}, onSell, Icons.at("sugar", 36))
	Guide.mark("goods", sell.root)
	local more = Ui.fit("", 24, {
		LayoutOrder = 99,
		Size = UDim2.fromOffset(44, TILE),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = shelf,
	}, 2.5)

	local slots: { [string]: Slot } = {}
	local function newSlot(def: Types.MaterialDef): Slot
		local button, body = Ui.pressable({
			Name = def.id,
			LayoutOrder = -def.order,
			Size = UDim2.fromOffset(TILE, TILE),
			Parent = shelf,
		}, onSell)
		local count = Ui.fit("", 21, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -2),
			Size = UDim2.new(1, -6, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
		}, 2.5)
		local plate = Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.white, Parent = body },
			{
				Ui.corner(14),
				Ui.stroke(3),
				Ui.gloss(Ui.shade(def.color, 0.2), Ui.shade(def.color, -0.2), Ui.shade(def.color, -0.45)),
				Art.rim(14, 2.5, 0.4, Ui.shade(def.color, 0.6)) :: any,
				Icons.view("m:" .. def.id, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.45),
					Size = UDim2.fromScale(0.84, 0.84),
					ZIndex = 3,
				}, 0.06),
				count,
			}
		)
		local scale = Instance.new("UIScale")
		scale.Parent = plate
		return {
			root = button :: any,
			count = count,
			have = 0,
			pop = Motion.spring(plate, 1, 3, 0.35, function(value)
				scale.Scale = math.max(0.6, value)
			end),
		}
	end

	local wanted, any = false, false
	local dirty = true
	local function paint()
		dirty = false
		local list = Facts.goods(State.me)
		any = #list > 0
		root.Visible = wanted and any
		if not any then
			for id, slot in slots do
				slot.root:Destroy()
				slots[id] = nil
			end
			return
		end
		local shown: { [string]: boolean } = {}
		for i, def in list do
			if i > most then
				break
			end
			shown[def.id] = true
			local slot = slots[def.id] or newSlot(def)
			slots[def.id] = slot
			local have = State.me.materials[def.id]
			if have ~= slot.have then
				slot.count.Text = Format.short(have)
				if have > slot.have then
					slot.pop.kick(4)
				end
				slot.have = have
			end
		end
		for id, slot in slots do
			if not shown[id] then
				slot.root:Destroy()
				slots[id] = nil
			end
		end
		local extra = #list - most
		more.Visible = extra > 0
		more.Text = `+{extra}`
		sell.setText(`Sell {Format.short(Facts.stockValue(State.me, State.world.market.prices))}`)
		root.Size = UDim2.fromOffset(
			math.min(#list, most) * (TILE + GAP) + (if extra > 0 then 44 + GAP else 0) + BUTTON + 16,
			TILE + 14
		)
	end
	-- Haulers bring goods in many times a second; four times is enough to read.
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
