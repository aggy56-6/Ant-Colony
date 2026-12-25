-- The group's gift, posed by the client's own code. No argument: beside the real gate as the client draws it, with a
-- keeper of the market next to it (render with --single). "wait", "ready", "hello" or "party", with [frames] [from] [to] in
-- seconds: a strip of moments; "hello" and "party" from 0 to 1 of their length.
return function(h, env, what, frames, from, to)
	local g = env.genv
	local client = "StarterPlayer/StarterPlayerScripts/Client/"
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Stand = h:find("ReplicatedStorage/Shared/Models/GroupGift", env)
	local Rig = h:find(client .. "World/Keepers/Rig", env)
	local Poses = h:find(client .. "World/GiftPoses", env)
	if what then
		local n, first = tonumber(frames) or 6, tonumber(from) or 0
		local last = tonumber(to) or first
		local out = {}
		for i = 1, n do
			local at = first + (last - first) * (i - 1) / math.max(1, n - 1)
			local moment = what == "hello" or what == "party"
			local senses = {
				yaw = if what == "hello" then 0.4 else 0,
				near = if what == "wait" then 0 else 1,
				ready = if what == "ready" then 1 else 0,
				hello = if what == "hello" then at else nil,
				party = if what == "party" then at else nil,
			}
			local t = if moment then 2 + at * 3 else at
			local model = Stand.build()
			for _, name in { "Present", "Ant" } do
				local rig = Rig.new(model[name])
				Rig.place(rig, Poses[name:lower()](rig, t, senses))
			end
			table.insert(out, { string.format("%s %.2f", what, at), model })
		end
		return out
	end
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local Gift = h:find("ReplicatedStorage/Shared/Config/GroupGift", env)
	local State = h:find(client .. "State", env)
	State.world =
		{ plots = { ["1"] = { owner = tostring(g.game:GetService("Players").LocalPlayer.UserId) } } }
	State.me =
		{ settings = { tutorial = 100 }, derived = { giftGroup = 0 }, groupGift = { readyAt = 1, count = 1 } }
	State.ready = true
	h:find(client .. "World/GroupGift", env).Start()
	h:advance(0.1)
	local at = Territories.plotCFrame(1) * g.CFrame.new(Gift.AT) * g.CFrame.Angles(0, Gift.TURN, 0)
	-- the yard around it, brought to the origin
	local near = g.Instance.new("Folder")
	local root = g.Instance.new("Folder")
	World.build(root)
	h:service("Workspace").CurrentCamera:FindFirstChild("GroupGift").Parent = root
	local beetle = World.market().Beetle
	beetle:PivotTo(at * g.CFrame.new(-17, 0, 0))
	beetle.Parent = root
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local there = at:PointToObjectSpace(d.Position)
			local size = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			if there.Magnitude < 90 or size > 200 then
				local copy = d:Clone()
				copy.CFrame = at:ToObjectSpace(d.CFrame)
				copy.Parent = near
			end
		end
	end
	return { { "gift", near } }
end
