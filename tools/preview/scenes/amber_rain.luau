-- The Amber Rain, drawn by the real client view: coins, big coins and a jackpot under its beam. Render with --single.
return function(h, env)
	local g = env.genv
	local client = "StarterPlayer/StarterPlayerScripts/Client/"
	local Logic = h:find("ReplicatedStorage/Shared/Logic/Rain", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local State = h:find(client .. "State", env)
	State.world = { event = { id = "shower", endsAt = h.epoch + h.time + 130 }, plots = {} }
	State.me = { settings = { tutorial = 100 }, derived = {} }
	State.ready = true
	for _, kind in h:find("ReplicatedStorage/Shared/Config/Rain", env).kinds do
		kind.life = 1000 -- the exporter lets some time pass
	end
	local rng, list = g.Random.new(4), {}
	for i = 1, 70 do
		list[i] = {
			id = i,
			x = rng:NextNumber(-38, 38),
			z = rng:NextNumber(-30, 30),
			at = 18 + rng:NextNumber(0, 2),
			kind = if i == 70 then 3 elseif i % 7 == 0 then 2 else 1,
		}
	end
	list[70].x, list[70].z, list[70].at = 12, -8, 19
	local Net = h:shared("Net", env)
	local handler
	Net.on = function(name, fn)
		if name == "Rain" then
			handler = fn
		end
	end
	h:find(client .. "World/AmberRain", env).Start()
	h:service("Workspace").CurrentCamera.CFrame = g.CFrame.lookAt(g.Vector3.new(0, 60, 70), g.Vector3.zero)
	handler(Logic.encode(list))
	h:advance(0.6, 1 / 30)
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), g.Vector3.new(90, 1, 70), { color = Kit.rgb(168, 150, 74) })
	local rain = h:service("Workspace").CurrentCamera:FindFirstChild("AmberRain")
	for _, part in rain:GetDescendants() do
		if part:IsA("BasePart") and part.Position.Y < -100 then
			part.Transparency = 1 -- parked
		end
	end
	return {
		{ "ground", ground },
		{ "rain", rain },
	}
end
