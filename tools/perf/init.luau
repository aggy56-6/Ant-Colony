-- lune run tools/perf [section, comma separated] [out.json]   What the game asks of the engine.
-- Sections: boot, frame, windows, server, soak. Default: all, about four minutes; `frame` alone takes half of one.
-- Counts (writes, parts moved, objects, bytes) are exact and the same on every run. Milliseconds are Lune on this
-- machine with a stand-in engine: compare two versions of the code with them, never read them as frame times in Roblox.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Meter = require("../tests/support/meter")
local Yard = require("../tests/support/yard")
local layout = require("../tests/support/layout")

local only = process.args[1] or "all"
local function wanted(name)
	return only == "all" or only:find(name, 1, true) ~= nil
end
local PHONE = roblox.Vector2.new(812, 375)
local result = {}

local function row(...)
	print(string.format(...))
end
local function sorted(map, value)
	local list = {}
	for key in map do
		table.insert(list, key)
	end
	table.sort(list, function(a, b)
		local x, y = value(map[a]), value(map[b])
		return if x ~= y then x > y else a < b
	end)
	return list
end

local function boot()
	row("\nBOOT                 ms  objects  viewports  loops")
	for _, size in { { "desktop" }, { "phone", PHONE } } do
		local y = Yard.new({ world = true, viewport = size[2], warm = 5, players = 6 })
		local from = os.clock()
		Yard.client(y)
		local ms = (os.clock() - from) * 1000
		local loops = 0
		for _, signal in y.h:service("RunService")._signals do
			loops += #signal.handlers
		end
		local gui = Meter.holds(y.h, y.player.PlayerGui)
		row("%-16s %6d %8d %10d %6d", size[1], ms, gui.instances, gui.viewports, loops)
		result["boot " .. size[1]] = { ms = ms, objects = gui.instances, viewports = gui.viewports }
	end
end

