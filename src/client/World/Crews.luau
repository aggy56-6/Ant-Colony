--!strict
-- The ants at work at every forager in view: all of a small crew, a fair share of a large one (`WorkSpots.places`), and
-- none where nobody is employed, so a busier place always looks it. Where an ant is follows from the clock alone, so whoever
-- is out of view costs nothing and is in the right place when seen again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Materials = require(Shared.Config.Materials)
local Ants = require(Shared.Models.Ants)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Pace = require(Client.Pace)
local BuildingView = require(script.Parent.BuildingView)
local Sight = require(script.Parent.Sight)
local Templates = require(script.Parent.Templates)
local Workers = require(script.Parent.Workers)
local WorkSpots = require(script.Parent.WorkSpots)
type View = BuildingView.View

type Ant = Ants.Gait & {
	rig: Ants.Rig,
	look: string,
	lod: number,
	way: WorkSpots.Way,
	yaw: number,
	posed: number, -- when it was last moved; 0 = not yet
	born: number, -- when it came out of the ground
	offset: number, -- its own clock
}
type Crew = { view: View, ants: { Ant }, lod: number, distance: number, color: Color3, seen: boolean }

local SCALE = 0.56
local REACH, REACH_LOW = 220, 120 -- studs from the camera
local JOINTED, JOINTED_LOW = 12, 4 -- ants with moving legs at once; the rest are a few parts each
local CLOSE, FULL = 85, 24 -- studs within which they have legs, and feet and glinting eyes
local FEW = 6 -- the largest crew shown in full detail
local STICK = 1.15
local SPEED = 3.2 -- studs a second
local TURN = 0.45 -- seconds to face the way before setting off
local SCOOPS = 2 -- bites at the source before a load is taken up
local SHIFT = 6 -- scoops, of which those that stay rest for the last
local PECK = 0.95 -- seconds per blow of those that hammer
local RISE = 0.45
local FAR_BEAT = 4 -- distant ants move every so many frames
local ROOM = 4
local SPRAY = 55
local STILL = 0.6 -- not posed for so long: put in place at once instead of turning there

local Crews = {}
local crews: { [View]: Crew } = {}
local folder: Folder
local lowDetail = false
local frame = 0

local function lookFor(i: number, material: string?): string
	if i % 2 == 1 then
		return if material == "leaves" then "worker_leaf" else "worker_crumb"
	end
	return if i % 4 == 2 then "digger" else "worker"
end

local function dress(ant: Ant, crew: Crew)
	ant.rig = Workers.take(ant.look, crew.view.color, SCALE, crew.lod, folder)
	ant.lod, ant.posed = crew.lod, 0
	Workers.tint(ant.rig, crew.color)
end

local function puff(crew: Crew, ant: Ant)
	if crew.seen and crew.distance < SPRAY * 2 then
		Particles.burst("dust", crew.view.cframe * ant.way.path[1], crew.color, 4, 1)
	end
end

local function disband(view: View)
	local crew = crews[view]
	if crew then
		for _, ant in crew.ants do
			Workers.give(ant.rig)
		end
		crews[view] = nil
	end
end

-- Ants to draw for the workers a building has.
local function shown(v: View): number
	local jobs = v.def.jobs or 1
	return if v.crew == 0 then 0 else math.max(1, math.floor(v.crew / jobs * WorkSpots.places(jobs) + 1e-6))
end

-- Brings one crew to its number and detail. `late`: somebody was hired while the building stood there.
local function muster(crew: Crew, want: number, late: boolean)
	local v, now = crew.view, os.clock()
	local ways = WorkSpots.of(v.def.id, Templates.get(v.def.id, v.color, v.mutation).model)
	while #crew.ants > want do
		local ant = table.remove(crew.ants) :: Ant
		puff(crew, ant)
		Workers.give(ant.rig)
	end
	for _, ant in crew.ants do
		if ant.lod ~= crew.lod then
			Workers.give(ant.rig)
			dress(ant, crew)
		end
	end
	for i = #crew.ants + 1, math.min(want, #ways) do
		local ant: Ant = {
			rig = nil :: any,
			look = lookFor(i, v.def.material),
			lod = 0,
			way = ways[i],
			yaw = ways[i].yaw,
			posed = 0,
			born = if late then now else 0,
			offset = i * 3.7 + math.abs(v.cframe.X * 0.31 + v.cframe.Z * 0.17) % 7,
			gait = 0,
			moving = 0,
			surge = 0,
			turn = 0,
			advance = 1,
			spin = 0,
		}
		dress(ant, crew)
		table.insert(crew.ants, ant)
		if late then
			puff(crew, ant)
		end
	end
end

-- A few times a second, with every building nearest first: { view, distance } and whatever else the caller keeps there.
function Crews.update(list: { any })
	local reach = if lowDetail then REACH_LOW else REACH
	local jointed = math.ceil((if lowDetail then JOINTED_LOW else JOINTED) * Pace.crowd)
	local kept: { [View]: boolean } = {}
	for _, item in list do
		local v: View = item.view
		local crew = crews[v]
		if item.distance > reach * (if crew then STICK else 1) then
			break
		end
		if v.crew == 0 or not v.built or v.tier == 0 or v.hidden then
			continue
		end
		kept[v] = true
		local fresh = crew == nil
		if not crew then
			crew = {
				view = v,
				ants = {},
				lod = 0,
				distance = item.distance,
				color = Materials.byId[v.def.material :: string].color,
				seen = false,
			}
			crews[v] = crew
		end
		crew.distance = item.distance
		local want = shown(v)
		local lod = 2
		if item.distance < CLOSE * (if crew.lod ~= 2 then STICK else 1) and want <= jointed then
			jointed -= want
			lod = if item.distance < FULL * (if crew.lod == 1 then STICK else 1)
					and want <= FEW
					and not lowDetail
				then 1
				else 3
		end
		if #crew.ants ~= want or crew.lod ~= lod or (crew.ants[1] and crew.ants[1].lod ~= lod) then
			crew.lod = lod
			muster(crew, want, not fresh or os.clock() - v.staffedAt < 0.5)
		end
	end
	for v in crews do
		if not kept[v] then
			disband(v)
		end
	end
