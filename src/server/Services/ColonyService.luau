--!strict
-- Owns every player's loaded colony: profile, replication, wallet and modifier stack. The base layer of the server.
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
	player: Player,
	id: string, -- user id as a string; the owner key used everywhere
	slot: string, -- plot slot "1".."6"
	data: Types.PlayerState,
	ready: boolean, -- client has its snapshot
	joinedAt: number,
	-- Replicated writes. Mutating `data` directly is fine when followed by touch() on the changed path.
	set: (Colony, Patch.Path, any) -> (),
	touch: (Colony, Patch.Path) -> (),
	derive: (Colony, string, any) -> (), -- writes data.derived[key] only when it changed
	-- Wallet
	give: (Colony, Currency, number) -> (),
	spend: (Colony, Currency, number) -> boolean,
	-- Modifiers
	setSource: (Colony, string, { Types.Modifier }) -> (), -- replaces everything that source contributed
	stat: (Colony, string, string?, number?) -> number, -- (stat, tag, base)
	has: (Colony, string) -> boolean, -- finished research id
	pass: (Colony, string) -> boolean,
	-- Messages; dropped until the client is ready
	toast: (Colony, "info" | "good" | "bad" | "reward", string) -> (),
	effect: (Colony, string, any?) -> (),
}

local FLUSH_INTERVAL = 0.1

local ColonyService = {}
local store: any = nil
local colonies: { [Player]: Colony } = {}
local byId: { [string]: Colony } = {}
local internals: { [Colony]: { session: any, writer: Patch.Writer, sources: Modifiers.Sources, resolved: Modifiers.Resolved } } =
	{}
local loading: { [Player]: boolean } = {}
local saving = 0

function ColonyService.get(player: Player): Colony?
	return colonies[player]
end
function ColonyService.byId(id: string): Colony?
	return byId[id]
end
function ColonyService.bySlot(slot: string): Colony?
	for _, c in colonies do
		if c.slot == slot then
			return c
		end
	end
	return nil
end
function ColonyService.all(): { [Player]: Colony }
	return colonies
end

-- Registers a request handler that receives the caller's Colony. Returns (ok, messageOrResult) like Net.handle.
function ColonyService.handle(name: string, handler: (Colony, ...any) -> (boolean, any?))
	Net.handle(name, function(player: Player, ...: any)
		local colony = colonies[player]
		if not colony then
			return false, "Still loading"
		end
		return handler(colony, ...)
	end)
end

local function newColony(player: Player, slot: string, session: any, data: any): Colony
	local writer = Patch.writer(data)
	local inner = { session = session, writer = writer, sources = {}, resolved = {} }
	local colony = {
		player = player,
		id = tostring(player.UserId),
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
	function colony.give(_: any, currency: Currency, amount: number)
		assert(amount >= 0 and amount == amount, "give: bad amount")
		writer:set({ currency }, data[currency] + amount)
	end
	function colony.spend(_: any, currency: Currency, amount: number): boolean
		assert(amount >= 0 and amount == amount, "spend: bad amount")
		if data[currency] < amount then
			return false
		end
		writer:set({ currency }, data[currency] - amount)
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
	internals[colony] = inner
	return colony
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
	return inner ~= nil and store:save(inner.session, saveData(colony))
end

local function freeSlot(): string?
	for slot = 1, Game.MAX_PLAYERS do
		local key = tostring(slot)
		if not World.root.plots[key].owner then
			return key
		end
	end
	return nil
end

local function publishIdentity(colony: Colony)
	local identity = colony.data.identity
	local base: Patch.Path = { "plots", colony.slot }
	local plot = World.root.plots[colony.slot]
	plot.owner = colony.id
	plot.ownerName = colony.player.DisplayName
	plot.name = identity.name
	plot.color = identity.color
	plot.emblem = identity.emblem
	plot.land = colony.data.land
	World.writer:touch(base)
end
ColonyService.publishIdentity = publishIdentity

local function onJoin(player: Player)
	if colonies[player] or loading[player] then
		return
	end
	loading[player] = true
	local session = store:load("p_" .. player.UserId)
	loading[player] = nil
	if not session then
		player:Kick("Your colony is still being saved by another server. Please rejoin in a minute.")
		return
	end
	if not player.Parent then -- left while loading
		store:save(session, session.data, true)
		return
	end
	local slot = freeSlot()
	if not slot then
		store:save(session, session.data, true)
		player:Kick("This yard is full. Please try another server.")
		return
	end

	local data = Template.upgrade(session.data, Clock.now()) :: any
	if data.identity.name == "" then
		local index = tonumber(slot) :: number
		data.identity = {
			-- cut on a character boundary: half a character is invalid UTF-8 and could never be saved
			name = player.DisplayName:sub(1, (utf8.offset(player.DisplayName, 13) or 0) - 1) .. "'s Mound",
			color = index,
			emblem = Palette.emblems[index],
		}
	end
	data.derived = {
		workers = 0,
		workerCap = 0,
		jobs = 0,
		soldiers = 0,
		soldierCap = 0,
		diggers = 0,
		diggersBusy = 0,
		conquered = 0,
		conquerCap = 0,
		armySlots = 1,
		incomeMult = 1,
		friendBoost = 0,
		researchSlots = 1,
		queenSlots = 1,
		craftSlots = 1,
		queenLuck = 1,
		landMult = 1,
		output = {},
	} :: Types.Derived

	local colony = newColony(player, slot, session, data)
	colonies[player] = colony
	byId[colony.id] = colony
	publishIdentity(colony)
	Bus.joined:Fire(colony)
end

local function onLeave(player: Player)
	Net.forget(player)
	local colony = colonies[player]
	if not colony then
		return
	end
	Bus.leaving:Fire(colony)
	local inner = internals[colony]
	local data = saveData(colony)
	colonies[player] = nil
	byId[colony.id] = nil
	internals[colony] = nil
	World.set({ "plots", colony.slot }, { land = {}, buildings = {} })
	World.set({ "leaders", colony.id }, nil)
	saving += 1
	store:save(inner.session, data, true)
	saving -= 1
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
	store = ProfileStore.new(Game.DATASTORE)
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
	for _, player in Players:GetPlayers() :: { any } do
		task.spawn(onJoin, player)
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
		for _, player in Players:GetPlayers() :: { any } do
			task.spawn(onLeave, player)
		end
		local deadline = os.clock() + 25
		repeat
			task.wait(0.1)
		until (saving == 0 and next(colonies) == nil) or os.clock() > deadline
	end)
end
return ColonyService
