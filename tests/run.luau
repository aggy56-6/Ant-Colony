-- lune run tests/run [filter]   Runs tests/**/*.spec.luau. A spec returns { ["test name"] = function(t) ... end }.
local fs = require("@lune/fs")
local process = require("@lune/process")

local filter = process.args[1]
local t = {}
function t.eq(actual, expected, what)
	local function same(a, b)
		if type(a) ~= "table" or type(b) ~= "table" then
			return a == b
				or (
					type(a) == "number"
					and type(b) == "number"
					and math.abs(a - b) <= 1e-6 * math.max(1, math.abs(a), math.abs(b))
				)
		end
		for k, v in a do
			if not same(v, b[k]) then
				return false
			end
		end
		for k in b do
			if a[k] == nil then
				return false
			end
		end
		return true
	end
	if not same(actual, expected) then
		error(`{what or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end
function t.near(actual, expected, tolerance, what)
	if math.abs(actual - expected) > tolerance then
		error(`{what or "value"}: expected {expected} +-{tolerance}, got {actual}`, 2)
	end
end
function t.ok(value, what)
	if not value then
		error(what or "expected a truthy value", 2)
	end
	return value
end

local specs = {}
local function find(dir)
	local entries = fs.readDir(dir)
	table.sort(entries)
	for _, e in entries do
		local p = dir .. "/" .. e
		if fs.isDir(p) then
			find(p)
		elseif e:find("%.spec%.luau$") then
			table.insert(specs, p)
		end
	end
end
find("tests")

local passed, failed = 0, 0
for _, path in specs do
	if not filter or path:find(filter, 1, true) then
		local ok, cases = pcall(require, "../" .. path:gsub("%.luau$", ""))
		if not ok then
			failed += 1
			print(`FAIL {path}\n  {tostring(cases)}`)
			continue
		end
		local names = {}
		for name in cases do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local good, err = xpcall(cases[name], function(e)
				return tostring(e) .. "\n" .. debug.traceback(nil, 2)
			end, t)
			if good then
				passed += 1
			else
				failed += 1
				print(`FAIL {path} > {name}\n  {err}`)
			end
		end
	end
end
print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