end

-- A building that is gone, rebuilt in other colours or picked up takes its ants along at once.
function Crews.forget(view: View)
	disband(view)
end

local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }

local function along(way: WorkSpots.Way, s: number): (Vector3, Vector3)
	local path = way.path
	for i = 2, #path do
		local step = path[i] - path[i - 1]
		local long = step.Magnitude
		if s <= long or i == #path then
			return path[i - 1] + step * math.clamp(s / long, 0, 1), step
		end
		s -= long
	end
	return path[1], Vector3.zero
end

-- Sets `pose` for the moment and returns where the ant is, which way it wants to face and how fast it goes, 0..1.
local function act(ant: Ant, i: number, t: number): (Vector3, number, number)
	local way = ant.way
	local own = t + ant.offset
	pose.attack, pose.dig, pose.carry = 0, nil, nil
	if way.length == 0 then
		local shift = own / Ants.SCOOP % SHIFT
		local busy = math.min(1, shift * 3, (SHIFT - 1 - shift) * 3)
		if busy > 0 then
			if ant.look == "worker" then -- hammers with its head
				pose.attack = own / PECK % 1
			else
				pose.dig = busy
			end
		end
		if i % 2 == 1 then
			pose.carry = -1
		end
		return way.path[1], way.yaw, 0
	end
	local walk = way.length / SPEED + 0.4
	local bite, hand = SCOOPS * Ants.SCOOP, Workers.HANDLING
	local p = own % (bite + 2 * (hand + TURN + walk))
	if p < bite then
		pose.dig, pose.carry = math.min(1, p * 3, (bite - p) * 3), -1
		return way.path[1], way.yaw, 0
	end
	p -= bite
	if p < hand then
		pose.carry = Workers.carried(true, p)
		return way.path[1], way.yaw, 0
	end
	p -= hand
	local loaded = p < TURN + walk
	if not loaded then
		p -= TURN + walk
		if p < hand then
			pose.carry = Workers.carried(false, p)
			return way.path[#way.path], way.turn, 0
		end
		p -= hand
	end
	pose.carry = if loaded then 1 else -1
	local k = math.clamp((p - TURN) / walk, 0, 1)
	local s = way.length * (0.5 * k + 0.5 * k * k * (3 - 2 * k))
	local at, heading = along(way, if loaded then s else way.length - s)
	if not loaded then
		heading *= -1
	end
	return at, math.atan2(-heading.X, -heading.Z), if p > TURN then 1 else 0
end

-- Every frame, after Sight.look. Moves are appended so the caller can apply them in bulk.
function Crews.step(now: number, parts: { BasePart }, frames: { CFrame })
	frame += 1
	for v, crew in crews do
		crew.seen = not v.hidden and Sight.sees(v.cframe.Position, v.half + ROOM)
		if not crew.seen then
			continue
		end
		local beat = if crew.lod == 2
			then FAR_BEAT
			elseif crew.distance > math.min(Pace.smooth, Workers.NEAR) then 2
			else 1
		for i, ant in crew.ants do
			local since = now - ant.posed
			if since < STILL and (frame + i) % beat ~= 0 then
				continue
			end
			local at, yaw, pace = act(ant, i, now)
			local turned = 0
			if since < STILL then
				turned = ((yaw - ant.yaw + math.pi) % (2 * math.pi) - math.pi) * math.min(1, since * 8)
			else
				ant.yaw = yaw
			end
			ant.yaw += turned
			local rig = ant.rig
			Ants.follow(ant, rig.stride, pace, pace * SPEED * since, turned, math.min(since, STILL))
			ant.posed = now
			local up = math.min(1, (now - ant.born) / RISE)
			local root = v.cframe
				* CFrame.new(at.X, at.Y - (1 - up) ^ 2 * rig.height, at.Z)
				* CFrame.Angles(0, ant.yaw, 0)
			pose.moving, pose.gait, pose.seed = ant.moving, ant.gait, i
			pose.advance, pose.spin, pose.turn, pose.surge = ant.advance, ant.spin, ant.turn, ant.surge
			local own = now + ant.offset
			if pose.dig and crew.lod ~= 2 and crew.distance < SPRAY then
				local tossed = math.floor(own / Ants.SCOOP - Ants.TOSS_AT)
				if since < STILL and tossed ~= math.floor((own - since) / Ants.SCOOP - Ants.TOSS_AT) then
					Movers.scatter(
						{ shape = "block", size = Vector3.one * 0.32, color = crew.color },
						root * Vector3.new(0, 0.9, -1.3),
						root:VectorToWorldSpace(Vector3.new(-2, 9, 3)),
						0.6
					)
				end
			end
			local used = #frames
			Ants.pose(rig, root, own, pose, frames, used)
			table.move(rig.parts, 1, #rig.parts, used + 1, parts)
		end
	end
end

function Crews.setLowDetail(on: boolean)
	lowDetail = on
end

function Crews.Start(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Crews"
	folder.Parent = parent
end
return Crews
