--!strict
-- How to join in when a boss sits on the Picnic: one press on its bar or on the card that announced it asks, sends every
-- free army there and shows the way; the next one shows the fight from above.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(script.Parent.Facts)
local March = require(script.Parent.March)
local Market = require(script.Parent.Market)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local PLACE = March.BOSS_PLACE
local BossFight = {}
local sent = false -- the armies there went for the boss, not for the place

local function joined(): string?
	return March.armiesAt(State.me, PLACE)[1]
end

-- A share of its health in words: a small one is no zero.
function BossFight.share(share: number): string
	return if share < 0.01 then "under 1%" else Facts.pct(share)
end

-- The line under its name: what the player's own ants have done and won so far, or where it is and what a press does.
function BossFight.line(): string
	local mine = State.me.derived.bossShare
	local there = joined() ~= nil
	if mine then
		return if mine.amber == 0
			then "Keep hitting it to win Amber!"
			else `You dealt {BossFight.share(mine.share)}: {mine.amber} Amber!{if there
				then ""
				else " Go back for more"}`
	end
	return if there
		then "Your ants are after it! Tap to watch"
		else `At {Territories.byId[PLACE].name}. Tap to join the fight!`
end

function BossFight.join()
	local boss = State.world.boss
	if not boss then
		return
	end
	local key = joined()
	if key and State.me.derived.soldiers > 0 then
		Bridge.watch:Fire(key)
		return
	end
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	local keys, _, why = March.free(State.me, State.world, id, Clock.now())
	if not Facts.hasBarracks(State.me) then
		Bridge.ask:Fire({
			title = boss.name,
			icon = "swarm",
			text = `It sits at {Territories.byId[PLACE].name}, in the middle of the yard. Get soldiers, then send them there. Everybody who helps wins Amber!`,
			yes = "Get soldiers",
			no = "Not now",
			onYes = function()
				Market.lead("shop", "barracks")
			end,
		})
	elseif #keys == 0 then
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("info", why)
	else
		Bridge.ask:Fire({
			title = boss.name,
			icon = "swarm",
			text = `It sits at {Territories.byId[PLACE].name}, in the middle of the yard. Send your soldiers: everybody who helps wins Amber!`,
			yes = "Attack it!",
			no = "Not now",
			onYes = function()
				March.order(PLACE, boss.name, keys, nil, function()
					sent = true
				end)
			end,
		})
	end
end

-- It fell, or left: nobody stays behind to fight the garrison that comes back.
function BossFight.over()
	local keys = March.armiesAt(State.me, PLACE)
	if sent and #keys > 0 then
		March.back(keys)
	end
	sent = false
end

-- Its bar in the main screen, `wide` by `tall`: name, strength and the time it stays, and on the same dark ground under it
-- the way to it. The function paints it.
local WAY = 22
function BossFight.bar(wide: number, tall: number): (TextButton, () -> ())
	local compact = View.compact
	local LEFT = if compact then 128 else 150
	local fill = Ui.frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.tones.berry.face,
	})
	local name = Ui.fit("", if compact then 28 else 32, {
		Name = "BossName",
		Position = UDim2.fromOffset(18, 3),
		Size = UDim2.new(1, -LEFT - 36, 1, -6),
		TextColor3 = Theme.light,
		ZIndex = 3,
	})
	local time = Ui.fit("", if compact then 24 else 27, {
		Name = "BossLeft",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 3),
		Size = UDim2.new(0, LEFT, 1, -6),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	local way = Ui.fit("", 19, {
		Name = "BossWay",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -1),
		Size = UDim2.new(1, -20, 0, WAY),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	local button, body = Ui.pressable({
		Name = "Boss",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(wide, math.max(tall + WAY + 4, if compact then View.touch - 8 else 0)),
		Visible = false,
	}, BossFight.join)
	Ui.frame({
		Name = "Plate",
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, tall + WAY),
		BackgroundColor3 = Theme.ink,
		Parent = body,
	}, {
		Ui.stroke(4) :: any,
		Ui.frame({
			Name = "Bar",
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundColor3 = Theme.soil,
		}, { fill :: any, name, time }),
		way,
	})
	return button,
		function()
			local b = State.world.boss
			button.Visible = b ~= nil and not Market.called() -- the stall's sign is there
			if b then
				local share = b.hp / b.maxHp
				name.Text = b.name
				fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
				local left = math.max(0, State.world.event.endsAt - Clock.now())
				time.Text = `{math.ceil(share * 100)}%  {Format.time(left)}`
				way.Text = BossFight.line()
			end
		end
end
return BossFight
