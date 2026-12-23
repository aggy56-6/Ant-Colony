-- Amber lying on a plot, drawn by the real client view, with a chamber beside it for size. Render with --single.
return function(h, env)
	local g = env.genv
	local client = "StarterPlayer/StarterPlayerScripts/Client/"
	local Buildings = h:find("ReplicatedStorage/Shared/Models/Buildings", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local State = h:find(client .. "State", env)
	local now = h.epoch + h.time
	State.world =
		{ plots = { ["1"] = { owner = tostring(g.game:GetService("Players").LocalPlayer.UserId) } } }
	State.me = {
		settings = {},
		derived = { drop = { id = "1", x = 48, z = 48, amber = 2, at = now - 5, gone = now + 100 } },
	}
	State.ready = true
	h:find(client .. "World/AmberDrop", env).Start()
	h:advance(0.1)
	local at = Territories.plotCFrame(1)
	local ground = Kit.model("ground")
	Kit.block(
		ground,
		at * g.CFrame.new(0, -0.5, 0),
		g.Vector3.new(60, 1, 44),
		{ color = Kit.rgb(134, 168, 92) }
	)
	local house = Buildings.build("egg_chamber", Palette.colony[1])
	house:PivotTo(at * g.CFrame.new(-14, 0, 4))
	return {
		{ "ground", ground },
		{ "house", house },
		{ "drop", h:service("Workspace").CurrentCamera:FindFirstChild("AmberDrop") },
	}
end