local function frame()
	local y = Yard.new({ world = true })
	Yard.client(y)
	Yard.brawl(y, 130)
	layout(y.h, y.player)
	local meter = Meter.new(y.h)
	row("\nFRAME (60 a second)     ms  parts moved  writes  that change  interface")
	for _, where in { "home", "away", "battle", "overhead" } do
		Yard.look(y, where)
		y.h:advance(6, 1 / 30)
		local r = meter:record(5, 60)
		local ui = 0
		for _, l in r.loops do
			ui += l.gui
		end
		row("%-20s %6.2f %12.0f %7.1f %12.1f %10.1f", where, r.ms, r.moved, r.writes, r.changed, ui)
		for _, name in
			sorted(r.loops, function(l)
				return l.ms
			end)
		do
			local l = r.loops[name]
			if l.ms > 0.03 or l.changed > 0.5 then
				row(
					"    %-16s %6.2f %12.0f %7.1f %12.1f %10.1f",
					name,
					l.ms,
					l.moved,
					l.writes,
					l.changed,
					l.gui
				)
			end
		end
		local top = {}
		for i, kind in
			sorted(r.kinds, function(n)
				return n
			end)
		do
			if i <= 6 then
				table.insert(top, `{kind} {string.format("%.1f", r.kinds[kind])}`)
			end
		end
		row("    most changed: %s", table.concat(top, ", "))
		result["frame " .. where] = r
	end
	local drawn, casts, clear = 0, 0, 0
	for _, d in y.h:service("Workspace"):GetDescendants() do
		if d:IsA("BasePart") then
			drawn += 1
			casts += if d.CastShadow and d.Transparency < 1 then 1 else 0
			clear += if d.Transparency > 0 and d.Transparency < 1 then 1 else 0
		end
	end
	row("parts in the world %d, casting a shadow %d, see-through %d", drawn, casts, clear)
	result.world = { parts = drawn, casts = casts, clear = clear }
	assert(#y.h.errors == 0, y.h.errors[1])
end

local function windows()
	for _, size in { { "desktop" }, { "phone", PHONE } } do
		local y = Yard.new({ viewport = size[2], warm = 5, players = 2 })
		Yard.client(y)
		local h, gui = y.h, y.player.PlayerGui
		local Bridge, Motion = y.client("Bridge"), y.client("UI/Motion")
		local meter = Meter.new(h)
		row(
			"\nWINDOWS, %-8s first ms  again ms  objects  viewports  effects  interface writes a frame",
			size[1]
		)
		local function settle()
			for _ = 1, 12 do
				layout(h, y.player)
				h:advance(0.2, 1 / 30)
			end
		end
		local function measure(name, open)
			local function timed()
				local from = os.clock()
				open()
				h:advance(1 / 30, 1 / 30)
				return (os.clock() - from) * 1000
			end
			local first = timed()
			settle()
			local held = Meter.holds(h, gui.Windows)
			local r = meter:record(1, 60)
			local writes = if r.loops.Motion then r.loops.Motion.gui else 0
			Bridge.open:Fire(nil)
			h:advance(1, 1 / 30)
			local again = timed()
			Bridge.open:Fire(nil)
			h:advance(1, 1 / 30)
			row(
				"%-26s %6.0f %9.0f %8d %10d %8d %10.1f",
				name,
				first,
				again,
				held.instances,
				held.viewports,
				Motion.count(),
				writes
			)
			result[`window {size[1]} {name}`] = {
				first = first,
				again = again,
				objects = held.instances,
				viewports = held.viewports,
				writes = writes,
			}
		end
		measure("(none)", function() end)
		local names = {}
		for _, module in h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren() do
			table.insert(names, module.Name)
		end
		table.sort(names)
		for _, name in names do
			local tabs = y.client("UI/Screens/" .. name).tabs or { { id = nil } }
			for _, tab in tabs do
				measure(if tab.id then `{name} {tab.id}` else name, function()
					Bridge.open:Fire(name, tab.id)
				end)
			end
		end
		assert(#h.errors == 0, h.errors[1])
	end
end

-- Roughly what a value costs on the wire: a type byte, 8 for a number, the length of a string.
local function bytes(v)
	local kind = typeof(v)
	if kind == "number" then
		return 9
	elseif kind == "string" then
		return 2 + #v
	elseif kind == "buffer" then
		return 2 + buffer.len(v)
	elseif kind == "table" then
		local n = 2
		for key, item in v do
			n += (if #v > 0 then 0 else bytes(key)) + bytes(item)
		end
		return n
	end
	return 1
end

local function server()
	local y = Yard.new({ warm = 60 })
	Yard.brawl(y, 130)
	local h = y.h
	local sent, packets, biggest = {}, {}, {}
	local Net = h:shared("Net")
	local fire = Net.fire
	local listening = y.player
	Net.fire = function(player, name, ...)
		if player == listening then
			local n = 0
			for i = 1, select("#", ...) do
				n += bytes((select(i, ...)))
			end
			sent[name] = (sent[name] or 0) + n
			packets[name] = (packets[name] or 0) + 1
			biggest[name] = math.max(biggest[name] or 0, n)
		end
		return fire(player, name, ...)
	end
	for _, p in y.players do
		h.clients[p] = true
		h:request(p, "Ready")
	end
	h:advance(2, 1 / 60)
	table.clear(sent)
	table.clear(packets)
	table.clear(biggest)
	local meter = Meter.new(h)
	local SECONDS = 30
	local r = meter:record(SECONDS, 60)
	row("\nSERVER, 6 grown colonies, %d units      ms a frame (of 16.7)  %.3f", #y.sim.units, r.ms)
	for _, name in
		sorted(r.loops, function(l)
			return l.ms
		end)
	do
		row("    %-16s %.3f", name, r.loops[name].ms)
	end
	row("to each client      bytes/s  packets/s  biggest")
	local total = 0
	for _, name in
		sorted(sent, function(n)
			return n
		end)
	do
		total += sent[name]
		row("    %-16s %6.0f %8.1f %9d", name, sent[name] / SECONDS, packets[name] / SECONDS, biggest[name])
	end
	row("    all              %6.0f", total / SECONDS)
	result.server =
		{ ms = r.ms, units = #y.sim.units, bytes = total / SECONDS, sent = sent, seconds = SECONDS }
end

-- Half an hour of coming, going, fighting and opening windows.
local function soak()
	local y = Yard.new({ warm = 5, players = 4 })
	Yard.client(y)
	local h = y.h
	local Bridge = y.client("Bridge")
	local MINUTES = 30
	row("\nSOAK minute  KB of memory  interface objects  world objects  connections  timers")
	for minute = 0, MINUTES do
		if minute % 10 == 0 then
			local held = Meter.holds(h, y.player.PlayerGui)
			local world = #h:service("Workspace"):GetDescendants()
			local kb = gcinfo()
			row("%11d %13d %18d %14d %12d %7d", minute, kb, held.instances, world, held.handlers, held.timers)
			result["soak " .. minute] =
				{ kb = kb, gui = held.instances, world = world, handlers = held.handlers }
		end
		local guest = h:join("Guest" .. minute, 5000 + minute)
		Bridge.open:Fire(({ "shop", "premium", "research", "colony", "sell" })[minute % 5 + 1])
		h:advance(20, 0.2)
		Yard.look(y, ({ "home", "battle", "overhead" })[minute % 3 + 1])
		Bridge.open:Fire(nil)
		Yard.brawl(y, 15)
		h:advance(20, 0.2)
		h:leave(guest)
		h:advance(20, 0.2)
	end
	assert(#h.errors == 0, h.errors[1])
end

local SECTIONS = {
	{ "boot", boot },
	{ "frame", frame },
	{ "windows", windows },
	{ "server", server },
	{ "soak", soak },
}
for _, s in SECTIONS do
	if wanted(s[1]) then
		s[2]()
	end
end
if process.args[2] then
	fs.writeFile(process.args[2], serde.encode("json", result))
end
