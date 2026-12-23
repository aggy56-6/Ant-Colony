-- For the tests: fails when the scenes whose names start with one of `kinds` have flicker, floating pieces, pieces over
-- the edge of their tiles or covered writing. `except[scene][class]` is the reason a finding is meant to be there; an
-- exception that no longer excuses anything fails too, so the list stays short.
local Check = require("./check")
local Scenes = require("./scenes")

local FAILS = { fight = true, loose = true, footprint = true, screen = true }

return function(kinds, except)
	local scenes, made = Scenes.new()
	local bad, used, looked = {}, {}, 0
	for _, scene in scenes do
		local kind = scene.name:match("^[^/]+")
		if table.find(kinds, kind) then
			looked += 1
			local excused = except and except[scene.name] or {}
			for _, f in Check.scene(scene, made).findings do
				if excused[f.class] then
					used[scene.name .. f.class] = true
				elseif FAILS[f.class] then
					table.insert(bad, `{scene.name}: {f.class}, {f.text}\n      {f.where}`)
				end
			end
			for class in excused do
				if not used[scene.name .. class] then
					table.insert(bad, `{scene.name}: nothing left to excuse ({class}); drop the exception`)
				end
			end
		end
	end
	assert(looked > 0, "no such scenes")
	if #bad > 0 then
		local shown = table.concat(bad, "\n  ", 1, math.min(#bad, 8))
		error(`{#bad} finding(s), see tools/fit:\n  {shown}`, 0)
	end
	return looked
end
