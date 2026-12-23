-- The mound of "Last Ant Standing" as the client draws it. Arguments: [seconds since it opened or shut] [out] [frames] [to]
-- Without any: shut. "out" = it is closing. --cols <frames> --view -0.5,0.4,-1
return function(h, env, at, way, frames, to)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local out = {}
	local n = tonumber(frames) or 1
	local first = tonumber(at)
	for i = 1, n do
		local folder = g.Instance.new("Folder")
		World.mound(folder)
		local mound = folder.Mound
		mound:PivotTo(g.CFrame.new())
		if first then
			local Host = h:find("StarterPlayer/StarterPlayerScripts/Client/World/TrialHost", env)
			local last = tonumber(to) or first
			local stage = Host.new(mound)
			-- played up to that moment, as in the game
			local t = first + (last - first) * (i - 1) / math.max(1, n - 1)
			for step = 0, math.floor(t * 30) do
				stage.play(if way == "out" then "closing" else "opening", step / 30)
			end
			stage.rig.model.Parent = folder
		end
		table.insert(
			out,
			{
				if first
					then string.format(
						"%s %.1f",
						way or "in",
						first + ((tonumber(to) or first) - first) * (i - 1) / math.max(1, n - 1)
					)
					else "shut",
				folder,
			}
		)
	end
	return out
end
