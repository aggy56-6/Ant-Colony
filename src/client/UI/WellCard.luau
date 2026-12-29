--!strict
-- What one sees while making a wish: the luck in the well on top, the two ways to throw a coin below, and the way out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Well)
local Well = require(Shared.Logic.Well)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local WIDE, TALL = 560, 152
local SAY = 2.2 -- seconds a refusal stands there

type Card = {
	gui: ScreenGui,
	scale: number,
	percent: TextLabel,
	pop: Motion.Spring,
	bar: Ui.Bar,
	by: TextLabel,
	time: TextLabel,
	wallet: TextLabel,
	sugar: Ui.Button,
	amber: Ui.Button?,
	painted: string,
	saidAt: number,
}
local WellCard = {}
local card: Card? = nil
local pressed: ("sugar" | "amber") -> () = function() end
local left: () -> () = function() end

-- "+7%" more than without a coin; the first one shows too.
function WellCard.percent(coins: number): string
	local luck = Well.luck(coins) * 100
	return if coins > 0 and luck < 10 then string.format("+%.1f%%", luck) else `+{math.floor(luck)}%`
end

local function build(): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "WellCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local root = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ zoom }
	)
	local plate = Ui.frame({
		Name = "Plate",
		AnchorPoint = Vector2.new(0.5, 0),
		-- upright it is as wide as the screen, so Roblox's own buttons would lie on it
		Position = UDim2.new(0.5, 0, 0, if View.upright then View.top + 6 else 14),
		Size = UDim2.fromOffset(WIDE, TALL),
		Parent = root,
	}, { Ui.slab(Theme.ink, 9) })
	Ui.fit("Shop luck for everyone here", 25, {
		Name = "Title",
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.fromOffset(WIDE - 190, 32),
		Parent = plate,
	})
	local time = Ui.label("", 22, {
		Name = "Time",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 8),
		Size = UDim2.fromOffset(160, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = plate,
	})
	local percent = Ui.fit("+0%", 54, {
		TextColor3 = Theme.amber,
		Name = "Luck",
		Position = UDim2.fromOffset(14, 42),
		Size = UDim2.fromOffset(170, 62),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = plate,
	})
	local size = Instance.new("UIScale")
	size.Parent = percent
	local bar = Ui.bar(Theme.tones.honey.face, {
		Name = "Bar",
		Position = UDim2.fromOffset(196, 56),
		Size = UDim2.fromOffset(WIDE - 214, 34),
		Parent = plate,
	}, 22)
	local by = Ui.fit("", 21, {
		Name = "By",
		Position = UDim2.fromOffset(18, 110),
		Size = UDim2.new(1, -36, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = plate,
	})

	-- below: one big button for each currency, and what is left to throw
	local tall = if View.compact then View.touch + 6 else 74
	local row = Ui.frame({
		Name = "Row",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(900, tall),
		Parent = root,
	}, {
		Ui.list("x", 14, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	local wallet = Ui.label("", 25, {
		Name = "Purse",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24 - tall),
		Size = UDim2.fromOffset(620, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = root,
	}, 3)
	local narrow = View.upright
	local sugar = Ui.button("", "leaf", {
		Name = "Sugar",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(if narrow then 240 else 280, tall),
		TextSize = 32,
		Parent = row,
	}, function()
		pressed("sugar")
	end, Icons.at("sugar", 44))
	-- Luck is a chance and Amber can be bought, so not where Roblox forbids paid random items
	local amber: Ui.Button? = nil
	if not State.me.derived.noInvites then
		amber = Ui.button(tostring(Config.AMBER), "honey", {
			Name = "Amber",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(if narrow then 180 else 190, tall),
			TextSize = 32,
			Parent = row,
		}, function()
			pressed("amber")
		end, Icons.at("amber", 44))
	end
	Ui.button("Leave", "bark", {
		Name = "Leave",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(if narrow then 150 else 170, tall),
		TextSize = 29,
		Parent = row,
	}, function()
		left()
	end)
	Popups.selectOnGamepad(sugar)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return {
		gui = gui,
		scale = View.scale,
		percent = percent,
		pop = Motion.spring(percent, 1, 3, 0.35, function(value)
			size.Scale = math.max(0.1, value)
		end),
		bar = bar,
		by = by,
		time = time,
		wallet = wallet,
		sugar = sugar,
		amber = amber,
		painted = "",
		saidAt = -100,
	}
end

-- Draws what changed; called every frame.
function WellCard.step()
	local c = card
	if not c then
		return
	end
	if c.scale ~= View.scale then -- the phone was turned
		c.gui:Destroy()
		c = build()
		card = c
	end
	local me, well, now = State.me, State.world.well, Clock.now()
	c.time.Text = `Restock {Format.time(math.max(0, Well.round(now) - now))}`
	local price = Well.price(me, now)
	local said = os.clock() - c.saidAt < SAY
	local look = `{well.coins} {well.name} {price} {me.sugar} {me.amber} {said}`
	if look == c.painted then
		return
	end
	c.painted = look
	c.percent.Text = WellCard.percent(well.coins)
	c.bar.set(
		Well.luck(well.coins) / Config.LUCK.most,
		if well.coins == 1 then "1 coin" else `{Format.commas(well.coins)} coins`
	)
	if not said then
		c.by.TextColor3 = Theme.white
		c.by.Text = if well.name and well.coins > 0
			then `Last wish: {well.name}`
			else "Each coin helps the next restock. No promises!"
	end
	c.wallet.Text = if c.amber
		then `You have {Format.short(me.sugar)} Sugar and {Format.commas(me.amber)} Amber`
		else `You have {Format.short(me.sugar)} Sugar`
	c.sugar.setText(Format.short(price))
	c.sugar.setTone(if me.sugar >= price then "leaf" else "berry")
	if c.amber then
		c.amber.setTone(if me.amber >= Config.AMBER then "honey" else "berry")
	end
end

function WellCard.show(throw: ("sugar" | "amber") -> (), leave: () -> ())
	WellCard.hide()
	pressed, left = throw, leave
	card = build()
	WellCard.step()
end

function WellCard.hide()
	if card then
		card.gui:Destroy()
		card = nil
	end
end

-- A coin is in the water.
function WellCard.landed(big: boolean)
	local c = card
	if c and not Motion.still() then
		c.pop.kick(if big then 7 else 3)
		if big then
			Motion.burst(c.percent, Theme.spark)
		end
	end
end

-- Toasts are out of sight meanwhile, so it is said here.
function WellCard.refuse(why: string)
	local c = card
	if c then
		c.saidAt = os.clock()
		c.by.Text, c.by.TextColor3 = why, Theme.spark
		c.sugar.shake()
		Bridge.sound:Fire("error")
	end
end
return WellCard
