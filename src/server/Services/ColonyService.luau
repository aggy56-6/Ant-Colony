--!strict
-- Owns every player's loaded colony: profile, replication, wallet and modifier stack. The base layer of the server.
-- Wild colonies (BotService) are Colonies too, without a player, a save or a client. They are kept apart: `get`, `all`
-- and `byId` only ever return people; `everyone`, `resident` and `bySlot` return whoever lives in the yard.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Modifiers = require(Shared.Logic.Modifiers)
local Net = require(Shared.Net)
local Patch = require(Shared.Net.Patch)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ProfileStore = require(Server.Data.ProfileStore)
local Template = require(Server.Data.Template)

export type Currency = "sugar" | "amber"
export type Colony = {
	player: Player, -- nil for wild colonies; only touch it in code that is for people
	wild: boolean, -- run by the server
	id: string, -- user id as a string, or "wild_n"; the owner key used everywhere
	displayName: string, -- who runs it, for messages
	slot: string, -- plot slot "1".."6"
	data: Types.PlayerState,
	ready: boolean, -- client has its snapshot
	joinedAt: number,
	-- Replicated writes. Mutating `data` directly is fine when followed by touch() on the changed path.
	set: (Colony, Patch.Path, any) -> (),
	touch: (Colony, Patch.Path) -> (),
	derive: (Colony, string, any) -> (), -- writes data.derived[key] only when it changed
	-- Wallet
	give: (Colony, Currency, number, why: string?) -> (), -- `why` is for analytics: by default the calling service
	spend: (Colony, Currency, number, why: string?) -> boolean,
	-- Modifiers
	setSource: (Colony, string, { Types.Modifier }) -> (), -- replaces everything that source contributed
	stat: (Colony, string, string?, number?) -> number, -- (stat, tag, base)
	has: (Colony, string) -> boolean, -- finished research id
	pass: (Colony, string) -> boolean,
	-- Messages; dropped until the client is ready
	toast: (Colony, "info" | "quiet" | "good" | "bad" | "war" | "reward", string) -> (),
	effect: (Colony, string, any?) -> (),
}

local FLUSH_INTERVAL = 0.1

local ColonyService = {}
local store: any = nil
local colonies: { [Player]: Colony } = {}
local residents: { [string]: Colony } = {} -- by id, wild ones included
local slots: { [string]: Colony } = {}
local internals: {
	[Colony]: {
		session: any,
		writer: Patch.Writer,
		sources: Modifiers.Sources,
		resolved: Modifiers.Resolved,
		wiped: boolean?,
	},
} =
	{}
local loading: { [Player]: boolean } = {}
local pending = 0 -- loads and last saves still running; shutdown waits for them
local closing = false

function ColonyService.get(player: Player): Colony?
	return colonies[player]
end
function ColonyService.byId(id: string): Colony?
	local colony = residents[id]
	return if colony and not colony.wild then colony else nil
end
function ColonyService.all(): { [Player]: Colony }
	return colonies
end
function ColonyService.resident(id: string): Colony?
	return residents[id]
end
function ColonyService.bySlot(slot: string): Colony?
	return slots[slot]
end
function ColonyService.everyone(): { [string]: Colony }
	return residents
end

-- Registers a request handler that receives the caller's Colony. Returns (ok, messageOrResult) like Net.handle.
function ColonyService.handle(name: string, handler: (Colony, ...any) -> (boolean, any?))
	Net.handle(name, function(player: Player, ...: any)
		local colony = colonies[player]
		if not colony then
			return false, "Still loading"
		end
		local ok, answer = handler(colony, ...)
		Bus.asked:Fire(colony, name, ok, answer)
		return ok, answer
	end)
end

-- The service three calls up: whoever called give() or spend().
local function caller(): string
	return (debug.info(3, "s") :: string):match("Services%p([%w_]+)") or "other"
end

type Owner = { player: Player?, id: string, displayName: string }

