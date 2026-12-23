--!strict
-- The seven-day calendar: six cards and one big one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 14

local function build(ctx: Window.Context)
	local columns = 4
	local width = math.floor((ctx.width - GAP * (columns - 1) - 12) / columns)
	local top = 50
	local height = math.floor((ctx.height - top - GAP - 10) / 2)
	local head, timer = Art.section("", Theme.tones.dew.face, { Parent = ctx.body })
	timer:Destroy()
	timer = head:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
	local holder = Ui.frame({
		Position = UDim2.fromOffset(6, top),
		Size = UDim2.new(1, -12, 1, -top),
		Parent = ctx.body,
	})

	local function paint()
		Ui.clear(holder)
		local me = State.me
		local ready = Daily.ready(me, Clock.now())
		local next = Daily.next(me)
		-- After the last claim of a round the calendar shows it complete until tomorrow.
		local round = if not ready and next == 1 and me.daily.claimed > 0 then #Daily.days + 1 else next
		for i, day in Daily.days do
			local big = i == #Daily.days
			local taken, now = i < round, i == round and ready
			local color = if big
				then "plum"
				elseif day.building then "berry"
				elseif day.amber then "honey"
				else "dew"
			local column = if big then 3 else (i - 1) % 3
			local row = if big then 0 else (i - 1) // 3
			local h = if big then height * 2 + GAP else height
			local card = Art.banner({
				width = width,
				height = h,
				tone = if taken then "stone" else color,
				place = if big then "court" else nil,
				lightAt = Vector2.new(0.5, 0.45),
				flow = if now or (big and not taken) then "rainbow" elseif i == round then "gold" else nil,
			})
			card.Name = "Day" .. i
			card.Position = UDim2.fromOffset(column * (width + GAP), row * (height + GAP))
			card.Parent = holder
			if now then
				Art.ribbon("TODAY", color, 120, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, -16),
					Parent = card,
				}, "gold")
			elseif big and not taken then
				Motion.twinkle(card, 6)
			end
			local titleSize = if big then 46 else 34
			local pressable = now or big or not View.compact -- phones have no room for buttons that do nothing
			local foot = if pressable then View.touch + 14 else 8
			local titleProps = {
				Position = UDim2.new(if now and View.compact then 0.4 else 0, 8, 0, if now then 14 else 8),
				Size = UDim2.new(if now and View.compact then 0.6 else 1, -16, 0, titleSize),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			}
			if big then
				Ui.title("DAY " .. i, titleSize, "gold", titleProps, 4)
			else
				Ui.fit("DAY " .. i, titleSize, titleProps, 3.5)
			end

			local def = if day.building then Buildings.get(day.building) else nil
			local picture = if def
				then Model3D.building(def.id, Cards.colonyColor(), nil, { zoom = 1.15, outline = 0.05 })
				else Icons.view(
					if day.amber then "amber" else "sugar",
					{ Size = UDim2.fromScale(1, 1) },
					0.08
				)
			local room = h - titleSize - 8 - foot - (if big then 24 else 6)
			local beside = room < 60 -- a phone's card with a button: picture and amount share one line
			local art = Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = if beside
					then UDim2.new(0.22, 0, 0, (h - foot) / 2 + 6)
					else UDim2.new(0.5, 0, 0, titleSize + 8 + (h - titleSize - 8 - foot - 24) / 2),
				Size = if beside
					then UDim2.fromOffset(84, 84)
					else UDim2.new(1, if big then 0 else -20, 0, room),
				ZIndex = 3,
				Parent = card,
			}, {
				picture :: any,
				Instance.new("UIAspectRatioConstraint") :: any,
			})
			if not taken then
				Motion.bob(art, if big then 7 else 3)
			end
			local text = if def
				then def.name
				elseif day.amber then `+{day.amber} Amber`
				else "+" .. Format.short(Daily.sugar(day, me, State.world.market.prices))
			Ui.fit(text, if big then 32 else 28, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(if beside then 0.4 else 0, 8, 1, -foot),
				Size = UDim2.new(if beside then 0.6 else 1, -16, 0, if big then 36 else 30),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
				Parent = card,
			}, 3.5)
			if taken or not pressable then
				Icons.at(if taken then "yes" else "lock", if taken then 58 else 42, {
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -8, 0, 8),
					ZIndex = 5,
					Parent = card,
				})
			end
			if not pressable then
				continue
			end
			local button = Ui.button(if taken then "Claimed" elseif now then "CLAIM" else "Locked", "leaf", {
				Name = if now then "Glint" else "Wait",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -9),
				Size = UDim2.new(1, -22, 0, View.touch),
				TextSize = 30,
				ZIndex = 5,
				Parent = card,
			}, function(button)
				Actions.send(button, function(got: any)
					Bridge.sound:Fire("reward")
					local what = if got.building
						then `{Buildings.get(got.building).name} is in your Stash`
						elseif got.amber then `+{got.amber} Amber`
						else `+{Format.short(got.sugar)} Sugar`
					Bridge.toast:Fire("reward", `Day {got.index}: {what}!`)
				end, "ClaimDaily")
			end)
			button.setEnabled(now)
		end
	end
	ctx.observe("me.daily", paint)
	local wasReady = Daily.ready(State.me, Clock.now())
	ctx.tick(function()
		local now = Clock.now()
		local ready = Daily.ready(State.me, now)
		timer.Text = if ready
			then "Today's reward is ready!"
			else `Next reward in {Format.time((Daily.today(now) + 1) * 86400 - now)}`
		if ready ~= wasReady then
			wasReady = ready
			paint()
		end
	end)
end

return {
	title = "Daily Rewards",
	icon = "calendar",
	width = 1180,
	height = 700,
	build = build,
} :: Window.Screen
