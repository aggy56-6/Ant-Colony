-- The mound behind a player's base at every stage, left to right, or `yard <stage> [color]`: as it stands behind plot 1.
--   lune run tools/preview/export .out/growth.json colony_mound
--   node tools/preview/render.mjs .out/growth.json .out/growth.png --single --view 0,80,-370 --look 0,34,0 --fov 50 --w 1600
return function(h, env, where, stage, color)
	local g = env.genv
	local Colony = h:shared("Models/ColonyMound", env)
	local Palette = h:shared("Config/Palette", env)
	local root = g.Instance.new("Folder")
	local function grow(at, upTo, tint)
		for i = 1, upTo do
			local piece = Colony.build(i, Palette.colony[tint])
			piece:PivotTo(at)
			piece.Parent = root
		end
	end
	if where == "yard" then
		local World = h:shared("Models/World", env)
		World.build(root)
		for slot = 1, 6 do
			local own = if slot == 1 then tonumber(stage) or 5 else (slot - 2) % 5 + 1
			grow(World.Layout.mound(slot), own, if slot == 1 then tonumber(color) or 2 else slot)
		end
		return { { "yard", root } }
	end
	local Ground = h:shared("Models/World/Ground", env)
	for i = 1, Colony.STAGES do
		local at = g.CFrame.new((3 - i) * 105, 0, 0) -- seen from the front, +X is on the left
		local model = g.Instance.new("Model")
		Ground.mound(model, model, at, g.Random.new(i))
		model.Parent = root
		grow(at, i, i)
	end
	return { { "stages", root } }
end
