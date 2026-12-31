-- Headless Roblox: enough of the engine to boot this game's server and clients under Lune, on virtual time.
-- Real datatypes and property validation come from @lune/roblox; class members come from api.json.
-- What it does NOT do: physics, rendering, GUI layout, animation playback, raycasts against geometry.
--
--   local h = Harness.new({ project = true })       -- maps src/ into the tree
--   local server = h:env("server"); h:runScripts("server")
--   Harness.new({ bots = false }) keeps wild colonies away, for tests that count on an empty yard
--   Harness.new({ world = true }) also builds the scenery, which is skipped by default because it is slow
--   local player = h:join("Alice", 1001)            -- fires PlayerAdded
--   local client = h:env("client", player); h:runScripts("client", player)
--   h:advance(5)                                    -- 5 virtual seconds of Heartbeats and timers
--   h:assertClean()                                 -- fails on any error raised in a thread
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local API = serde.decode("json", fs.readFile("tests/harness/api.json"))
local memberCache = {}
local function members(class)
	local cached = memberCache[class]
	if cached then
		return cached
	end
	local info = API[class] or error("unknown class " .. class)
	local out = { e = {}, m = {}, p = {}, isa = { [class] = true } }
	if info.s and API[info.s] then
		local parent = members(info.s)
		for _, k in { "e", "m", "p", "isa" } do
			for name in parent[k] do
				out[k][name] = true
			end
		end
	end
	for _, k in { "e", "m", "p" } do
		for _, name in info[k] do
			out[k][name] = true
		end
	end
	memberCache[class] = out
	return out
end

local Harness = {}
Harness.__index = Harness

local Mock = {} -- metatable for instances
local function isMock(v)
	return type(v) == "table" and getmetatable(v) == Mock