local function newColony(owner: Owner, slot: string, session: any, data: any, writer: Patch.Writer): Colony
	local player = owner.player :: Player
	local inner = { session = session, writer = writer, sources = {}, resolved = {} }
	local colony = {
		player = player,
		wild = owner.player == nil,
		id = owner.id,
		displayName = owner.displayName,
		slot = slot,
		data = data,
		ready = false,
		joinedAt = Clock.now(),
	} :: any
	function colony.set(_: any, path: Patch.Path, value: any)
		writer:set(path, value)
	end
	function colony.touch(_: any, path: Patch.Path)
		writer:touch(path)
	end
	function colony.derive(_: any, key: string, value: any)
		if data.derived[key] ~= value then
			writer:set({ "derived", key }, value)
		end
	end
	function colony.give(self: any, currency: Currency, amount: number, why: string?)
		assert(amount >= 0 and amount < math.huge, "give: bad amount") -- also false for NaN
		writer:set({ currency }, data[currency] + amount)
		if player and amount > 0 then
			Bus.wallet:Fire(self, currency, amount, why or caller())
		end
	end
	function colony.spend(self: any, currency: Currency, amount: number, why: string?): boolean
		assert(amount >= 0 and amount < math.huge, "spend: bad amount")
		if data[currency] < amount then
			return false
		end
		writer:set({ currency }, data[currency] - amount)
		if player and amount > 0 then
			Bus.wallet:Fire(self, currency, -amount, why or caller())
		end
		return true
	end
	function colony.setSource(self: any, key: string, modifiers: { Types.Modifier })
		(inner.sources :: any)[key] = if #modifiers > 0 then modifiers else nil
		inner.resolved = Modifiers.resolve(inner.sources)
		self:derive("landMult", self:stat("land.price"))
		Bus.modifiers:Fire(self)
	end
	function colony.stat(_: any, stat: string, tag: string?, base: number?): number
		return Modifiers.get(inner.resolved, stat, tag, base)
	end
	function colony.has(_: any, researchId: string): boolean
		return data.research.done[researchId] == true
	end
	function colony.pass(_: any, key: string): boolean
		return data.passes[key] == true
	end
	function colony.toast(self: any, kind: string, text: string)
		if self.ready then
			Net.fire(player, "Toast", kind, text)
		end
	end
	function colony.effect(self: any, name: string, payload: any?)
		if self.ready then
			Net.fire(player, "Effect", name, payload)
		end
	end
	if player then
		internals[colony] = inner
	end
	return colony
end

local function noDerived(): Types.Derived
	return {
		workers = 0,
		employed = 0,
		workerCap = 0,
		workerMult = 1,
		jobs = 0,
		soldiers = 0,
		soldierCap = 0,
		power = 0,
		diggers = 0,
		diggersBusy = 0,
		conquered = 0,
		conquerCap = 0,
		parted = {},
		leftLand = {},
		armySlots = 1,
		incomeMult = 1,
		friendBoost = 0,
		member = false,
		researchSlots = 1,
		queenSlots = 1,
		craftSlots = 1,
		queenLuck = 1,
		shopLuck = 1,
		landMult = 1,
		carry = {},
		storageCap = Game.BASE["storage.cap"],
		output = {},
	}
end

local function saveData(colony: Colony): any
	local copy = Patch.clone(colony.data)
	copy.derived = nil
	copy.lastSeen = Clock.now()
	return copy
end

-- Yields. True only when the save is durable; ProcessReceipt depends on that.
function ColonyService.save(colony: Colony): boolean
	local inner = internals[colony]
	if not inner then
		return false
	end
	local saved = store:save(inner.session, saveData(colony))
	if inner.session.lost and colonies[colony.player] == colony then
		-- Another server owns this colony now; nothing done here would last.
		colony.player:Kick("Your colony was opened in another yard. Please rejoin.")
	end
	return saved
end

local function keyOf(userId: number | string): string
	return "p_" .. userId
end

-- Nothing of this visit is kept: the next one is the player's very first.
function ColonyService.forget(colony: Colony)
	local inner = internals[colony]
	if inner then
		inner.wiped = true
	end
