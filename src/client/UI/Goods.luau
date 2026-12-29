--!strict
-- What the player carries: a tile for each of the best goods, what all of it is worth, and a bar with how full the stash
-- is. Nearly full it stirs, full it is red and beats; a tap then leads to the stall that buys, before that it says so.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Facts = require(script.Parent.Facts)
local HudParts = require(script.Parent.HudParts)
local Icons = require(script.Parent.Icons)
local Market = require(script.Parent.Market)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Goods = { root: TextButton, show: (boolean) -> () }
type Slot = {
	root: Frame,
	plate: Frame,
	count: TextLabel,
	have: number,
	full: boolean,
	pop: Motion.Spring,
}

local TILE, GAP, EDGE = 52, 4, 13
local MORE = 34
local Goods = {}
Goods.TALL = 84 -- the card on a computer
Goods.LINE = 46 -- on a phone, which shows two, says less and has no card

function Goods.mount(trove: Trove.Trove): Goods
	local compact = View.compact
	local shownMost = if compact then 2 else 4
	local TELLS = if compact then 118 else 178
	local TILE = if compact then 42 else TILE
	local EDGE = if compact then 0 else EDGE
	local HIGH = if compact then Goods.LINE else Goods.TALL
	local OUTLINE = if compact then 3 else nil
	local HIT = if compact then View.touch else Goods.TALL
	local level = "ok"
	local root, body = Ui.pressable({
		Name = "Goods",
		Size = UDim2.fromOffset(200, HIT),
		Visible = false,
	}, function()
		local stash = Facts.stash(State.me)
		if stash.level == "ok" then
			local worth = Format.short(Facts.stockValue(State.me, State.world.market.prices))
			Bridge.toast:Fire("info", `Your goods are worth {worth} Sugar. Tap Sell to go to the Market Log!`)
			return
		end
		Market.go("sell") -- no room for more: straight to where they are sold
	end)
	body.Size = UDim2.new(1, 0, 0, HIGH) -- in the middle of what one can press
	-- the brightest card there is: this is what all the digging is for
	local TONE = Theme.tones.honey
	local ground = if compact
		then Ui.frame({ Name = "Ground", Parent = body })
		else HudParts.card(body, TONE.face)
	local shelf = Ui.frame({
		Name = "Shelf",
		Position = UDim2.fromOffset(EDGE, if compact then 2 else 12),
		Size = UDim2.new(1, -EDGE * 2, 0, TILE),
		ZIndex = 2,
		Parent = body,
	}, { Ui.list("x", GAP) })
	local more = Ui.label("", 22, { -- "+3" kinds that found no place
		Name = "More",
		LayoutOrder = 99,
		Size = UDim2.fromOffset(MORE - GAP, TILE),
		TextColor3 = Theme.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Visible = false,
		Parent = shelf,
	})
	local worth = Ui.fit("", if compact then 18 else 23, {
		Name = "Worth",
		Size = UDim2.new(1, 0, 0, if compact then 21 else 25),
		TextColor3 = Theme.ink,
	}, OUTLINE)
	local held = Ui.fit("", if compact then 17 else 20, {
		Name = "Held",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local fill = Ui.frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.clay })
	Motion.stripes(fill, Theme.amber)
	local size = Instance.new("UIScale")
	Ui.frame({
		Name = "Tells",
		LayoutOrder = 100,
		Size = UDim2.fromOffset(TELLS, TILE),
		Parent = shelf,
	}, {
		worth :: GuiObject,
		Ui.frame({
			Name = "Stores",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.new(1, 0, 0, if compact then 20 else 25),
			BackgroundColor3 = Theme.ink,
		}, { fill :: any, held, size }),
	})
	-- Full: the whole card turns red and beats until something is sold.
	local beat = Instance.new("UIScale")
	beat.Parent = body
	Motion.add(ground, function(t)
		beat.Scale = if level == "ok"
			then 1
			else 1 + (if level == "full" then 0.045 else 0.02) * math.max(0, math.sin(t * 5))
	end)
	local pop = Motion.spring(fill, 1, 3, 0.35, function(value)
		size.Scale = math.max(0.6, value)
	end)

	local slots: { [string]: Slot } = {}
	local function newSlot(def: Types.MaterialDef): Slot
		local plate = Ui.slab(TONE.lip, 5)
		local count = Ui.fit("", 19, {
			Name = "Count",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 1),
			Size = UDim2.new(1, -2, 0, 21),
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
			plate,
			Icons.view("m:" .. def.id, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.4),
				Size = UDim2.fromScale(0.82, 0.82),
				ZIndex = 3,
			}),
			count,
		})
		return {
			root = tile,
			plate = plate,
			count = count,
			have = 0,
			full = false,
			pop = Motion.spring(tile, 1, 3, 0.35, function(value)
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
		local shown: { [string]: boolean } = {}
		for i, def in list do
			if i > shownMost then
				break
			end
			shown[def.id] = true
			local slot = slots[def.id] or newSlot(def)
			slots[def.id] = slot
			local have = State.me.materials[def.id]
			local full = Facts.carried(State.me, def.id).level == "full"
			if have ~= slot.have or full ~= slot.full then
				slot.count.Text = if full then "FULL" else Format.short(have)
				slot.plate.BackgroundColor3 = if full then Theme.rust else TONE.lip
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
		local extra = #list - shownMost
		more.Visible = extra > 0 and not compact
		more.Text = `+{extra}`
		root.Size = UDim2.fromOffset(
			EDGE * 2 + math.min(#list, shownMost) * (TILE + GAP) + (if more.Visible then MORE else 0) + TELLS,
			HIT
		)

		local stash = Facts.stash(State.me)
		held.Text = stash.text
		worth.Text = `{if compact then "Worth" else "Goods worth"} {Format.short(
			Facts.stockValue(State.me, State.world.market.prices)
		)}`
		fill.Size = UDim2.fromScale(math.clamp(stash.share, 0, 1), 1)
		local full = stash.level == "full"
		local tone = if full then Theme.tones.berry else TONE
		ground.BackgroundColor3 = tone.face
		fill.BackgroundColor3 = if full
			then tone.lip
			elseif stash.level == "near" then Theme.rust
			else Theme.clay
		local ink = if full or compact then Theme.light else Theme.ink
		worth.TextColor3, more.TextColor3 = ink, ink
		if stash.level ~= level then
			if stash.level ~= "ok" then
				pop.kick(4)
			end
			level = stash.level
		end
	end
	-- Goods come in many times a second; four times is enough to read.
	local function changed()
		dirty = true
	end
	trove:add(State.observe("me.materials", changed))
	trove:add(State.observe("me.derived", changed))
	trove:add(State.observe("world.market", changed))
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
