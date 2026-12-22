--!strict
-- Supercolony documents shared by every server, the index that keeps tags unique, the trophy ranking, and a nudge that
-- tells other servers to look again. A document only ever changes inside UpdateAsync, so two servers can't overwrite
-- each other. Everything here yields unless noted.
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Types = require(ReplicatedStorage.Shared.Types)
local Patch = require(ReplicatedStorage.Shared.Net.Patch)
type Doc = Types.Supercolony
type TagRecord = { group: string, at: number }

local SUFFIX = if RunService:IsStudio() then "_studio" else "" -- test groups never touch live ones
local DOCS = "AntColonyGroups_v1" .. SUFFIX -- "g_<group id>" documents and "t_<TAG>" records
local RANKS = "AntColonyGroupRanks_v1" .. SUFFIX
local TOPIC = "Supercolony_"
local TRIES = 4
local TAG_GRACE = 600 -- a tag whose founding never finished is free again after this long
local RESERVE = 15 -- requests kept back for saving players

local GroupStore = {
	deadline = math.huge, -- os.clock() after which nothing is retried; set while the server closes
}

local function open(name: string, ordered: boolean): any
	local ok, store = pcall(function(): any
		return if ordered
			then DataStoreService:GetOrderedDataStore(name)
			else DataStoreService:GetDataStore(name)
	end)
	if ok and RunService:IsStudio() then
		ok = pcall(function()
			local probe: any = store
			probe:GetAsync("probe")
		end)
	end
	return if ok then store else nil
end
local docs: any = open(DOCS, false)
local ranks: any = if docs then open(RANKS, true) else nil
local memory: { [string]: any } = {} -- stands in for `docs` in Studio without API access

local function attempt(fn: () -> ()): boolean
	for i = 1, TRIES do
		local ok, err: any = pcall(fn :: any)
		if ok then
			return true
		end
		local pause = 2 ^ (i - 1) * 0.5
		if i == TRIES or os.clock() + pause > GroupStore.deadline then
			warn(`[GroupStore] {err}`)
			break
		end
		task.wait(pause)
	end
	return false
end

-- Doesn't yield. False while optional reads and flushes should wait.
function GroupStore.idle(): boolean
	local ok, budget = pcall(function()
		return math.min(
			DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync),
			DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync)
		)
	end)
	return not ok or budget > RESERVE
end

local function read(key: string): (boolean, any)
	if not docs then
		return RunService:IsStudio(), Patch.clone(memory[key])
	end
	local value: any = nil
	local ok = attempt(function()
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		value = docs:GetAsync(key, options)
	end)
	return ok, value
end

-- `fn` gets the stored value and returns the one to write, or nil to leave it. It may run several times.
local function update(key: string, fn: (any) -> any): boolean
	if not docs then
		local value = fn(Patch.clone(memory[key]))
		if value ~= nil then
			memory[key] = Patch.clone(value)
		end
		return RunService:IsStudio()
	end
	return attempt(function()
		docs:UpdateAsync(key, fn)
	end)
end

---------------------------------------------------------------- documents

-- (true, nil) when there is no such group; false when it could not be read.
function GroupStore.load(id: string): (boolean, Doc?)
	return read("g_" .. id)
end

-- Runs one transaction. `fn` edits the document, or returns a new one, and says whether to write it. Returns whether
-- the store answered at all, and the document as it is now.
function GroupStore.change(id: string, fn: (Doc?) -> (boolean, Doc?)): (boolean, Doc?)
	local result: Doc? = nil
	local ran = update("g_" .. id, function(old: Doc?): Doc?
		local rev = if old then old.rev else 0
		local write, new = fn(old)
		local doc = new or old
		result = doc
		if write and doc then
			doc.rev = rev + 1
			return doc
		end
		return nil
	end)
	-- the caller keeps this copy, so it must not share tables with what was written
	return ran, if ran then Patch.clone(result) else nil
end

---------------------------------------------------------------- tags

-- True when the tag is ours now; the second result is false when the store could not be asked.
function GroupStore.claimTag(tag: string, id: string): (boolean, boolean)
	local ok, held = read("t_" .. tag)
	local stale: string? = nil
	if not ok then
		return false, false
	elseif held and held.group ~= id and held.group ~= "" then
		local record: TagRecord = held
		local answered, doc = GroupStore.load(record.group)
		if not answered then
			return false, false
		elseif doc and not doc.disbanded or not doc and os.time() - record.at < TAG_GRACE then
			return false, true
		end
		stale = record.group
	end
	local mine = false
	local ran = update("t_" .. tag, function(old: TagRecord?): TagRecord?
		mine = old == nil or old.group == id or old.group == "" or old.group == stale
		return if mine then { group = id, at = os.time() } else nil
	end)
	return ran and mine, ran
end

function GroupStore.freeTag(tag: string, id: string)
	update("t_" .. tag, function(old: TagRecord?): TagRecord?
		return if old and old.group == id then { group = "", at = 0 } else nil
	end)
end

function GroupStore.findTag(tag: string): (boolean, Doc?)
	local ok, record = read("t_" .. tag)
	if not ok or not record or record.group == "" then
		return ok, nil
	end
	local answered, doc = GroupStore.load(record.group)
	return answered, if doc and doc.tag == tag and not doc.disbanded then doc else nil
end

---------------------------------------------------------------- ranking

-- Trophies only ever grow, so the highest number wins when servers write out of order.
function GroupStore.rank(id: string, trophies: number)
	if ranks then
		attempt(function()
			ranks:UpdateAsync(id, function(old: number?): number?
				return if old and old >= trophies then nil else trophies
			end)
		end)
	end
end

function GroupStore.unrank(id: string)
	if ranks then
		attempt(function()
			ranks:RemoveAsync(id)
		end)
	end
end

function GroupStore.top(count: number): (boolean, { string })
	local ids: { string } = {}
	if not ranks then
		for key, value in memory do
			if key:sub(1, 2) == "g_" and not value.disbanded then
				table.insert(ids, value.id)
			end
		end
		return true, ids
	end
	local ok = attempt(function()
		ids = {}
		for _, entry in ranks:GetSortedAsync(false, count):GetCurrentPage() do
			table.insert(ids, entry.key)
		end
	end)
	return ok, ids
end

---------------------------------------------------------------- nudges

-- Messages may be lost, so they only make a change show sooner; polling finds it anyway. Doesn't yield.
function GroupStore.nudge(id: string, rev: number)
	task.spawn(pcall, function()
		MessagingService:PublishAsync(TOPIC .. id, { rev = rev, job = game.JobId })
	end)
end

-- Calls `fn` with the newest revision whenever another server changed the group. Doesn't yield; returns a stop function.
function GroupStore.watch(id: string, fn: (number) -> ()): () -> ()
	local connection: RBXScriptConnection? = nil
	local stopped = false
	task.spawn(function()
		local ok, result = pcall(function()
			return MessagingService:SubscribeAsync(TOPIC .. id, function(message: any)
				local data = message.Data
				if not stopped and type(data) == "table" and data.job ~= game.JobId then
					fn(tonumber(data.rev) or 0)
				end
			end)
		end)
		if ok then
			connection = result
			if stopped then
				result:Disconnect()
			end
		end
	end)
	return function()
		stopped = true
		if connection then
			connection:Disconnect()
		end
	end
end
return GroupStore
