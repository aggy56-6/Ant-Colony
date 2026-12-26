-- A mid-game plot drawn by the real BuildingRenderer, with a 5-stud avatar for scale.
--   lune run tools/preview/export .out/plot.json plot [place|granary|reach|land|<camera height, to see distant detail>]
--   node tools/preview/render.mjs .out/plot.json .out/plot.png --single --view 90,95,-600 --look 0,0,-640 --fov 55
local ROWS = {
	-- ids left to right; rows run from the front of the plot backwards
	{
		"daisy",
		"sentry_mound",
		"crumb_pile",
		"crumb_pile",
		"seed_cache",
		"clover",
		"spitter_perch",
		"thorn_wall",
	},
	{ "soldier_den", "clay_pit", "leaf_station", "scent_marker_work", "seed_mill", "beetle_stable" },
	{ "berry_patch", "egg_chamber", "egg_chamber", "larva_nook", "nursery", "toadstool" },
	{ "digger_den", "granary", "honeypot_vault", "mound_house", "pebble_lamp" },
	{ "queens_court", "root_tower", "tinker_burrow", "lost_marble" },
	{ "spiral_mound", "pupa_hall", "bottle_cap", "thinking_moss" },
}

return function(h, env, mode)
	local g = env.genv
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local Defs = h:shared("Config/Buildings", env)
	local Territories = h:shared("Config/Territories", env)
	local Kit = h:shared("Models/Kit", env)
	local plot = Territories.plotCFrame(1)

	local buildings, own, uid = {}, {}, 0
	local z = 1
	for _, row in ROWS do
		local x, deepest = 17, 0
		for _, id in row do
			local def = Defs.byId[id]
			if not def then
				print("no building " .. id)
				continue
			end
			uid += 1
			local built = id ~= "tinker_burrow" and id ~= "nursery"
			buildings[tostring(uid)] =
				{ id = id, x = x, z = z, rot = 0, built = built, crew = if built then def.jobs else nil }
			own[tostring(uid)] = {
				id = id,
				x = x,
				z = z,
				rot = 0,
				built = built,
				stored = 40,
				lastTick = 0,
				worker = true,
				work = def.buildTime * 0.45,
			}
			x += def.size[1] + 1
			deepest = math.max(deepest, def.size[2])
		end
		z += deepest + 1
	end
	local land = {}
	for cx = 2, 6 do
		for cz = 0, 5 do
			land[`{cx},{cz}`] = cx < 6 or cz < 3 or nil
		end
	end
	local State = client("State")
	State.world = {
		plots = { ["1"] = { owner = "1", color = 1, land = land, buildings = buildings } },
		territories = {},
		event = {},
	}
	State.me = {
		sugar = 1e6,
		inventory = { honeypot_vault = 2, spiral_mound = 1 },
		buildings = own,
		digQueue = {},
		land = land,
		research = { done = {} },
		identity = { color = 1 },
		settings = { tutorial = 100 },
		derived = { output = {}, landMult = 1 },
	}
	State.ready = true
	local camera = g.workspace.CurrentCamera
	local function look(x, tz)
		local at = (plot * g.CFrame.new(x * 2 - 96, 0, tz * 2 - 96)).Position
		camera.CFrame = g.CFrame.lookAt(at + g.Vector3.new(0, tonumber(mode) or 40, 0.01), at)
	end
	look(32, 20)
	local Placement = client("Controllers/PlacementController")
	Placement.Init()
	client("Controllers/BuildingRenderer").Start()
	local ambient = g.Instance.new("Folder")
	ambient.Name = "Ambient"
	ambient.Parent = g.workspace
	client("World/Walkers").Start(ambient)
	Placement.Start()
	g.task.wait(0.5)
	if mode == "place" then
		client("Bridge").place:Fire("honeypot_vault")
		look(46, 24)
	elseif mode == "granary" then
		State.me.inventory.granary = 1
		client("Bridge").place:Fire("granary")
		look(38, 27)
	elseif mode == "reach" then
		for id, b in buildings do
			if b.id == "granary" then
				client("Bridge").selected:Fire(id)
			end
		end
	elseif mode == "land" then
		client("Bridge").buyLand:Fire()
	end
	g.task.wait(if mode == "place" or mode == "land" or mode == "granary" then 0.4 else 12)

	local ground = Kit.model("Ground")
	h:shared("Models/World/Ground", env).plot(ground, 1, g.Random.new(3))
	Kit.block(
		ground,
		g.CFrame.new(0, h:shared("Models/World/Layers", env).LAWN - 8, -640),
		g.Vector3.new(420, 16, 420),
		{ color = Kit.rgb(122, 178, 72) }
	)
	local avatar = Kit.model("Avatar")
	local at = plot * g.CFrame.new(44 * 2 - 96, 0.2, 9 * 2 - 94)
	local skin, shirt = { color = Kit.rgb(245, 205, 48) }, { color = Kit.rgb(13, 105, 172) }
	Kit.block(avatar, at * g.CFrame.new(0, 3, 0), g.Vector3.new(2, 2, 1), shirt)
	for side = -1, 1, 2 do
		Kit.block(
			avatar,
			at * g.CFrame.new(side * 0.5, 1, 0),
			g.Vector3.new(0.95, 2, 1),
			{ color = Kit.rgb(60, 90, 60) }
		)
		Kit.block(avatar, at * g.CFrame.new(side * 1.5, 3, 0), g.Vector3.new(0.95, 2, 1), skin)
	end
	Kit.ball(avatar, at * g.CFrame.new(0, 4.6, 0), 1.3, skin)

	local items = { { "ground", ground }, { "avatar", avatar } }
	for _, name in { "Plots", "Crews", "Ambient", "Reach", "RarityTiles", "Ghost", "LandPlates" } do
		local folder = g.workspace:FindFirstChild(name)
		if folder then
			table.insert(items, { name, folder })
		end
	end
	return items
end
