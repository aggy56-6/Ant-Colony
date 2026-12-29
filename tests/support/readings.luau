-- Shows one of the previewer's shots (tools/preview/ui/shots) at one size and collects what cannot be read on it, each
-- place once with its longest words.
-- Also names every button that a finger cannot press ("deaf").
--   readings(shot, { width, height, touch }) -> { { kind, much, text, path, shot, count } }
local shots = require("../../tools/preview/ui/shots")
local deaf = require("./deaf")
local legible = require("./legible")

-- These lay signs from the world out flat, where their size on the screen means nothing: only their colours count.
local WORLD = { land_tags = true, foragers = true, home_sign = true, all_signs = true, all_boards = true }

return function(shot, size)
	local flat = WORLD[shot[1]]
	local w = shots.stage(shot, size, true)
	local list, seen = {}, {}
	while w.frame() do
		local all = legible(w.h, w.player, size[3])
		for _, path in deaf(w.player.PlayerGui) do
			table.insert(all, { kind = "deaf", much = "to a finger", text = "", path = path })
		end
		for _, f in all do
			if flat and f.kind ~= "faint" and f.kind ~= "deaf" then
				continue
			end
			local key = f.kind .. (f.path:gsub("%d+", ""))
			local old = seen[key]
			if old then
				old.count += 1
				if #f.text > #old.text then
					old.much, old.text = f.much, f.text
				end
			else
				f.shot, f.count = shot[1], 1
				seen[key] = f
				table.insert(list, f)
			end
		end
	end
	w.h:assertClean()
	return list
end
