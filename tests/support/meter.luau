-- Counts the work game code gives the engine: property writes (all of them, and those that change something), parts
-- moved, and per frame loop the milliseconds and writes. Counts are exact; milliseconds are Lune's and only good for
-- comparing two versions of the code.
local Meter = {}
Meter.__index = Meter
local active = nil -- the meter that is recording

local hooked = false
local function hook(h)
	if hooked then
		return
	end
	hooked = true
	local mock = getmetatable(h.game)
	local set, index = mock.__newindex, mock.__index
	local create = h.instance
	mock.__newindex = function(inst, key, value)
		local m = active
		if m and not m.moving and string.byte(key) ~= 95 then
			m.writes += 1
			m.source.writes += 1
			if index(inst, key) ~= value then
				m.changed += 1
				m.source.changed += 1
				local name = inst._class .. "." .. key
				m.kinds[name] = (m.kinds[name] or 0) + 1
				if inst._info.isa.GuiBase2d or inst._info.isa.UIBase then
					m.source.gui += 1
				end
			end
		end
		return set(inst, key, value)
	end
	getmetatable(h).instance = function(self, class, ...)
		if active then
			active.created += 1
		end
		return create(self, class, ...)
	end
end

local function fresh()
	return { writes = 0, changed = 0, moved = 0, gui = 0, seconds = 0, runs = 0 }
end

function Meter.new(h)
	hook(h)
	local m = setmetatable({ h = h, wrapped = {} }, Meter)
	m:reset()
	local ws = h:service("Workspace")
	local bulk = ws.BulkMoveTo
	ws._props.BulkMoveTo = function(self, parts, frames, mode)
		if active == m then
			m.moved += #parts
			m.source.moved += #parts
			m.moving = true
			bulk(self, parts, frames, mode)
			m.moving = false
		else
			bulk(self, parts, frames, mode)
		end
	end
	return m
end

function Meter:reset()
	self.writes, self.changed, self.moved, self.created = 0, 0, 0, 0
	self.kinds, self.loops, self.source = {}, {}, fresh()
	self.moving = false
end

-- Books the cost of every per-frame loop under the file it is written in.
function Meter:watchLoops()
	local function wrap(owner)
		if self.wrapped[owner] then
			return
		end
		local fn = owner.fn
		self.wrapped[owner] = true
		local name = debug.info(fn, "s"):match("([%w_]+)%.[%w%.]*luau") or "?"
		owner.fn = function(...)
			if active ~= self then
				return fn(...)
			end
			local loop = self.loops[name]
			if not loop then
				loop = fresh()
				self.loops[name] = loop
			end
			local before = self.source
			self.source = loop
			local from = os.clock()
			fn(...)
			loop.seconds += os.clock() - from
			loop.runs += 1
			self.source = before
		end
	end
	for _, signal in self.h:service("RunService")._signals do
		for _, c in signal.handlers do
			wrap(c)
		end
	end
	for _, step in self.h.renderSteps do
		wrap(step)
	end
end

-- Runs `seconds` of virtual time at `fps` and returns the totals per frame.
function Meter:record(seconds, fps, each)
	local h = self.h
	self:watchLoops()
	self:reset()
	local frames = math.round(seconds * fps)
	local spent = 0
	for i = 1, frames do
		if each then
			each(i)
		end
		active = self
		local from = os.clock()
		h:advance(1 / fps, 1 / fps)
		spent += os.clock() - from
		active = nil
	end
	local out = {
		writes = self.writes / frames,
		changed = self.changed / frames,
		moved = self.moved / frames,
		created = self.created / frames,
		ms = spent / frames * 1000,
		loops = {},
		kinds = {},
	}
	for name, l in self.loops do
		out.loops[name] = {
			writes = l.writes / frames,
			changed = l.changed / frames,
			gui = l.gui / frames,
			moved = l.moved / frames,
			ms = l.seconds / frames * 1000,
		}
	end
	for name, n in self.kinds do
		out.kinds[name] = n / frames
	end
	return out
end

-- Everything that ought to be back where it was once a window is closed.
function Meter.holds(h, root)
	local handlers, instances, viewports, shown = 0, 0, 0, 0
	local function count(inst)
		for _, signal in inst._signals do
			handlers += #signal.handlers
		end
	end
	for _, service in h.services do
		count(service)
	end
	for _, d in root:GetDescendants() do
		count(d)
		instances += 1
		if d._class == "ViewportFrame" then
			viewports += 1
			local at = d
			while at and at ~= root and (not at._info.isa.GuiObject or at.Visible) do
				at = at.Parent
			end
			shown += if at == root then 1 else 0
		end
	end
	return {
		handlers = handlers,
		instances = instances,
		viewports = viewports,
		shown = shown,
		timers = #h.timers,
	}
end

return Meter
