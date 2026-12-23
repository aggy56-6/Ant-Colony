-- Film strip of one creature over a full gait cycle, walking to the left over a ruler of slabs so that sliding feet
-- show. lune run tools/preview/export .out/walk.json ants_walk <key> [frames] [walk|idle|strike|fly]
-- Render with --view side --cols 4.
return function(h, env, key, frames, mode)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local out = {}
	local n = tonumber(frames) or 8
	for i = 0, n - 1 do
		local k = i / n
		local rig = Ants.build(key or "worker", Palette.colony[2], 1)
		local walking = mode == nil or mode == "walk"
		local cf = {}
		Ants.pose(rig, g.CFrame.new(0, 0, 0), if mode == "idle" then 3.5 + k * 3 else k * 0.4, {
			moving = if walking then 1 else 0,
			gait = if walking then k else 0,
			attack = if mode == "strike" then 0.05 + k * 0.9 else 0,
			fly = mode == "fly",
		}, cf)
		for p, part in rig.parts do
			part.CFrame = cf[p]
		end
		for slab = -4, 4 do -- the ground slides back under it
			local z = slab + k * rig.stride % 2
			Kit.block(
				rig.model,
				g.CFrame.new(0, -0.1, z),
				g.Vector3.new(5, 0.2, 1),
				{ color = if slab % 2 == 0 then Kit.rgb(150, 178, 110) else Kit.rgb(176, 200, 132) }
			)
		end
		table.insert(out, { `{key} {i + 1}/{n}`, rig.model })
	end
	return out
end
