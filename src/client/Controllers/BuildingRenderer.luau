--!strict
-- Draws every plot from State.world.plots: land, buildings and dig sites, with distance detail and a per-frame budget.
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
local State = require(Client.State)
local Motion = require(Client.UI.Motion)
local BuildingView = require(Client.World.BuildingView)
local Court = require(Client.World.Court)
local Crews = require(Client.World.Crews)
local Land = require(Client.World.Land)
local Sight = require(Client.World.Sight)
local Stores = require(Client.World.Stores)
local Templates = require(Client.World.Templates)
type View = BuildingView.View
type Plot = { slot: string, frame: CFrame, folder: Folder, land: Land.Land, views: { [string]: View } }

local HALF_TILE = Game.TILE / 2
local REACH = { 1100, 340, 110 } -- studs at which tiers 1 (far), 2 and 3 (near) begin
-- Building parts in the world at once, all plots together. With the yard's 6000 this keeps Workspace under 12 000.
local PARTS, PARTS_LOW = 4500, 2200
local SLACK = 1.08 -- a building may keep its tier this far over the limit, so the last one in doesn't flicker
local STICK = 1.12 -- a tier is kept until this much past its edge, so walking the line doesn't flicker
local BUDGET = 0.003 -- seconds of model work per frame
local MAX_JOBS = 8 -- and never more than this many
local SCAN = 0.2
local CLOD_LIFE = 0.8
local ROOM = 8 -- studs around a building that its smoke, flags and shadow reach

local BuildingRenderer = {}
local plots: { [string]: Plot } = {}
local root: Folder
local mySlot: string? = nil
local none: { [string]: View } = {}
type Wish = { view: View, plot: Plot, distance: number, tier: number, want: number }
local wishes: { Wish } = {} -- reused between scans
local queue: { Wish } = {}
local lowDetail = false
local clods: { { part: BasePart, velocity: Vector3, at: number } } = {}
local settled = false -- first load is quiet: no pops for buildings that were already there

local function desiredTier(v: View, distance: number): number
	for tier = 3, 1, -1 do
		if distance < REACH[tier] * (if v.tier >= tier then STICK else 1) then
			return tier
		end
	end
	return 0
end

-- Gives every building its far shape first, nearest first, then spends what is left on detail, nearest first again.
local function share(count: number)
	local limit = if lowDetail then PARTS_LOW else PARTS
	local spent = 0
	for pass = 1, 2 do
		for i = 1, count do
			local w = wishes[i]
			local id = w.view.def.id
			local from, to = 0, math.min(w.want, 1)
			if pass == 2 then
				from, to = w.tier, w.want
			end
			for tier = to, from + 1, -1 do
				local extra = Templates.cost(id, tier) - Templates.cost(id, from)
				if spent + extra <= (if w.view.tier >= tier then limit * SLACK else limit) then
					w.tier = tier
					spent += extra
					break
				end
			end
		end
	end
end

local function removeView(plot: Plot, uid: string)
	Crews.forget(plot.views[uid])
	Court.forget(plot.views[uid])
	BuildingView.unload(plot.views[uid])
	plot.views[uid] = nil
	if plot.slot == mySlot then
		Stores.forget(uid)
	end
end

local function celebrate(plot: Plot, v: View)
	if v.tier >= 2 then
		local now = os.clock()
		if v.built then
			BuildingView.pop(v, now)
		else
			BuildingView.spring(v, "drop", now)
		end
		for _, c in BuildingView.clods(v, plot.folder) do
			table.insert(clods, { part = c.part, velocity = c.velocity, at = now })
		end
	end
end

