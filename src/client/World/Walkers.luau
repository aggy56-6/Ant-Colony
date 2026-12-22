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
local State = require(Client.State)

export type Stop = { x: number, z: number } -- plot space, studs
export type Box = { x0: number, z0: number, x1: number, z1: number }
type Walker = {
	rig: Ants.Rig,
	x: number,
	z: number,
	to: Stop,
	yaw: number,
	wait: number,
	gait: number,
	speed: number,
}
type Troop = { frame: CFrame, walkers: { Walker }, stops: { Stop }, boxes: { Box }, color: Color3 }

local MAX, HOUSED_PER_WALKER = 14, 10
local REACH, STICK = 260, 40 -- studs from the camera to the plot centre
local SCALE = 0.62
local LOOKS = { "worker", "worker_crumb", "worker", "worker_leaf", "worker", "digger" }
local CLEARANCE = 0.8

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
			table.insert(stops, { x = step.X, z = step.Z })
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
	for _ = 1, 6 do
		local stop = troop.stops[rng:NextInteger(1, #troop.stops)]
		local x, z = stop.x + rng:NextNumber(-1, 1), stop.z + rng:NextNumber(-1, 1)
		if math.abs(x - w.x) + math.abs(z - w.z) > 4 and Walkers.open(w.x, w.z, x, z, troop.boxes) then
			w.to = { x = x, z = z }
			return
		end
	end
	w.wait = rng:NextNumber(1, 3) -- boxed in; look around and try again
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
		local rig =
			Ants.build(LOOKS[i % #LOOKS + 1], color, SCALE, if lowDetail then 2 elseif mine then 1 else 3)
		rig.model.Parent = folder
		local at = stops[rng:NextInteger(1, #stops)]
		table.insert(troop.walkers, {
			rig = rig,
			x = at.x,
			z = at.z,
			to = at,
			yaw = rng:NextNumber(0, 6),
			wait = rng:NextNumber(0, 3),
			gait = 0,
			speed = rng:NextNumber(5, 8),
		})
	end
end

local parts: { BasePart }, cframes: { CFrame } = {}, {}
local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }
local function step(dt: number)
	local t = os.clock()
	local used = 0
	table.clear(parts)
	table.clear(cframes)
	for _, troop in troops do
		for i, w in troop.walkers do
			local moving = 0
			if w.wait > 0 then
				w.wait -= dt
				if w.wait <= 0 then
					chooseNext(troop, w)
				end
			else
				local dx, dz = w.to.x - w.x, w.to.z - w.z
				local left = math.sqrt(dx * dx + dz * dz)
				local go = w.speed * dt
				if left <= go + 0.05 then
					w.x, w.z = w.to.x, w.to.z
					w.wait = rng:NextNumber(0.6, 4)
				else
					w.x += dx / left * go
					w.z += dz / left * go
					moving = 1
					w.gait += go / w.rig.stride
					local turn = (math.atan2(-dx, -dz) - w.yaw + math.pi) % (2 * math.pi) - math.pi
					w.yaw += turn * math.min(1, dt * 9)
				end
			end
			local rig = w.rig
			pose.moving, pose.gait = moving, w.gait
			Ants.pose(
				rig,
				troop.frame * CFrame.new(w.x, 0.24, w.z) * CFrame.Angles(0, w.yaw, 0),
				t + i,
				pose,
				cframes,
				used
			)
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