end
local function kindOf(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if mt == Mock then
			return "Instance"
		elseif type(mt) == "table" and rawget(mt, "__kind") then
			return rawget(mt, "__kind")
		end
		return "table"
	end
	return typeof(v)
end

---------------------------------------------------------------- scheduler

function Harness:_error(err)
	table.insert(self.errors, tostring(err))
	if self.verbose then
		print("[harness error] " .. tostring(err))
	end
end

function Harness:_resume(thread, ...)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		self:_error(tostring(err) .. "\n" .. debug.traceback(thread))
	end
end

function Harness:_spawn(fn, ...)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	self:_resume(thread, ...)
	return thread
end

function Harness:_at(time, thread, ...)
	self.order += 1
	table.insert(self.timers, { time = time, order = self.order, thread = thread, args = table.pack(...) })
end

function Harness:_runTimers()
	for _ = 1, 10000 do
		local best, bestIndex
		for i, t in self.timers do
			if
				t.time <= self.time + 1e-9
				and (not best or t.time < best.time or (t.time == best.time and t.order < best.order))
			then
				best, bestIndex = t, i
			end
		end
		if not best then
			return
		end
		table.remove(self.timers, bestIndex)
		if not self.cancelled[best.thread] then
			self:_resume(best.thread, table.unpack(best.args, 1, best.args.n))
		end
	end
	error("harness: timers never settle (infinite task.defer/wait(0) loop?)")
end

function Harness:advance(seconds, dt)
	dt = dt or 1 / 20
	local target = self.time + seconds
	while self.time < target - 1e-9 do
		local step = math.min(dt, target - self.time)
		self.time += step
		self:_runTimers()
		local rs = self.services.RunService
		if rs then
			for _, name in { "PreRender", "RenderStepped" } do
				self:_fire(rs, name, step)
			end
			for _, binding in self.renderSteps do
				self:_spawn(binding.fn, step)
			end
			for _, name in { "PreAnimation", "Stepped", "PreSimulation", "PostSimulation", "Heartbeat" } do
				if name == "Stepped" then
					self:_fire(rs, name, self.time, step)
				else
					self:_fire(rs, name, step)
				end
			end
		end
		self:_runTimers()
	end
end

function Harness:assertClean()
	if #self.errors > 0 then
		local shown = table.concat(self.errors, "\n---\n", 1, math.min(5, #self.errors))
		error(`{#self.errors} error(s) in game threads:\n{shown}`, 2)
	end
end

---------------------------------------------------------------- signals

local SignalMt = { __kind = "RBXScriptSignal" }
SignalMt.__index = SignalMt
local ConnectionMt = { __kind = "RBXScriptConnection" }
ConnectionMt.__index = ConnectionMt
function ConnectionMt:Disconnect()
	self.Connected = false
	local i = table.find(self._signal.handlers, self)
	if i then
		table.remove(self._signal.handlers, i)
	end
end
function SignalMt:Connect(fn)
	assert(type(fn) == "function", "Connect expects a function")
	local c = setmetatable({ Connected = true, _signal = self, fn = fn }, ConnectionMt)
	table.insert(self.handlers, c)
	return c
end
SignalMt.ConnectParallel = SignalMt.Connect
function SignalMt:Once(fn)
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
function SignalMt:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		self.h:_resume(thread, ...)
	end)
	return coroutine.yield()
end
function Harness:_analytics(player, event)
	if self.analyticsFail then
		error("Analytics is unavailable", 0)
	end
	event.user = player.UserId
	event.at = self.time
	table.insert(self.analytics, event)
end
function Harness:_signal()
	return setmetatable({ handlers = {}, h = self }, SignalMt)
end
function Harness:_fireSignal(signal, ...)
	for _, c in table.clone(signal.handlers) do
		if c.Connected then
			self:_spawn(c.fn, ...)
		end
	end
end
function Harness:_fire(inst, name, ...)
	local signal = rawget(inst, "_signals")[name]
	if signal then
		self:_fireSignal(signal, ...)
	end
end
-- Public: fire any engine event by hand, e.g. h:fire(button, "Activated")
Harness.fire = Harness._fire

---------------------------------------------------------------- instances

local Methods = {}
local ClassMethods = {}

local function descend(inst, fn)
	for _, child in table.clone(rawget(inst, "_children")) do
		fn(child)
		descend(child, fn)
	end
end

function Harness:instance(class, parent, name)
	local info = members(class)
	local ok, real = pcall(roblox.Instance.new, class)
	local inst = setmetatable({
		_class = class,
		_info = info,
		_real = if ok then real else nil,
		_props = {},
		_children = {},
		_signals = {},
		_attributes = {},
		_h = self,
	}, Mock)
	inst._props.Name = name or class
	if class == "ScreenGui" then
		inst._props.Enabled = true -- as in Roblox
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local INSTANCE_PROPS = {
	Parent = true,
	PrimaryPart = true,
	Adornee = true,
	Part0 = true,
	Part1 = true,
	Attachment0 = true,
	Attachment1 = true,
	CurrentCamera = true,
	CameraSubject = true,
	SoundGroup = true,
	Character = true,
	RootPart = true,
	SeatPart = true,
	SelectedObject = true,
	SelectionImageObject = true,
	NextSelectionUp = true,
	NextSelectionDown = true,
	NextSelectionLeft = true,
	NextSelectionRight = true,
	Animator = true,
	LocalPlayer = true,
	Value = true,
	CurrentPage = true,
	WalkToPart = true,
	RespawnLocation = true,
	ReplicationFocus = true,
}

local function setParent(inst, parent)
	local h = inst._h
	local old = inst._props.Parent
	if old == parent then
		return
	end
	if inst._destroyed and parent then
		error(`The Parent property of {inst.Name} is locked`, 3)
	end
	if parent ~= nil and not isMock(parent) then
		error("Parent must be an Instance, got " .. kindOf(parent), 3)
	end
	local p = parent
	while p do
		if p == inst then
			error("Attempt to set parent would result in circular reference", 3)
		end
		p = p._props.Parent
	end
	if old then
		local a = old
		while a do
			if rawget(a, "_signals").DescendantRemoving then
				h:_fire(a, "DescendantRemoving", inst)
				for _, d in inst:GetDescendants() do
					h:_fire(a, "DescendantRemoving", d)
				end
			end
			a = a._props.Parent
		end
		local i = table.find(old._children, inst)
		if i then
			table.remove(old._children, i)
		end
		h:_fire(old, "ChildRemoved", inst)
	end
	inst._props.Parent = parent
	if parent then
		table.insert(parent._children, inst)
		h:_fire(parent, "ChildAdded", inst)
		local a = parent
		while a do
			if rawget(a, "_signals").DescendantAdded then
				h:_fire(a, "DescendantAdded", inst)
				for _, d in inst:GetDescendants() do
					h:_fire(a, "DescendantAdded", d)
				end
			end
			a = a._props.Parent
		end
	end
	h:_fire(inst, "AncestryChanged", inst, parent)
end

function Mock.__index(inst, key)
	local props = rawget(inst, "_props")
	local v = props[key]
	if v ~= nil then
		return v
	end
	if type(key) == "string" and string.byte(key) == 95 then -- "_private" harness fields
		return nil
	end
	if key == "ClassName" then
		return inst._class
	end
	local info = inst._info
	if info.e[key] or (key == "Changed") then
		local s = inst._signals[key]
		if not s then
			s = inst._h:_signal()
			inst._signals[key] = s
		end
		return s
	end
	local class = inst._class
	local cm = ClassMethods[class]
	if cm and cm[key] then
		return cm[key]
	end
	if Methods[key] and (info.m[key] or API.Instance.m[key]) then
		return Methods[key]
	end
	if info.m[key] then
		inst._h.unimplemented[class .. ":" .. key] = true
		return function() end
	end
	if INSTANCE_PROPS[key] and info.p[key] then
		return nil
	end
	if info.p[key] or info.p[key] == nil and key == "Parent" then
		-- derived geometry
		if key == "Position" and info.isa.BasePart then
			return inst.CFrame.Position
		elseif key == "WorldPosition" and class == "Attachment" then
			local parent = props.Parent
			return if parent and parent._info.isa.BasePart
				then (parent.CFrame * inst.CFrame).Position
				else inst.CFrame.Position
		elseif key == "IsLoaded" and class == "Sound" then
			-- h.silent holds the files Roblox would refuse to play
			local id = inst.SoundId
			return id ~= "" and not inst._h.silent[id]
		elseif key == "WorldPivot" and info.isa.Model then
			return inst:GetPivot()
		elseif key == "AbsoluteSize" then
			return inst._h.viewport
		elseif class == "ScrollingFrame" and (key == "AbsoluteCanvasSize" or key == "AbsoluteWindowSize") then
			return inst._h.viewport -- nothing to scroll, until tests/support/layout knows better
		elseif key == "AbsolutePosition" then
			return roblox.Vector2.zero
		elseif key == "ViewportSize" then
			return inst._h.viewport
		end
		if inst._real then
			local ok, value = pcall(function()
				return inst._real[key]
			end)
			if ok then
				return value
			end
		end
		return nil
	end
	for _, child in rawget(inst, "_children") do
		if child._props.Name == key then
			return child
		end
	end
	error(`{key} is not a valid member of {class} "{inst:GetFullName()}"`, 2)
end

function Mock.__newindex(inst, key, value)
	if type(key) == "string" and string.byte(key) == 95 then
		rawset(inst, key, value)
		return
	end
	local info = inst._info
	if key == "Parent" then
		return setParent(inst, value)
	end
	if key == "OnServerInvoke" or key == "OnClientInvoke" or key == "OnInvoke" or key == "ProcessReceipt" then
		inst._props[key] = value
		return
	end
	if not info.p[key] then
		error(`{key} is not a valid member of {inst._class} "{inst:GetFullName()}"`, 2)
	end
	if INSTANCE_PROPS[key] and (value == nil or isMock(value)) then
		inst._props[key] = value
	elseif isMock(value) then
		error(`Unable to assign property {key}. Got Instance`, 2)
	else
		if key == "Position" and info.isa.BasePart then
			local cf = inst.CFrame
			inst._props.CFrame = cf - cf.Position + value
		elseif inst._real then
			-- the real instance rejects wrong value types
			local ok, err = pcall(function()
				inst._real[key] = value
			end)
			if
				not ok
				and not string.find(tostring(err), "not a valid member")
				and not string.find(tostring(err), "nsupported")
			then
				error(
					`Unable to assign {inst._class}.{key} = {tostring(value)} ({kindOf(value)}): {string.split(
						tostring(err),
						"[Stack"
					)[1]}`,
					2
				)
			end
			-- string -> enum conversions etc. come back normalised
			local got, real = pcall(function()
				return inst._real[key]
			end)
			inst._props[key] = if got and real ~= nil and type(value) == "string" then real else value
		else
			inst._props[key] = value
		end
	end
	-- Roblox ties these two together: scaled text always wraps, and switching the wrap off ends the scaling for good.
	if key == "TextWrapped" and value == false and inst.TextScaled then
		inst.TextScaled = false
	elseif key == "TextScaled" and value == true then
		inst.TextWrapped = true
	end
	local signals = inst._signals
	local h = inst._h
	if signals["#" .. key] then
		h:_fireSignal(signals["#" .. key])
	end
	if signals.Changed then
		h:_fireSignal(signals.Changed, if info.isa.ValueBase then value else key)
	end
end
function Mock.__tostring(inst)
	return inst._props.Name
end

function Methods.GetFullName(self)
	local parts = {}
	local i = self
	while i and i._class ~= "DataModel" do
		table.insert(parts, 1, i._props.Name)
		i = i._props.Parent
	end
	return table.concat(parts, ".")
end
function Methods.IsA(self, class)
	return self._info.isa[class] == true
end
function Methods.GetChildren(self)
	return table.clone(self._children)
end
function Methods.GetDescendants(self)
	local out = {}
	descend(self, function(d)
		table.insert(out, d)
	end)
	return out
end
function Methods.FindFirstChild(self, name, recursive)
	for _, c in self._children do
		if c._props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in self._children do
			local found = c:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function Methods.FindFirstChildOfClass(self, class)
	for _, c in self._children do
		if c._class == class then
			return c
		end
	end
	return nil
end
function Methods.FindFirstChildWhichIsA(self, class, recursive)
	for _, c in if recursive then self:GetDescendants() else self._children do
		if c:IsA(class) then
			return c
		end
	end
	return nil
end
function Methods.FindFirstAncestor(self, name)
	local p = self._props.Parent
	while p and p._props.Name ~= name do
		p = p._props.Parent
	end
	return p
end
function Methods.FindFirstAncestorWhichIsA(self, class)
	local p = self._props.Parent
	while p and not p:IsA(class) do
		p = p._props.Parent
	end
	return p
end
Methods.FindFirstAncestorOfClass = Methods.FindFirstAncestorWhichIsA
function Methods.IsDescendantOf(self, other)
	local p = self._props.Parent
	while p do
		if p == other then
			return true
		end
		p = p._props.Parent
	end
	return other == nil
end
function Methods.IsAncestorOf(self, other)
	return other:IsDescendantOf(self)
end
function Methods.WaitForChild(self, name, timeout)
	local h = self._h
	local found = self:FindFirstChild(name)
	local waited = 0
	while not found do
		if timeout and waited >= timeout then
			return nil
		end
		if waited > 30 then
			error(`Infinite yield on {self:GetFullName()}:WaitForChild("{name}")`, 2)
		end
		h:_at(h.time + 0.05, coroutine.running())
		coroutine.yield()
		waited += 0.05
		found = self:FindFirstChild(name)
	end
	return found
end
function Methods.Destroy(self)
	if self._destroyed then
		return
	end
	self._h:_fire(self, "Destroying")
	for _, c in table.clone(self._children) do
		c:Destroy()
	end
	setParent(self, nil)
	self._destroyed = true
	for _, s in self._signals do
		for _, c in s.handlers do
			c.Connected = false
		end
		table.clear(s.handlers)
	end
end
function Methods.ClearAllChildren(self)
	for _, c in table.clone(self._children) do
		c:Destroy()
	end
end
function Methods.Clone(self)
	local map = {}
	local function copy(inst)
		local c = inst._h:instance(inst._class)
		map[inst] = c
		for k, v in inst._props do
			if k ~= "Parent" then
				c._props[k] = v
			end
		end
		for k, v in inst._attributes do
			c._attributes[k] = v
		end
		if c._real then
			for k, v in inst._props do
				if k ~= "Parent" and not isMock(v) then
					pcall(function()
						c._real[k] = v
					end)
				end
			end
		end
		for _, child in inst._children do
			setParent(copy(child), c)
		end
		return c
	end
	local out = copy(self)
	for _, c in map do
		for k, v in c._props do
			if k ~= "Parent" and isMock(v) and map[v] then
				c._props[k] = map[v]
			end
		end
	end
	return out
end
function Methods.SetAttribute(self, name, value)
	self._attributes[name] = value
	if self._signals["@" .. name] then
		self._h:_fireSignal(self._signals["@" .. name])
	end
	self._h:_fire(self, "AttributeChanged", name)
end
function Methods.GetAttribute(self, name)
	return self._attributes[name]
end
function Methods.GetAttributes(self)
	return table.clone(self._attributes)
end
function Methods.GetPropertyChangedSignal(self, name)
	if not self._info.p[name] then
		error(`{name} is not a valid property name.`, 2)
	end
	local key = "#" .. name
	self._signals[key] = self._signals[key] or self._h:_signal()
	return self._signals[key]
end
function Methods.GetAttributeChangedSignal(self, name)
	local key = "@" .. name
	self._signals[key] = self._signals[key] or self._h:_signal()
	return self._signals[key]
end
function Methods.AddTag(self, tag)
	self._h.tags[tag] = self._h.tags[tag] or {}
	self._h.tags[tag][self] = true
end
function Methods.RemoveTag(self, tag)
	if self._h.tags[tag] then
		self._h.tags[tag][self] = nil
	end
end
function Methods.HasTag(self, tag)
	return self._h.tags[tag] ~= nil and self._h.tags[tag][self] == true
end
-- PVInstance / Model / BasePart
function Methods.GetPivot(self)
	if self._info.isa.BasePart then
		return self.CFrame * (self._props.PivotOffset or roblox.CFrame.new())
	end
	if self._props.PrimaryPart then
		return self._props.PrimaryPart.CFrame
	end
	if self._props.WorldPivot then
		return self._props.WorldPivot
	end
	local cf = self:GetBoundingBox()
	return cf
end
function Methods.PivotTo(self, cf)
	if self._info.isa.BasePart then
		self.CFrame = cf
	end
	local old = self:GetPivot()
	local delta = cf * old:Inverse()
	descend(self, function(d)
		if d._info.isa.BasePart then
			d.CFrame = delta * d.CFrame
		elseif d._props.WorldPivot then
			d._props.WorldPivot = delta * d._props.WorldPivot
		end
	end)
	if self._info.isa.Model then
		self._props.WorldPivot = cf
	end
end
function Methods.GetBoundingBox(self)
	local V = roblox.Vector3
	local lo, hi = V.one * math.huge, V.one * -math.huge
	descend(self, function(d)
		if d._info.isa.BasePart then
			local cf, s = d.CFrame, d.Size
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local p = cf * V.new(s.X * x / 2, s.Y * y / 2, s.Z * z / 2)
						lo = V.new(math.min(lo.X, p.X), math.min(lo.Y, p.Y), math.min(lo.Z, p.Z))
						hi = V.new(math.max(hi.X, p.X), math.max(hi.Y, p.Y), math.max(hi.Z, p.Z))
					end
				end
			end
		end
	end)
	if lo.X == math.huge then
		return roblox.CFrame.new(), V.zero
	end
	return roblox.CFrame.new((lo + hi) / 2), hi - lo
end
function Methods.GetExtentsSize(self)
	local _, size = self:GetBoundingBox()
	return size
end
function Methods.ScaleTo(self, scale)
	local factor = scale / (self._scale or 1)
	self._scale = scale
	local pivot = self:GetPivot()
	descend(self, function(d)
		if d._info.isa.BasePart then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.CFrame = pivot * (rel - rel.Position + rel.Position * factor)
			d.Size *= factor
		elseif d._class == "Weld" or d._class == "Motor6D" then
			d.C0 = d.C0 - d.C0.Position + d.C0.Position * factor
			d.C1 = d.C1 - d.C1.Position + d.C1.Position * factor
		elseif d._class == "Attachment" then
			d.CFrame = d.CFrame - d.CFrame.Position + d.CFrame.Position * factor
		end
	end)
end
function Methods.GetScale(self)
	return self._scale or 1
end
function Methods.TranslateBy(self, v)
	self:PivotTo(self:GetPivot() + v)
end

local function serializable(v, path, seen)
	local kind = kindOf(v)
	if kind == "function" or kind == "thread" then
		error(`remote argument {path} holds a {kind}`)
	elseif kind ~= "table" then
		return v
	end
	assert(not seen[v], "remote argument is cyclic at " .. path)
	seen[v] = true
	if getmetatable(v) then
		error(`remote argument {path} has a metatable`)
	end
	local out = {}
	local strings, numbers = 0, 0
	for k, item in v do
		if type(k) == "string" then
			strings += 1
		elseif type(k) == "number" then
			numbers += 1
		else
			error(`remote argument {path} has a {type(k)} key`)
		end
		out[k] = serializable(item, path .. "." .. tostring(k), seen)
	end
	if strings > 0 and numbers > 0 then
		error(`remote argument {path} mixes string and number keys (Roblox drops one kind)`)
	elseif numbers > 0 and numbers ~= #v then
		error(`remote argument {path} is a sparse array (Roblox truncates it)`)
	end
	seen[v] = nil
	return out
end
local function pack(...)
	local args = table.pack(...)
	for i = 1, args.n do
		args[i] = serializable(args[i], "#" .. i, {})
	end
	return args
end

-- Client-side listeners are per player: each client env sees its own signal through _forPlayer.
local function clientSignal(remote, player)
	remote._client = remote._client or {}
	remote._client[player] = remote._client[player] or remote._h:_signal()
	return remote._client[player]
end
for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
	ClassMethods[class] = {
		FireClient = function(self, player, ...)
			assert(isMock(player) and player._class == "Player", "FireClient: player expected")
			local args = pack(...)
			local h = self._h
			h.traffic[self.Name] = (h.traffic[self.Name] or 0) + 1
			if class == "UnreliableRemoteEvent" then
				for i = 1, args.n do
					if type(args[i]) == "buffer" and buffer.len(args[i]) > 900 then
						error(
							`{self.Name}: unreliable payload of {buffer.len(args[i])} bytes would be dropped`,
							2
						)
					end
				end
			end
			if h.clients[player] then
				h:_fireSignal(clientSignal(self, player), table.unpack(args, 1, args.n))
			else
				-- Roblox queues reliable events until the client connects
				self._queue = self._queue or {}
				self._queue[player] = self._queue[player] or {}
				if class == "RemoteEvent" then
					table.insert(self._queue[player], args)
				end
			end
		end,
		FireAllClients = function(self, ...)
			for _, p in self._h.services.Players:GetPlayers() do
				self:FireClient(p, ...)
			end
		end,
		FireServer = function(self, ...)
			local args = pack(...)
			self._h:_fire(self, "OnServerEvent", self._h.callingPlayer, table.unpack(args, 1, args.n))
		end,
	}
end
ClassMethods.RemoteFunction = {
	InvokeServer = function(self, ...)
		local h = self._h
		local player = h.callingPlayer or error("InvokeServer outside a client env")
		local args = pack(...)
		local handler = self._props.OnServerInvoke
		while not handler do
			h:_at(h.time + 0.05, coroutine.running())
			coroutine.yield()
			handler = self._props.OnServerInvoke
		end
		local thread = coroutine.running()
		local results, waiting = nil, false
		h:_spawn(function()
			local r = pack(handler(player, table.unpack(args, 1, args.n)))
			results = r
			if waiting then
				h:_at(h.time, thread)
			end
		end)
		if not results then
			waiting = true
			coroutine.yield()
		end
		return table.unpack(results, 1, results.n)
	end,
}
ClassMethods.BindableEvent = {
	Fire = function(self, ...)
		self._h:_fire(self, "Event", ...)
	end,
}

ClassMethods.Player = {
	LoadCharacterAsync = function(self)
		local h = self._h
		if self._props.Character then
			h:_fire(self, "CharacterRemoving", self._props.Character)
			self._props.Character:Destroy()
		end
		local m = h:instance("Model", nil, self.Name)
		local root = h:instance("Part", m, "HumanoidRootPart")
		local head = h:instance("Part", m, "Head")
		head.Size = roblox.Vector3.one
		m.PrimaryPart = root
		local hum = h:instance("Humanoid", m, "Humanoid")
		h:instance("Animator", hum, "Animator")
		hum._props.Health, hum._props.MaxHealth, hum._props.WalkSpeed = 100, 100, 16
		hum._props.MoveDirection = roblox.Vector3.zero
		self._props.Character = m
		m.Parent = h.services.Workspace
		h:_fire(self, "CharacterAdded", m)
		-- the engine moves a new character to a spawn pad only now, whatever its CharacterAdded handlers did
		local pad = self._props.RespawnLocation
			or h.services.Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		if self._props.Character == m then
			m:PivotTo(if pad then pad.CFrame * roblox.CFrame.new(0, 3.5, 0) else roblox.CFrame.new(0, 100, 0))
		end
	end,
	Kick = function(self, reason)
		self._h.kicked[self] = reason or true
		self._h:leave(self)
	end,
	IsFriendsWith = function(self, id)
		return self._h.friends[self.UserId .. ":" .. id] or self._h.friends[id .. ":" .. self.UserId] or false
	end,
	RequestStreamAroundAsync = function() end,
	IsFriendsWithAsync = function(self, id)
		return self:IsFriendsWith(id)
	end,
	GetJoinData = function()
		return {}
	end,
	GetMouse = function(self)
		self._mouse = self._mouse or self._h:instance("Mouse")
		return self._mouse
	end,
	IsInGroup = function()
		return false
	end,
	GetNetworkPing = function()
		return 0.05
	end,
	DistanceFromCharacter = function()
		return 0
	end,
}
-- h.groups["<user>:<group>"] = true makes a member; h.groupsDown = Roblox doesn't answer. A player's own answer is kept
-- for the visit, as in the engine.
ClassMethods.Player.IsInGroupAsync = function(self, group)
	local h = self._h
	h:_at(h.time + 0.1, coroutine.running())
	coroutine.yield()
	assert(not h.groupsDown, "HTTP 503")
	local key = self.UserId .. ":" .. group
	h.groupAnswers = h.groupAnswers or {}
	if h.groupAnswers[key] == nil then
		h.groupAnswers[key] = (h.groups or {})[key] == true
	end
	return h.groupAnswers[key]
end
-- h.groupRanks["<user>:<group>"] = 255 is the group's owner
ClassMethods.Player.GetRankInGroupAsync = function(self, group)
	local h = self._h
	h:_at(h.time + 0.1, coroutine.running())
	coroutine.yield()
	assert(not h.groupsDown, "HTTP 503")
	return (h.groupRanks or {})[self.UserId .. ":" .. group] or 0
end
ClassMethods.GroupService = {
	GetGroupsAsync = function(self, user)
		local h = self._h
		h:_at(h.time + 0.1, coroutine.running())
		coroutine.yield()
		assert(not h.groupsDown, "HTTP 503")
		local list = {}
		for key in h.groups or {} do
			local who, group = key:match("^(%d+):(%d+)$")
			if tonumber(who) == user then
				table.insert(list, { Id = tonumber(group), Name = "Group " .. group })
			end
		end
		return list
	end,
	PromptJoinAsync = function(self, group)
		local h = self._h
		h.groups = h.groups or {}
		h.groups[h:service("Players"):GetPlayers()[1].UserId .. ":" .. group] = true -- the only one here
		return roblox.Enum.GroupMembershipStatus.Joined
	end,
}
ClassMethods.Player.LoadCharacter = ClassMethods.Player.LoadCharacterAsync
ClassMethods.Humanoid = {
	TakeDamage = function(self, n)
		self._props.Health = math.max(0, self._props.Health - n)
		if self._props.Health == 0 then
			self._h:_fire(self, "Died")
		end
	end,
	GetState = function()
		return roblox.Enum.HumanoidStateType.Running
	end,
	MoveTo = function() end,
	SetStateEnabled = function() end,
}

---------------------------------------------------------------- services

ClassMethods.DataModel = {
	GetService = function(self, name)
		return self._h:service(name)
	end,
	BindToClose = function(self, fn)
		table.insert(self._h.closers, fn)
	end,
	IsLoaded = function()
		return true
	end,
}
ClassMethods.Players = {
	GetPlayers = function(self)
		local out = {}
		for _, c in self._children do
			if c._class == "Player" then
				table.insert(out, c)
			end
		end
		return out
	end,
	GetPlayerByUserId = function(self, id)
		for _, p in self:GetPlayers() do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end,
	GetPlayerFromCharacter = function(self, char)
		for _, p in self:GetPlayers() do
			if p._props.Character == char then
				return p
			end
		end
		return nil
	end,
	GetUserThumbnailAsync = function()
		return "rbxasset://thumb", true
	end,
	-- h.usernames: lower-case name -> user id, for people who are not here
	GetUserIdFromNameAsync = function(self, name)
		for _, p in self:GetPlayers() do
			if p.Name:lower() == name:lower() then
				return p.UserId
			end
		end
		local id = self._h.usernames[name:lower()]
		if not id then
			error("Players:GetUserIdFromNameAsync() failed: Unknown user", 0)
		end
		return id
	end,
	GetNameFromUserIdAsync = function(_, id)
		return "User" .. id
	end,
}
ClassMethods.RunService = {
	-- replaced per env, see env()
	BindToRenderStep = function(self, name, priority, fn)
		self._h.renderSteps[name] = { priority = priority, fn = fn }
	end,
	UnbindFromRenderStep = function(self, name)
		self._h.renderSteps[name] = nil
	end,
}
ClassMethods.Workspace = {
	GetServerTimeNow = function(self)
		return self._h.epoch + self._h.time
	end,
	Raycast = function(self, origin, direction, params)
		return if self._h.raycast then self._h.raycast(origin, direction, params) else nil
	end,
	BulkMoveTo = function(_, parts, frames)
		assert(#parts == #frames, "BulkMoveTo: one CFrame per part")
		for i, part in parts do
			part.CFrame = frames[i]
		end
	end,
	GetPartBoundsInBox = function()
		return {}
	end,
	GetPartBoundsInRadius = function()
		return {}
	end,
}
local function project(camera, point)
	local size, p = camera.ViewportSize, camera.CFrame:PointToObjectSpace(point)
	local depth = -p.Z
	local k = size.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2) / math.max(0.01, math.abs(depth))
	local x, y = size.X / 2 + p.X * k, size.Y / 2 - p.Y * k
	return roblox.Vector3.new(x, y, depth), depth > 0 and x >= 0 and y >= 0 and x <= size.X and y <= size.Y
end
ClassMethods.Camera = {
	WorldToViewportPoint = function(self, p)
		return project(self, p)
	end,
	WorldToScreenPoint = function(self, p) -- there is no top bar here to leave out
		return project(self, p)
	end,
	ViewportPointToRay = function(self, x, y)
		local cf = self.CFrame
		return {
			Origin = cf.Position,
			Direction = cf.LookVector,
			Unit = { Origin = cf.Position, Direction = cf.LookVector },
		}
	end,
}
ClassMethods.Camera.ScreenPointToRay = ClassMethods.Camera.ViewportPointToRay
ClassMethods.HttpService = {
	GenerateGUID = function(self, braces)
		self._h.guid += 1
		local s = string.format("%08d-0000-4000-8000-000000000000", self._h.guid)
		return if braces == false then s else "{" .. s .. "}"
	end,
	JSONEncode = function(_, v)
		return serde.encode("json", v)
	end,
	JSONDecode = function(_, s)
		return serde.decode("json", s)
	end,
}
ClassMethods.CollectionService = {
	GetTagged = function(self, tag)
		local out = {}
		for inst in self._h.tags[tag] or {} do
			table.insert(out, inst)
		end
		return out
	end,
	AddTag = function(_, inst, tag)
		inst:AddTag(tag)
	end,
	HasTag = function(_, inst, tag)
		return inst:HasTag(tag)
	end,
	GetInstanceAddedSignal = function(self, tag)
		local key = "+" .. tag
		self._signals[key] = self._signals[key] or self._h:_signal()
		return self._signals[key]
	end,
}
ClassMethods.CollectionService.GetInstanceRemovedSignal = function(self, tag)
	local key = "-" .. tag
	self._signals[key] = self._signals[key] or self._h:_signal()
	return self._signals[key]
end
-- DataStore: values are JSON round-tripped like the real thing. h.stores[name][key] holds the encoded string.
-- Set h.dataStoreFails = n to make the next n calls throw, h.dataStoreConflicts = n to run the next n transforms twice,
-- h.dataStoreLies = n to let the next n updates land and then throw anyway.
ClassMethods.DataStoreService = {
	GetDataStore = function(self, name)
		local h = self._h
		h.stores[name] = h.stores[name] or {}
		local data = h.stores[name]
		local function call()
			h.dataStoreCalls += 1
			if h.dataStoreFails > 0 then
				h.dataStoreFails -= 1
				error("502: API Services rejected request with error. HTTP 500", 0)
			end
			h:_at(h.time + 0.1, coroutine.running())
			coroutine.yield()
		end
		local function encode(v)
			serializable(v, "datastore value", {})
			return serde.encode("json", v)
		end
		return {
			GetAsync = function(_, key)
				call()
				return data[key] and serde.decode("json", data[key])
			end,
			SetAsync = function(_, key, value)
				call()
				data[key] = encode(value)
			end,
			UpdateAsync = function(_, key, fn)
				call()
				local function read()
					return data[key] and serde.decode("json", data[key])
				end
				if h.dataStoreConflicts > 0 then -- another server wrote first: Roblox runs the transform again
					h.dataStoreConflicts -= 1
					fn(read(), nil)
				end
				local result = fn(read(), nil)
				if result ~= nil then
					data[key] = encode(result)
				end
				if h.dataStoreLies > 0 then
					h.dataStoreLies -= 1
					error("504: the write landed but the answer was lost", 0)
				end
				return result
			end,
			GetSortedAsync = function(_, ascending, size)
				call()
				local page = {}
				for key, text in data do
					table.insert(page, { key = key, value = serde.decode("json", text) })
				end
				table.sort(page, function(a, b)
					return if ascending then a.value < b.value else a.value > b.value
				end)
				for i = #page, size + 1, -1 do
					page[i] = nil
				end
				return {
					GetCurrentPage = function()
						return page
					end,
				}
			end,
			RemoveAsync = function(_, key)
				call()
				data[key] = nil
			end,
		}
	end,
	GetRequestBudgetForRequestType = function()
		return 100
	end,
}
ClassMethods.DataStoreService.GetOrderedDataStore = ClassMethods.DataStoreService.GetDataStore
-- Harnesses given the same `topics` table hear each other, 0.1 s later. Set h.messagesFail to cut one off.
ClassMethods.MessagingService = {
	PublishAsync = function(self, topic, message)
		local h = self._h
		if h.messagesFail then
			error("MessagingService is unavailable", 0)
		end
		local text = serde.encode("json", serializable(message, "message", {}))
		for _, listener in h.topics[topic] or {} do
			local other = listener.h
			other:_at(
				other.time + 0.1,
				coroutine.create(function()
					if listener.on then
						listener.fn({ Data = serde.decode("json", text), Sent = h.epoch + h.time })
					end
				end)
			)
		end
	end,
	SubscribeAsync = function(self, topic, fn)
		local h = self._h
		if h.messagesFail then
			error("MessagingService is unavailable", 0)
		end
		h:_at(h.time + 0.1, coroutine.running())
		coroutine.yield()
		local listener = { h = h, fn = fn, on = true }
		h.topics[topic] = h.topics[topic] or {}
		table.insert(h.topics[topic], listener)
		return {
			Disconnect = function()
				listener.on = false
				local at = table.find(h.topics[topic], listener)
				if at then
					table.remove(h.topics[topic], at)
				end
			end,
		}
	end,
}
ClassMethods.MarketplaceService = {
	UserOwnsGamePassAsync = function(self, userId, passId)
		return self._h.passes[userId .. ":" .. passId] or false
	end,
	GetProductInfoAsync = function(self, id, kind)
		return { PriceInRobux = self._h.robux and self._h.robux[id], Name = "Product " .. id }
	end,
	PromptGamePassPurchase = function(self, player, id)
		table.insert(self._h.prompts, { player = player, pass = id })
	end,
	PromptRobloxSubscriptionPurchase = function(self, player)
		table.insert(self._h.prompts, { player = player, subscription = true })
	end,
	PromptProductPurchase = function(self, player, id)
		table.insert(self._h.prompts, { player = player, product = id })
	end,
}
ClassMethods.AnalyticsService = {
	LogOnboardingFunnelStepEvent = function(self, _player, step, name, fields)
		self._h.funnel = self._h.funnel or {}
		self._h.funnelDevice = fields and fields.CustomField01
		table.insert(self._h.funnel, `{step} {name}`)
	end,
	LogFunnelStepEvent = function(self, player, funnel, session, step, name, fields)
		local event = { funnel = funnel, session = session, step = step, name = name, fields = fields }
		self._h:_analytics(player, event)
	end,
	LogCustomEvent = function(self, player, name, value, fields)
		self._h:_analytics(player, { event = name, value = value, fields = fields })
	end,
	LogEconomyEvent = function(self, player, flow, currency, amount, balance, kind, sku, fields)
		self._h:_analytics(player, {
			flow = flow.Name,
			currency = currency,
			amount = amount,
			balance = balance,
			kind = kind,
			sku = sku,
			fields = fields,
		})
	end,
}
-- Set h.badgesFail to make Roblox refuse every award.
ClassMethods.BadgeService = {
	AwardBadgeAsync = function(self, userId, id)
		local h = self._h
		h.badgeCalls += 1
		if h.badgesFail then
			error("HTTP 500", 0)
		elseif h.badges[`{userId}:{id}`] then
			return false
		end
		h.badges[`{userId}:{id}`] = true
		return true
	end,
	GetBadgeInfoAsync = function(_, id)
		return { Name = "Badge " .. id, IsEnabled = true }
	end,
	UserHasBadgeAsync = function(self, userId, id)
		if self._h.badgesFail then
			error("HTTP 500", 0)
		end
		return self._h.badges[`{userId}:{id}`] or false
	end,
}
ClassMethods.PolicyService = {
	GetPolicyInfoForPlayerAsync = function(self)
		return self._h.policy
	end,
}
ClassMethods.TextService = {
	FilterStringAsync = function(self, text)
		if self._h.filterFails then
			error("filter is unavailable", 0)
		end
		return {
			GetNonChatStringForBroadcastAsync = function()
				return (text:gsub("badword", "#######"))
			end,
		}
	end,
	GetTextSize = function(_, text, size)
		return roblox.Vector2.new(#text * size * 0.5, size)
	end,
}
ClassMethods.UserInputService = {
	GetMouseLocation = function(self)
		return self._h.mouse or roblox.Vector2.new(960, 540)
	end,
	IsKeyDown = function(self, key)
		return self._h.keys[key] == true
	end,
	IsMouseButtonPressed = function()
		return false
	end,
	GetLastInputType = function(self)
		return self._h.lastInputType or roblox.Enum.UserInputType.MouseMovement
	end,
	GetFocusedTextBox = function()
		return nil
	end,
	GetStringForKeyCode = function(_, key)
		return key.Name
	end,
}
-- Bound actions see input first, highest priority first, newest first within one priority. See Harness:input.
ClassMethods.ContextActionService = {
	BindActionAtPriority = function(self, name, fn, _touchButton, priority, ...)
		local h = self._h
		self:UnbindAction(name)
		h.order += 1
		table.insert(
			h.actions,
			{ name = name, fn = fn, priority = priority, order = h.order, inputs = { ... } }
		)
		table.sort(h.actions, function(a, b)
			if a.priority ~= b.priority then
				return a.priority > b.priority
			end
			return a.order > b.order
		end)
	end,
	BindAction = function(self, name, fn, touchButton, ...)
		self:BindActionAtPriority(name, fn, touchButton, 2000, ...)
	end,
	UnbindAction = function(self, name)
		for i, a in self._h.actions do
			if a.name == name then
				table.remove(self._h.actions, i)
				return
			end
		end
	end,
}
ClassMethods.StarterGui = {
	SetCore = function(self, name, value)
		self._core = self._core or {}
		self._core[name] = value
	end,
	GetCore = function(self, name)
		return self._core and self._core[name]
	end,
	SetCoreGuiEnabled = function() end,
}
ClassMethods.GuiService = {
	GetGuiInset = function()
		return roblox.Vector2.new(0, 58), roblox.Vector2.zero
	end,
	IsTenFootInterface = function()
		return false
	end,
	Select = function(self, parent) -- the first thing in there that can take the gamepad's focus
		for _, d in parent:GetDescendants() do
			if d:IsA("GuiButton") and d.Selectable and d.Visible then
				self.SelectedObject = d
				return
			end
		end
	end,
}
ClassMethods.Debris = {
	AddItem = function(self, inst, t)
		local h = self._h
		h:_at(
			h.time + (t or 10),
			coroutine.create(function()
				inst:Destroy()
			end)
		)
	end,
}
-- Tweens jump to their goal when they finish.
ClassMethods.TweenService = {
	Create = function(self, inst, info, goal)
		local h = self._h
		for k in goal do
			if not inst._info.p[k] then
				error(`TweenService: {k} is not a property of {inst._class}`, 2)
			end
		end
		local tween = h:instance("Tween")
		tween._goal, tween._inst, tween._info2 = goal, inst, info
		return tween
	end,
	GetValue = function(_, a)
		return a
	end,
}
ClassMethods.Tween = {
	Play = function(self)
		local h = self._h
		self._playing = (self._playing or 0) + 1
		local id = self._playing
		if self._info2.RepeatCount < 0 then
			return
		end
		h:_at(
			h.time + self._info2.Time + self._info2.DelayTime,
			coroutine.create(function()
				if self._playing == id and not self._inst._destroyed then
					for k, v in self._goal do
						self._inst[k] = v
					end
					h:_fire(self, "Completed", roblox.Enum.PlaybackState.Completed)
				end
			end)
		)
	end,
	Cancel = function(self)
		self._playing = (self._playing or 0) + 1
		self._h:_fire(self, "Completed", roblox.Enum.PlaybackState.Cancelled)
	end,
	Pause = function(self)
		self._playing = (self._playing or 0) + 1
	end,
}
ClassMethods.Animator = {
	LoadAnimation = function(self)
		return self._h:instance("AnimationTrack")
	end,
}
ClassMethods.Terrain = {
	WriteVoxels = function() end,
	FillBlock = function() end,
	FillBall = function() end,
}

function Harness:service(name)
	local s = self.services[name]
	if not s then
		s = self:instance(name, nil, name)
		s._props.Parent = self.game
		table.insert(self.game._children, s)
		self.services[name] = s
	end
	return s
end

---------------------------------------------------------------- project tree + module loading

-- Read up front: Lune's file API yields to its own scheduler, which would stall a game thread mid-require.
local sources = {}
local function source(path)
	if not sources[path] then
		sources[path] = fs.readFile(path)
		if path:find("ProductIds") or path:find("BadgeIds") then
			sources[path] = sources[path]:gsub("= %d+,", "= 0,") -- this Roblox sells nothing until a test says so
		end
	end
	return path
end

local function mount(h, dir, parent, name)
	local folder
	local init
	for _, suffix in { "init.luau", "init.server.luau", "init.client.luau" } do
		if fs.isFile(dir .. "/" .. suffix) then
			init = suffix
		end
	end
	local function classOf(file)
		return if file:find("%.server%.luau$")
			then "Script"
			elseif file:find("%.client%.luau$") then "LocalScript"
			else "ModuleScript"
	end
	folder = h:instance(if init then classOf(init) else "Folder", parent, name)
	if init then
		folder._path = source(dir .. "/" .. init)
	end
	local entries = fs.readDir(dir)
	table.sort(entries)
	for _, entry in entries do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			mount(h, path, folder, entry)
		elseif entry:find("%.luau$") and entry ~= init then
			local base = entry:gsub("%.luau$", ""):gsub("%.server$", ""):gsub("%.client$", "")
			local s = h:instance(classOf(entry), folder, base)
			s._path = source(path)
		end
	end
	return folder
end

local TweenInfoMt = { __kind = "TweenInfo" }
local RandomMt = { __kind = "Random" }
RandomMt.__index = RandomMt
function RandomMt:_next()
	-- LCG: deterministic across runs, good enough for tests
	self.state = (self.state * 1103515245 + 12345) % 2147483648
	return self.state / 2147483648
end
function RandomMt:NextNumber(a, b)
	a, b = a or 0, b or 1
	return a + (b - a) * self:_next()
end
function RandomMt:NextInteger(a, b)
	return a + math.floor(self:_next() * (b - a + 1))
end
function RandomMt:NextUnitVector()
	local a, z = self:_next() * 2 * math.pi, self:_next() * 2 - 1
	local r = math.sqrt(1 - z * z)
	return roblox.Vector3.new(r * math.cos(a), r * math.sin(a), z)
end
function RandomMt:Shuffle(t)
	for i = #t, 2, -1 do
		local j = self:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
end
function RandomMt:Clone()
	return setmetatable({ state = self.state }, RandomMt)
end

-- An environment is what one machine sees: its own module cache, script globals and RunService answers.
function Harness:env(role, player)
	local key = player or role
	if self.envs[key] then
		return self.envs[key]
	end
	local h = self
	if player then
		h.clients[player] = true
	end
	local isServer = role == "server"
	local cache = {}
	local E = { role = role, player = player }

	-- Views let one shared instance answer differently per env.
	local runService = setmetatable({}, {
		__kind = "Instance",
		__index = function(_, k)
			if k == "IsServer" then
				return function()
					return isServer
				end
			elseif k == "IsClient" then
				return function()
					return not isServer
				end
			elseif k == "IsStudio" then
				return function()
					return h.studio
				end
			elseif k == "IsRunning" then
				return function()
					return not h.editing -- set it for tests of what Studio runs outside a playtest
				end
			end
			local rs = h:service("RunService")
			local v = rs[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(rs, ...)
				end
			end
			return v
		end,
	})
	local players = setmetatable({}, {
		__kind = "Instance",
		__index = function(_, k)
			if k == "LocalPlayer" then
				return player
			end
			local ps = h:service("Players")
			local v = ps[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(ps, ...)
				end
			end
			return v
		end,
		__newindex = function(_, k, v)
			h:service("Players")[k] = v
		end,
	})
	local remoteView = setmetatable({}, { __mode = "k" })
	-- OnClientEvent must be this player's signal, and calls must know who is calling.
	local function clientRemote(remote)
		local view = remoteView[remote]
		if view then
			return view
		end
		view = setmetatable({}, {
			__kind = "Instance",
			__index = function(_, k)
				if k == "OnClientEvent" then
					local s = clientSignal(remote, player)
					local queued = remote._queue and remote._queue[player]
					if queued then
						remote._queue[player] = nil
						h:_at(
							h.time,
							coroutine.create(function()
								for _, args in queued do
									h:_fireSignal(s, table.unpack(args, 1, args.n))
								end
							end)
						)
					end
					return s
				end
				local v = remote[k]
				if type(v) == "function" then
					return function(_, ...)
						local previous = h.callingPlayer
						h.callingPlayer = player
						if k == "InvokeServer" then
							-- the caller is captured before any yield
							return v(remote, ...)
						end
						local r = table.pack(v(remote, ...))
						h.callingPlayer = previous
						return table.unpack(r, 1, r.n)
					end
				end
				return v
			end,
		})
		remoteView[remote] = view
		return view
	end
	local replicated = if isServer
		then nil
		else setmetatable({}, {
			__kind = "Instance",
			__index = function(_, k)
				local rs = h:service("ReplicatedStorage")
				local v = rs[k]
				if type(v) == "function" then
					return function(_, ...)
						local r = v(rs, ...)
						if isMock(r) and r.Name == "Remotes" then
							return setmetatable({}, {
								__kind = "Instance",
								__index = function(_, k2)
									local fv = r[k2]
									if type(fv) == "function" then
										return function(_, ...)
											local child = fv(r, ...)
											return if isMock(child) then clientRemote(child) else child
										end
									end
									return if isMock(fv) and fv:IsA("BaseRemoteEvent")
											or isMock(fv) and fv._class == "RemoteFunction"
										then clientRemote(fv)
										else fv
								end,
							})
						end
						return r
					end
				end
				return v
			end,
		})

	local gameView = setmetatable({}, {
		__kind = "Instance",
		__index = function(_, k)
			if k == "GetService" then
				return function(_, name)
					if name == "RunService" then
						return runService
					elseif name == "Players" then
						return players
					elseif name == "ReplicatedStorage" and replicated then
						return replicated
					end
					return h:service(name)
				end
			elseif k == "PlaceId" or k == "GameId" or k == "CreatorId" or k == "PrivateServerOwnerId" then
				return h.game._props[k] or 0
			elseif k == "CreatorType" then
				return h.game._props.CreatorType or roblox.Enum.CreatorType.User
			elseif k == "JobId" then
				return h.jobId
			end
			local v = h.game[k]
			if type(v) == "function" then
				return function(_, ...)
					return v(h.game, ...)
				end
			end
			return v
		end,
	})

	local genv = {}
	for _, name in
		{
			"assert",
			"error",
			"getmetatable",
			"ipairs",
			"next",
			"pairs",
			"rawequal",
			"rawget",
			"rawlen",
			"rawset",
			"select",
			"setmetatable",
			"tonumber",
			"tostring",
			"type",
			"unpack",
			"xpcall",
			"pcall",
			"math",
			"string",
			"table",
			"utf8",
			"bit32",
			"buffer",
			"coroutine",
			"debug",
			"newproxy",
			"vector",
		}
	do
		genv[name] = (getfenv and getfenv()[name]) or nil
	end
	genv.assert, genv.error, genv.getmetatable, genv.ipairs, genv.next, genv.pairs =
		assert, error, getmetatable, ipairs, next, pairs
	genv.rawequal, genv.rawget, genv.rawlen, genv.rawset, genv.select =
		rawequal, rawget, rawlen, rawset, select
	genv.setmetatable, genv.tonumber, genv.tostring, genv.type, genv.unpack =
		setmetatable, tonumber, tostring, type, table.unpack
	genv.xpcall, genv.pcall, genv.math, genv.string, genv.table, genv.utf8 =
		xpcall, pcall, math, string, table, utf8
	genv.bit32, genv.buffer, genv.coroutine, genv.debug, genv.vector = bit32, buffer, coroutine, debug, vector
	for _, name in
		{
			"Vector3",
			"Vector2",
			"CFrame",
			"Color3",
			"UDim",
			"UDim2",
			"Enum",
			"BrickColor",
			"NumberRange",
			"NumberSequence",
			"NumberSequenceKeypoint",
			"ColorSequence",
			"ColorSequenceKeypoint",
			"Rect",
			"Region3",
			"Ray",
			"Font",
			"PhysicalProperties",
			"Faces",
			"Axes",
			"Vector3int16",
			"Vector2int16",
		}
	do
		genv[name] = roblox[name]
	end
	genv.typeof = kindOf
	genv.game = gameView
	genv.workspace = h:service("Workspace")
	genv.shared = {}
	genv.print = function(...)
		if h.verbose then
			print(...)
		end
	end
	genv.warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		table.insert(h.warnings, table.concat(parts, " "))
		if h.verbose then
			print("[warn]", ...)
		end
	end
	genv.time = function()
		return h.time
	end
	genv.tick = function()
		return h.epoch + h.time
	end
	genv.os = {
		clock = function()
			return h.time
		end,
		time = function(t)
			return if t then os.time(t) else math.floor(h.epoch + h.time)
		end,
		date = function(f, t)
			return os.date(f, t or math.floor(h.epoch + h.time))
		end,
		difftime = function(a, b)
			return a - b
		end,
	}
	genv.Instance = {
		new = function(class, parent)
			assert(type(class) == "string", "Instance.new expects a class name")
			if not API[class] then
				error(`Unable to create an Instance of type "{class}"`, 2)
			end
			return h:instance(class, parent)
		end,
	}
	genv.TweenInfo = {
		new = function(t, style, direction, count, reverses, delay)
			return setmetatable({
				Time = t or 1,
				EasingStyle = style or roblox.Enum.EasingStyle.Quad,
				EasingDirection = direction or roblox.Enum.EasingDirection.Out,
				RepeatCount = count or 0,
				Reverses = reverses or false,
				DelayTime = delay or 0,
			}, TweenInfoMt)
		end,
	}
	genv.Random = {
		new = function(seed)
			h.seed += 1
			return setmetatable({ state = math.floor((seed or h.seed) * 7919 + 17) % 2147483648 }, RandomMt)
		end,
	}
	genv.RaycastParams = {
		new = function()
			return {
				FilterType = roblox.Enum.RaycastFilterType.Exclude,
				FilterDescendantsInstances = {},
				IgnoreWater = true,
				CollisionGroup = "Default",
				RespectCanCollide = false,
			}
		end,
	}
	genv.OverlapParams = {
		new = function()
			return {
				FilterType = roblox.Enum.RaycastFilterType.Exclude,
				FilterDescendantsInstances = {},
				MaxParts = 0,
				CollisionGroup = "Default",
			}
		end,
	}
	genv.DateTime = {
		now = function()
			return {
				UnixTimestamp = math.floor(h.epoch + h.time),
				UnixTimestampMillis = math.floor((h.epoch + h.time) * 1000),
			}
		end,
	}
	genv.task = {
		wait = function(t)
			local started = h.time
			h:_at(h.time + math.max(t or 0, 1 / 60), coroutine.running())
			coroutine.yield()
			return h.time - started
		end,
		spawn = function(fn, ...)
			return h:_spawn(fn, ...)
		end,
		defer = function(fn, ...)
			local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
			h:_at(h.time, thread, ...)
			return thread
		end,
		delay = function(t, fn, ...)
			local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
			h:_at(h.time + (t or 0), thread, ...)
			return thread
		end,
		cancel = function(thread)
			h.cancelled[thread] = true
		end,
		synchronize = function() end,
		desynchronize = function() end,
	}
	genv.wait, genv.spawn, genv.delay = nil, nil, nil -- deprecated; using them is a bug here
	genv._G = {}

	local function load(scriptInst)
		local moduleEnv = setmetatable({ script = scriptInst }, { __index = genv })
		return luau.load(sources[scriptInst._path], {
			debugName = scriptInst._path,
			environment = moduleEnv,
			injectGlobals = false,
		})
	end
	local LOADING = {}
	genv.require = function(module)
		if not isMock(module) or module._class ~= "ModuleScript" then
			error("require expects a ModuleScript, got " .. tostring(module), 2)
		end
		local cached = cache[module]
		if cached == LOADING then
			error("cyclic require of " .. module:GetFullName(), 2)
		elseif cached then
			return cached.value
		end
		cache[module] = LOADING
		local ran, value = pcall(function()
			return load(module)()
		end)
		if not ran then
			cache[module] = nil
			error(value, 0)
		end
		if value == nil then
			-- Types.luau style modules return nil in Roblox only by mistake, but tolerate the explicit case
			value = {}
		end
		cache[module] = { value = value }
		return value
	end
	E.genv = genv
	E.require = genv.require
	E.load = load
	E.game = gameView
	-- Run a function in this env as a game thread. Yields are fine; use h:advance to let it finish.
	function E.spawn(fn, ...)
		return h:_spawn(fn, ...)
	end
	self.envs[key] = E
	return E
end

-- Shortcut: h:shared("Logic/Grid"), server env by default.
function Harness:shared(path, env)
	return self:find("ReplicatedStorage/Shared/" .. path, env)
end
function Harness:serverModule(path)
	return self:find("ServerScriptService/Server/" .. path)
end
function Harness:find(path, env)
	env = env or self:env("server")
	local node = self.game
	for _, part in string.split(path, "/") do
		if node == self.game then
			node = self:service(part)
		else
			node = node:FindFirstChild(part) or error("no instance at " .. path)
		end
	end
	return env.require(node)
end

function Harness:runScripts(role, player)
	local env = self:env(role, player)
	local root = if role == "server"
		then self:service("ServerScriptService")
		else self.game:GetService("StarterPlayer")
	local class = if role == "server" then "Script" else "LocalScript"
	local roots = if role == "server" then { root } else { self:service("ReplicatedFirst"), root }
	for _, from in roots do
		for _, d in from:GetDescendants() do
			if d._class == class then
				self:_spawn(env.load(d))
			end
		end
	end
end

-- Make a request the way a client would, from a test. Returns the handler's results.
function Harness:request(player, name, ...)
	local remote = self:service("ReplicatedStorage"):FindFirstChild("Remotes"):FindFirstChild(name)
		or error("no remote " .. name)
	local args = table.pack(...)
	local out
	self:_spawn(function()
		self.callingPlayer = player
		out = table.pack(remote:InvokeServer(table.unpack(args, 1, args.n)))
	end)
	local waited = 0
	while not out and waited < 30 do
		self:advance(0.05)
		waited += 0.05
	end
	assert(out, "request never returned: " .. name)
	return table.unpack(out, 1, out.n)
end

-- Feed one input event through ContextActionService and then UserInputService.
-- h:input(Enum.KeyCode.R, "Begin"); h:input(Enum.UserInputType.Touch, "Change", Vector3.new(x, y, 0), sameInputObject)
function Harness:input(what, state, position, object)
	local isKey = what.EnumType == roblox.Enum.KeyCode
	local input = object or self:instance("InputObject")
	local props = input._props
	props.KeyCode = if isKey then what else nil
	props.UserInputType = if not isKey
		then what
		elseif what.Name:find("^Button") or what.Name:find("^DPad") then roblox.Enum.UserInputType.Gamepad1
		else roblox.Enum.UserInputType.Keyboard
	props.UserInputState = (roblox.Enum.UserInputState :: any)[state]
	props.Position = position or props.Position or roblox.Vector3.zero
	props.Delta = props.Delta or roblox.Vector3.zero
	if isKey then
		self.keys[what] = if state == "Begin" then true else nil
	end
	local sunk = false
	for _, action in table.clone(self.actions) do
		if not sunk and table.find(action.inputs, what) then
			self:_spawn(function()
				sunk = action.fn(action.name, props.UserInputState, input)
					~= roblox.Enum.ContextActionResult.Pass
			end)
		end
	end
	local event = ({ Begin = "InputBegan", Change = "InputChanged", End = "InputEnded" })[state]
	self:_fire(self:service("UserInputService"), event, input, sunk)
	return input
end

function Harness:join(name, userId)
	local p = self:instance("Player", nil, name)
	p._props.UserId, p._props.DisplayName = userId, name
	self:instance("PlayerGui", p, "PlayerGui")
	self:instance("PlayerScripts", p, "PlayerScripts")
	self:instance("Backpack", p, "Backpack")
	p.Parent = self:service("Players")
	self:_fire(self:service("Players"), "PlayerAdded", p)
	return p
end
-- Makes a new colony one that is past its first minutes: no opening film, no tutorial, no head start on digs.
function Harness:settle(player)
	local data = self:serverModule("Services/ColonyService").get(player).data
	data.settings.tutorial = 100
	data.stats.build, data.stats.collect = 10, 1
	data.stats.play = math.max(data.stats.play or 0, 3600) -- has met the whole interface
	data.stats.power = math.max(data.stats.power or 0, self:shared("Config/Minigames").POWER) -- and the Ant Games
	data.stats.rival = data.stats.rival or 1 -- whose news would come in between
end
function Harness:leave(player)
	if player._props.Parent == nil then
		return
	end
	self:_fire(self:service("Players"), "PlayerRemoving", player)
	self.clients[player] = nil
	if player._props.Character then
		player._props.Character:Destroy()
	end
	player.Parent = nil
end
function Harness:shutdown()
	for _, p in self:service("Players"):GetPlayers() do
		self:leave(p)
	end
	local left = #self.closers
	for _, fn in self.closers do
		self:_spawn(function()
			fn()
			left -= 1
		end)
	end
	local waited = 0
	while left > 0 and waited < 30 do
		self:advance(0.1)
		waited += 0.1
	end
	assert(left == 0, "BindToClose ran past 30 s")
end

function Harness.new(options)
	options = options or {}
	local h = setmetatable({
		time = 0,
		epoch = options.epoch or 1767225600, -- 2026-01-01
		order = 0,
		seed = options.seed or 1,
		guid = 0,
		jobId = options.jobId or "job-1",
		studio = false,
		verbose = options.verbose or false,
		timers = {},
		cancelled = setmetatable({}, { __mode = "k" }),
		renderSteps = {},
		actions = {}, -- ContextActionService bindings
		errors = {},
		warnings = {},
		unimplemented = {},
		silent = {},
		services = {},
		envs = {},
		clients = {},
		tags = {},
		friends = {},
		passes = {},
		prompts = {},
		analytics = {}, -- everything but the onboarding funnel, with the player's id
		badges = {}, -- "userId:badgeId"
		badgeCalls = 0,
		kicked = {},
		usernames = {},
		keys = {},
		closers = {},
		traffic = {}, -- remote name -> packets sent
		stores = options.stores or {}, -- pass the same table to a second harness to simulate a rejoin elsewhere
		dataStoreCalls = 0,
		dataStoreFails = 0,
		dataStoreConflicts = 0,
		dataStoreLies = 0,
		topics = options.topics or {}, -- MessagingService; share between harnesses like `stores`
		messagesFail = false,
		filterFails = false,
		policy = { ArePaidRandomItemsRestricted = false },
		viewport = options.viewport or roblox.Vector2.new(1920, 1080), -- what AbsoluteSize and ViewportSize report
	}, Harness)
	h.game = h:instance("DataModel", nil, "Game")
	for _, name in
		{
			"Workspace",
			"Players",
			"ReplicatedStorage",
			"ServerScriptService",
			"ServerStorage",
			"StarterPlayer",
			"StarterGui",
			"Lighting",
			"SoundService",
			"RunService",
		}
	do
		h:service(name)
	end
	local camera = h:instance("Camera", h.services.Workspace, "Camera")
	h.services.Workspace._props.CurrentCamera = camera
	h:instance("Terrain", h.services.Workspace, "Terrain")
	if not options.world then
		-- WorldService keeps a yard that is already there; building the real one costs every test ~0.5 s
		h:instance("Folder", h.services.Workspace, "World")
	end
	h.services.Players._props.MaxPlayers = 6
	local starter = h:instance("StarterPlayerScripts", h.services.StarterPlayer, "StarterPlayerScripts")
	if options.project ~= false then
		mount(h, "src/shared", h.services.ReplicatedStorage, "Shared")
		mount(h, "src/server", h.services.ServerScriptService, "Server")
		mount(h, "src/client", starter, "Client")
		if options.loading or options.fresh then -- the loading screen takes five seconds; most specs do without
			mount(h, "src/first", h:service("ReplicatedFirst"), "First")
		end
	end
	-- Most specs want a colony with workers from the first second; `fresh` starts one the way a new player gets it.
	if options.project ~= false and not options.fresh then
		local Template = h:serverModule("Data/Template")
		local new = Template.new
		Template.new = function(now)
			local profile = new(now, true)
			profile.inventory.crumb_pile = 2
			return profile
		end
	end
	if options.bots == false then
		-- for tests of an empty yard; the plots stay free
		h:shared("Config/Bots").MAX = 0
	end
	-- Idle animation is thousands of property writes a second; only previews and the motion test ask for it.
	h:service("GuiService")._props.MenuIsOpen = false
	h:service("GuiService")._props.ReducedMotionEnabled = not options.motion
	-- what Roblox's own buttons leave of its bar; a preview may put some at the left
	h:service("GuiService")._props.TopbarInset =
		roblox.Rect.new(0, 0, (options.viewport or roblox.Vector2.new(1920, 1080)).X, 58)
	return h
end

Harness.isInstance = isMock
Harness.typeof = kindOf
return Harness
