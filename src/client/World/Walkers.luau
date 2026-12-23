--!strict
-- Workers strolling through nearby bases: from forager to chamber to the mound, round the buildings, carrying goods.
-- Purely visual: the number follows the size of the colony, not its real roster. Those employed are drawn by Crews.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Grid = require(Shared.Logic.Grid)
local Ants = require(Shared.Models.Ants)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local State = require(Client.State)
local Pace = require(Client.Pace)
local Pointer = require(script.Parent.Pointer)
local Sight = require(script.Parent.Sight)
local Workers = require(script.Parent.Workers)

-- Plot space, studs. A doorstep, the middle of its building, whether that is still being dug, and the colour of the
-- goods to be had there, if any.
export type Stop = { x: number, z: number, atX: number, atZ: number, dig: boolean, goods: Color3? }
type Point = { x: number, z: number }
export type Box = { x0: number, z0: number, x1: number, z1: number }
type Task = "rest" | "dig" | "drop" | "take"
type Walker = Ants.Gait & {
	rig: Ants.Rig,
	look: string,
	lod: number,
	goods: Color3?, -- what it carries, or carried last
	x: number,
	z: number,
	to: Stop,
	path: { Point }, -- corners still ahead; the last one is `to`
	yaw: number,
	wait: number,
	here: Stop?, -- the doorstep it stands on
	task: Task,
	since: number, -- when the task began
	loaded: boolean,
	pace: number, -- 0..1 of its speed: eases in and out
	speed: number,
	drawn: boolean, -- in view the last time anybody looked
	fresh: boolean?, -- wears a model that has not been put in place yet
}
type Troop = {
	frame: CFrame,
	walkers: { Walker },
	stops: { Stop },
	boxes: { Box },
	taken: { [number]: boolean }, -- tiles under buildings, see `tile`
	color: Color3,
}

local LEAST, MOST, BUILDINGS_PER_WALKER = 4, 14, 3
local REACH, STICK = 260, 40 -- studs from the camera to the plot centre
local SCALE = 0.62
local LOOKS = { "worker", "worker_crumb", "worker", "worker_leaf", "worker", "digger" }
local CLEARANCE = 0.8
local TILE = Game.TILE
local MARGIN = 1 -- tiles round the plot that may be walked on too
local STOPS_PER_HOME = 6
local SIDE = Game.PLOT_TILES + 2 * MARGIN
local SEARCH = 5000 -- tiles looked at for one way at most
local JOINTED, JOINTED_LOW = 10, 4 -- with moving legs at once, all bases together
local CLOSE, FULL, STICK_LOD = 95, 28, 1.15 -- studs within which they have legs, and feet and glinting eyes
local PARK = CFrame.new(0, 9000, 0)
local ROOM = 8 -- studs around a walker that its shadow and thrown soil reach
local CARRIES = { worker_crumb = true, worker_leaf = true }
local SOIL = Color3.fromRGB(150, 116, 82)
local SPRAY = 70 -- studs from the camera within which digging throws crumbs

local Walkers = {}
local rng = Random.new()
local folder: Folder
local troops: { [string]: Troop } = {}
local dirty: { [string]: boolean } = {}
local lowDetail = false
local searched = false -- one long way is worked out per frame

