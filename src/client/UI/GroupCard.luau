--!strict
-- What the gift beside the gate asks for: two things to do and the button that opens it. Joining works without leaving
-- the game. A like can't be checked, so the card asks for it and says nothing it doesn't know.
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Shop = require(Shared.Config.Shop)
local Format = require(Shared.Util.Format)
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Popups = require(script.Parent.Popups)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local GroupCard = {}
local close: (() -> ())? = nil

local function shut()
	if close then
		close()
	end
end

-- Roblox's own window. True once the player is in.
local function join(group: number): boolean
	local ok, status = pcall(function(): any
		return GroupService:PromptJoinAsync(group :: any)
	end)
	if not ok then
		Bridge.toast:Fire("bad", "Join from our game's page on Roblox, then come back")
		return false
	elseif status == Enum.GroupMembershipStatus.JoinRequestPending then
		Bridge.toast:Fire("info", "You asked to join. The gift opens once you are in")
		return false
	end
	return status == Enum.GroupMembershipStatus.Joined or status == Enum.GroupMembershipStatus.AlreadyMember
end

function GroupCard.ask(layer: Instance, open: () -> ())
	shut()
	local group = State.me.derived.giftGroup or 0
	local ROW = if View.compact then 58 else 50
	local body, footer, done = Popups.dialog(layer, "Group gift", "gift", ROW * 3 + 12, function()
		close = nil
	end)
	close = done
	local ink = Art.paper(body, "Legendary", Vector2.new(0.1, 0.5))
	for i, row in
		{
			{ icon = "allies", text = "Join our Roblox group" },
			{ icon = "trophy", text = "Give the game a thumbs up on its page" },
			{ icon = "gift", text = "Open a new gift every 30 minutes!" },
		}
	do
		local y = (i - 1) * (ROW + 4)
		Icons.view(row.icon, {
			Position = UDim2.fromOffset(6, y),
			Size = UDim2.fromOffset(ROW, ROW),
			Parent = body,
		}, 0.08)
		Ui.body(row.text, 27, {
			Position = UDim2.fromOffset(ROW + 20, y),
			Size = UDim2.new(1, -ROW - 24, 0, ROW),
			TextColor3 = ink,
			TextYAlignment = Enum.TextYAlignment.Center,
			Parent = body,
		})
	end
	local size = UDim2.fromOffset(230, View.touch)
	if group ~= 0 then
		Ui.button("Join group", "paper", { LayoutOrder = 1, Size = size, Parent = footer }, function(self)
			task.spawn(function()
				self.setBusy(true)
				local joined = join(group)
				self.setBusy(false)
				if joined then
					self.setText("You're in!")
					self.setEnabled(false)
				end
			end)
		end)
	end
	Popups.selectOnGamepad(
		Ui.button("Open gift", "print", { LayoutOrder = 2, Size = size, Parent = footer }, function()
			shut()
			open()
		end)
	)
	Bridge.sound:Fire("open")
end

function GroupCard.reward(layer: Instance, got: any)
	shut()
	local items: { Popups.Reward } = { { icon = "sugar", text = `+{Format.short(got.sugar)}` } }
	for _, prize in got.prizes do
		if prize.amber then
			table.insert(items, { icon = "amber", text = `+{prize.amber}` })
		elseif prize.building then
			local def = Buildings.get(prize.building)
			table.insert(items, { icon = "stash", text = def.name })
		else
			for _, boost in Shop.boosts do
				if boost.key == prize.boost then
					table.insert(items, { icon = boost.icon, text = `2x for {Format.time(prize.seconds)}` })
				end
			end
		end
	end
	Popups.rewards(layer, "Group gift!", "gift", "Thank you! The next one is ready in 30 minutes.", items)
end
return GroupCard
