-- The yard, a new colony and the marching column as the opening shows them. Prints the camera of each second given.
-- Usage: export out.json cutscene 0 1.5 3   then render.mjs out.json out.png --single --view x,y,z --look x,y,z --fov f
return function(h, env, ...)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Models = h:find("ReplicatedStorage/Shared/Models/Buildings", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local Buildings = h:find("ReplicatedStorage/Shared/Config/Buildings", env)
	local Game = h:find("ReplicatedStorage/Shared/Config/Game", env)
	local Grid = h:find("ReplicatedStorage/Shared/Logic/Grid", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Cutscene = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Cutscene", env)
	local Camera = h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/CameraController", env)
	local root = g.Instance.new("Folder")
	World.build(root)
	local plot = Territories.plotCFrame(1)
	for _, b in Game.START_BUILDINGS do
		local model = Models.build(b.id, Palette.colony[1])
		model:PivotTo(plot * Grid.localCFrame(Buildings.byId[b.id], b.x, b.z, b.rot))
		model.Parent = root
	end
	local at = tonumber((...)) or 0
	Cutscene.column(plot, Palette.colony[1], 12, root)(at)
	local home = Camera.arrival(plot)
	local v, fov = Cutscene.view(plot, home, 70, at)
	local look = v.Position + v.LookVector * 10
	print(`{v.X},{v.Y},{v.Z} {look.X},{look.Y},{look.Z} {fov}`)
	return { { "cutscene", root } }
end