-- None without anywhere to live.
function Walkers.count(buildings: { [string]: Types.PublicBuilding }): number
	local homes, all = false, 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def then
			all += 1
			homes = homes or def.workers ~= nil
		end
	end
	return if homes then math.clamp(LEAST + all // BUILDINGS_PER_WALKER, LEAST, MOST) else 0
end

local function tile(x: number, z: number): number
	return ((x + Grid.HALF) // TILE + MARGIN) * SIDE + (z + Grid.HALF) // TILE + MARGIN
end
local function middle(at: number): (number, number)
	return (at // SIDE - MARGIN + 0.5) * TILE - Grid.HALF, (at % SIDE - MARGIN + 0.5) * TILE - Grid.HALF
end

-- Doorsteps to visit, footprints to walk around and the tiles those cover.
function Walkers.layout(
	buildings: { [string]: Types.PublicBuilding }
): ({ Stop }, { Box }, { [number]: boolean })
	local stops: { Stop }, boxes: { Box }, taken: { [number]: boolean } = {}, {}, {}
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if def then
			local w, d = Grid.footprint(def, b.rot)
			local x0, z0 = b.x * TILE - Grid.HALF, b.z * TILE - Grid.HALF
			table.insert(boxes, { x0 = x0, z0 = z0, x1 = x0 + w * TILE, z1 = z0 + d * TILE })
			for tx = 0, w - 1 do
				for tz = 0, d - 1 do
					taken[tile(x0 + (tx + 0.5) * TILE, z0 + (tz + 0.5) * TILE)] = true
				end
			end
		end
	end
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if def then
			local door = Grid.localCFrame(def, b.x, b.z, b.rot)
			local material = if b.built and def.material then Materials.byId[def.material] else nil
			-- at the front if there is room, else at whichever side has any
			for side = 0, 3 do
				local turned = door * CFrame.Angles(0, side * math.pi / 2, 0)
				local half = def.size[if side % 2 == 0 then 2 else 1] * TILE / 2
				local wide = def.size[if side % 2 == 0 then 1 else 2]
				local out = turned * Vector3.new(if wide % 2 == 0 then TILE / 2 else 0, 0, -half - TILE / 2)
				if not taken[tile(out.X, out.Z)] then
					local further = turned * Vector3.new(0, 0, -half - TILE * 1.5)
					local back = if taken[tile(further.X, further.Z)] then 0 else 0.7
					local at = out + turned.LookVector * back
					table.insert(stops, {
						x = at.X,
						z = at.Z,
						atX = door.X,
						atZ = door.Z,
						dig = not b.built,
						goods = if material then material.color else nil,
					})
					break
				end
			end
		end
	end
	-- the steps of the mound behind the bed: where everybody comes from and goes home to
	local home: Stop = { x = 0, z = Grid.HALF - 7, atX = 0, atZ = Grid.HALF, dig = false }
	for _ = 0, #stops // STOPS_PER_HOME do
		table.insert(stops, home)
	end
	return stops, boxes, taken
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

-- Corners of a way round the buildings, over free tiles; nil when there is none.
function Walkers.route(
	ax: number,
	az: number,
	bx: number,
	bz: number,
	boxes: { Box },
	taken: { [number]: boolean }
): { Point }?
	if Walkers.open(ax, az, bx, bz, boxes) then
		return { { x = bx, z = bz } }
	end
	-- from the goal back to the start, so the trail reads forwards
	local from, goal = tile(bx, bz), tile(ax, az)
	local after: { [number]: number } = { [from] = from }
	local list = { from }
	local head = 1
	while list[head] and not after[goal] and head < SEARCH do
		local at = list[head]
		head += 1
		local x, z = at // SIDE, at % SIDE
		for dx = -1, 1 do
			for dz = -1, 1 do
				local ox, oz = x + dx, z + dz
				local i = ox * SIDE + oz
				if
					not after[i]
					and ox >= 0
					and oz >= 0
					and ox < SIDE
					and oz < SIDE
					and not taken[i]
					-- not across the corner of a building
					and (dx == 0 or dz == 0 or not (taken[ox * SIDE + z] or taken[x * SIDE + oz]))
				then
					after[i] = at
					table.insert(list, i)
				end
			end
		end
	end
	if not after[goal] then
		return nil
	end
	local points: { Point } = {}
	local i = goal
	repeat
		local x, z = middle(i)
		table.insert(points, { x = x, z = z })
		i = after[i]
	until i == from
	table.insert(points, { x = bx, z = bz })
	-- pull the way tight round the corners
	local path: { Point } = {}
	local x, z, k = ax, az, 1
	while k <= #points do
		local last = k
		for j = k + 1, #points do
			if not Walkers.open(x, z, points[j].x, points[j].z, boxes) then
				break
			end
			last = j
		end
		x, z = points[last].x, points[last].z
		table.insert(path, points[last])
		k = last + 1
	end
	return path
end

local function chooseNext(troop: Troop, w: Walker)
	w.here = nil
	table.clear(w.path)
	if searched then
		w.wait = 0.05
		return
	end
	local carries = CARRIES[w.look]
	-- free jaws are drawn to where something is being dug
	local helps = not carries and rng:NextNumber() < (if w.look == "digger" then 0.9 else 0.4)
	for try = 1, 8 do
		local stop = troop.stops[rng:NextInteger(1, #troop.stops)]
		if try <= 6 and ((helps and not stop.dig) or (carries and (stop.goods ~= nil) == w.loaded)) then
			continue -- goods go from the foragers to everybody else
		end
		if math.abs(stop.x - w.x) + math.abs(stop.z - w.z) > 4 then
			searched = true
			local path = Walkers.route(w.x, w.z, stop.x, stop.z, troop.boxes, troop.taken)
			if path then
				w.to, w.path = stop, path
				return
			end
			break
		end
	end
	w.wait = rng:NextNumber(1, 3) -- boxed in; look around and try again
end

local function arrive(w: Walker, t: number)
	w.x, w.z, w.here, w.since = w.to.x, w.to.z, w.to, t
	if CARRIES[w.look] then
		w.task = if w.loaded then "drop" else "take"
		if not w.loaded and w.to.goods then
			w.goods = w.to.goods
			Workers.tint(w.rig, w.goods :: Color3)
		end
		w.wait = Workers.HANDLING + rng:NextNumber(0.3, 2)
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
			Workers.give(w.rig)
		end
		troops[slot] = nil
	end
end

local function muster(slot: string, plot: Types.PublicPlot)
	local stops, boxes, taken = Walkers.layout(plot.buildings)
	local want = Walkers.count(plot.buildings)
	if lowDetail or Pointer.kind() == "touch" then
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
			taken = taken,
			color = color,
		}
		troops[slot] = troop
	end
	troop.stops, troop.boxes, troop.taken = stops, boxes, taken
	-- something may have been put in somebody's way, or on top of them
	for _, w in troop.walkers do
		if taken[tile(w.x, w.z)] then
			local stop = stops[rng:NextInteger(1, #stops)]
			w.x, w.z, w.here = stop.x, stop.z, nil
			table.clear(w.path)
		elseif #w.path > 0 then
			w.path = {}
		end
	end
	while #troop.walkers > want do
		Workers.give((table.remove(troop.walkers) :: Walker).rig)
	end
	while #troop.walkers < want do
		local i = #troop.walkers + 1
		local look = LOOKS[i % #LOOKS + 1]
		local rig = Workers.take(look, color, SCALE, 2, folder)
		local at = stops[rng:NextInteger(1, #stops)]
		table.insert(troop.walkers, {
			rig = rig,
			look = look,
			lod = 2,
			x = at.x,
			z = at.z,
			to = at,
			path = {},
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
			fresh = true,
		})
	end
end

local parts: { BasePart }, cframes: { CFrame } = {}, {}
local frame = 0
local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }

-- One frame on the way or on the doorstep.
local function walk(troop: Troop, w: Walker, t: number, dt: number)
	local x, z, heading = w.x, w.z, w.yaw
	local corner = w.path[1] or w
	local dx, dz = corner.x - x, corner.z - z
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
	elseif #w.path == 0 then
		chooseNext(troop, w) -- its way was blocked
	elseif left < 0.05 then
		table.remove(w.path, 1)
		if #w.path == 0 then
			arrive(w, t)
		end
	else
		heading = math.atan2(-dx, -dz)
		-- turn towards it first, set off gently, slow down for the last stud
		local off = math.abs((heading - w.yaw + math.pi) % (2 * math.pi) - math.pi)
		local want = if off > 1 then 0 else math.min(1, (if #w.path > 1 then 1 else left / 1.6) + 0.2)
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

local function carried(w: Walker, t: number): number
	if w.task == "drop" or w.task == "take" then
		return Workers.carried(w.task == "take", t - w.since)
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
	searched = false
	for _, troop in troops do
		for i, w in troop.walkers do
			walk(troop, w, t, dt)
			local rig = w.rig
			local root = troop.frame * CFrame.new(w.x, 0.24, w.z) * CFrame.Angles(0, w.yaw, 0)
			local own = t + i -- its own clock
			local wasDrawn = w.drawn
			local fresh = not wasDrawn or w.fresh == true
			w.fresh = nil
			w.drawn = Sight.sees(root.Position, ROOM)
			if not w.drawn then
				if wasDrawn then -- it walks on unseen; its old picture must not stand where it was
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
			if distance > math.min(Pace.smooth, Workers.NEAR) and (frame + i) % 2 == 1 and not fresh then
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

-- Legs for the nearest ones in view, a handful of parts for the rest.
local near: { { w: Walker, far: number, color: Color3 } } = {}
local function detail(eye: Vector3)
	table.clear(near)
	for _, troop in troops do
		for _, w in troop.walkers do
			local at = troop.frame * Vector3.new(w.x, 0, w.z)
			if Sight.sees(at, ROOM) then -- the others keep what they have: whoever turns round sees no change
				table.insert(near, { w = w, far = (at - eye).Magnitude, color = troop.color })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local jointed = math.ceil((if lowDetail then JOINTED_LOW else JOINTED) * Pace.crowd)
	for i, n in near do
		local w = n.w
		local lod = 2
		if i <= jointed and n.far < CLOSE * (if w.lod ~= 2 then STICK_LOD else 1) then
			lod = if not lowDetail and n.far < FULL * (if w.lod == 1 then STICK_LOD else 1) then 1 else 3
		end
		if lod ~= w.lod then
			Workers.give(w.rig)
			w.rig = Workers.take(w.look, n.color, SCALE, lod, folder)
			w.lod, w.drawn = lod, true -- a borrowed one may stand anywhere, so it is moved or put away at once
			w.fresh = true
			if w.goods then
				Workers.tint(w.rig, w.goods)
			end
		end
	end
end

local function scan()
	local eye = Sight.look()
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
	detail(eye)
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
