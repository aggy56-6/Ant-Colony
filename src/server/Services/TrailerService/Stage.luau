--!strict
-- Sets the yard up for filming the trailer (client half: World/Trailer). Loaded only where filming is switched on.
-- To film a scene, set the attribute TrailerStage on Workspace (server side) to its name: the yard is brought into a known
-- state, the clock slows to TrailerRate, the client films, and what has to happen during the take happens on cue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Services = script.Parent.Parent
local Server = Services.Parent
local Bots = require(Shared.Config.Bots)
local Buildings = require(Shared.Config.Buildings)
local Research = require(Shared.Config.Research)
local Shop = require(Shared.Config.Shop)
local Territories = require(Shared.Config.Territories)
local Types = require(Shared.Types)
local Grid = require(Shared.Logic.Grid)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local Base = require(script.Parent.Base)
local ArmyService = require(Services.ArmyService)
local BotService = require(Services.BotService)
local BuildingService = require(Services.BuildingService)
local ColonyService = require(Services.ColonyService)
local EventService = require(Services.EventService)
local TerritoryService = require(Services.TerritoryService)
local ProtectionService = require(Services.ProtectionService)
local SpellService = require(Services.SpellService)
local UnitService = require(Services.UnitService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit
type Cue = { at: number, run: (Colony) -> () } -- seconds into the take
type Scene = {
	length: number,
	setup: ((Colony) -> ())?, -- may take its time
	before: ((Colony) -> ())?, -- `lead` seconds ahead of the take
	lead: number?,
	rush: boolean?, -- the client gets ready at full speed and says when the take begins
	cues: { Cue }?,
}

local PAST_TUTORIAL = 100 -- value of the "tutorial" setting once it is over
local SLATE = 0.5 -- the client's plain frame before a take
local RUSH = 30 -- seconds a scene may take to get ready
local FAST = 4 -- how fast the game runs while an army hatches
local RIVALS = {
	{ slot = 2, name = "Rustleg", color = 6 },
	{ slot = 3, name = "Mosscap", color = 3 },
	{ slot = 4, name = "Amberjaw", color = 5 },
	{ slot = 5, name = "Duskmarch", color = 4 },
	{ slot = 6, name = "Briar", color = 2 },
}
local EMBLEMS = { "leaf", "star", "crown", "sun", "moon" }

local Stage = {}
local roll = Instance.new("RemoteEvent") -- only in the film copy, so it is not among the game's Remotes
roll.Name = "TrailerRoll"
local sim = UnitService.sim
local rng = Random.new(7) -- the same every time, so takes can be repeated

---------------------------------------------------------------- the base

local function openAll(colony: Colony)
	for cx = 0, Grid.CHUNKS - 1 do
		for cz = 0, Grid.CHUNKS - 1 do
			if not colony.data.land[`{cx},{cz}`] then
				BuildingService.openLand(colony, cx, cz)
			end
		end
	end
end

-- Digs what is missing of the base, the last building in about `seconds`; 0 = there at once.
local function build(colony: Colony, seconds: number)
	for i, spot in Base.list do
		local def = Buildings.get(spot.id)
		local x, z = Grid.tileAt(def, spot.rot, Vector3.new(spot.x, 0, spot.z))
		local work = seconds * (0.35 + 0.65 * i / #Base.list) -- one after the other
		BuildingService.digWild(colony, spot.id, x, z, spot.rot, work)
	end
end

local function clearBase(colony: Colony)
	for uid, b in table.clone(colony.data.buildings) do
		if b.id ~= "egg_chamber" then
			BuildingService.remove(colony, uid)
		end
	end
end

local function hasBase(colony: Colony): boolean
	return BuildingService.hasBuilt(colony, Base.list[1].id)
end

---------------------------------------------------------------- armies

local function armyOf(colony: Colony): { Unit }
	local list = {}
	for _, u in sim.units do
		if u.alive and u.owner == colony.id then
			table.insert(list, u)
		end
	end
	table.sort(list, function(a, b)
		return a.nid < b.nid
	end)
	return list
end

-- Puts a colony's soldiers in rows around `at` (world space, facing -Z of it) and sends them to `target`.
local function line(colony: Colony, at: CFrame, abreast: number, gap: number, target: string?)
	for i, u in armyOf(colony) do
		local column, row = (i - 1) % abreast, (i - 1) // abreast
		local p = at
			* Vector3.new(
				(column - (abreast - 1) / 2) * gap + rng:NextNumber(-1, 1),
				0,
				row * gap + rng:NextNumber(-1, 1)
			)
		u.x, u.z, u.hp = p.X, p.Z, u.maxHp
		u.yaw = math.atan2(-at.LookVector.X, -at.LookVector.Z)
	end
	ArmyService.send(colony, "1", target)
end

local function plot(colony: Colony): CFrame
	return Territories.plotCFrame(tonumber(colony.slot) :: number)
end

-- Yields until everybody's barracks are full, with the clock sped up.
local function muster(list: { Colony })
	Workspace:SetAttribute("FilmRate", FAST)
	for _ = 1, 160 do
		local missing = false
		for _, colony in list do
			local want = 0
			for _, b in colony.data.buildings do
				local def = Buildings.byId[b.id]
				if b.built and def and def.unit then
					want += def.squad or 1
				end
			end
			missing = missing or #armyOf(colony) < math.min(want, colony.data.derived.soldierCap)
		end
		if not missing then
			break
		end
		task.wait(0.5)
	end
	Workspace:SetAttribute("FilmRate", 1)
end

local function rival(slot: number): Colony
	return ColonyService.bySlot(tostring(slot)) :: Colony
end

-- The colony whose plot is next door, and the fort both want.
local function enemy(colony: Colony): Colony
	return rival((tonumber(colony.slot) :: number) % 6 + 1)
end

local function night(open: boolean)
	local items = {}
	if open then
		for _, shelf in Shop.nightMarket.shelves do
			for i = 1, shelf.slots do
				local def = Buildings.get(shelf.rows[i][1])
				table.insert(items, { id = def.id, amber = def.amber :: number, stock = 1 })
			end
		end
	end
	World.set({ "nightMarket" }, { open = open, changesAt = Clock.now() + 900, items = items })
end

local function capturing(colony: Colony, speed: number)
	colony:setSource(
		"trailerFlag",
		if speed > 1 then { { stat = "conquer.speed", op = "mult", value = speed } } else {}
	)
end

---------------------------------------------------------------- scenes

local function harvest(at: number, x: number, z: number): Cue
	return {
		at = at,
		run = function(colony)
			local best, gap = nil :: string?, math.huge
			for uid, b in colony.data.buildings do
				local def = Buildings.get(b.id)
				if b.built and def.material then
					local p = Grid.localCFrame(def, b.x, b.z, b.rot).Position
					local far = (p - Vector3.new(x, 0, z)).Magnitude
					if far < gap then
						best, gap = uid, far
					end
				end
			end
			if best then
				BuildingService.harvest(colony, best)
			end
		end,
	}
end

local function fill(colony: Colony)
	for uid, b in colony.data.buildings do
		if b.built and Buildings.get(b.id).material then
			b.stored = 400
			colony:touch({ "buildings", uid })
		end
	end
end

-- Daylight, whatever was filmed before.
local function day()
	EventService.finish()
	if World.root.nightMarket.open then
		night(false)
		Workspace:SetAttribute("FilmRate", FAST)
		task.wait(10)
		Workspace:SetAttribute("FilmRate", 1)
	end
end

-- Puts the avatar on its mark, in the plot's own frame.
local function stand(colony: Colony, at: CFrame)
	local character = colony.player and colony.player.Character
	if character then
		character:PivotTo(plot(colony) * at)
	end
end

local scenes: { [string]: Scene } = {
	crumb = { length = 2.5 },
	crumb_reveal = { length = 2.5 },
	crumb_giant = { length = 2.5 },
	build = {
		length = 3.5,
		before = function(colony)
			clearBase(colony)
			for id in colony.data.inventory do
				colony:set({ "inventory", id }, nil)
			end
			for _, id in Base.byHand do
				BuildingService.addItem(colony, id, 1)
			end
		end,
		cues = {
			{
				at = 1.9,
				run = function(colony)
					BuildingService.finishDigging(colony)
					build(colony, 1.3)
				end,
			},
		},
	},
	grow = {
		length = 4,
		before = fill,
		cues = { harvest(0.5, -56, -48), harvest(1.1, -56, -26), harvest(1.7, -56, -4), harvest(2.4, 8, 12) },
	},
	tree_colony = { length = 5.5 }, -- the nest grows for 1.2 s first
	tree_swarm = { length = 5.5 },
	storm = { length = 3.4, setup = day, rush = true },
	-- the games run behind the plain frame until their best moment comes
	race = { length = 1.6, setup = day, rush = true },
	catch = { length = 1.6, setup = day, rush = true },
	dash = { length = 1.6, setup = day, rush = true },
	arena = { length = 3.4, setup = day },
	collect = {
		length = 2.6,
		setup = function(colony)
			day()
			muster({ colony }) -- or the Attack button is still grey
		end,
		before = function(colony)
			fill(colony)
			stand(colony, CFrame.new(-38, 4, -84) * CFrame.Angles(0, math.pi, 0))
		end,
		lead = 1.5, -- the labels come a moment later
	},
	send = {
		length = 2,
		setup = function(colony)
			day()
			muster({ colony })
		end,
		before = function(colony)
			stand(colony, CFrame.new(0, 4, -96))
			line(colony, plot(colony) * CFrame.new(0, 0, -112), 6, 5, "stump_" .. colony.slot)
		end,
		lead = 1,
	},
	attack = {
		length = 2.2,
		setup = function(colony)
			day()
			TerritoryService.release("stump_" .. colony.slot)
			muster({ colony })
		end,
		before = function(colony)
			stand(colony, CFrame.new(0, 4, -118))
			line(colony, plot(colony) * CFrame.new(0, 0, -172), 9, 5, nil)
		end,
		lead = 1.5, -- the button hears that the army is at home
	},
	watch = {
		length = 2.8,
		setup = function(colony)
			day()
			muster({ colony, enemy(colony) })
			colony:set({ "queens", "owned", "tempest" }, 1)
			colony:set({ "queens", "equipped" }, { "tempest" })
			colony:set({ "spells" }, { readyAt = 0, cast = 0 })
		end,
		before = function(colony)
			local foe = enemy(colony)
			local fort = "stump_" .. colony.slot
			TerritoryService.suspend(fort, true)
			local middle = plot(colony) * CFrame.new(0, 0, -467)
			line(colony, middle * CFrame.new(-4, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), 8, 4.6, fort)
			line(foe, middle * CFrame.new(10, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 8, 4.6, fort)
			local at = (middle * CFrame.new(20, 0, 0)).Position
			local ok, why = SpellService.cast(colony, "tempest", at.X, at.Z, true)
			if not ok then
				warn("Trailer: no spell: " .. tostring(why))
			end
		end,
		lead = 1.3, -- it lands 1.5 seconds after it is cast
	},
	prestige = { length = 4.2, setup = day, before = fill },
	march = { length = 1.3 },
	clash = {
		length = 2.7,
		setup = function(colony)
			muster({ colony, enemy(colony) })
		end,
		before = function(colony)
			local foe = enemy(colony)
			local fort = "stump_" .. colony.slot
			TerritoryService.suspend(fort, true) -- its garrison goes
			local middle = plot(colony) * CFrame.new(0, 0, -467)
			line(colony, middle * CFrame.new(-9, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), 7, 4.6, fort)
			line(foe, middle * CFrame.new(9, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 7, 4.6, fort)
			for _, side in { colony, foe } do
				for _, u in armyOf(side) do
					u.hp = u.maxHp * rng:NextNumber(0.12, 0.6) -- it has been going on for a while
				end
			end
		end,
	},
	flag = {
		length = 1.5,
		setup = function(colony)
			muster({ colony })
		end,
		before = function(colony)
			local fort = "stump_" .. colony.slot
			ArmyService.send(enemy(colony), "1", nil)
			for _, u in armyOf(enemy(colony)) do
				sim:remove(u)
			end
			TerritoryService.release(fort)
			TerritoryService.suspend(fort, true)
			line(colony, plot(colony) * CFrame.new(-4, 0, -470) * CFrame.Angles(0, math.pi, 0), 7, 4.4, fort)
		end,
		cues = {
			{
				at = 0,
				run = function(colony)
					capturing(colony, 90)
					TerritoryService.suspend("stump_" .. colony.slot, false)
				end,
			},
		},
	},
	market = {
		length = 4.2,
		lead = 2.4, -- the moth lands 4.6 seconds after the market opens
		before = function()
			night(true)
		end,
	},
	trial = {
		length = 3.4, -- the take, and a moment to build the arena; the fight itself is on the client
		setup = function()
			night(false)
		end,
	},
	boss = {
		length = 5,
		setup = function(colony)
			night(false)
			muster({ colony })
			EventService.finish()
			EventService.begin("mantis")
			Workspace:SetAttribute("FilmRate", FAST)
			task.wait(12) -- for the night to leave and the storm to gather
			Workspace:SetAttribute("FilmRate", 1)
		end,
		cues = {
			{
				at = -0.4,
				run = function(colony)
					-- on the camera's side: the Mantis turns to whoever it fights
					line(colony, CFrame.lookAt(Vector3.new(10, 0, 8.4), Vector3.zero), 6, 4.2, "picnic")
				end,
			},
			{
				at = 3.3, -- the last blow
				run = function()
					for _, u in sim.units do
						if u.owner == "event" and u.def.tier >= 12 then
							u.hp = 1
						end
					end
				end,
			},
		},
	},
	empire = {
		length = 3,
		lead = 3, -- the night takes 9 seconds to leave, so the sun comes up during the take
		setup = function()
			EventService.finish()
			night(true)
			Workspace:SetAttribute("FilmRate", FAST)
			task.wait(10)
			Workspace:SetAttribute("FilmRate", 1)
		end,
		before = function()
			night(false)
		end,
	},
}
Stage.scenes = scenes

---------------------------------------------------------------- filming

local ready: { [Colony]: boolean } = {}
-- Everything that stays the same for the whole film.
local function prepare(colony: Colony)
	if ready[colony] then
		return
	end
	ready[colony] = true
	BotService.set(0); -- wild colonies think for themselves; the rivals here only do as they are told
	(Bots :: any).PEACE_AFTER_JOINING = math.huge -- nobody is raided in the middle of a take
	ProtectionService.set(colony, 0) -- the rivals must be able to fight
	for _, def in Research.list do -- some of the skills are learned, the rest is still to come
		if def.cost <= 3e5 then
			colony:set({ "research", "done", def.id }, true)
		end
	end
	colony.displayName = "Sunny Mound" -- nobody's name is in the film
	colony:set({ "identity", "name" }, "Sunny Mound")
	ColonyService.publishIdentity(colony)
	colony:set({ "settings", "showHealth" }, false)
	sim.calm[colony.id] = nil :: any
	local list = { colony }
	for i, r in RIVALS do
		if not ColonyService.bySlot(tostring(r.slot)) then
			table.insert(
				list,
				ColonyService.addWild(
					"film_" .. r.slot,
					tostring(r.slot),
					{ name = r.name, color = r.color, emblem = EMBLEMS[i] }
				)
			)
		end
	end
	task.wait(0.5) -- their diggers arrive a moment later
	for _, c in list do
		c:setSource(
			"trailer",
			{
				{ stat = "soldiers.cap", op = "add", value = 60 },
				{ stat = "diggers", op = "add", value = 90 },
				{ stat = "workers.cap", op = "add", value = 40000 },
				{ stat = "conquer.cap", op = "add", value = 10 },
			} :: { Types.Modifier }
		)
		openAll(c)
		if c ~= colony then
			build(c, 0)
			task.wait(0.1)
		end
	end
	colony:give("sugar", 48_250_000)
	colony:give("amber", 2_400)
end

local busy = false
-- Yields until the take is over.
function Stage.film(name: string)
	local scene = scenes[name]
	local _, colony = next(ColonyService.all())
	if busy or not scene or not colony then
		return
	end
	busy = true
	local mine = colony :: Colony
	prepare(mine)
	if name ~= "build" and not hasBase(mine) then
		build(mine, 0)
		task.wait(1)
	end
	local rate = math.clamp(tonumber(Workspace:GetAttribute("TrailerRate")) or 1, 0.05, 1)
	Workspace:SetAttribute("TrailerScene", nil)
	World.set({ "event", "nextAt" }, Clock.now() + 3600) -- only the events a scene asks for
	if scene.setup then
		scene.setup(mine)
	end
	-- whoever records sets TrailerHold, starts the recording at TrailerReady and then lets go
	Workspace:SetAttribute("TrailerReady", true)
	while Workspace:GetAttribute("TrailerHold") do
		task.wait()
	end
	Workspace:SetAttribute("TrailerReady", nil)
	if scene.before then
		scene.before(mine)
	end
	task.wait(math.max(0.3, (scene.lead or 0) - SLATE))
	if scene.rush then
		local rolling, waited = false, 0
		local heard = roll.OnServerEvent:Connect(function()
			rolling = true
		end)
		Workspace:SetAttribute("TrailerScene", name)
		while not rolling and waited < RUSH do
			waited += task.wait()
		end
		heard:Disconnect()
		Workspace:SetAttribute("FilmRate", rate)
		Workspace:SetAttribute("TrailerRolling", true)
	else
		Workspace:SetAttribute("FilmRate", rate)
		Workspace:SetAttribute("TrailerScene", name)
	end
	for _, cue in (scene.cues or {}) :: { Cue } do
		task.delay(math.max(0, SLATE + cue.at), cue.run, mine)
	end
	task.wait(SLATE * 2 + scene.length + 0.4)
	Workspace:SetAttribute("FilmRate", 1)
	Workspace:SetAttribute("TrailerRolling", nil)
	capturing(mine, 1)
	busy = false
end

function Stage.Start()
	roll.Parent = ReplicatedStorage
	-- the yard around the camera is loaded, not the yard around the avatar
	local focus = Instance.new("Part")
	focus.Name = "TrailerFocus"
	focus.Anchored = true
	focus.CanCollide, focus.CanQuery, focus.CanTouch = false, false, false
	focus.Transparency = 1
	focus.Size = Vector3.one
	focus.Position = Vector3.new(0, 10, 0)
	focus.Parent = Workspace
	local function settle(colony: Colony)
		colony:set({ "settings", "tutorial" }, PAST_TUTORIAL) -- no opening film, no arrows
		if colony.player then
			colony.player.ReplicationFocus = focus
		end
	end
	Bus.joined:Connect(settle)
	for _, colony in ColonyService.all() do
		settle(colony)
	end
	Workspace:GetAttributeChangedSignal("TrailerStage"):Connect(function()
		local name = Workspace:GetAttribute("TrailerStage")
		if type(name) == "string" and not busy then
			Stage.film(name)
			Workspace:SetAttribute("TrailerStage", nil)
		end
	end)
end
return Stage
