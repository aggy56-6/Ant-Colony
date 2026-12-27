--!strict
-- The owner's console (UI/Screens/admin). The client only sends wishes: every one is checked here, against who owns the
-- game on Roblox, and written to the server's log. Nobody else is told that it exists.
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Bus = require(script.Parent.Parent.Bus)
local ColonyService = require(script.Parent.ColonyService)
local DevService = require(script.Parent.DevService)
local SocialService = require(script.Parent.SocialService)
local SpectateService = require(script.Parent.SpectateService)
local SupercolonyService = require(script.Parent.SupercolonyService)
type Colony = ColonyService.Colony

-- User ids of others the owner trusts with everything here. Leave empty for the owner alone.
local TRUSTED: { number } = {}
local OWNER_RANK = 255 -- of a group, if a group owns the game
local TOPIC = "OwnerSays"
local WIPES = "OwnerWipes" -- { ask = user id } to whichever server has them, { done = user id } back
local GONE = "Your colony starts over. Join again!"
local BAN_DAYS = 7
local TRIES = 5
-- DevService commands the console may use, on the chosen player or on the server
local COMMANDS = {
	sugar = true,
	amber = true,
	drop = true,
	item = true,
	land = true,
	learn = true,
	rush = true,
	prestige = true,
	shield = true,
	games = true,
	bots = true,
	event = true,
}

local AdminService = {}
local admins: { [Player]: boolean } = {}
local wiped: { [string]: boolean } = {} -- another server has done it

-- May yield.
local function owns(player: Player): boolean
	if RunService:IsStudio() or table.find(TRUSTED, player.UserId) then
		return true
	elseif game.CreatorId == 0 then
		return false
	elseif game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	-- One failed call would hide the console for the whole visit, so it asks again.
	for try = 1, TRIES do
		local ok, rank = pcall(function()
			return player:GetRankInGroupAsync(game.CreatorId)
		end)
		if ok then
			return rank == OWNER_RANK
		end
		warn(`[Admin] Roblox did not say who owns the group, try {try} of {TRIES}`)
		task.wait(try * 2)
	end
	return false
end

local function tell(text: string)
	for _, colony in ColonyService.all() do
		colony:toast("info", text)
	end
end

local function beside(who: Player, other: Player): boolean
	local character, goal = who.Character, other.Character
	if not character or not goal then
		return false
	end
	character:PivotTo(goal:GetPivot() * CFrame.new(6, 1, 0))
	return true
end

-- "Seed Mill" or "seed_mill" -> its id
local function building(text: string): string?
	local wanted = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
	for _, def in Buildings.list do
		if def.id == wanted or def.name:lower() == wanted then
			return def.id
		end
	end
	return nil
end

local function clan(data: any): string?
	local own = if type(data) == "table" then data.supercolony else nil
	return own and own.id
end

-- For somebody in this server. They have to leave for it, because a yard full of what they had can't be a new player's.
local function wipeHere(id: string): boolean
	local colony = ColonyService.byId(id)
	if not colony then
		return false
	end
	ColonyService.forget(colony)
	local group = clan(colony.data)
	colony.player:Kick(GONE)
	if group then
		task.spawn(SupercolonyService.drop, group, id)
	end
	return true
end

local function publish(topic: string, message: any): boolean
	return (pcall(function()
		MessagingService:PublishAsync(topic, message)
	end))
end

-- Yields. Whoever has this name on Roblox, here, in another server or in none, is a new player at their next visit.
local function wipe(owner: Colony, name: string): (boolean, string)
	name = name:gsub("%s", ""):gsub("^@", "")
	if not name:match("^[%w_]+$") then
		return false, "Type a username, like Builderman"
	end
	local found, userId = pcall(function()
		return Players:GetUserIdFromNameAsync(name)
	end)
	if not found or type(userId) ~= "number" then
		return false, `Nobody is called {name}. Use the username, not the display name`
	end
	local id = tostring(userId)
	if id == owner.id then
		return false, "That's you! Use Start over instead"
	elseif wipeHere(id) then
		return true, `{name} starts over. They have to join again`
	end
	wiped[id] = nil
	publish(WIPES, { ask = id })
	local old: any = nil
	local ok = ColonyService.wipe(userId, function()
		return wiped[id] == true
	end, function(data)
		old = data
	end)
	local elsewhere = wiped[id] == true
	wiped[id] = nil
	if elsewhere then
		return true, `{name} was in another server and starts over. They have to join again`
	elseif not ok then
		return false, `Could not reach the save of {name}. Try again in a minute`
	elseif old == nil then
		return true, `{name} has no progress. They are a new player already`
	end
	local group = clan(old)
	if group then
		SupercolonyService.drop(group, id)
	end
	return true, `{name} is a new player at their next visit`
