--!strict
-- State replication: the server mutates a tree through a Patch.Writer and flushes batches of { path, value };
-- the client applies them to its copy. A patch with no value deletes the key.
export type Path = { string | number }
export type Patch = { p: Path, v: any }

local Patch = {}

function Patch.apply(root: { [any]: any }, patch: Patch)
	local node = root
	local path = patch.p
	for i = 1, #path - 1 do
		local nextNode = node[path[i]]
		if type(nextNode) ~= "table" then
			nextNode = {}
			node[path[i]] = nextNode
		end
		node = nextNode
	end
	node[path[#path]] = patch.v
end

function Patch.clone(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, item in v do
		out[k] = Patch.clone(item)
	end
	return out
end

export type Writer = {
	root: { [any]: any },
	set: (Writer, Path, any) -> (), -- applies to root and queues the change
	touch: (Writer, Path) -> (), -- queue the current value at a path that was mutated directly
	flush: (Writer) -> { Patch }?, -- nil when nothing changed
}

-- Later writes to the same path within a batch replace earlier ones; a write to a parent drops queued children.
function Patch.writer(root: { [any]: any }): Writer
	local queued: { [string]: { path: Path, order: number } } = {}
	local order = 0
	local count = 0
	local writer = { root = root }

	function writer.touch(_: any, path: Path)
		local key = table.concat(path :: any, "\0")
		order += 1
		if not queued[key] then
			count += 1
		end
		queued[key] = { path = table.clone(path), order = order }
	end
	function writer.set(self: any, path: Path, value: any)
		Patch.apply(root, { p = path, v = value })
		self:touch(path)
	end
	function writer.flush(_: any): { Patch }?
		if count == 0 then
			return nil
		end
		local list: { { path: Path, order: number } } = {}
		for _, q in queued do
			-- skip when an ancestor is queued too: its value already includes this one
			local covered = false
			local prefix = ""
			for i = 1, #q.path - 1 do
				prefix = if i == 1 then tostring(q.path[1]) else prefix .. "\0" .. tostring(q.path[i])
				if queued[prefix] then
					covered = true
					break
				end
			end
			if not covered then
				table.insert(list, q)
			end
		end
		table.sort(list, function(a, b)
			return a.order < b.order
		end)
		local out: { Patch } = {}
		for i, q in list do
			local value: any = root
			for _, k in q.path do
				value = if type(value) == "table" then value[k] else nil
			end
			out[i] = { p = q.path, v = Patch.clone(value) }
		end
		queued = {}
		count = 0
		return out
	end
	return writer :: any
end
return Patch