local function syncPlot(slot: string, data: Types.PublicPlot)
	local plot = plots[slot]
	if not plot then
		local folder = Instance.new("Folder")
		folder.Name = "Plot" .. slot
		folder.Parent = root
		local frame = Territories.plotCFrame(tonumber(slot) :: number)
		plot = { slot = slot, frame = frame, folder = folder, land = Land.new(frame, folder), views = {} }
		plots[slot] = plot
	end
	local color = Palette.colony[data.color or 0] or Palette.neutral
	plot.land.update(data.land, color)
	for uid, v in plot.views do
		local b = data.buildings[uid]
		if not b or b.id ~= v.def.id then
			removeView(plot, uid)
		end
	end
	for uid, b in data.buildings do
		if not Buildings.byId[b.id] then
			continue -- a newer server may know buildings this client doesn't
		end
		local v = plot.views[uid]
		if not v then
			local fresh = BuildingView.new(uid, slot, slot == mySlot, b, plot.frame, color)
			plot.views[uid] = fresh
			if settled and slot == mySlot then
				-- the player is looking at the spot; don't leave a gap where the ghost was
				BuildingView.setTier(fresh, 3, plot.folder)
				celebrate(plot, fresh)
			end
			continue
		end
		BuildingView.staff(v, if v.def.jobs then b.crew or 0 else 0)
		local cframe = plot.frame * Grid.localCFrame(v.def, b.x, b.z, b.rot)
		if cframe ~= v.cframe then
			BuildingView.moveTo(v, cframe)
		end
		if b.built ~= v.built or b.mutation ~= v.mutation or color ~= v.color then
			local finished = b.built and not v.built
			local improved = b.mutation ~= v.mutation and b.mutation ~= nil
			local tier = v.tier
			Crews.forget(v)
			Court.forget(v)
			BuildingView.unload(v)
			v.built, v.mutation, v.color = b.built, b.mutation, color
			if tier > 0 then
				BuildingView.setTier(v, tier, plot.folder)
				if finished then
					celebrate(plot, v)
				elseif improved and tier >= 2 then
					BuildingView.spring(v, "boost", os.clock())
				end
			end
		end
	end
end

local function sync()
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	local world = State.world.plots
	mySlot = nil
	for slot, data in world do
		if data.owner == me then
			mySlot = slot
		end
	end
	for slot, data in world do
		syncPlot(slot, data)
	end
	settled = settled or mySlot ~= nil
end

local function nearer(a: Wish, b: Wish): boolean
	return a.distance < b.distance
end

local function scan()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	table.clear(queue)
	local count = 0
	for _, plot in plots do
		for _, v in plot.views do
			count += 1
			local distance = math.max(0, (v.cframe.Position - eye).Magnitude - v.half)
			local w = wishes[count]
			if w then
				w.view, w.plot, w.distance = v, plot, distance
			else
				w = { view = v, plot = plot, distance = distance, tier = 0, want = 0 }
				wishes[count] = w
			end
			w.tier, w.want = 0, desiredTier(v, distance)
		end
	end
	for i = #wishes, count + 1, -1 do
		wishes[i] = nil
	end
	table.sort(wishes, nearer)
	share(count)
	Crews.update(wishes)
	Court.update(wishes)
	-- farthest first, because work is taken from the end; but anything that frees parts goes before what adds them
	for i = count, 1, -1 do
		local w = wishes[i]
		if w.tier > w.view.tier then
			table.insert(queue, w)
		end
	end
	for i = count, 1, -1 do
		local w = wishes[i]
		if w.tier < w.view.tier then
			table.insert(queue, w)
		end
	end
end

local function work()
	local started = os.clock()
	for _ = 1, MAX_JOBS do
		local job = table.remove(queue)
		if not job then
			return
		end
		local v = job.view
		if job.plot.views[v.uid] == v then
			BuildingView.setTier(v, job.tier, job.plot.folder)
		end
		if os.clock() - started > BUDGET then
			return
		end
	end
end

