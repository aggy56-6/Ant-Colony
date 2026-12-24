-- lune run tools/readable [name patterns, comma separated] [WxH[t], comma separated]
-- Everything a player could not read: cut off, too small, hidden or under something, on every screen and with every
-- sentence of the game at its longest. t = a touch screen. Default: the smallest phone. `tools/readable.sh` runs all of
-- it at all sizes. The rules are in tests/support/legible; the shots come from tools/preview/ui.
local process = require("@lune/process")
local readings = require("../tests/support/readings")
local shots = require("./preview/ui/shots")

local filter, sizes = process.args[1] or "", process.args[2] or "667x375t"
local function wanted(name)
	for pattern in filter:gmatch("[^,]+") do
		if name:find(pattern) then
			return true
		end
	end
	return filter == ""
end

local total = 0
for w, h, touch in sizes:gmatch("(%d+)x(%d+)(t?)") do
	local size = { tonumber(w), tonumber(h), touch == "t" }
	local places, order = {}, {} -- the same place in several shots is named once
	for _, shot in shots.list do
		if not wanted(shot[1]) or shot[1]:find("film") then
			continue
		end
		local fine, found = pcall(readings, shot, size)
		if not fine then
			total += 1
			print(`{shot[1]} at {w}x{h}: {found}`)
			continue
		end
		for _, f in found do
			local key = f.kind .. (f.path:gsub("%d+", ""))
			local old = places[key]
			if not old then
				f.shots = {}
				places[key] = f
				table.insert(order, f)
			elseif #f.text > #old.text then
				old.text, old.much, old.shot = f.text, f.much, f.shot
			end
			places[key].shots[shot[1]] = true
		end
	end
	table.sort(order, function(a, b)
		return if a.kind ~= b.kind then a.kind < b.kind else a.path < b.path
	end)
	for _, f in order do
		total += 1
		local n = -1
		for _ in f.shots do
			n += 1
		end
		print(
			`{f.kind} ({f.much}) "{f.text}" {f.path} in {f.shot} at {w}x{h}{if n > 0
				then ` and {n} more`
				else ""}`
		)
	end
end
print(`{total} findings`)
process.exit(if total > 0 then 1 else 0)
