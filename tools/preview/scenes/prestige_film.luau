-- The film of a prestige over a base with some buildings. Prints the camera of the second given.
-- Usage: export out.json prestige_film 3.2 [level]   then render.mjs like the scene "cutscene"
return function(h, env, ...)
	local g = env.genv
	local seconds, level = ...
	local function shared(path)
		return h:find("ReplicatedStorage/Shared/" .. path, env)
	end
	local World, Models = shared("Models/World"), shared("Models/Buildings")
	local Buildings, Grid = shared("Config/Buildings"), shared("Logic/Grid")
	local plot = shared("Config/Territories").plotCFrame(1)
	local color = shared("Config/Palette").colony[1]
	local Film = h:find("StarterPlayer/StarterPlayerScripts/Client/World/PrestigeFilm", env)
	local Camera = h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/CameraController", env)
	local root = g.Instance.new("Folder")
	World.build(root)
	local ids =
		{ "crumb_pile", "soldier_den", "egg_chamber", "glowworm_den", "moonwell", "granary", "bullet_den" }
	local ghosts = {}
	for i = 0, 34 do
		local def = Buildings.byId[ids[i % #ids + 1]]
		local model = Models.build(def.id, color)
		local cf = plot * Grid.localCFrame(def, 12 + i % 7 * 11, 6 + i // 7 * 14, 0)
		model:PivotTo(cf)
		table.insert(ghosts, { cframe = cf, model = model })
	end
	local at = tonumber(seconds) or 3
	local step = Film.stage(plot, ghosts, tonumber(level) or 1, root, false)
	for i = 0, math.floor(at * 30) do
		step(i / 30)
	end
	local v, fov = Film.view(plot, Camera.arrival(plot), 70, at)
	local look = v.Position + v.LookVector * 10
	print(`{v.X},{v.Y},{v.Z} {look.X},{look.Y},{look.Z} {fov}`)
	return { { "prestige_film", root } }
end
