--!strict
-- The client's read-only copy of the server's state. `State.me` is Types.PlayerState, `State.world` is Types.WorldState.
-- observe(path, fn) calls fn now and again whenever anything at, above or below the path changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Net = require(Shared.Net)
local Patch = require(Shared.Net.Patch)
local Signal = require(Shared.Util.Signal)

local State = {
	me = {} :: Types.PlayerState,
	world = {} :: Types.WorldState,
	ready = false,
	loaded = Signal.new() :: Signal.Signal<>,
}
type Observer = { path: { string }, fn: (any) -> (), dirty: boolean }
local observers: { Observer } = {}

local function read(path: { string }): any
	local node: any = State
	for _, key in path do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return node
end

-- path is dotted and starts with "me" or "world", e.g. "me.sugar", "world.territories.picnic". Returns a disconnect function.
function State.observe(path: string, fn: (any) -> ()): () -> ()
	local observer: Observer = { path = string.split(path, "."), fn = fn, dirty = false }
	table.insert(observers, observer)
	if State.ready then
		task.spawn(fn, read(observer.path))
	end
	return function()
		local i = table.find(observers, observer)
		if i then
			table.remove(observers, i)
		end
	end
end
function State.get(path: string): any
	return read(string.split(path, "."))
end
-- Yields until the first snapshot has arrived.
function State.wait()
	while not State.ready do
		task.wait()
	end
end

local function applyAll(root: string, patches: { Patch.Patch }?)
	if not patches then
		return
	end
	local tree = (State :: any)[root]
	for _, patch in patches do
		Patch.apply(tree, patch)
		for _, o in observers do
			if not o.dirty and o.path[1] == root then
				local related = true
				for i = 1, math.min(#patch.p, #o.path - 1) do
					if tostring(patch.p[i]) ~= o.path[i + 1] then
						related = false
						break
					end
				end
				o.dirty = related
			end
		end
	end
end

local function notify()
	for _, o in table.clone(observers) do
		if o.dirty then
			o.dirty = false
			task.spawn(o.fn, read(o.path))
		end
	end
end

function State.Init()
	Net.on("State", function(kind: string, a: any, b: any)
		if kind == "snapshot" then
			State.me = a
			State.world = b
			State.ready = true
			for _, o in observers do
				o.dirty = true
			end
			notify()
			State.loaded:Fire()
		elseif State.ready then
			applyAll("me", a)
			applyAll("world", b)
			notify()
		end
	end)
	task.spawn(function()
		repeat
			local ok = Net.request("Ready")
			if not ok then
				task.wait(0.5)
			end
		until ok
	end)
end
return State
