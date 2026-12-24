--!strict
-- Looks over what lives outside the code before a release: ids, prices, server size, the saved map. Run it in Studio's
-- command bar with the published place open: require(game.ServerScriptService.Server.LaunchCheck).run()
local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Config
local Badges = require(Config.Badges)
local Game = require(Config.Game)
local GroupGift = require(Config.GroupGift)
local Shop = require(Config.Shop)
local WorldModel = require(ReplicatedStorage.Shared.Models.World)

local LaunchCheck = {}

-- Yields. Every line starts with OK, LATER (the game runs without it) or FIX.
function LaunchCheck.report(): { string }
	local lines: { string } = {}
	local function say(mark: string, text: string)
		table.insert(lines, `{mark}  {text}`)
	end
	local function check(good: boolean, fine: string, bad: string)
		say(if good then "OK" else "FIX", if good then fine else bad)
	end

	check(game.GameId ~= 0, "The place is published", "Publish the place first: File > Publish to Roblox")
	check(
		Players.MaxPlayers == Game.MAX_PLAYERS,
		`{Game.MAX_PLAYERS} players to a server`,
		`Servers hold {Players.MaxPlayers} players, but a yard has {Game.MAX_PLAYERS} plots: set Server Size to {Game.MAX_PLAYERS}`
	)
	local map = workspace:FindFirstChild("World") :: Instance?
	local version = if map then map:GetAttribute("Version") else nil
	check(
		version == WorldModel.VERSION,
		"The saved map is up to date",
		"The map is missing or old: run the map command, see docs/STUDIO_SETUP.md, then save"
	)

	check(
		game.PlaceId == GroupGift.PLACE or game.GameId == GroupGift.PLACE,
		"This is the game the group gift was made for",
		`This place is {game.PlaceId}, but Config/GroupGift says {GroupGift.PLACE}`
	)
	check(
		GroupGift.GROUP ~= 0 or game.CreatorType == Enum.CreatorType.Group,
		"The group gift knows its group",
		"The group gift is hidden: put the group's id in Config/GroupGift"
	)

	local usedBy: { [number]: string } = {}
	local function item(
		kind: string,
		thing: { key: string, id: number, name: string },
		ask: () -> number?,
		robux: number?
	)
		if thing.id == 0 then
			say("LATER", `{kind} {thing.key} has no id yet`)
			return
		elseif usedBy[thing.id] then
			say("FIX", `{kind} {thing.key} has the same id as {usedBy[thing.id]}`)
			return
		end
		usedBy[thing.id] = thing.key
		local found, price = pcall(ask)
		if not found then
			say("FIX", `{kind} {thing.key}: Roblox knows no {kind} with id {thing.id}`)
		elseif robux and price == nil then
			say("FIX", `{kind} {thing.key} is not for sale on Roblox`)
		elseif robux and price ~= robux then
			say("LATER", `{kind} {thing.key} costs {price} on Roblox and {robux} in Config/Shop`)
		else
			say("OK", `{kind} {thing.key}`)
		end
	end
	local function priceOf(id: number, info: Enum.InfoType): () -> number?
		return function()
			local answer: any = MarketplaceService:GetProductInfoAsync(id, info)
			return answer.PriceInRobux
		end
	end
	for _, pass in Shop.passes do
		item("pass", pass, priceOf(pass.id, Enum.InfoType.GamePass), pass.robux)
	end
	for _, product in Shop.products do
		item("product", product, priceOf(product.id, Enum.InfoType.Product), product.robux)
	end
	for _, currency in { "sugar", "amber" } do -- the + beside both counters leads to these
		local live = false
		for _, product in Shop.products do
			live = live or (product.group == currency and product.id ~= 0)
		end
		if not live then
			say("LATER", `the + beside {currency} shows only "Coming soon": create one of its packs`)
		end
	end
	for _, badge in Badges do
		item("badge", badge, function()
			BadgeService:GetBadgeInfoAsync(badge.id :: any)
			return nil
		end)
	end
	return lines
end

function LaunchCheck.run()
	local fix, later = 0, 0
	for _, line in LaunchCheck.report() do
		if line:find("^FIX") then
			fix += 1
			warn(line)
		else
			later += if line:find("^LATER") then 1 else 0
			print(line)
		end
	end
	print(`Launch check: {fix} to fix, {later} that can wait`)
end
return LaunchCheck
