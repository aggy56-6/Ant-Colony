-- The group's gift beside a gate, drawn by the real client view, with a chamber for size. Render with --single.
return function(h, env)
	local g = env.genv
	local client = "StarterPlayer/StarterPlayerScripts/Client/"
	local Buildings = h:find("ReplicatedStorage/Shared/Models/Buildings", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local Gift = h:find("ReplicatedStorage/Shared/Config/GroupGift", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local State = h:find(client .. "State", env)
	State.world =
		{ plots = { ["1"] = { owner = tostring(g.game:GetService("Players").LocalPlayer.UserId) } } }
	State.me =
		{ settings = { tutorial = 100 }, derived = { giftGroup = 0 }, groupGift = { readyAt = 1, count = 1 } }
	State.ready = true
	h:find(client .. "World/GroupGift", env).Start()
	h:advance(0.1)
	local at = Territories.plotCFrame(1) * g.CFrame.new(Gift.AT)
	local ground = Kit.model("ground")
	Kit.block(
		ground,
		at * g.CFrame.new(0, -0.5, 0),
		g.Vector3.new(60, 1, 44),
		{ color = Kit.rgb(134, 168, 92) }
	)
	local house = Buildings.build("egg_chamber", Palette.colony[1])
	house:PivotTo(at * g.CFrame.new(-20, 0, 4))
	return {
		{ "ground", ground },
		{ "house", house },
		{ "gift", h:service("Workspace").CurrentCamera:FindFirstChild("GroupGift") },
	}
end