end

-- Yields, for up to half a minute. Throws away the save of somebody who is in no yard. `first` sees what was in it. Returns
-- false while another server has it open, when `cancelled` says so, or when Roblox can't be reached.
function ColonyService.wipe(userId: number, cancelled: () -> boolean, first: (any) -> ()): boolean
	local session = store:load(keyOf(userId), function()
		return closing or cancelled()
	end)
	if not session then
		return false
	end
	pending += 1
	pcall(first, session.data)
	local saved = store:save(session, nil, true)
	pending -= 1
	return saved
end

-- Field by field: the whole plot, buildings included, is far too big to resend for a new colour.
local function publishIdentity(colony: Colony)
	local identity = colony.data.identity
	local plot = World.root.plots[colony.slot]
	local fields = {
		owner = colony.id,
		ownerName = colony.displayName,
		wild = if colony.wild then true else nil,
		name = identity.name,
		color = identity.color,
		emblem = identity.emblem,
	}
	for key, value in fields :: { [string]: any } do
		if (plot :: any)[key] ~= value then
			World.set({ "plots", colony.slot, key }, value)
		end
	end
end
ColonyService.publishIdentity = publishIdentity

---------------------------------------------------------------- moving in and out

local function settle(colony: Colony)
	residents[colony.id] = colony
	slots[colony.slot] = colony
	World.set({ "plots", colony.slot, "land" }, colony.data.land)
	publishIdentity(colony)
	Bus.settled:Fire(colony)
end

local function vacate(colony: Colony)
	residents[colony.id] = nil
	slots[colony.slot] = nil
	World.set({ "plots", colony.slot }, { land = {}, buildings = {} })
end

-- Lets a player's colony begin again where it is: everything in the yard that knows it lets go of it, `change` rewrites its
-- data, and it settles in anew. `change` must not yield.
function ColonyService.startOver(colony: Colony, change: () -> ())
	Bus.vacating:Fire(colony)
	World.set({ "plots", colony.slot, "buildings" }, {})
	change()
	settle(colony)
end

-- Nobody receives a wild colony's own state, so its writes are applied and forgotten.
local function mute(root: any): Patch.Writer
	return {
		root = root,
		set = function(_, path, value)
			Patch.apply(root, { p = path, v = value })
		end,
		touch = function() end,
		flush = function()
			return nil
		end,
	}
end

function ColonyService.addWild(
	id: string,
	slot: string,
	identity: { name: string, color: number, emblem: string }
): Colony
	assert(not slots[slot] and not residents[id], "that plot or id is taken")
	local data = Template.new(Clock.now(), true) :: any
	data.identity = identity
	data.protection = 0
	data.derived = noDerived()
	local colony =
		newColony({ player = nil, id = id, displayName = identity.name }, slot, nil, data, mute(data))
	settle(colony)
	return colony
end

function ColonyService.removeWild(colony: Colony)
	assert(colony.wild, "people leave by themselves")
	if residents[colony.id] == colony then
		Bus.vacating:Fire(colony)
		vacate(colony)
	end
end

-- Yards keep a plot free ahead of time; should there be none, a wild colony makes room on the spot.
local function freeSlot(): string?
	for slot = 1, Game.MAX_PLAYERS do
		local key = tostring(slot)
		if not slots[key] then
			return key
		end
	end
	local newest: Colony? = nil
	for _, colony in residents do
		if colony.wild and (not newest or colony.joinedAt > newest.joinedAt) then
			newest = colony
		end
	end
	if newest then
		ColonyService.removeWild(newest)
		return newest.slot
	end
	return nil
end

