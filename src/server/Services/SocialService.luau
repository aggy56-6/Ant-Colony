--!strict
-- Alliances, friend boost, gifts between allies, colony identity, settings, and time-based counters.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local Palette = require(Shared.Config.Palette)
local Settings = require(Shared.Config.Settings)
local Format = require(Shared.Util.Format)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

local REQUEST_TTL = 60
local TIME_METRIC_SECONDS = 10
local NAME_MAX = 20

local SocialService = {}
local requests: { [string]: { [string]: number } } = {} -- target id -> sender id -> expiry

---------------------------------------------------------------- text

-- Yields. The text if Roblox allows it for everyone, otherwise nil.
function SocialService.filter(colony: Colony, text: string): string?
	local ok, clean = pcall(function()
		return TextService:FilterStringAsync(text, colony.player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and clean == text then text else nil
end

---------------------------------------------------------------- alliances

local function countKeys(set: { [string]: boolean }?): number
	local n = 0
	if set then
		for _ in set do
			n += 1
		end
	end
	return n
end

local function allyCount(id: string): number
	return countKeys(World.root.allies[id])
end

-- Supercolony mates need no ally slot.
local function slotsUsed(id: string): number
	local n = 0
	for ally in World.root.allies[id] or {} :: { [string]: boolean } do
		if not World.areMates(id, ally) then
			n += 1
		end
	end
	return n
end

local function hasRoom(colony: Colony): boolean
	return slotsUsed(colony.id) < math.floor(colony:stat("ally.slots"))
end

local function link(a: string, b: string, on: boolean)
	for _, pair in { { a, b }, { b, a } } do
		if on then
			World.set({ "allies", pair[1], pair[2] }, true)
		elseif World.areAllies(pair[1], pair[2]) then
			World.set({ "allies", pair[1], pair[2] }, nil)
		end
	end
end

-- After a colony left its supercolony: alliances with old mates that no longer fit in either side's slots end.
function SocialService.endMateship(colony: Colony, mates: { Colony })
	for _, mate in mates do
		if World.areAllies(colony.id, mate.id) then
			for _, c in { colony, mate } do
				if slotsUsed(c.id) > math.floor(c:stat("ally.slots")) then
					link(colony.id, mate.id, false)
					break
				end
			end
		end
	end
end

local function requestAlly(colony: Colony, targetId: string): (boolean, any?)
	local target = ColonyService.byId(targetId)
	if not target or target == colony then
		return false, "They are not in this yard"
	elseif World.areAllies(colony.id, targetId) then
		return false, "Already allies"
	end
	local mates = World.areMates(colony.id, targetId)
	if not mates and not hasRoom(colony) then
		return false, "You can't have more allies yet"
	elseif not mates and not hasRoom(target) then
		return false, "They can't have more allies yet"
	end
	local now = Clock.now()
	local mine = requests[colony.id]
	if mine and (mine[targetId] or 0) > now then
		mine[targetId] = nil
		link(colony.id, targetId, true)
		for _, c in { colony, target } do
			local other = if c == colony then target else colony
			c:toast("good", `You are now allied with {other.data.identity.name}`)
		end
		return true, "allied"
	end
	requests[targetId] = requests[targetId] or {}
	if (requests[targetId][colony.id] or 0) > now then
		return false, "Already asked"
	end
	requests[targetId][colony.id] = now + REQUEST_TTL
	target:effect("allyRequest", { from = colony.id, name = colony.data.identity.name })
	target:toast("info", `{colony.data.identity.name} wants an alliance`)
	return true, "asked"
end

local function breakAlly(colony: Colony, targetId: string, notify: boolean?): (boolean, any?)
	if requests[colony.id] and requests[colony.id][targetId] then
		requests[colony.id][targetId] = nil -- declining a request
		return true
	elseif not World.areAllies(colony.id, targetId) then
		return false, "You are not allies"
	end
	link(colony.id, targetId, false)
	local target = ColonyService.byId(targetId)
	if target and notify ~= false then
		target:toast("bad", `{colony.data.identity.name} ended the alliance`)
	end
	return true
end

local function sendMaterials(
	colony: Colony,
	targetId: string,
	material: string,
	amount: number
): (boolean, any?)
	local target = ColonyService.byId(targetId)
	if not target or not World.areAllies(colony.id, targetId) then
		return false, "You can only send to an ally here"
	elseif not BuildingService.hasBuilt(colony, "swap_post") then
		return false, "Build a Swap Post first"
	elseif not Materials.byId[material] or (colony.data.materials[material] or 0) < amount then
		return false, "You don't have that much"
	end
	local sent = BuildingService.addMaterial(target, material, amount, true) -- no more than fits; the rest stays here
	if sent <= 0 then
		return false, `They have no room for more {Materials.byId[material].name}`
	end
	BuildingService.addMaterial(colony, material, -sent)
	local name = Materials.byId[material].name
	target:toast("reward", `{colony.data.identity.name} sent {Format.short(sent)} {name}`)
	return true, sent
end

---------------------------------------------------------------- friends

local friends: { [string]: { [string]: boolean } } = {} -- symmetric, only for people on the server

local function applyFriends(colony: Colony)
	local boost = math.min(Game.FRIEND_BOOST_MAX, countKeys(friends[colony.id]) * Game.FRIEND_BOOST)
	if colony.data.derived.friendBoost ~= boost then
		colony:derive("friendBoost", boost)
		colony:setSource("friends", { { stat = "income", op = "pct", value = boost } })
	end
end

-- Yields.
local function findFriends(colony: Colony)
	for _, other in table.clone(ColonyService.all()) do
		if other ~= colony then
			local ok, yes = pcall(colony.player.IsFriendsWithAsync, colony.player, other.player.UserId :: any)
			if ColonyService.byId(colony.id) ~= colony then
				return
			elseif ok and yes and ColonyService.byId(other.id) == other then
				for _, pair in { { colony, other }, { other, colony } } do
					local id = pair[1].id
					friends[id] = friends[id] or {}
					friends[id][pair[2].id] = true
					applyFriends(pair[1])
				end
			end
		end
	end
end

---------------------------------------------------------------- identity and settings

local function takenBy(colony: Colony, key: "color" | "emblem", value: any): Colony?
	for _, other in ColonyService.all() do
		if other ~= colony and (other.data.identity :: any)[key] == value then
			return other
		end
	end
	return nil
end

-- Returning players may find their colour or emblem in use here; they get a free one so flags stay readable.
local function resolveClash(colony: Colony)
	local identity = colony.data.identity
	if takenBy(colony, "color", identity.color) then
		for i = 1, #Palette.colony do
			if not takenBy(colony, "color", i) then
				identity.color = i
				break
			end
		end
	end
	if takenBy(colony, "emblem", identity.emblem) then
		for _, emblem in Palette.emblems do
			if not takenBy(colony, "emblem", emblem) then
				identity.emblem = emblem
				break
			end
		end
	end
	colony:touch({ "identity" })
	ColonyService.publishIdentity(colony)
end

local function setIdentity(colony: Colony, name: string, color: number, emblem: string): (boolean, any?)
	local identity = colony.data.identity
	if not Palette.colony[color] or not table.find(Palette.emblems, emblem) then
		return false, "Unknown colour or emblem"
	end
	if name ~= identity.name then
		local trimmed = name:match("^%s*(.-)%s*$") :: string
		if not colony:pass("custom_colony") then
			return false, "Renaming needs the Custom Colony pass"
		elseif #trimmed == 0 or (utf8.len(trimmed) or math.huge) > NAME_MAX or trimmed:find("%c") then
			return false, `Use 1 to {NAME_MAX} letters`
		end
		local clean = SocialService.filter(colony, trimmed)
		if not clean then
			return false, "That name isn't allowed"
		end
		name = clean
	end
	-- Checked after the filter's yield, together with the write.
	if ColonyService.get(colony.player) ~= colony then
		return false
	elseif takenBy(colony, "color", color) then
		return false, "Another colony flies that colour"
	elseif takenBy(colony, "emblem", emblem) then
		return false, "Another colony flies that emblem"
	end
	colony:set({ "identity" }, { name = name, color = color, emblem = emblem })
	ColonyService.publishIdentity(colony)
	return true
end

local function setSetting(colony: Colony, key: string, value: any): (boolean, any?)
	local def = Settings[key]
	if not def or type(value) ~= type(def.default) then
		return false, "Unknown setting"
	end
	if type(value) == "number" then
		value = math.clamp(value, def.min or -math.huge, def.max or math.huge)
	end
	local top = key == "tutorial" and def.max or math.huge
	local ends = value == top and colony.data.settings[key] ~= value
	colony:set({ "settings", key }, value)
	if ends then
		Bus.tutorialDone:Fire(colony)
	end
	return true
end

----------------------------------------------------------------

function SocialService.Start()
	Bus.joined:Connect(function(colony: Colony)
		resolveClash(colony)
		findFriends(colony)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		local id = colony.id
		for ally, theirs in World.root.allies do
			if theirs[id] then
				World.set({ "allies", ally, id }, nil)
			end
		end
		World.set({ "allies", id }, nil)
		requests[id] = nil
		for _, senders in requests do
			senders[id] = nil
		end
		friends[id] = nil
		for otherId, theirs in friends do
			if theirs[id] then
				theirs[id] = nil
				local other = ColonyService.byId(otherId)
				if other then
					applyFriends(other)
				end
			end
		end
	end)
	Every(TIME_METRIC_SECONDS, function(colony)
		Bus.metric:Fire(colony, "play", TIME_METRIC_SECONDS)
		if allyCount(colony.id) > 0 then
			Bus.metric:Fire(colony, "allied", TIME_METRIC_SECONDS)
		end
	end)
	ColonyService.handle("RequestAlly", requestAlly)
	ColonyService.handle("BreakAlly", breakAlly)
	ColonyService.handle("SendMaterials", sendMaterials)
	ColonyService.handle("SetIdentity", setIdentity)
	ColonyService.handle("SetSetting", setSetting)
end
return SocialService
