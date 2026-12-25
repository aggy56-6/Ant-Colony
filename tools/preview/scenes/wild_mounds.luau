-- The mound of a wild colony at levels I to V, left to right.
--   lune run tools/preview/export .out/wild.json wild_mounds
--   node tools/preview/render.mjs .out/wild.json .out/wild.png --single --view 0,70,-330 --look 0,18,0 --fov 50
return function(h, env)
	local g = env.genv
	local Wild = h:shared("Models/WildMound", env)
	local Ground = h:shared("Models/World/Ground", env)
	local root = g.Instance.new("Folder")
	for level = 1, 5 do
		local model = g.Instance.new("Model")
		local at = g.CFrame.new((level - 3) * 105, 0, 0)
		Ground.mound(model, model, at, g.Random.new(level))
		local thorns = Wild.build(level)
		thorns:PivotTo(at)
		thorns.Parent = model
		model.Parent = root
	end
	return { { "wild", root } }
end
