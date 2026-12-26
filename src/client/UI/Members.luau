--!strict
-- The card for subscribers at the top of the Passes tab: what Roblox Plus or Premium brings here, and either the button to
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
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Window = require(script.Parent.Window)

local PERKS: { { icon: string?, text: string } } = {
	{ icon = "sugar", text = `+{Members.INCOME * 100}% Sugar from every sale` },
	{ icon = "amber", text = `{Members.AMBER} Amber every day` },
	{ icon = "night", text = `+{Members.OFFLINE * 100}% offline storage` },
	{ text = "Premium sign by your name" },
}

local Card = {}
function Card.height(): number
	return if View.compact then 252 else 214
end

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
	local tall = Card.height()
	local width = ctx.width - 26
	local LEFT, FOOT = 190, View.touch + 24
	local card = Art.banner({
		width = width,
		height = tall,
		tone = "plum",
		lightAt = Vector2.new(LEFT / 2 / width, 0.5),
		flow = "gold",
		order = order,
	})
	card.Name = "Members"
	card.Parent = list
	Motion.bob(
		Ui.label(Members.SIGN, 150, {
			Name = "Premium",
			Position = UDim2.fromOffset(14, 14),
			Size = UDim2.fromOffset(LEFT - 26, tall - 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 6),
		4
	)
	Ui.fit("Roblox Plus or Premium", 36, {
		Position = UDim2.fromOffset(LEFT, 10),
		Size = UDim2.new(1, -LEFT - 16, 0, 40),
		TextColor3 = Theme.sugar,
		ZIndex = 4,
		Parent = card,
	}, 4)
	local half = math.floor((width - LEFT - 16) / 2)
	local row = math.floor((tall - 54 - FOOT) / 2)
	for i, perk in PERKS do
		local x, y = LEFT + (i - 1) % 2 * half, 54 + (i - 1) // 2 * row
		local picture = {
			Position = UDim2.fromOffset(x, y + (row - 34) / 2),
			Size = UDim2.fromOffset(34, 34),
			ZIndex = 4,
			Parent = card,
		}
		if perk.icon then
			Icons.view(perk.icon, picture)
		else
			Ui.apply(
				Ui.label(Members.SIGN, 32, { TextXAlignment = Enum.TextXAlignment.Center }, 2.5),
				picture
			)
		end
		Ui.fit(perk.text, 23, {
			Position = UDim2.fromOffset(x + 40, y),
			Size = UDim2.fromOffset(half - 46, row),
			TextWrapped = true,
			ZIndex = 4,
			Parent = card,
		}, 2.5)
	end
	local button = Ui.button("", "leaf", {
		Name = "MemberButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -12),
		Size = UDim2.new(1, -LEFT - 14, 0, View.touch),
		TextSize = 30,
		ZIndex = 5,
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
