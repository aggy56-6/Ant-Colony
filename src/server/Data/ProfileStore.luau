--!strict
-- Session-locked saves on top of DataStoreService. A profile is only ever writable by one server:
-- load() takes a lock inside UpdateAsync, save() refreshes it, a releasing save drops it. If the lock is lost, the
-- session dies and saving stops. Within one server a key has one session at a time: a quick rejoin waits for the last
-- save of the visit before it.
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

-- `by` is the session that wrote the record last
export type Record = { data: any, lock: { job: string, at: number }?, by: string? }
export type Session = {
	key: string,
	id: string,
	data: any,
	alive: boolean, -- may still write
	lost: boolean, -- another server took the profile over
	started: number,
	written: number,
}

local LOCK_TTL = 600 -- a crashed server's lock is ignored after this long
local LOAD_ATTEMPTS = 8
local RETRY_WAIT = 4
local SAVE_TRIES = 3
local RELEASE_TRIES = 9 -- about 24 s, what a closing server can spare: nobody is left to try again after this one
local MAX_BACKOFF = 4
local LATE_WAIT = 20 -- pause between further tries once a visit's last save has failed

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
			task.wait(math.min(MAX_BACKOFF, 2 ^ (i - 1) * 0.5))
		end
	end
	return false, tostring(result)
end

-- JSON has no NaN or infinity; a profile holding one must never replace a good save. Returns where it is.
local function broken(v: any, path: string): string?
	if type(v) == "number" and (v ~= v or math.abs(v) == math.huge) then
		return path
	elseif type(v) == "table" then
		for k, item in v do
			local at = broken(item, `{path}.{tostring(k)}`)
			if at then
				return at
			end
		end
	end
	return nil
end

function ProfileStore.new(name: string)
	local self = setmetatable({
		store = nil :: any,
		memory = nil :: { [string]: any }?, -- stands in for the store in Studio only
		busy = {} :: { [string]: boolean }, -- keys with a session here, until its last save is done
		unsaved = {} :: { [string]: { data: any, by: string } }, -- last saves that failed; see `late`
		sessions = 0,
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
	elseif RunService:IsStudio() then
		self.memory = {}
		warn("[ProfileStore] DataStores unavailable; saves are in memory only for this session")
	else
		warn(`[ProfileStore] DataStores unavailable, nobody can load: {store}`)
	end
	return self
end

local function open(self: any, key: string, data: any): Session
	self.sessions += 1
	local id = `{self.job}:{self.sessions}`
	return { key = key, id = id, data = data, alive = true, lost = false, started = 0, written = 0 }
end

-- Yields. Returns nil when the profile is locked elsewhere, the DataStore is down or `cancelled` says so; the caller
-- must kick, never play on. Every session has to end in a releasing save.
function ProfileStore.load(self: any, key: string, cancelled: (() -> boolean)?): Session?
	local giveUp = os.clock() + LOAD_ATTEMPTS * RETRY_WAIT
	while self.busy[key] do
		if os.clock() > giveUp or (cancelled and cancelled()) then
			return nil
		end
		task.wait(0.25)
	end
	if self.memory then
		self.busy[key] = true
		return open(self, key, self.memory[key])
	elseif not self.store then
		return nil
	end
	self.busy[key] = true
	local kept = self.unsaved[key]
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
				local data = old and old.data
				if kept and old and old.lock and old.lock.job == self.job then
					data = kept.data -- still our lock, so nobody has played on from the older save
				end
				return { data = data, lock = { job = self.job, at = now } }
			end)
		end)
		if ok and not locked and record then
			self.unsaved[key] = nil
			return open(self, key, (record :: any).data)
		end
		if attempt == LOAD_ATTEMPTS or (cancelled and cancelled()) then
			break
		end
		task.wait(RETRY_WAIT) -- usually the previous server is still saving
	end
	self.busy[key] = nil
	return nil
end

-- The store was down for the whole of a visit's last save. While the lock is still ours, keep trying, and let load()
-- hand the data back if the player returns to this server first.
local function late(self: any, key: string, entry: { data: any, by: string })
	local giveUp = os.clock() + LOCK_TTL
	while os.clock() < giveUp do
		task.wait(LATE_WAIT)
		if self.unsaved[key] ~= entry then
			return
		elseif not self.busy[key] then
			self.busy[key] = true
			local ok = pcall(function()
				self.store:UpdateAsync(key, function(old: Record?): Record?
					if not (old and old.lock and old.lock.job == self.job) then
						return nil -- it landed after all, or another server has taken over
					end
					return { data = entry.data, lock = nil, by = entry.by }
				end)
			end)
			self.busy[key] = nil
			if ok then
				break
			end
		end
	end
	if self.unsaved[key] == entry then
		self.unsaved[key] = nil
	end
end

-- Yields. `release` drops the lock and ends the session. Returns true only when the data is durably stored.
function ProfileStore.save(self: any, session: Session, data: any, release: boolean?): boolean
	if not session.alive then
		if release then
			self.busy[session.key] = nil
		end
		return false
	end
	if release then
		session.alive = false
	end
	local fault = broken(data, "data")
	if fault then
		warn(`[ProfileStore] {session.key} has a bad number at {fault}; keeping the last good save`)
	end
	if self.memory then
		if not fault then
			self.memory[session.key] = data
		end
		if release then
			self.busy[session.key] = nil
		end
		return fault == nil
	end
	-- A retried older save must not land on top of a newer one.
	session.started += 1
	local order = session.started
	local lost = false
	local ok, err = retry(if release then RELEASE_TRIES else SAVE_TRIES, function()
		lost = false
		return self.store:UpdateAsync(session.key, function(old: Record?): Record?
			if session.written > order then
				return nil
			elseif not (old and old.lock and old.lock.job == self.job) then
				-- Our own release may have landed although the call reported an error.
				lost = not (release and old and old.by == session.id)
				return nil
			end
			return {
				data = if fault then old.data else data,
				lock = if release then nil else { job = self.job, at = os.time() },
				by = session.id,
			}
		end)
	end)
	if release then
		if not ok and not fault then
			local entry = { data = data, by = session.id }
			self.unsaved[session.key] = entry
			task.spawn(late, self, session.key, entry)
		end
		self.busy[session.key] = nil
	end
	if lost then
		session.alive = false
		session.lost = true
		warn(`[ProfileStore] lost the lock on {session.key}; not saving`)
		return false
	elseif not ok then
		warn(`[ProfileStore] save failed for {session.key}: {err}`)
	else
		session.written = math.max(session.written, order)
	end
	return ok and fault == nil
end
return ProfileStore
