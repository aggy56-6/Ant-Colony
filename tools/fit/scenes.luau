-- What the fit scanner looks at: every model of the game built by the game's own code, alone and next to its neighbours.
-- Each scene is { name, build = () -> roots, limit?, ground?, loose?, footprint?, area? }.
local fs = require("@lune/fs")
local Harness = require("../../tests/harness")

local Scenes = {}
local FAR = 950 -- the War Table zoomed all the way out (CameraController)
local OWN = 170 -- the player's own camera, zoomed out (default.project.json), plus a little

function Scenes.new()
	local h = Harness.new({ project = true })
	local env = h:env("client", h:join("Artist", 1))
	local g = env.genv
	local V, C, A = g.Vector3.new, g.CFrame.new, g.CFrame.Angles
	local function shared(path)
		return h:shared(path, env)
	end
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end

	-- Remember which line of which module made each part.
	local Kit = shared("Models/Kit")
	local made = setmetatable({}, { __mode = "k" })
	for _, name in { "block", "wedge", "ball", "egg", "cylinder" } do
		local make = Kit[name]
		Kit[name] = function(...)
			local part = make(...)
			local chain = {}
			for level = 2, 12 do
				local source, line = debug.info(level, "sl")
				if not source then
					break
				end
				local file = source:match('([%w_]+)%.?l?u?a?u?"?%]?$') or source
				if file ~= "Kit" and file ~= "init" and #chain < 3 and source:find("src/") then
					table.insert(chain, `{file}:{line}`)
				end
			end
			made[part] = table.concat(chain, "<")
			return part
		end
	end

	-- A game thread, so anything the code under test waits for works; errors surface at once.
	local function run(fn)
		local out
		env.spawn(function()
			out = fn()
		end)
		h:advance(0.1)
		h:assertClean()
		return assert(out, "scene did not finish building")
	end

	local Config = shared("Config/Buildings")
	local Territories = shared("Config/Territories")
	local Palette = shared("Config/Palette")
	local Game = shared("Config/Game")
	local Grid = shared("Logic/Grid")
	local Buildings = shared("Models/Buildings")
	local Land = client("World/Land")
	local TILE = Game.TILE
	local Layers = shared("Models/World/Layers")
	local LAND = Layers.LAND
	local COLONY = g.Color3.fromRGB(230, 30, 214) -- worn by nobody, so it can't happen to match
	local MOSS = { color = Kit.rgb(112, 156, 70), material = g.Enum.Material.Grass }

	local list = {}
	local function scene(name, options)
		options.name = name
		local build = options.build
		options.build = function()
			return run(build)
		end
		table.insert(list, options)
	end
	-- how far off a building's part is still drawn (Templates, BuildingRenderer)
	local function buildingLimit(s)
		return if s.size < 1.1 then 124 elseif s.size < 7 then 381 else FAR
	end
	local function carpet(w, d, y)
		return Kit.block(nil, C(0, y - 1, 0), V(w, 2, d), MOSS)
	end

	-- the yard underneath, so nothing is judged from below
	local function bed(parent, plot)
		Kit.block(parent, plot * C(0, Layers.RIM - 10, 0), V(440, 20, 440), MOSS)
	end

	------------------------------------------------------------ buildings
	for _, def in Config.list do
		scene("building/" .. def.id, {
			build = function()
				return {
					carpet(def.size[1] * TILE + 6, def.size[2] * TILE + 6, LAND),
					Buildings.build(def.id, COLONY),
				}
			end,
			limit = buildingLimit,
			ground = 1,
			loose = true,
			buried = true,
			footprint = { def.size[1] * TILE / 2, def.size[2] * TILE / 2 },
		})
	end

	------------------------------------------------------------ dig sites, one per size, with the building half risen
	local Scaffold = client("World/Scaffold")
	local sizes = {}
	for _, def in Config.list do
		local model = Buildings.build(def.id, COLONY)
		local box, size = model:GetBoundingBox()
		local height = box.Position.Y + size.Y / 2
		local key = `{def.size[1]}x{def.size[2]}`
		if not sizes[key] then
			sizes[key] = true
			scene("digsite/" .. key, {
				build = function()
					return {
						carpet(def.size[1] * TILE + 6, def.size[2] * TILE + 6, LAND),
						Scaffold(def.size[1] * TILE, def.size[2] * TILE, height),
					}
				end,
				limit = buildingLimit,
				ground = 1,
				loose = true,
				footprint = { def.size[1] * TILE / 2, def.size[2] * TILE / 2 },
			})
		end
	end

	------------------------------------------------------------ plots packed with buildings, side by side at every rotation
	local function pack(slot, rng, order)
		local plot = Territories.plotCFrame(slot)
		local folder = g.Instance.new("Folder")
		local land = {}
		for x = 0, 7 do
			for z = 0, 7 do
				land[`{x},{z}`] = (x + z * 8 + slot) % 11 ~= 0 or nil -- a few chunks unowned, for kerbs inside the plot
			end
		end
		local view = Land.new(plot, folder)
		view.update(land, COLONY)
		view.grid(true)
		bed(folder, plot)
		local placed = {}
		for i, want in order do
			local def, rot = want.def, want.rot
			local w, d = Grid.footprint(def, rot)
			local done = false
			for z = 0, Game.PLOT_TILES - d do
				for x = 0, Game.PLOT_TILES - w do
					if not Grid.blocked(Config.byId, land, placed, def, x, z, rot) then
						placed[tostring(i)] = { id = def.id, x = x, z = z, rot = rot }
						local model = Buildings.build(def.id, COLONY)
						model:PivotTo(plot * Grid.localCFrame(def, x, z, rot))
						model.Parent = folder
						done, want.done = true, true
						break
					end
				end
				if done then
					break
				end
			end
		end
		return folder
	end
	local order = {}
	for _, def in Config.list do
		for rot = 0, 3 do
			table.insert(order, { def = def, rot = rot })
		end
	end
	local rng = g.Random.new(7)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local PACKS = 6
	for n = 1, PACKS do
		scene("neighbours/" .. n, {
			build = function()
				local mine = {}
				for i = n, #order, PACKS do
					table.insert(mine, order[i])
				end
				return { pack(1, rng, mine) }
			end,
			limit = buildingLimit,
			between = true, -- each building alone is covered above
		})
	end

	------------------------------------------------------------ the yard, live: flags, rings, shields, land, termite camp
	scene("yard", {
		build = function()
			local World = shared("Models/World")
			local View = client("World/TerritoryView")
			local root = g.Instance.new("Folder")
			World.build(root)
			local plots, landed = {}, {}
			for i = 1, 6 do
				local land = {}
				for _, key in Game.START_CHUNKS do
					land[key] = true
				end
				if i % 2 == 0 then
					for x = 0, 7 do
						for z = 0, 7 do
							land[`{x},{z}`] = true
						end
					end
				end
				plots[tostring(i)] = {
					owner = tostring(i),
					ownerName = "P" .. i,
					color = i,
					emblem = Palette.emblems[i],
					land = land,
					buildings = {},
				}
				local folder = g.Instance.new("Folder")
				folder.Name = "Land"
				folder.Parent = root
				Land.new(Territories.plotCFrame(i), folder).update(land, Palette.colony[i])
				table.insert(landed, folder)
			end
			for i, def in Territories.list do
				local view = View.new(def, root, function() end)
				view.update({
					owner = tostring(i % 6 + 1),
					capturer = tostring((i + 1) % 6 + 1),
					progress = 0.6,
					contested = false,
					defenders = 0,
					protectedUntil = if i % 3 == 0 then 1e12 else nil,
				}, plots, 0)
			end
			local camp = shared("Models/World/Outpost")(26)
			camp:PivotTo(C(World.Layout.polar(75, 345)))
			camp.Parent = root
			return { root }
		end,
		limit = function()
			return FAR
		end,
		ground = function(s)
			return s.part.Parent.Name == "Lawn" or s.part.Name == "Cloud"
		end,
		loose = true,
		buried = true,
		area = 0.04,
	})

	------------------------------------------------------------ everything the interface lays over a plot
	for _, id in { "crumb_pile", "scent_marker_work", "honeypot_vault" } do
		scene("placing/" .. id, {
			build = function()
				local def = Config.get(id)
				local plot = Territories.plotCFrame(1)
				local folder = g.Instance.new("Folder")
				shared("Models/World/Ground").plot(folder, 1, g.Random.new(3))
				local land, start = {}, 0
				for _, key in Game.START_CHUNKS do
					land[key] = true
				end
				local view = Land.new(plot, folder)
				view.update(land, COLONY)
				view.grid(true)
				client("World/LandPlates")(plot, folder).refresh(land, 100, start)
				local Ghost = client("World/Ghost")
				bed(folder, plot)
				local ghost = Ghost.new(def, COLONY, plot, folder)
				ghost.place(28, 12, 0, function(x)
					return x % 2 == 0
				end, true)
				ghost.step(1)
				local other = Buildings.build("daisy", COLONY)
				other:PivotTo(plot * Grid.localCFrame(Config.get("daisy"), 26, 12, 0))
				other.Parent = folder
				local beacon = client("World/Beacon")(folder)
				local at = plot * Grid.localCFrame(def, 28, 12, 0)
				beacon.aim({ at = at.Position, height = 10, radius = 8 })
				beacon.step(0)
				return { folder }
			end,
			limit = function(s)
				return if s.size < 1.6 then OWN else 420
			end,
			area = 0.02,
		})
	end

	------------------------------------------------------------ creatures
	local Ants = shared("Models/Ants")
	local POSES = {
		{ name = "rest" },
		{ name = "walk1", moving = 1, gait = 0.15 },
		{ name = "walk2", moving = 1, gait = 0.6 },
		{ name = "strike", attack = Ants.STRIKE_AT },
		{ name = "fly", fly = true, moving = 1, gait = 0.3 },
	}
	for _, key in Ants.keys do
		for lod = 1, 3 do
			for _, pose in POSES do
				scene(`creature/{key}/{lod}/{pose.name}`, {
					build = function()
						local rig = Ants.build(key, COLONY, 1, lod)
						local frames = {}
						if pose.name ~= "rest" then
							Ants.pose(rig, g.CFrame.identity, 1.3, {
								moving = pose.moving or 0,
								gait = pose.gait or 0,
								attack = pose.attack or 0,
								fly = pose.fly or false,
							}, frames)
						end
						for i, part in rig.parts do
							part.CFrame = frames[i] or rig.rest[i]
						end
						return { rig.model }
					end,
					limit = function()
						return if lod == 1 then 60 elseif lod == 3 then 160 else 420
					end,
					loose = pose.name == "rest" and lod == 1,
					buried = pose.name == "rest",
				})
			end
		end
	end

	------------------------------------------------------------ the mound of a wild colony at each level
	for level = 2, 5 do
		scene("wild_mound/" .. level, {
			build = function()
				local mound = Kit.model("Mound")
				Kit.block(mound, C(0, -5, 0), V(110, 10, 110), MOSS) -- hides its underside, as in the yard
				shared("Models/World/Ground").mound(mound, mound, C(), g.Random.new(level))
				return { mound, shared("Models/WildMound").build(level) }
			end,
			limit = function()
				return FAR
			end,
		})
	end

	------------------------------------------------------------ the mound of a player at each stage
	for stage = 1, shared("Models/ColonyMound").STAGES do
		scene("colony_mound/" .. stage, {
			build = function()
				local mound = Kit.model("Mound")
				Kit.block(mound, C(0, -5, 0), V(110, 10, 110), MOSS)
				shared("Models/World/Ground").mound(mound, mound, C(), g.Random.new(stage))
				local all = { mound }
				for i = 1, stage do
					table.insert(all, shared("Models/ColonyMound").build(i, COLONY))
				end
				return all
			end,
			limit = function()
				return FAR
			end,
		})
	end

	------------------------------------------------------------ Last Ant Standing: the arena, its fighters, its host
	local Trial = shared("Models/Trial")
	scene("trial/arena", {
		build = function()
			return { Trial.arena() }
		end,
		limit = function()
			return 150 -- the camera hangs over the sand
		end,
	})
	for _, kind in { "queen", "nipper", "spitter", "brute", "burster", "matriarch", "host" } do
		for _, state in { "idle", "walk", "windup", "special" } do
			if not (kind == "burster" and state == "special") then -- it is in pieces
				scene(`trial/{kind}/{state}`, {
					build = function()
						local rig = if kind == "queen"
							then Trial.queen("ember", COLONY)
							else Trial.rig(kind, COLONY)
						Trial.pose(rig, state, 0.12, if state == "walk" then 12 else 0)
						return { rig.model }
					end,
					limit = function()
						return if kind == "host" then 60 else 110
					end,
				})
			end
		end
	end

	------------------------------------------------------------ the group's gift beside the gate, in all its moods
	local Gift = shared("Models/GroupGift")
	local GiftRig, GiftPoses = client("World/Keepers/Rig"), client("World/GiftPoses")
	for name, moods in
		{
			rest = {},
			polish = { near = 1, ready = 0 },
			ready = { near = 1, ready = 1 },
			party = { near = 1, ready = 0, party = 0.4 },
		}
	do
		scene(`gift/{name}`, {
			build = function()
				local model = Gift.build()
				if moods.near then
					moods.yaw = 0
					for _, piece in { "Present", "Ant" } do
						local rig = GiftRig.new(model[piece])
						GiftRig.place(rig, GiftPoses[piece:lower()](rig, 1.3, moods))
					end
				end
				return { model }
			end,
			limit = function()
				return 60
			end,
		})
	end

	------------------------------------------------------------ flags and the interface's own models
	local Flag = shared("Models/Flag")
	for _, emblem in Palette.emblems do
		for _, height in { 28, 46 } do
			scene(`flag/{emblem}/{height}`, {
				build = function()
					return { Flag.build(COLONY, emblem, height).model }
				end,
			})
		end
	end
	local Model3D = client("UI/Model3D")
	local Icons = client("UI/Icons")
	local Scenery = client("UI/Scenery")
	local function picture(name, show)
		scene(name, {
			build = function()
				local lazy, model = Model3D.lazy, nil
				Model3D.lazy = function(_, build)
					model = build()
					return g.Instance.new("Frame")
				end
				show()
				Model3D.lazy = lazy
				return { model }
			end,
			limit = function()
				return 60
			end,
		})
	end
	for name in fs.readFile("src/client/UI/Icons.luau"):gmatch('icon%(%s*"([%w_]+)"') do
		picture("icon/" .. name, function()
			Icons.view(name, nil, nil, COLONY)
		end)
	end
	for _, def in shared("Config/Materials").list do
		if Icons.has(def.id) then
			picture("icon/" .. def.id, function()
				Icons.view(def.id)
			end)
		end
	end
	for _, emblem in Palette.emblems do
		picture("icon/emblem_" .. emblem, function()
			Icons.emblem(emblem, COLONY, {})
		end)
	end
	local Queens = shared("Models/Queens")
	for _, def in shared("Config/Queens").list do
		for _, plain in { false, true } do
			for _, act in { "rest", "own", "crowned", "enter" } do
				scene(`queen/{def.id}/{if plain then "plain" else "full"}/{act}`, {
					build = function()
						local rig, frames = Queens.build(def.id, 1, plain), {}
						if act ~= "rest" then
							Queens.pose(rig, g.CFrame.identity, 1.3, frames, rig[act], 0.5)
						end
						for i, part in rig.parts do
							part.CFrame = frames[i] or rig.rest[i]
						end
						return { rig.model }
					end,
					limit = function()
						return 60
					end,
					loose = act == "rest",
					buried = act == "rest" and not plain,
				})
			end
		end
	end
	picture("scenery/rays", function()
		Scenery.rays(COLONY, 2, g.Vector2.new(0.5, 0.4))
	end)
	return list, made, { h = h, env = env, shared = shared, client = client, pack = pack, A = A }
end

return Scenes