local function onJoin(player: Player)
	if colonies[player] or loading[player] then
		return
	end
	loading[player] = true
	pending += 1
	local function gone(): boolean
		return closing or not player.Parent
	end
	local session = store:load(keyOf(player.UserId), gone)
	-- Gives the profile back exactly as it was found.
	local function refuse(reason: string?)
		if session then
			store:save(session, session.data, true)
		end
		loading[player] = nil
		pending -= 1
		if reason and player.Parent then
			player:Kick(reason)
		end
	end
	if gone() then
		refuse()
		return
	elseif not session then
		refuse("Your colony is still being saved by another yard. Please rejoin in a few minutes.")
		return
	end
	local upgraded, result = pcall(function()
		return Template.upgrade(Patch.clone(session.data), Clock.now())
	end)
	if not upgraded then
		warn(`[ColonyService] can't read the save of {player.UserId}: {result}`)
		refuse("Your colony could not be opened. Please try another yard.")
		return
	end
	local slot = freeSlot()
	if not slot then
		refuse("This yard is full. Please try another one.")
		return
	end
	loading[player] = nil
	pending -= 1

	local data = result :: any
	-- for the loading screen, which has to know before anything else is there; a save is always later than its start
	player:SetAttribute(
		"Visit",
		if data.lastSeen <= data.createdAt
			then "first"
			elseif World.root.nightMarket.open then "night"
			else "day"
	)
	if data.identity.name == "" then
		local index = tonumber(slot) :: number
		data.identity = {
			-- cut on a character boundary: half a character is invalid UTF-8 and could never be saved
			name = player.DisplayName:sub(1, (utf8.offset(player.DisplayName, 13) or 0) - 1) .. "'s Mound",
			color = index,
			emblem = Palette.emblems[index],
		}
	end
	data.derived = noDerived()

	local owner = { player = player, id = tostring(player.UserId), displayName = player.DisplayName }
	local colony = newColony(owner, slot, session, data, Patch.writer(data))
	colonies[player] = colony
	settle(colony)
	Bus.joined:Fire(colony)
end

local function onLeave(player: Player)
	Net.forget(player)
	local colony = colonies[player]
	if not colony then
		return
	end
	Bus.vacating:Fire(colony)
	Bus.leaving:Fire(colony)
	local inner = internals[colony]
	local data = if inner.wiped then nil else saveData(colony)
	colonies[player] = nil
	internals[colony] = nil
	vacate(colony)
	World.set({ "leaders", colony.id }, nil)
	pending += 1
	local saved = store:save(inner.session, data, true)
	pending -= 1
	Bus.left:Fire(colony, saved)
end

local function flush()
	local shared = World.writer:flush()
	for player, colony in colonies do
		local mine = internals[colony].writer:flush()
		if colony.ready and (mine or shared) then
			Net.fire(player, "State", "patch", mine, shared)
		end
	end
end

function ColonyService.Init()
	store = ProfileStore.new(if RunService:IsStudio() then Game.DATASTORE .. "_studio" else Game.DATASTORE) -- test saves never touch live ones
	ColonyService.handle("Ready", function(colony)
		if colony.ready then
			return true
		end
		flush() -- so queued patches are not replayed on top of the snapshot
		colony.ready = true
		Net.fire(colony.player, "State", "snapshot", Patch.clone(colony.data), Patch.clone(World.root))
		Bus.ready:Fire(colony)
		return true
	end)
end

function ColonyService.Start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(onLeave)
	-- Deferred until every service has started: without DataStores (Studio) loading does not yield, and the services
	-- below would miss the join.
	for _, player in Players:GetPlayers() :: { any } do
		task.defer(onJoin, player)
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= FLUSH_INTERVAL then
			elapsed = 0
			flush()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Game.AUTOSAVE_SECONDS)
			for player, colony in table.clone(colonies) do
				if colonies[player] == colony then
					ColonyService.save(colony)
					task.wait(0.5) -- spread the requests out
				end
			end
		end
	end)

	game:BindToClose(function()
		closing = true
		for _, player in Players:GetPlayers() :: { any } do
			task.spawn(onLeave, player)
		end
		local deadline = os.clock() + 25
		repeat
			task.wait(0.1)
		until (pending == 0 and next(colonies) == nil) or os.clock() > deadline
	end)
end
return ColonyService
