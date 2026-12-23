-- Foragers with their ants at work, drawn by the real client code: each id with a full crew, half of it and nobody.
--   lune run tools/preview/export .out/x.json crews crumb_pile berry_patch ...   (default: one of every rarity)
return function(h, env, ...)
	local g = env.genv
	local CF, V = g.CFrame.new, g.Vector3.new
	local client = "StarterPlayer/StarterPlayerScripts/Client/World/"
	local View, Crews = h:find(client .. "BuildingView", env), h:find(client .. "Crews", env)
	local color = h:shared("Config/Palette", env).colony[2]
	local ids = { ... }
	if #ids == 0 then
		ids = { "crumb_pile", "berry_patch", "mud_kiln", "crystal_grotto", "jelly_vat", "moonwell" }
	end
	local out = {}
	local parent = g.Instance.new("Folder")
	Crews.Start(parent)
	for _, id in ids do
		local def = h:shared("Config/Buildings", env).get(id)
		for _, crew in { def.jobs, math.ceil(def.jobs / 2), 0 } do
			local model = g.Instance.new("Folder")
			local b = { id = id, x = 0, z = 0, rot = 0, built = true, crew = crew }
			local v = View.new("u", "1", true, b, CF(), color)
			v.cframe = CF()
			View.setTier(v, 3, model)
			h:service("Workspace").CurrentCamera.CFrame = g.CFrame.lookAt(V(0, 20, -20), V(0, 0, 0))
			h:find(client .. "Sight", env).look()
			Crews.update({ { view = v, distance = 30 } })
			local parts, frames = {}, {}
			for t = 0, 40 do
				table.clear(parts)
				table.clear(frames)
				Crews.step(104 + t / 20, parts, frames)
				for i, part in parts do
					part.CFrame = frames[i]
				end
			end
			for _, ant in parent.Crews:GetChildren() do
				ant:Clone().Parent = model
			end
			Crews.update({})
			table.insert(out, { `{id} {crew}/{def.jobs}`, model })
		end
	end
	return out
end
