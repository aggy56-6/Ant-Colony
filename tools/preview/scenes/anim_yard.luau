-- The yard's own motion, one picture per moment: `flag` (a territory flag in the wind) or a building id with a move
-- (idle, drop, finish, collect, boost).
-- lune run tools/preview/export .out/x.json anim_yard <flag|building> [frames] [move] [seconds]
return function(h, env, what, frames, move, seconds)
	local g = env.genv
	local V, CF = g.Vector3.new, g.CFrame.new
	h:service("GuiService")._props.ReducedMotionEnabled = false
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local n, long = tonumber(frames) or 8, tonumber(seconds) or 0.9
	local out = {}
	local client = "StarterPlayer/StarterPlayerScripts/Client/World/"
	for i = 0, n - 1 do
		local now = 100 + i / n * long
		local model = Kit.model("Moment")
		model.Parent = h:service("Workspace")
		if what == "flag" then
			local TerritoryView = h:find(client .. "TerritoryView", env)
			local def = h:find("ReplicatedStorage/Shared/Config/Territories", env).byId.stump_2
			h:service("Workspace").CurrentCamera.CFrame = CF(def.position + V(0, 20, 50))
			local view = TerritoryView.new(def, model, function() end)
			view.update(
				{ owner = "7", progress = 1, contested = false, defenders = 0 },
				{ ["1"] = { owner = "7", color = 2, land = {}, buildings = {}, emblem = "leaf" } },
				0
			)
			view.step(0, now, true)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CFrame -= def.position
				end
			end
		else
			local View = h:find(client .. "BuildingView", env)
			local b =
				{ id = what or "soldier_den", x = 0, z = 0, rot = 0, built = move ~= "drop", crew = 999 }
			local v = View.new("u", "1", true, b, CF(), Palette.colony[2])
			v.cframe = CF()
			View.setTier(v, 3, model)
			if move and move ~= "idle" then
				if move == "finish" then
					View.pop(v, 100)
				else
					View.spring(v, move, 100)
				end
			end
			-- up to the moment, frame by frame, as the game would
			for t = 100, now, 1 / 60 do
				local parts, cframes = {}, {}
				View.animate(v, t, true, parts, cframes)
				for p, part in parts do
					part.CFrame = cframes[p]
				end
			end
		end
		table.insert(out, { `{what} {move or ""} {string.format("%.2f", now - 100)} s`, model })
	end
	return out
end
