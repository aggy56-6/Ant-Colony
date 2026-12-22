--!strict
-- Session-locked saves on top of DataStoreService. A profile is only ever writable by one server:
-- load() takes a lock inside UpdateAsync, save() refreshes it, release() drops it. If the lock is lost, saving stops.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

export type Record = { data: any, lock: { job: string, at: number }? }
export type Session = { key: string, data: any, alive: boolean, started: number?, written: number? }

local LOCK_TTL = 600 -- a crashed server's lock is ignored after this long
local LOAD_ATTEMPTS = 8
local RETRY_WAIT = 4

local ProfileStore = {}
ProfileStore.__index = ProfileStore

local function retry<T>(attempts: number, fn: () -> T): (boolean, T | string)
	local ok, result
	for i = 1, attempts do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if i < attempts then
			task.wait(2 ^ (i - 1) * 0.5)
		end
	end
	return false, tostring(result)
end

function ProfileStore.new(name: string)
	local self = setmetatable({
		store = nil :: any,
		memory = {} :: { [string]: any },
		job = if game.JobId ~= "" then game.JobId else "studio",
	}, ProfileStore)
	local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	if ok and RunService:IsStudio() then
		-- Studio without API access: probe once, fall back to memory so the game still runs.
		ok = pcall(function()
			(store :: any):GetAsync("probe")
		end)
	end
	if ok then
		self.store = store
	else
		warn("[ProfileStore] DataStores unavailable; saves are in memory only for this session")
	end
	return self
end

-- Yields. Returns nil when the profile is locked elsewhere or the DataStore is down; the caller must kick, never play on.
function ProfileStore.load(self: any, key: string): Session?
	if not self.store then
		return { key = key, data = self.memory[key], alive = true }
	end
	for attempt = 1, LOAD_ATTEMPTS do
		local locked = false
		local ok, record = retry(3, function()
			locked = false
			return self.store:UpdateAsync(key, function(old: Record?): Record?
				local now = os.time()
				if old and old.lock and old.lock.job ~= self.job and now - old.lock.at < LOCK_TTL then
					locked = true
					return nil -- cancels the write
				end
				return { data = old and old.data, lock = { job = self.job, at = now } }
			end)
		end)
		if ok and not locked and record then
			return { key = key, data = (record :: any).data, alive = true }
		end
		if attempt < LOAD_ATTEMPTS then
			task.wait(RETRY_WAIT) -- usually the previous server is still saving
		end
	end
	return nil
end

-- Yields. `release` drops the lock. Returns true only when the data is durably stored.
function ProfileStore.save(self: any, session: Session, data: any, release: boolean?): boolean
	if not session.alive then
		return false
	end
	if release then
		session.alive = false
	end
	if not self.store then
		self.memory[session.key] = data
		return true
	end
	-- A retried older save must not land on top of a newer one.
	local order = (session.started or 0) + 1
	session.started = order
	local lost = false
	local ok, err = retry(if release then 5 else 3, function()
		lost = false
		return self.store:UpdateAsync(session.key, function(old: Record?): Record?
			if old and old.lock and old.lock.job ~= self.job then
				lost = true
				return nil
			elseif (session.written or 0) > order then
				return nil
			end
			return { data = data, lock = if release then nil else { job = self.job, at = os.time() } }
		end)
	end)
	if lost then
		session.alive = false
		warn(`[ProfileStore] lost the lock on {session.key}; not saving`)
		return false
	elseif not ok then
		warn(`[ProfileStore] save failed for {session.key}: {err}`)
	else
		session.written = math.max(session.written or 0, order)
	end
	return ok
end
return ProfileStore
