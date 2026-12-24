-- The mound of the Ant Games as the client draws it. Arguments: [seconds] [frames] [to]
-- --cols <frames> --view -0.5,0.4,-1
return function(h, env, at, frames, to)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Host = h:find("StarterPlayer/StarterPlayerScripts/Client/World/GameHost", env)
	local out = {}
	local n, first = tonumber(frames) or 1, tonumber(at) or 0
	local last = tonumber(to) or first
	for i = 1, n do
		local folder = g.Instance.new("Folder")
		World.mound(folder)
		local mound = folder.Mound
		mound:PivotTo(g.CFrame.new())
		local stage = Host.new(mound)
		local t = first + (last - first) * (i - 1) / math.max(1, n - 1)
		for step = 0, math.floor(t * 30) do -- played up to that moment, as in the game
			stage.play(step / 30)
		end
		table.insert(out, { string.format("%.1f", t), folder })
	end
	return out
end
