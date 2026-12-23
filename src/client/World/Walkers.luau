--!strict
-- Decorative workers strolling between the buildings of nearby plots. Purely visual: the number follows the colony's
-- housing, not its real roster.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Grid = require(Shared.Logic.Grid)
local Ants = require(Shared.Models.Ants)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local State = require(Client.State)
local Pace = require(Client.Pace)
local Sight = require(script.Parent.Sight)

-- Plot space, studs. A doorstep, the middle of its building, and whether that is still being dug.
export type Stop = { x: number, z: number, atX: number, atZ: number, dig: boolean }
export type Box = { x0: number, z0: number, x1: number, z1: number }
type Task = "rest" | "dig" | "drop" | "take"
type Walker = Ants.Gait & {
	rig: Ants.Rig,
	look: string,
	x: number,
	z: number,
	to: Stop,
	yaw: number,
	wait: number,
	here: Stop?, -- the doorstep it stands on
	task: Task,
	since: number, -- when the task began
	loaded: boolean,
	pace: number, -- 0..1 of its speed: eases in and out
	speed: number,
	drawn: boolean, -- in view the last time anybody looked
}
type Troop = { frame: CFrame, walkers: { Walker }, stops: { Stop }, boxes: { Box }, color: Color3 }

local MAX, HOUSED_PER_WALKER = 14, 10
local REACH, STICK = 260, 40 -- studs from the camera to the plot centre
local SCALE = 0.62
local LOOKS = { "worker", "worker_crumb", "worker", "worker_leaf", "worker", "digger" }
local CLEARANCE = 0.8
local PARK = CFrame.new(0, 9000, 0)
local ROOM = 8 -- studs around a walker that its shadow and thrown soil reach
local CARRIES = { worker_crumb = true, worker_leaf = true }
local HANDLING = 1.7 -- seconds to set a load down or pick one up
local SOIL = Color3.fromRGB(150, 116, 82)
local SPRAY = 70 -- studs from the camera within which digging throws crumbs

local Walkers = {}
local rng = Random.new()
local folder: Folder
local troops: { [string]: Troop } = {}
local dirty: { [string]: boolean } = {}
local lowDetail = false

function Walkers.count(buildings: { [string]: Types.PublicBuilding }): number
	local housed = 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.workers then
			housed += def.workers
		end
	end
	return if housed == 0 then 0 else math.clamp(math.ceil(housed / HOUSED_PER_WALKER), 2, MAX)
end

-- Doorsteps to visit and footprints to walk around.
function Walkers.layout(buildings: { [string]: Types.PublicBuilding }): ({ Stop }, { Box })
	local stops: { Stop }, boxes: { Box } = {}, {}
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if def then
			local w, d = Grid.footprint(def, b.rot)
			local x0, z0 = b.x * Game.TILE - Grid.HALF, b.z * Game.TILE - Grid.HALF
			table.insert(boxes, { x0 = x0, z0 = z0, x1 = x0 + w * Game.TILE, z1 = z0 + d * Game.TILE })
			local step = Grid.localCFrame(def, b.x, b.z, b.rot)
				* Vector3.new(0, 0, -def.size[2] * Game.TILE / 2 - 1.8)
			table.insert(stops, {
				x = step.X,
				z = step.Z,
				atX = (x0 * 2 + w * Game.TILE) / 2,
				atZ = (z0 * 2 + d * Game.TILE) / 2,
				dig = not b.built,
			})
		end
	end
	return stops, boxes
end

-- Does the straight walk from a to b stay outside every footprint?
function Walkers.open(ax: number, az: number, bx: number, bz: number, boxes: { Box }): boolean
	local dx, dz = bx - ax, bz - az
	for _, box in boxes do
		local enter, leave = 0, 1
		local x0, x1 = box.x0 - CLEARANCE, box.x1 + CLEARANCE
		local z0, z1 = box.z0 - CLEARANCE, box.z1 + CLEARANCE
		for axis = 1, 2 do
			local from, delta = if axis == 1 then ax else az, if axis == 1 then dx else dz
			local low, high = if axis == 1 then x0 else z0, if axis == 1 then x1 else z1
			if math.abs(delta) < 1e-6 then
				if from <= low or from >= high then
					leave = -1
				end
			else
				local a, b = (low - from) / delta, (high - from) / delta
				enter = math.max(enter, math.min(a, b))
				leave = math.min(leave, math.max(a, b))
			end
		end
		if enter < leave then
			return false
		end
	end
	return true
