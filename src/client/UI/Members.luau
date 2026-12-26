--!strict
-- The card for subscribers at the end of the Passes tab: what Roblox Plus or Premium brings here, and either the button to
-- join or today's gift.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Members = require(Shared.Config.Members)
local Clock = require(Shared.Util.Clock)
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

local PERKS = {
	`+{Members.INCOME * 100}% Sugar from every sale`,
	`{Members.AMBER} Amber every day`,
	`+{Members.OFFLINE * 100}% offline storage`,
	"Premium sign by your name",
}

local Card = {}
local function join()
	local ok, problem = pcall(function()
		(MarketplaceService :: any):PromptRobloxSubscriptionPurchase(Players.LocalPlayer)
	end)
	if not ok then
		warn("[Members] no prompt: " .. tostring(problem))
		Bridge.toast:Fire("info", "Look for Roblox Plus on the Roblox website")
	end
end

function Card.build(ctx: Window.Context, list: Instance, order: number)
	local tall = if View.compact then 270 else 220
	local width = ctx.width - 18
	local LEFT = math.floor(width * 0.24)
	local card = Ui.frame({
		Name = "Members",
		LayoutOrder = order,
		Size = UDim2.fromOffset(width, tall),
		Parent = list,
	}, {
		Art.den(Theme.clay, LEFT - 8, tall - 8, 30, { Position = UDim2.fromOffset(4, 4) }) :: any,
		Ui.label(Members.SIGN, 130, {
			Name = "Premium",
			Position = UDim2.fromOffset(4, 10),
			Size = UDim2.fromOffset(LEFT - 8, tall - 48),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}),
		Ui.fit("Roblox Plus or Premium", 34, {
			Position = UDim2.fromOffset(LEFT + 16, 0),
			Size = UDim2.new(1, -LEFT - 16, 0, 42),
			TextColor3 = Theme.light,
		}),
	})
	local half = math.floor((width - LEFT - 16) / 2)
	local row = math.floor((tall - 46 - View.touch - 12) / 2)
	for i, perk in PERKS do
		Ui.fit(perk, 23, {
			Position = UDim2.fromOffset(LEFT + 16 + (i - 1) % 2 * half, 46 + (i - 1) // 2 * row),
			Size = UDim2.fromOffset(half - 12, row),
			TextColor3 = Theme.tones.honey.light,
			Parent = card,
		})
	end
	local button = Ui.button("", "leaf", {
		Name = "MemberButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(1, -LEFT - 14, 0, View.touch),
		TextSize = 30,
		Parent = card,
	}, function(self)
		if not State.me.derived.member then
			join()
		else
			Actions.send(self, function()
				Bridge.sound:Fire("reward")
			end, "ClaimMember")
		end
	end)
	local function show()
		local me = State.me
		local waits = Members.waiting(me, Clock.now())
		button.setText(
			if not me.derived.member
				then "Get Roblox Plus"
				elseif waits then `Claim {Members.AMBER} Amber`
				else "Thank you! More Amber tomorrow"
		)
		button.setEnabled(not me.derived.member or waits)
	end
	ctx.observe("me.derived.member", show)
	ctx.observe("me.member", show)
end
return Card
