-- A Queen's Court with crowned queens, up to three ids:
--   lune run tools/preview/export .out/court.json court aurora clove cobble
return function(h, env, ...)
	local g = env.genv
	local Queens = h:shared("Models/Queens", env)
	local Court = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Court", env)
	local model = h:shared("Models/Buildings", env).build("queens_court", g.Color3.fromRGB(64, 156, 255))
	for place, id in { ... } do
		local spot = Court.PLACES[place]
		local rig, out = Queens.build(id, Queens.stature(id) * spot.size, place > 1), {}
		Queens.pose(rig, spot.at, 0.9, out)
		for i, part in rig.parts do
			part.CFrame = out[i]
			part.Parent = model
		end
	end
	return { { "court", model } }
end