end

local function chooseNext(troop: Troop, w: Walker)
	w.here = nil
	-- free jaws are drawn to where something is being dug
	local helps = not CARRIES[w.look] and rng:NextNumber() < (if w.look == "digger" then 0.9 else 0.4)
	for try = 1, 8 do
		local stop = troop.stops[rng:NextInteger(1, #troop.stops)]
		if helps and try <= 4 and not stop.dig then
			continue
		end
		local x, z = stop.x + rng:NextNumber(-1, 1), stop.z + rng:NextNumber(-1, 1)
		if math.abs(x - w.x) + math.abs(z - w.z) > 4 and Walkers.open(w.x, w.z, x, z, troop.boxes) then
			w.to = { x = x, z = z, atX = stop.atX, atZ = stop.atZ, dig = stop.dig }
			return
		end
	end
	w.wait = rng:NextNumber(1, 3) -- boxed in; look around and try again
end

local function arrive(w: Walker, t: number)
	w.x, w.z, w.here, w.since = w.to.x, w.to.z, w.to, t
	if CARRIES[w.look] then
		w.task = if w.loaded then "drop" else "take"
		w.wait = HANDLING + rng:NextNumber(0.3, 2)
	elseif w.to.dig then
		w.task = "dig"
		w.wait = Ants.SCOOP * rng:NextInteger(3, 6)
	else
		w.task = "rest"
		w.wait = rng:NextNumber(1, 5)
	end
end

local function disband(slot: string)
	local troop = troops[slot]
	if troop then
		for _, w in troop.walkers do
			w.rig.model:Destroy()
		end
		troops[slot] = nil
	end
end

local function muster(slot: string, plot: Types.PublicPlot)
	local stops, boxes = Walkers.layout(plot.buildings)
	local want = if #stops == 0 then 0 else Walkers.count(plot.buildings)
	if lowDetail then
		want = math.ceil(want / 2)
	end
	local color = Palette.colony[plot.color or 1]
	local troop = troops[slot]
	if troop and troop.color ~= color then
		disband(slot)
		troop = nil :: any
	end
	if not troop then
		troop = {
			frame = Territories.plotCFrame(tonumber(slot) :: number),
			walkers = {},
			stops = stops,
			boxes = boxes,
			color = color,
		}
		troops[slot] = troop
	end
	troop.stops, troop.boxes = stops, boxes
	while #troop.walkers > want do
		(table.remove(troop.walkers) :: Walker).rig.model:Destroy()
	end
	while #troop.walkers < want do
		local i = #troop.walkers + 1
		local mine = plot.owner == tostring((Players.LocalPlayer :: Player).UserId)
		local look = LOOKS[i % #LOOKS + 1]
		local rig = Ants.build(look, color, SCALE, if lowDetail then 2 elseif mine then 1 else 3)
		rig.model.Parent = folder
		local at = stops[rng:NextInteger(1, #stops)]
		table.insert(troop.walkers, {
			rig = rig,
			look = look,
			x = at.x,
			z = at.z,
			to = at,
			yaw = rng:NextNumber(0, 6),
			wait = rng:NextNumber(0, 3),
			task = "rest" :: Task,
			since = 0,
			loaded = true,
			pace = 0,
			gait = 0,
			moving = 0,
			surge = 0,
			turn = 0,
			advance = 1,
			spin = 0,
			speed = rng:NextNumber(5, 8),
			drawn = true, -- so that one mustered out of view is put away too
		})
	end
end

local parts: { BasePart }, cframes: { CFrame } = {}, {}
local frame = 0
local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }

-- One frame on the way or on the doorstep.
local function walk(troop: Troop, w: Walker, t: number, dt: number)
	local x, z, heading = w.x, w.z, w.yaw
	local dx, dz = w.to.x - x, w.to.z - z
	local left = math.sqrt(dx * dx + dz * dz)
	if w.wait > 0 then
		w.wait -= dt
		w.pace = 0
		local here = w.here
		if here then
			heading = math.atan2(x - here.atX, z - here.atZ) -- face the building
		end
		if w.wait <= 0 then
			if w.task == "drop" or w.task == "take" then
				w.loaded = w.task == "take"
			end
			w.task = "rest"
			chooseNext(troop, w)
		end
	elseif left < 0.05 then
		arrive(w, t)
	else
		heading = math.atan2(-dx, -dz)
		-- turn towards it first, set off gently, slow down for the last stud
		local off = math.abs((heading - w.yaw + math.pi) % (2 * math.pi) - math.pi)
		local want = if off > 1 then 0 else math.min(1, left / 1.6 + 0.2)
		w.pace += (want - w.pace) * math.min(1, dt * 6)
		local go = math.min(left, w.speed * w.pace * dt)
		w.x += dx / left * go
		w.z += dz / left * go
	end
	local turned = ((heading - w.yaw + math.pi) % (2 * math.pi) - math.pi) * math.min(1, dt * 6)
	w.yaw += turned
	local gone = math.sqrt((w.x - x) ^ 2 + (w.z - z) ^ 2)
	Ants.follow(w, w.rig.stride, w.pace, gone, turned, dt)
end

-- How far along a load is: 1 on its back, 0 on the ground, -1 in the ground.
local function carried(w: Walker, t: number): number
	local k = (t - w.since) / HANDLING
	if w.task == "drop" then
		return if k < 0.5 then 1 - k * 2 elseif k < 0.62 then 0 else math.max(-1, (0.62 - k) / 0.38)
	elseif w.task == "take" then
		return if k < 0.38 then k / 0.38 - 1 elseif k < 0.5 then 0 else math.min(1, k * 2 - 1)
	end
	return if w.loaded then 1 else -1
end

local function step(dt: number)
	local t = os.clock()
	local used = 0
	table.clear(parts)
	table.clear(cframes)
	local eye = Sight.look()
	frame += 1
	for _, troop in troops do
		for i, w in troop.walkers do
			walk(troop, w, t, dt)
			local rig = w.rig
			local root = troop.frame * CFrame.new(w.x, 0.24, w.z) * CFrame.Angles(0, w.yaw, 0)
			local own = t + i -- its own clock
			local fresh = not w.drawn
			w.drawn = Sight.sees(root.Position, ROOM)
			if not w.drawn then
				if not fresh then -- it walks on unseen; its old picture must not stand where it was
					for k, part in rig.parts do
						parts[used + k], cframes[used + k] = part, PARK
					end
					used += #rig.parts
				end
				continue
			end
			local distance = (root.Position - eye).Magnitude
			pose.moving, pose.gait, pose.seed = w.moving, w.gait, i
			pose.advance, pose.spin, pose.turn, pose.surge = w.advance, w.spin, w.turn, w.surge
			pose.carry = if CARRIES[w.look] then carried(w, t) else nil
			pose.dig = nil
			if w.task == "dig" then
				pose.dig = math.min(1, (t - w.since) * 3, w.wait * 3)
				local tossed = math.floor(own / Ants.SCOOP - Ants.TOSS_AT)
				if
					tossed ~= math.floor((own - dt) / Ants.SCOOP - Ants.TOSS_AT)
					and not lowDetail
					and distance < SPRAY
				then
					local mouth = root * Vector3.new(0, 1, -1.6)
					Particles.burst("dust", mouth, SOIL, 2, 0.8)
					Movers.scatter(
						{ shape = "block", size = Vector3.one * 0.4, color = SOIL },
						mouth,
						root:VectorToWorldSpace(Vector3.new(-3, 11, 5)),
						0.7
					)
				end
			end
			if distance > Pace.smooth and (frame + i) % 2 == 1 and not fresh then
				continue
			end
			Ants.pose(rig, root, own, pose, cframes, used)
			table.move(rig.parts, 1, #rig.parts, used + 1, parts)
			used += #rig.parts
		end
	end
	if used > 0 then
		Workspace:BulkMoveTo(parts :: { any }, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function scan()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	for slot, plot in State.world.plots do
		local distance = (Territories.plotCFrame(tonumber(slot) :: number).Position - eye).Magnitude
		local here = troops[slot] ~= nil
		if plot.owner and distance < REACH + (if here then STICK else 0) then
			if not here or dirty[slot] then
				dirty[slot] = nil
				muster(slot, plot)
			end
		elseif here then
			disband(slot)
		end
	end
end

function Walkers.Start(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Walkers"
	folder.Parent = parent
	for slot in State.world.plots do
		State.observe("world.plots." .. slot, function()
			dirty[slot] = true
		end)
	end
	State.observe("me.settings.lowDetail", function(value)
		if lowDetail ~= (value == true) then
			lowDetail = value == true
			for slot in table.clone(troops) do
				disband(slot)
			end
		end
	end)
	task.spawn(function()
		while true do
			scan()
			task.wait(0.5)
		end
	end)
	RunService.PreRender:Connect(step)
end
return Walkers
