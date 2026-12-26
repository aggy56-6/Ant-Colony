-- The keepers of the Market Log, posed by the client's own code. Arguments: <what> [frames] [from] [to]
-- Snail, Beetle, Queen, Moth or Mantis: a strip of idle moments, seconds <from> to <to>; "hello": all five through a greeting;
-- "in" / "out": the moth's flight on its pad; "stage": the whole market with the moth <from> seconds into its arrival;
-- "path": the way in as a string of moths. Strips: render with --cols <frames> --view -0.5,0.3,-1.
return function(h, env, what, frames, from, to)
	local g = env.genv
	local C = g.CFrame.new
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local base = "StarterPlayer/StarterPlayerScripts/Client/World/Keepers"
	local Keepers, Rig, Poses = h:find(base, env), h:find(base .. "/Rig", env), h:find(base .. "/Poses", env)
	local n, first = tonumber(frames) or 6, tonumber(from) or 0
	local last = tonumber(to) or first
	local out = {}
	local function time(i)
		return first + (last - first) * (i - 1) / math.max(1, n - 1)
	end
	-- the market, and in it the pass booth's keeper
	local function stalls()
		local market = World.market()
		local folder = g.Instance.new("Folder")
		World.booth(folder)
		folder.Passes.Parent = market
		for _, child in market.Passes:GetChildren() do
			child.Parent = market
		end
		return market
	end
	local function pose(market, name, t, hello, phase)
		local rig = Rig.new(market[name])
		local root, flight = C(), nil
		if phase then
			root, flight = Keepers.flight(phase, t)
		end
		Rig.place(rig, root * Poses[name](rig, t, { yaw = 0, hello = hello }, flight))
	end
	-- one keeper with what stands around it, brought to the origin
	local function cut(market, name, reach, label)
		local pivot = market[name]:GetPivot()
		local shot = Kit.model(name)
		for _, d in market:GetDescendants() do
			if d:IsA("BasePart") then
				local at = pivot:PointToObjectSpace(d.Position)
				local own = d:FindFirstAncestor(name) ~= nil
				local size = math.max(d.Size.X, d.Size.Y, d.Size.Z)
				if
					own
					or (
						at.Y < (if name == "Moth" then 30 elseif name == "Mantis" then 40 else 13)
						and size < 30
						and math.abs(at.X) < reach
						and math.abs(at.Z) < reach
					)
				then
					local copy = d:Clone()
					copy.CFrame = pivot:ToObjectSpace(d.CFrame)
					copy.Parent = shot
				end
			end
		end
		table.insert(out, { label, shot })
	end
	if what == "hello" then
		for _, name in { "Snail", "Beetle", "Queen", "Moth", "Mantis" } do
			for i = 1, n do
				local market = stalls()
				pose(market, name, 1 + i * 0.4, (i - 0.5) / n)
				cut(market, name, 13, `{name} {i}`)
			end
		end
	elseif what == "in" or what == "out" then
		for i = 1, n do
			local market = World.market()
			pose(market, "Moth", time(i), nil, what)
			cut(market, "Moth", 20, string.format("%s %.2f", what, time(i)))
		end
	elseif what == "stage" or what == "path" then
		local market = World.market()
		if what == "path" then
			for i = 1, n do
				local copy = World.market()
				pose(copy, "Moth", time(i), nil, "in")
				table.insert(out, { "moth " .. i, copy.Moth })
			end
			market.Moth.Parent = nil
		else
			pose(market, "Moth", first, nil, "in")
			for _, name in { "Snail", "Beetle", "Queen" } do
				pose(market, name, 2, nil)
			end
		end
		table.insert(out, { "market", market })
	else
		for i = 1, n do
			local market = stalls()
			pose(market, what, time(i))
			cut(market, what, 13, string.format("%s %.2f", what, time(i)))
		end
	end
	return out
end
