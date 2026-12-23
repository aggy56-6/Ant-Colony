-- lune run tools/fit [filter] [--all] [--class fight|same|glass|loose|buried|footprint|screen] [--json out.json]
-- Builds the game's models without Roblox and lists surfaces that will flicker and pieces that do not meet.
-- Every line names the code that made the part. Low-priority classes are only counted unless asked for.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Check = require("@self/check")
local Scenes = require("@self/scenes")

local filter, only, out, all = nil, nil, nil, false
do
	local i = 1
	while i <= #process.args do
		local arg = process.args[i]
		if arg == "--all" then
			all = true
		elseif arg == "--class" then
			i += 1
			only = process.args[i]
		elseif arg == "--json" then
			i += 1
			out = process.args[i]
		else
			filter = arg
		end
		i += 1
	end
end

local started = os.clock()
local scenes, made = Scenes.new()
local groups, totals, worst = {}, {}, {}
local count, parts = 0, 0
for _, scene in scenes do
	if not filter or scene.name:find(filter, 1, true) then
		local report = Check.scene(scene, made)
		count += 1
		parts += report.parts
		for _, f in report.findings do
			totals[f.class] = (totals[f.class] or 0) + 1
			local key = f.class .. "|" .. f.where
			local group = groups[key]
			if not group then
				group = {
					class = f.class,
					where = f.where,
					count = 0,
					scenes = {},
					first = f,
					scene = scene.name,
				}
				groups[key] = group
				table.insert(worst, group)
			end
			group.count += 1
			group.scenes[scene.name] = true
			if f.weight > group.first.weight then
				group.first, group.scene = f, scene.name
			end
		end
	end
end
table.sort(worst, function(a, b)
	if a.class ~= b.class then
		return a.class < b.class
	end
	return a.first.weight > b.first.weight
end)
local quiet = { same = true, glass = true, buried = true }
for _, group in worst do
	if (only and group.class == only) or (not only and (all or not quiet[group.class])) then
		print(`{group.class:upper()} x{group.count}  {group.first.text}\n    {group.where}  [{group.scene}]`)
	end
end
local sums = {}
for class, n in totals do
	table.insert(sums, `{class} {n}`)
end
table.sort(sums)
print(
	string.format(
		"%d scenes, %d parts, %.0f s: %s",
		count,
		parts,
		os.clock() - started,
		if #sums > 0 then table.concat(sums, ", ") else "clean"
	)
)
if out then
	fs.writeFile(out, serde.encode("json", worst))
end
