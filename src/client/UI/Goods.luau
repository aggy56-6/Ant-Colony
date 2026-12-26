--!strict
-- What the goods are worth, large, and a bar with how full the stash is, beside the three places to go. Nearly full it
-- stirs, full it is red and beats; a tap then leads to the stall that buys, before that it says so.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Facts = require(script.Parent.Facts)
local HudParts = require(script.Parent.HudParts)
local Market = require(script.Parent.Market)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

export type Goods = { root: TextButton, show: (boolean) -> () }

local BAR = 27
local Goods = {}
Goods.TALL = 106

function Goods.mount(trove: Trove.Trove, wide: number): Goods
	local level = "ok"
	local root, body = Ui.pressable({
		Name = "Goods",
		Size = UDim2.fromOffset(wide, Goods.TALL),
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
	-- the brightest thing up here: this is what all the digging is for
	local TONE = Theme.tones.honey
	local ground = HudParts.card(body, TONE.face)
	local den = Ui.slab(TONE.lip, 5, {
		Name = "Den",
		Position = UDim2.fromOffset(15, 14),
		Size = UDim2.fromOffset(46, 42),
		ZIndex = 1,
		Parent = body,
	})
	Motion.bob(
		Marks.at("stash", 38, { Position = UDim2.fromOffset(19, 15), ZIndex = 2, Parent = body }, {
			Theme.light,
			TONE.lip,
			TONE.light,
		}),
		2
	)
	local title = Ui.fit("Goods worth", 19, {
		Name = "Title",
		Position = UDim2.fromOffset(74, 9),
		Size = UDim2.new(1, -86, 0, 21),
		TextColor3 = Theme.ink,
		ZIndex = 2,
		Parent = body,
	})
	local worth = Ui.fit("", 34, {
		Name = "Worth",
		Position = UDim2.fromOffset(74, 27),
		Size = UDim2.new(1, -86, 0, 35),
		TextColor3 = Theme.ink,
		ZIndex = 2,
		Parent = body,
	})
	local held = Ui.fit("", 21, {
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
		Name = "Stores",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -13 - BAR / 2),
		Size = UDim2.new(1, -24, 0, BAR),
		BackgroundColor3 = Theme.ink,
		ZIndex = 2,
		Parent = body,
	}, { fill :: any, held, size })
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

	local wanted, any = false, false
	local dirty = true
	local function paint()
		dirty = false
		any = #Facts.goods(State.me) > 0
		local stash = Facts.stash(State.me)
		held.Text = stash.text
		worth.Text = Format.short(Facts.stockValue(State.me, State.world.market.prices))
		fill.Size = UDim2.fromScale(math.clamp(stash.share, 0, 1), 1)
		local full = stash.level == "full"
		local tone = if full then Theme.tones.berry else TONE
		ground.BackgroundColor3 = tone.face
		den.BackgroundColor3 = tone.lip
		fill.BackgroundColor3 = if full
			then tone.lip
			elseif stash.level == "near" then Theme.rust
			else Theme.clay
		local ink = if full then Theme.light else Theme.ink
		title.TextColor3, worth.TextColor3 = ink, ink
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