local parts: { BasePart }, frames: { CFrame } = {}, {}
local function animate(dt: number, glow: boolean)
	local now = os.clock()
	Sight.look()
	table.clear(parts)
	table.clear(frames)
	for _, plot in plots do
		for _, v in plot.views do
			local moves = v.tier == 3 or v.popAt ~= nil or v.bounce ~= nil
			local seen = moves and Sight.sees(v.cframe.Position, v.half + v.height + ROOM)
			if seen or v.popAt or v.bounce then
				BuildingView.animate(v, now, glow or not v.seen, parts, frames)
			end
			v.seen = seen
		end
	end
	Crews.step(now, parts, frames)
	Court.step(now, parts, frames)
	for i = #clods, 1, -1 do
		local c = clods[i]
		if now - c.at > CLOD_LIFE then
			c.part:Destroy()
			table.remove(clods, i)
		else
			c.velocity -= Vector3.new(0, 70 * dt, 0)
			table.insert(parts, c.part)
			table.insert(frames, c.part.CFrame + c.velocity * dt)
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts :: any, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------- for the other controllers

function BuildingRenderer.mySlot(): string?
	return mySlot
end

local function mine(): { [string]: View }
	return if mySlot and plots[mySlot] then plots[mySlot].views else none
end

-- The local player's buildings by uid.
function BuildingRenderer.mine(): { [string]: View }
	return mine()
end

function BuildingRenderer.modelOf(uid: string): Model?
	local v = BuildingRenderer.view(uid)
	return if v then v.model else nil
end

function BuildingRenderer.view(uid: string): View?
	return mine()[uid]
end

-- The building a part belongs to, and whether it is the local player's.
function BuildingRenderer.uidAt(part: Instance): (string?, boolean)
	for slot, plot in plots do
		for uid, v in plot.views do
			if v.model and ((part :: any) == v.model or part:IsDescendantOf(v.model)) then
				return uid, slot == mySlot
			end
		end
	end
	return nil, false
end

-- The player's own building a ray passes through first. Tests boxes instead of raycasting, so flat decor can be picked too.
function BuildingRenderer.pick(ray: Ray): string?
	local best: string?, bestAt = nil, math.huge
	for uid, v in mine() do
		if v.model and not v.hidden then
			local o = v.cframe:PointToObjectSpace(ray.Origin)
			local d = v.cframe:VectorToObjectSpace(ray.Direction)
			local size = v.def.size
			local lo = Vector3.new(-size[1] * HALF_TILE, 0, -size[2] * HALF_TILE)
			local hi =
				Vector3.new(size[1] * HALF_TILE, math.clamp(v.height * 0.9, 1.5, 30), size[2] * HALF_TILE)
			local from, to = 0, 2000
			for _, axis in { "X", "Y", "Z" } do
				local p, s = (o :: any)[axis] :: number, (d :: any)[axis] :: number
				local a, b = (lo :: any)[axis] :: number, (hi :: any)[axis] :: number
				if math.abs(s) < 1e-6 then
					if p < a or p > b then
						to = -1
					end
				else
					local t1, t2 = (a - p) / s, (b - p) / s
					from = math.max(from, math.min(t1, t2))
					to = math.min(to, math.max(t1, t2))
				end
			end
			if from <= to and from < bestAt then
				best, bestAt = uid, from
			end
		end
	end
	return best
end

function BuildingRenderer.setHidden(uid: string, hidden: boolean)
	local v = BuildingRenderer.view(uid)
	if v and mySlot then
		BuildingView.setHidden(v, hidden, plots[mySlot].folder)
	end
end

function BuildingRenderer.showGrid(on: boolean)
	if mySlot and plots[mySlot] then
		plots[mySlot].land.grid(on)
	end
end

function BuildingRenderer.Start()
	root = Instance.new("Folder")
	root.Name = "Plots"
	root.Parent = Workspace
	Crews.Start(Workspace)
	Court.Start(Workspace)
	State.observe("world.plots", sync)
	State.observe("me.settings.lowDetail", function(on: any)
		lowDetail = on == true
		Crews.setLowDetail(lowDetail)
		Court.setLowDetail(lowDetail)
	end)
	local sinceScan, frame, rested = SCAN, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		sinceScan += dt
		frame += 1
		if sinceScan >= SCAN then
			sinceScan = 0
			scan()
			Stores.update(mine())
		end
		work()
		rested += dt
		if not Motion.menu or frame % 2 == 0 then -- behind a window every second frame is plenty
			animate(rested, frame % 4 == 0)
			rested = 0
		end
	end)
end
return BuildingRenderer
