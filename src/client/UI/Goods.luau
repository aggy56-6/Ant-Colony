--!strict
-- How full the colony's hands are, at the right end of the strip: what they are worth, and a flat bar with the numbers. Goods at their
-- limit say so in its place. It only shows: a tap tells what they are worth, selling happens at the Market Log.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Facts = require(script.Parent.Facts)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

export type Goods = { root: TextButton, show: (boolean) -> () }

local WORDS, BAR, GAP = 25, 25, 3
local Goods = {}

function Goods.mount(trove: Trove.Trove, wide: number, tall: number): Goods
	local root, body = Ui.pressable({
		Name = "Goods",
		Size = UDim2.fromOffset(wide, tall),
		Visible = false,
	}, function()
		local stash = Facts.stash(State.me)
		if stash.level == "ok" then
			local worth = Format.short(Facts.stockValue(State.me, State.world.market.prices))
			Bridge.toast:Fire("info", `Your goods are worth {worth} Sugar. Tap Sell to go to the Market Log!`)
			return
		end
		local more = Facts.raises(State.me, "goods.carry")
		Bridge.toast:Fire(
			"info",
			`Tap Sell to go to the Market Log. {if more then `Learn {more.name}` else "Dig more foragers"} to have room for more!`
		)
	end)
	local top = (tall - WORDS - GAP - BAR) / 2 - 2
	Marks.at("sugar", 20, { Position = UDim2.fromOffset(0, top + 2), Parent = body })
	local worth = Ui.fit("", 20, {
		Name = "Worth",
		Position = UDim2.fromOffset(26, top),
		Size = UDim2.new(1, -26, 0, WORDS),
		TextColor3 = Theme.light,
		Parent = body,
	})
	local held = Ui.fit("", 19, {
		Name = "Held",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local fill = Ui.frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.clay })
	local size = Instance.new("UIScale")
	Ui.frame({
		Name = "Stores",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, top + WORDS + GAP + BAR / 2),
		Size = UDim2.new(1, 0, 0, BAR),
		BackgroundColor3 = Theme.paperEdge,
		Parent = body,
	}, { fill :: any, held, size })
	local pop = Motion.spring(fill, 1, 3, 0.35, function(value)
		size.Scale = math.max(0.6, value)
	end)

	local wanted, any = false, false
	local level = "ok"
	local dirty = true
	local function paint()
		dirty = false
		any = #Facts.goods(State.me) > 0
		local stash = Facts.stash(State.me)
		held.Text = stash.text
		worth.Text = `Goods worth {Format.short(Facts.stockValue(State.me, State.world.market.prices))}`
		fill.Size = UDim2.fromScale(math.clamp(stash.share, 0, 1), 1)
		fill.BackgroundColor3 = if stash.level == "ok" then Theme.clay else Theme.level[stash.level]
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
