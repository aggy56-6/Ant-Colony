-- A full yard on the real server: six grown colonies at war over the Picnic, for performance measurements and budgets.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local HOUSES = { -- what a colony after some days is made of; walks round and round until the plot is full
	"crumb_pile",
	"soldier_den",
	"egg_chamber",
	"berry_patch",
	"aphid_ranch",
	"beetle_stable",
	"granary",
	"pupa_hall",
	"wasp_nest",
	"clover",
	"honeypot_vault",
	"bullet_den",
	"toadstool",
	"mantis_shrine",
	"digger_den",
	"root_tower",
}
local SPREAD = 60 -- buildings per colony

local Yard = {}

local function grow(h, player, slotColor)
	local colony = h:serverModule("Services/ColonyService").get(player)
	local World = h:serverModule("World")
	local Grid, Buildings = h:shared("Logic/Grid"), h:shared("Config/Buildings")
	local data = colony.data
	h:settle(player)
	data.protectedUntil = 0
	local land = {}
	for x = 0, Grid.CHUNKS - 1 do
		for z = 0, Grid.CHUNKS - 1 do
			land[`{x},{z}`] = true
		end
	end
	colony:set({ "land" }, land)
	World.set({ "plots", colony.slot, "land" }, land)
	World.set({ "territories", "twig_" .. colony.slot, "protectedUntil" }, h.epoch + h.time)
	local buildings, count, turn = {}, 0, slotColor
	local now = h.epoch + h.time
	for z = 0, 88, 8 do
		for x = 0, 88, 8 do
			if count < SPREAD then
				count += 1
				turn += 1
				local id = HOUSES[turn % #HOUSES + 1]
				local def = Buildings.get(id)
				if def.size[1] > 8 or def.size[2] > 8 then
					def = Buildings.get("crumb_pile")
				end
				buildings[tostring(count + 100)] = {
					id = def.id,
					x = x,
					z = z,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = now,
					worker = false,
				}
			end
		end
	end
	data.nextUid = 500
	data.digQueue = {}
	colony:set({ "buildings" }, buildings)
	local public = {}
	for uid, b in buildings do
		public[uid] = {
			id = b.id,
			x = b.x,
			z = b.z,
			rot = b.rot,
			built = true,
			crew = Buildings.get(b.id).jobs, -- everybody at work, the most there is to draw
		}
	end
	World.set({ "plots", colony.slot, "buildings" }, public)
	colony:set({ "sugar" }, 5e7)
	colony:set({ "amber" }, 5000)
	for _, id in { "wasp_nest", "clover", "crumb_pile", "granary", "toadstool", "soldier_den" } do
		colony:set({ "inventory", id }, 3)
	end
	colony:setSource("grown", {
		{ stat = "soldiers.cap", op = "add", value = 60 },
		{ stat = "workers.cap", op = "add", value = 100 },
	})
	data.armies["1"].target = "picnic"
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	h:serverModule("Services/UnitService").applyOrders(colony)
	return colony
end

-- options: world (scenery too), viewport, players (6), warm (seconds of war before the client joins)
function Yard.new(options)
	local o = options or {}
	local h = Harness.new({
		motion = o.motion ~= false,
		world = o.world,
		viewport = o.viewport,
		bots = false,
		seed = 11,
	})
	math.randomseed(11)
	h:runScripts("server")
	h:advance(0.1)
	h:serverModule("Services/TrialService").set(false) -- it goes by the clock on the wall
	local players = {}
	for i = 1, o.players or 6 do
		players[i] = h:join("P" .. i, 100 + i)
		h:advance(0.3)
	end
	local y = { h = h, players = players, player = players[1], colonies = {} }
	for i, p in players do
		y.colonies[i] = grow(h, p, i * 3)
	end
	h:advance(o.warm or 90, 0.1)
	y.sim = h:serverModule("Services/UnitService").sim
	return y
end

-- Boots the game on player 1's machine.
function Yard.client(y)
	local h = y.h
	h:runScripts("client", y.player)
	h:advance(2)
	y.env = h:env("client", y.player)
	function y.client(path)
		return h:find(CLIENT .. path, y.env)
	end
	y.camera = h:service("Workspace").CurrentCamera
	y.camera.FieldOfView = 70
	return y
end

-- Event creatures too tough to die crowd the Picnic, so there is a battle for as long as anybody measures.
function Yard.brawl(y, count)
	local Units = y.h:serverModule("Services/UnitService")
	local list = y.h:shared("Config/Units").list
	y.brawlers = y.brawlers or {}
	for _, u in y.brawlers do
		y.sim:remove(u)
	end
	table.clear(y.brawlers)
	for i = 1, count do
		local def = list[i % 16 + 1]
		y.brawlers[i] = Units.spawnNpc({
			owner = "event",
			unit = def.id,
			zone = y.sim.zones.picnic,
			seat = i,
			hpScale = 1e6,
		})
	end
end

-- Where players look from.
function Yard.look(y, where)
	local T = y.h:shared("Config/Territories")
	local C, V = roblox.CFrame, roblox.Vector3
	if where == "home" then
		local plot = T.plotCFrame(tonumber(y.colonies[1].slot))
		y.camera.CFrame = C.lookAt((plot * C.new(0, 30, 70)).Position, (plot * C.new(0, 4, 0)).Position)
	elseif where == "away" then -- at home with the back to it
		local plot = T.plotCFrame(tonumber(y.colonies[1].slot))
		y.camera.CFrame = C.lookAt((plot * C.new(0, 30, 70)).Position, (plot * C.new(0, 30, 200)).Position)
	elseif where == "battle" then
		y.camera.CFrame = C.lookAt(V.new(0, 45, 95), V.new(0, 0, 0))
	elseif where == "overhead" then
		y.camera.CFrame = C.lookAt(V.new(0, 370, 200), V.new(0, 0, 0))
	end
end
return Yard