end

-- What only the console can do. `target` is the chosen player's colony; the result is told to the owner.
local ACTIONS: { [string]: (owner: Colony, target: Colony, detail: string) -> (boolean, string) } = {
	say = function(owner, _, detail)
		local text = SocialService.filter(owner, detail)
		if not text or text == "" then
			return false, "Roblox doesn't allow that text"
		end
		tell(text)
		return true, "Everyone here can read it"
	end,
	sayall = function(owner, _, detail)
		local text = SocialService.filter(owner, detail)
		if not text or text == "" then
			return false, "Roblox doesn't allow that text"
		end
		local ok = pcall(function()
			MessagingService:PublishAsync(TOPIC, text)
		end)
		return ok, if ok then "Sent to every server" else "Roblox could not send it, try again"
	end,
	visit = function(owner, target)
		local ok = beside(owner.player, target.player)
		return ok, if ok then `You are with {target.player.DisplayName}` else "Not possible now"
	end,
	bring = function(owner, target)
		local ok = beside(target.player, owner.player)
		return ok, if ok then `{target.player.DisplayName} is here` else "Not possible now"
	end,
	kick = function(_, target)
		if admins[target.player] then
			return false, "Not the owner!"
		end
		local name = target.player.DisplayName
		target.player:Kick("The owner removed you from this server.")
		return true, `{name} is out of this server`
	end,
	ban = function(_, target)
		if admins[target.player] then
			return false, "Not the owner!"
		end
		local name = target.player.DisplayName
		local ok = pcall(function()
			Players:BanAsync({
				UserIds = { target.player.UserId },
				Duration = BAN_DAYS * 86400,
				DisplayReason = `You can't play for {BAN_DAYS} days.`,
				PrivateReason = "Banned from the owner's console",
				ApplyToUniverse = true,
				ExcludeAltAccounts = false,
			})
		end)
		return ok, if ok then `{name} can't play for {BAN_DAYS} days` else "Roblox could not do it, try again"
	end,
	reset = function(owner, _, detail)
		return wipe(owner, detail)
	end,
	spectate = function(owner, target)
		return SpectateService.begin(owner.player, target.player)
	end,
	unwatch = function(owner)
		SpectateService.stop(owner.player)
		return true, "Back in your own yard"
	end,
	fresh = function(owner, target)
		if owner ~= target then
			return false, "Only for your own colony"
		end
		return true, DevService.perform(owner, "fresh", {}) :: string
	end,
}

function AdminService.Init()
	ColonyService.handle("Admin", function(owner, name, id, given)
		local detail = given or ""
		if not admins[owner.player] then
			return false, "Only the owner can do that"
		end
		local target = ColonyService.byId(id)
		if not target or target.wild or not target.player then
			return false, "That player has left"
		end
		print(`[Admin] {owner.player.Name}: {name} on {target.player.Name} {detail}`)
		local action = ACTIONS[name]
		if action then
			return action(owner, target, detail)
		elseif not COMMANDS[name] then
			return false, "Unknown"
		end
		local args = string.split(detail, " ")
		if name == "item" then
			local found = building(detail)
			if not found then
				return false, "No building has that name"
			end
			args = { found }
		end
		return true, DevService.perform(target, name, args)
	end)
end

function AdminService.Start()
	Bus.joined:Connect(function(colony: Colony)
		task.spawn(function()
			if owns(colony.player) and ColonyService.get(colony.player) == colony then
				admins[colony.player] = true
				colony:derive("admin", true)
			end
		end)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		admins[colony.player] = nil
	end)
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(TOPIC, function(message: any)
				if type(message.Data) == "string" then
					tell(message.Data)
				end
			end)
		end)
	end)
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(WIPES, function(message: any)
				local data = message.Data
				if type(data) ~= "table" then
					return
				elseif type(data.done) == "string" then
					wiped[data.done] = true
				elseif type(data.ask) == "string" and wipeHere(data.ask) then
					publish(WIPES, { done = data.ask })
				end
			end)
		end)
	end)
end
return AdminService
