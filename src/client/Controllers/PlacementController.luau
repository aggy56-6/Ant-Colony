--!strict
-- World modes: placing and moving buildings, buying land, the hammer, and what a tap in the world selects.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Economy = require(Shared.Logic.Economy)
local Digging = require(Shared.Logic.Digging)
local Grid = require(Shared.Logic.Grid)
local Production = require(Shared.Logic.Production)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local BuildingRenderer = require(script.Parent.BuildingRenderer)
local CameraController = require(script.Parent.CameraController)
local ContextBar = require(Client.World.ContextBar)
local Ghost = require(Client.World.Ghost)
local LandPlates = require(Client.World.LandPlates)
local LandSign = require(Client.World.LandSign)
local Pointer = require(Client.World.Pointer)
local RarityOutlines = require(Client.World.RarityOutlines)
local Reach = require(Client.World.Reach)
local Stores = require(Client.World.Stores)
local Tags = require(Client.World.Tags)
local View = require(Client.UI.View)
local Crew = require(Client.UI.Crew)
local Facts = require(Client.UI.Facts)
local Tap = require(Client.UI.Tap)
local Selling = require(Client.UI.Selling)

local PRIORITY = 3200 -- above the phone thumbstick (3000) and the overhead view, so grabbing the ghost does nothing else
local FINGER = 90 -- pixels the ghost floats above a dragging finger, so it stays visible
local TAP_TIME, TAP_SLOP = 0.4, 14
local SLOW_TIME, SLOW_SLOP = 1.2, 24 -- the same for a beginner with their first buildings in hand
local PLACE_TIMEOUT = 3
local OUTLINE_EVERY = 0.15 -- seconds between looks at which buildings are near the ghost
local MARKS, MARKS_SMALL = 28, 12 -- buildings with an outline in move mode, on a computer and on a phone
local SIGN_EVERY = 0.25
local REACH_EVERY = 0.1 -- seconds between looks at what the mouse is over
local TILES = Game.PLOT_TILES
-- Just inside it, in the frame of the plot, and beside whoever stands there: their own avatar hides what is straight ahead.
local GATE = Vector3.new(-10, 0, 26 - Game.PLOT_TILES * Game.TILE / 2)

type Spot = { id: string, x: number, z: number, rot: number }
type Pending = Spot & { marker: Model }
export type Session = {
	name: string, -- "place" | "move" | "land" | "hammer" | "spell" | "watch"
	uid: string?, -- the building being moved
	trove: Trove.Trove,
	step: (dt: number) -> (),
	tap: ((ray: Ray) -> ())?, -- mouse click, finger tap or gamepad trigger
	confirm: (() -> ())?,
	rotate: (() -> ())?,
	land: (() -> ())?, -- leave for land mode
	cancel: (() -> ())?, -- instead of just ending the mode
	drag: ((input: InputObject, began: boolean) -> boolean)?,
	spot: Vector3?, -- where a beginner's building is, for the camera
}

local PlacementController = {}
local session: Session? = nil
local pending: { Pending } = {}
local lastRot = 0
local selected: string? = nil
local presses: { [InputObject]: { at: number, position: Vector3 } } = {} -- fingers and mouse buttons that are down
local lastScold = 0
local armed: { uid: string, what: string, at: number }? = nil -- a first press of the sell or stash key
local LAND_ROOM, LAND_TALL = 1.08, 0.66 -- around the land when some is for sale; the part of the height above the bar
local ARRIVES = 1.5 -- seconds to wait until the device sees its avatar at home
local SURE = 3 -- seconds for the second press

local function scold(reason: string)
	Bridge.sound:Fire("error")
	if os.clock() - lastScold > 0.6 then
		lastScold = os.clock()
		Bridge.toast:Fire("bad", reason)
	end
end

local function learning(): boolean
	return (tonumber(State.me.settings.tutorial) or 0) < 100
end

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then character:GetPivot().Position else nil
end

-- Running out of room is when players need to hear that land can be bought.
local function moreLand(): string
	local kind = Pointer.kind()
	local button = if kind == "mouse"
		then "Press G"
		elseif kind == "gamepad" then "Press Y"
		else "Tap More Land"
	return `{button} to buy more!`
end
-- `other`: the name of what stands there.
local function explain(reason: string, other: string?): string
	if other then
		return `{other} is in the way. Try another spot!`
	end
	return if reason == "Outside your land" then `That's outside your land. {moreLand()}` else reason
end

local function plotFrame(): CFrame?
	local slot = BuildingRenderer.mySlot()
	return if slot then Territories.plotCFrame(tonumber(slot) :: number) else nil
end

local function colonyColor(): Color3
	return Palette.colony[State.me.identity.color] or Palette.neutral
end

local function exit()
	local s = session
	if s then
		session = nil
		s.trove:clean()
		ContextBar.hide("mode")
		Bridge.mode:Fire(nil)
	end
end

-- Every mode shares one shape: exit() undoes exactly what enter() and the mode's trove set up.
local function enter(name: string, detail: string?): Session
	exit()
	local s: Session = { name = name, trove = Trove.new(), step = function() end }
	session = s
	Bridge.mode:Fire(name, detail)
	return s
end

-- The player's land from high above, with `margin` chunks around it, for as long as the mode lasts. Returns what looks
-- again once there is more land.
local function fromAbove(s: Session, plot: CFrame, margin: number): (boolean?) -> ()
	local function middle(): (Vector3, Vector2)
		local x1, z1, x2, z2 = Grid.CHUNKS, Grid.CHUNKS, 0, 0
		for key in State.me.land do
			local parts = string.split(key, ",")
			local cx, cz = tonumber(parts[1]) :: number, tonumber(parts[2]) :: number
			x1, z1, x2, z2 = math.min(x1, cx), math.min(z1, cz), math.max(x2, cx + 1), math.max(z2, cz + 1)
		end
		x1, z1 = math.max(0, x1 - margin), math.max(0, z1 - margin)
		x2, z2 = math.min(Grid.CHUNKS, x2 + margin), math.min(Grid.CHUNKS, z2 + margin)
		local side = Game.CHUNK_TILES * Game.TILE
		local at = plot * Vector3.new((x1 + x2) / 2 * side - Grid.HALF, 0, (z1 + z2) / 2 * side - Grid.HALF)
		return at, Vector2.new((x2 - x1) * side, (z2 - z1) * side)
	end
	local function look(glide: boolean?)
		if session ~= s then
			return
		end
		local camera = Workspace.CurrentCamera :: Camera
		local at, size = middle()
		local half = math.tan(math.rad(camera.FieldOfView) / 2)
		local view = camera.ViewportSize
		local far = LAND_ROOM
			* math.max(size.X / 2 / half * view.Y / math.max(1, view.X), size.Y / 2 / half / LAND_TALL)
		-- the bar is at the lower edge, which looks away from the gate: the land goes into what is free above it
		at += plot:VectorToWorldSpace(Vector3.new(0, 0, (1 - LAND_TALL) * half * far))
		if glide then
			CameraController.glide(at)
		else
			CameraController.eagle(at, far)
		end
	end
	local function home(): boolean
		local at = feet()
		return not at or (at - plot.Position).Magnitude <= Grid.HALF * 1.6
	end
	if home() then
		look()
	else
		task.spawn(function() -- the soil is at home; the answer can be faster than the move
			if Net.request("Teleport", "home") then
				local since = os.clock()
				while not home() and os.clock() - since < ARRIVES do
					task.wait()
				end
			end
			look()
		end)
	end
	s.trove:add(Bridge.arrived:Connect(function() -- that takes the view away
		task.defer(look)
	end))
	s.trove:add(function()
		CameraController.eagle(nil)
	end)
	return look
end

---------------------------------------------------------------- placing and moving

local function settle(entry: Pending)
	local i = table.find(pending, entry)
	if i then
		table.remove(pending, i)
		entry.marker:Destroy()
	end
end

-- A request's marker goes once the real building has replicated.
local function settleArrived()
	for _, entry in table.clone(pending) do
		for _, b in State.me.buildings do
			if b.id == entry.id and b.x == entry.x and b.z == entry.z then
				settle(entry)
				break
			end
		end
	end
end

local function pendingCount(id: string): number
	local n = 0
	for _, entry in pending do
		if entry.id == id then
			n += 1
		end
	end
	return n
end

-- Everything standing or about to stand on the plot.
local function occupied(): { [string]: Spot }
	local all: { [string]: Spot } = {}
	for uid, b in State.me.buildings do
		all[uid] = b
	end
	for i, entry in pending do
		all["pending" .. i] = entry
	end
	return all
end

local startLand: (backTo: string?) -> ()
local quickKeys: (def: Types.BuildingDef?) -> { ContextBar.Action }

local function startGhost(name: string, def: Types.BuildingDef, uid: string?)
	local frame = plotFrame()
	if not frame then
		return
	end
	local plot = frame :: CFrame
	local s = enter(name, uid or def.id)
	s.uid = uid
	local moving = if uid then State.me.buildings[uid] else nil
	local ghost = Ghost.new(def, colonyColor(), plot, Workspace)
	s.trove:add(ghost.destroy)
	local outlines = RarityOutlines(Workspace, if uid and View.compact then MARKS_SMALL else MARKS)
	s.trove:add(outlines.destroy)
	local tags: Tags.Tags? = nil
	local _, bulk = ghost.model:GetBoundingBox()
	if uid then
		local made = Tags()
		s.trove:add(made.destroy)
		tags = made
	end
	local reach: Reach.Reach? = nil
	if def.aura then
		local shown = Reach.new(Workspace, false)
		s.trove:add(shown.destroy)
		reach = shown
	end
	local outlinedAt = -math.huge
	local novice = learning() and not uid -- nothing can go wrong with the first buildings
	local born = os.clock()
	BuildingRenderer.showGrid(true)
	s.trove:add(function()
		BuildingRenderer.showGrid(false)
	end)
	if uid then
		BuildingRenderer.setHidden(uid, true)
		s.trove:add(function()
			BuildingRenderer.setHidden(uid, false)
		end)
	end

	local rot = if moving then moving.rot else lastRot
	local x, z = 0, 0
	local busy = false
	local covered: { [number]: boolean } = {}
	local drawn = ""

	local function title(): string
		if uid then
			return "Moving " .. def.name
		end
		local left = (State.me.inventory[def.id] or 0) - pendingCount(def.id)
		return `{def.name}  x{left}`
	end

	-- What no other spot would change.
	local function limited(): string?
		if not uid then
			if def.limit and Economy.placed(State.me, def.id) + pendingCount(def.id) >= def.limit then
				return `Only {def.limit} allowed`
			elseif not Economy.unlocked(State.me, def) then
				return "Learn it in Skills first"
			end
		end
		return nil
	end
	local function problem(): (string?, string?)
		local never = limited()
		if never then
			return never
		end
		return Grid.blocked(Buildings.byId, State.me.land, occupied(), def, x, z, rot, uid)
	end

	local function inTheWay(uid2: string?): string?
		local other = if uid2 then occupied()[uid2] else nil
		return if other then Buildings.get(other.id).name else nil
	end
	local function offerLand()
		Bridge.sound:Fire("error")
		Bridge.ask:Fire({
			title = "No room left!",
			icon = "land",
			text = `Your land has no free spot for {def.name}. Buy more land, or stash something you don't need.`,
			yes = "More Land",
			no = "Not now",
			onYes = function()
				startLand(if uid then nil else def.id)
			end,
		})
	end
	local said = ""
	local go = if uid then "Move here" else "Place"
	local function draw()
		local key = `{x},{z},{rot}`
		if key ~= drawn then
			drawn = key
			ghost.place(x, z, rot, function(tx, tz)
				return not covered[tx * TILES + tz] and Grid.onLand(State.me.land, tx, tz, 1, 1)
			end, problem() == nil)
			outlinedAt = -math.huge
			local reason, there = problem()
			local name = inTheWay(there)
			local text = if name
				then `{def.name}: {name} is in the way`
				elseif reason == "Outside your land" then `{def.name}: not your land`
				else title()
			if text ~= said then
				said = text
				ContextBar.setTitle("mode", text)
				if not novice then
					local moves = reason ~= nil and reason ~= limited()
					ContextBar.setAction("mode", "confirm", if moves then "Free spot" else go)
				end
			end
		end
	end
	local function recheck()
		covered = {}
		for key, b in occupied() do
			local other = Buildings.byId[b.id]
			if key ~= uid and other then
				local w, d = Grid.footprint(other, b.rot)
				for tx = b.x, b.x + w - 1 do
					for tz = b.z, b.z + d - 1 do
						covered[tx * TILES + tz] = true
					end
				end
			end
		end
		drawn, said = "", ""
	end

	local function set(nx: number, nz: number)
		local w, d = Grid.footprint(def, rot)
		x, z = math.clamp(nx, 0, TILES - w), math.clamp(nz, 0, TILES - d)
	end
	-- To the nearest place where it can stand, turned if it only fits that way; false when there is none.
	local function snap(): boolean
		for _, turn in { rot, (rot + 1) % 4 } do
			local nx, nz =
				Grid.nearestFree(Buildings.byId, State.me.land, occupied(), def, x, z, turn, TILES, uid)
			if nx and nz then
				x, z, rot = nx, nz, turn
				return true
			end
		end
		return false
	end
	local asked = ""
	local kept: string? = nil -- the tile that was pointed at when it was moved to a free spot; it stays until that changes
	local function aim(ray: Ray)
		local ground = Pointer.ground(ray)
		if not ground then
			return
		end
		local tx, tz = Grid.tileAt(def, rot, plot:PointToObjectSpace(ground))
		if not novice then
			if kept ~= `{tx},{tz}` then
				kept = nil
				set(tx, tz)
			end
		elseif asked ~= `{tx},{tz}` then
			asked = `{tx},{tz}`
			set(tx, tz)
			snap()
		end
	end

	if moving then
		x, z = moving.x, moving.z
	else
		local camera = Workspace.CurrentCamera :: Camera
		local size = camera.ViewportSize
		local ground = Pointer.ground(camera:ViewportPointToRay(size.X / 2, size.Y / 2))
		local start = if ground then plot:PointToObjectSpace(ground) else Vector3.new(0, 0, -Grid.HALF / 2)
		if novice then
			-- a beginner's first buildings stand where they can be seen and tapped from the gate, unless they look elsewhere
			local _, seen = camera:WorldToViewportPoint(plot * GATE)
			local inside = math.max(math.abs(start.X), math.abs(start.Z)) < Grid.HALF
			start = if seen or not inside then GATE else start
		end
		set(Grid.tileAt(def, rot, start))
		if not snap() then -- with a mouse it is there until that moves
			offerLand()
		end
	end

	if novice then
		s.spot = (plot * Grid.localCFrame(def, x, z, rot)).Position
	end

	-- With no pointer to follow, step to a free neighbour so tapping Place again keeps working.
	local function advance()
		local w, d = Grid.footprint(def, rot)
		for _, step in { { w, 0 }, { -w, 0 }, { 0, d }, { 0, -d } } do
			local nx, nz = x + step[1], z + step[2]
			if not Grid.blocked(Buildings.byId, State.me.land, occupied(), def, nx, nz, rot) then
				x, z = nx, nz
				return
			end
		end
		snap()
	end

	local function sendPlace()
		local entry: Pending = {
			id = def.id,
			x = x,
			z = z,
			rot = rot,
			marker = ghost.freeze(Workspace),
		}
		table.insert(pending, entry)
		Bridge.sound:Fire("place")
		if def.id == "granary" then
			Bridge.sound:Fire("granary")
		end
		task.delay(PLACE_TIMEOUT, settle, entry)
		task.spawn(function()
			local ok, reason = Net.request("Place", entry.id, entry.x, entry.z, entry.rot)
			if not ok then
				settle(entry)
				scold(explain(tostring(reason)))
				if session == s then
					recheck()
				end
			end
		end)
		-- one building at a time while learning: the tutorial has something to say after each
		if learning() or (State.me.inventory[def.id] or 0) - pendingCount(def.id) <= 0 then
			exit()
		else
			recheck()
			if Pointer.kind() ~= "mouse" then
				advance()
			end
		end
	end

	local function sendMove(id: string)
		if moving and moving.x == x and moving.z == z and moving.rot == rot then
			exit()
			return
		end
		busy = true
		local tx, tz, trot = x, z, rot
		task.spawn(function()
			local ok, reason = Net.request("Move", id, tx, tz, trot)
			if ok then
				Bridge.sound:Fire("place")
				-- keep the original hidden until its new position has replicated
				local waited = 0
				while waited < 1 and session == s do
					local b = State.me.buildings[id]
					if not b or (b.x == tx and b.z == tz and b.rot == trot) then
						break
					end
					waited += task.wait()
				end
				if session == s then
					exit()
				end
			else
				busy = false
				scold(explain(tostring(reason)))
			end
		end)
	end

	local function confirm()
		if busy then
			return
		end
		if novice and os.clock() - born < Facts.READ then
			return -- the button is not lit yet, and this may be a key
		elseif novice and problem() then
			snap()
		end
		local reason, there = problem()
		local free = reason and (there or Pointer.kind() == "touch") and reason ~= limited()
		if free and snap() then
			local ground = if Pointer.kind() == "touch" then nil else Pointer.ground(Pointer.ray())
			if ground then
				local tx, tz = Grid.tileAt(def, rot, plot:PointToObjectSpace(ground))
				kept = `{tx},{tz}`
				Bridge.toast:Fire("info", `{inTheWay(there)} is in the way. This is the nearest free spot!`)
			end
			Bridge.sound:Fire("click")
		elseif free or reason and there then
			offerLand()
		elseif reason then
			scold(explain(reason, inTheWay(there)))
		elseif uid then
			sendMove(uid)
		elseif novice then
			sendPlace()
		else
			Crew.ask(def, 1, "Place anyway", function()
				if session == s and not problem() then
					sendPlace()
				end
			end)
		end
	end
	s.confirm = confirm
	s.rotate = if novice
		then nil
		else function()
			-- turn about the middle of the footprint
			local w, d = Grid.footprint(def, rot)
			rot = (rot + 1) % 4
			lastRot = rot
			local w2, d2 = Grid.footprint(def, rot)
			set(math.round(x + (w - w2) / 2), math.round(z + (d - d2) / 2))
			Bridge.sound:Fire("click")
			Bridge.did:Fire("rotate")
		end
	s.step = function(dt)
		-- a beginner's stays where it was put until they click another spot
		if not busy and Pointer.kind() ~= "touch" and not (novice and Pointer.kind() == "mouse") then
			aim(Pointer.ray())
		end
		draw()
		ghost.step(dt)
		local at = plot * Grid.localCFrame(def, x, z, rot)
		if novice then
			s.spot = at.Position
		end
		if tags then
			tags.carry(def, at, bulk.Y)
		end
		if os.clock() - outlinedAt >= OUTLINE_EVERY then
			outlinedAt = os.clock()
			if tags then
				tags.update(BuildingRenderer.mine(), nil)
			end
			outlines.update(BuildingRenderer.mine(), at.Position)
			if reach then
				reach.show(
					{ id = def.id, x = x, z = z, rot = rot },
					at,
					State.me.buildings,
					BuildingRenderer.mine()
				)
			end
		end
	end
	s.tap = function(ray)
		if not busy then
			aim(ray)
		end
		if novice then
			Bridge.sound:Fire("click") -- only its button builds a beginner's
		elseif Pointer.kind() ~= "touch" then -- a finger covers what it taps, so touch confirms with the button
			confirm()
		end
	end

	s.land = if novice
		then nil
		else function()
			startLand(if uid then nil else def.id)
		end

	local finger: InputObject? = nil
	s.drag = function(input, began)
		if novice then
			-- a tap counts wherever it lands, on the ghost and on the thumbstick's side too, which would keep it to itself
			if began then
				presses[input] = { at = os.clock(), position = input.Position }
			end
			return false
		end
		if began then
			local ground = Pointer.ground(Pointer.rayAt(input.Position))
			if not ground or finger then
				return false
			end
			local p = plot:PointToObjectSpace(ground)
			local w, d = Grid.footprint(def, rot)
			local tx, tz = (p.X + Grid.HALF) / Game.TILE, (p.Z + Grid.HALF) / Game.TILE
			if tx < x - 2 or tz < z - 2 or tx > x + w + 2 or tz > z + d + 2 then
				return false
			end
			finger = input
			return true
		end
		if input ~= finger then
			return false
		end
		if input.UserInputState == Enum.UserInputState.Change then
			if not busy then
				aim(Pointer.rayAt(input.Position - Vector3.new(0, FINGER, 0)))
			end
		else
			finger = nil
		end
		return true
	end

	local actions: { ContextBar.Action } = if novice
		then {
			{
				text = "Build!",
				pad = "A",
				tone = "leaf",
				mark = "confirm",
				big = true,
				wait = Facts.READ,
				run = confirm,
			},
		}
		else {
			{
				text = go,
				noMouse = true,
				pad = "A",
				tone = "leaf",
				mark = "confirm",
				run = confirm,
			},
			{ text = "Rotate", key = "R", pad = "X", tone = "dew", run = s.rotate :: any },
			{ text = "Cancel", key = "Q", pad = "B", tone = "berry", run = exit },
		}
	if not novice then -- one thing at a time while learning
		table.insert(
			actions,
			3,
			{ text = "More Land", key = "G", pad = "Y", tone = "dew", run = s.land :: any }
		)
	end
	if uid then
		for i, action in quickKeys(def) do
			table.insert(actions, 2 + i, action)
		end
	end
	-- A finger has no pointer to look around with, and the avatar's view hides the land behind the buildings.
	local above = not novice and Pointer.kind() == "touch"
	if above then
		fromAbove(s, plot, 0)
	end
	ContextBar.show("mode", title(), actions, novice or above, if novice then nil else def.rarity)
	for _, path in { "me.buildings", "me.land", "me.inventory" } do
		s.trove:add(State.observe(path, function()
			if uid and not State.me.buildings[uid] then
				exit()
			elseif not uid and (State.me.inventory[def.id] or 0) <= 0 then
				exit()
			else
				recheck()
			end
		end))
	end
end

---------------------------------------------------------------- land

-- `backTo`: the building that was being placed; Done picks it up again.
startLand = function(backTo)
	local frame = plotFrame()
	if not frame then
		return
	end
	local plot = frame :: CFrame
	local s = enter("land")
	-- every patch for sale is in view, on a tall phone too, with nothing of the screen over it
	local look = fromAbove(s, plot, 1)
	local function done()
		exit()
		if backTo and (State.me.inventory[backTo] or 0) - pendingCount(backTo) > 0 then
			startGhost("place", Buildings.get(backTo))
		end
	end
	s.cancel = done
	local plates = LandPlates(plot, Workspace)
	s.trove:add(plates.destroy)
	local function price(): number
		return Grid.chunkPrice(State.me.land, State.me.derived.landMult)
	end
	local function chunkAt(ray: Ray): (number, number)
		local ground = Pointer.ground(ray)
		if not ground then
			return -1, -1
		end
		local p = plot:PointToObjectSpace(ground)
		local side = Game.CHUNK_TILES * Game.TILE
		return (p.X + Grid.HALF) // side, (p.Z + Grid.HALF) // side
	end
	local affordable: boolean? = nil
	local function refresh()
		affordable = State.me.sugar >= price()
		plates.refresh(State.me.land, price(), State.me.sugar)
		ContextBar.setTitle(
			"mode",
			if affordable
				then `Tap a green patch to buy it. You have {Format.short(State.me.sugar)} Sugar`
				else `Land costs {Format.short(price())} Sugar. You have {Format.short(State.me.sugar)}`
		)
	end
	s.trove:add(State.observe("me.land", function()
		refresh()
		look(true)
	end))
	s.trove:add(State.observe("me.derived.landMult", refresh))
	s.trove:add(State.observe("me.sugar", function()
		if (State.me.sugar >= price()) ~= affordable then
			refresh()
		end
	end))
	s.step = function()
		if Pointer.kind() ~= "touch" then
			local cx, cz = chunkAt(Pointer.ray())
			plates.hover(if Grid.canBuyChunk(State.me.land, cx, cz) then `{cx},{cz}` else nil)
		end
	end
	s.tap = function(ray)
		local cx, cz = chunkAt(ray)
		if Grid.canBuyChunk(State.me.land, cx, cz) then
			plates.hover(`{cx},{cz}`)
			Bridge.sound:Fire("click")
			Bridge.landTapped:Fire(cx, cz, price())
		end
	end
	ContextBar.show("mode", "Pick a green patch to buy more land", {
		{ text = "Done", key = "Q", pad = "B", tone = "berry", run = done },
	}, true)
	refresh()
end

---------------------------------------------------------------- picking

local outline: Highlight? = nil
local outlined: string? = nil
local reached: Reach.Reach? = nil

-- Rim light on the hovered or selected building.
local function mark(uid: string?)
	local model = if uid then BuildingRenderer.modelOf(uid) else nil
	if not uid or not model then
		if outline then
			outline:Destroy()
		end
		outline, outlined = nil, nil
		return
	end
	if not outline then
		local h = Instance.new("Highlight")
		h.FillColor = Color3.fromRGB(255, 226, 130)
		h.FillTransparency = 0.8
		h.OutlineColor = Color3.fromRGB(255, 250, 225)
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = Workspace
		outline = h
	end
	if outline and (outline.Adornee :: any) ~= model then
		outline.Adornee = model
	end
	outlined = uid
end

local function onSelected(uid: string?)
	selected = uid
	mark(uid)
end

-- How far a building with an aura reaches, while the mouse is over it or it is selected.
local function showReach()
	local uid: string? = nil
	if (not session or session.name == "hammer") and not Stores.covered() then
		local function has(id: string?): boolean
			local v = if id then BuildingRenderer.view(id) else nil
			return v ~= nil and v.def.aura ~= nil
		end
		local over = if Pointer.kind() == "mouse" then BuildingRenderer.pick(Pointer.ray()) else nil
		uid = if has(over) then over elseif has(selected) then selected else nil
	end
	local v = if uid then BuildingRenderer.view(uid) else nil
	local b = if uid then State.me.buildings[uid] else nil
	if v and b then
		if not reached then
			Bridge.did:Fire("reach")
		end
		local r = reached or Reach.new(Workspace, true)
		reached = r
		r.show(b, v.cframe, State.me.buildings, BuildingRenderer.mine())
	elseif reached then
		reached.destroy()
		reached = nil
	end
end

local function pick(ray: Ray)
	local uid = BuildingRenderer.pick(ray)
	if uid then
		Bridge.sound:Fire("click")
		local v = BuildingRenderer.view(uid)
		if
			v
			and v.def.material
			and v.built
			and Production.stored(State.me.buildings[uid], State.me.derived.output[uid], Clock.now()) >= 1
		then
			Stores.collect(v) -- one tap gathers, whatever else it opens
		end
		Bridge.selected:Fire(uid)
	elseif selected then
		Bridge.selected:Fire(nil)
	end
	return uid
end

local function tapWorld(ray: Ray)
	if pick(ray) or not CameraController.isOverhead() then
		return
	end
	local ground = Pointer.ground(ray)
	if not ground then
		return
	end
	for _, def in Territories.list do
		if (def.position - ground).Magnitude <= def.radius then
			Bridge.sound:Fire("click")
			Bridge.territoryTapped:Fire(def.id)
			return
		end
	end
	local none: { [string]: Types.EventOutpost } = {}
	for id, camp in State.world.event.outposts or none do
		if (Vector3.new(camp.x, 0, camp.z) - ground).Magnitude <= camp.radius then
			Bridge.sound:Fire("click")
			Bridge.territoryTapped:Fire(id)
			return
		end
	end
end

-- Looks like building does: the grid, every building in the colour of its rarity, and a plate that says what it is.
local function startHammer()
	local s = enter("hammer")
	local outlines = RarityOutlines(Workspace, if View.compact then MARKS_SMALL else MARKS)
	s.trove:add(outlines.destroy)
	local tags = Tags()
	s.trove:add(tags.destroy)
	BuildingRenderer.showGrid(true)
	s.trove:add(function()
		BuildingRenderer.showGrid(false)
	end)
	local lookedAt = -math.huge
	s.tap = pick
	s.step = function()
		local over = if Pointer.kind() == "touch" then nil else BuildingRenderer.pick(Pointer.ray())
		local focus = over or selected
		if Pointer.kind() ~= "touch" then
			mark(focus)
		end
		if os.clock() - lookedAt >= OUTLINE_EVERY then
			lookedAt = os.clock()
			local views = BuildingRenderer.mine()
			local v = if focus then views[focus] else nil
			local near = if v then v.cframe.Position else feet() or GATE
			outlines.update(views, near, focus)
			tags.update(views, focus)
		end
	end
	s.trove:add(function()
		mark(selected)
	end)
	local actions = quickKeys(nil)
	table.insert(actions, { text = "Done", key = "Q", pad = "B", tone = "berry", run = exit })
	ContextBar.show("mode", "Tap a building to manage it", actions)
end

---------------------------------------------------------------- quick keys

-- Move, stash or sell the building being moved, open, or under the mouse. Selling a dear one opens the question; a cheap
-- one takes a second press, and so does stashing something that is half dug.
function PlacementController.quick(what: string)
	if not State.ready or Stores.covered() then
		return
	end
	local s = session
	local uid: string? = nil
	if s and s.name == "move" then
		uid = s.uid
	elseif not s or s.name == "hammer" then
		uid = selected or (if Pointer.kind() == "mouse" then BuildingRenderer.pick(Pointer.ray()) else nil)
	end
	local b = if uid then State.me.buildings[uid] else nil
	if not uid or not b then
		return
	end
	local id, def = uid, Buildings.get(b.id)
	Bridge.did:Fire("quick")
	if what == "move" then
		if not s or s.name ~= "move" then
			Bridge.selected:Fire(nil)
			Bridge.move:Fire(id)
		end
		return
	elseif Facts.tutorial(State.me, State.world, BuildingRenderer.mySlot()) then
		scold("Finish the tutorial first")
		return
	end
	if what == "sell" and def.keep then
		scold("There is only one of these. Stash it instead!")
		return
	end
	local dear = what == "sell" and Facts.dear(State.me, def, 1)
	local again = if what == "sell"
		then not dear and Selling.asks(def, 1, true)
		else Digging.precious(b, def, Clock.now())
	if again then
		local first = armed
		if not first or first.uid ~= id or first.what ~= what or os.clock() - first.at > SURE then
			armed = { uid = id, what = what :: string, at = os.clock() }
			mark(id)
			Bridge.sound:Fire("click")
			Bridge.toast:Fire(
				"info",
				if what == "sell"
					then `Press X again to lose your {def.name} for {Facts.payback(def, 1)}`
					else "Press C again to stash it. Digging starts over next time"
			)
			return
		end
	end
	armed = nil
	local stashed = Facts.stashed(def, b)
	local function go()
		local ok, reason = Net.request(if what == "sell" then "SellBuilding" else "PickUp", id)
		if not ok then
			scold(tostring(reason))
			return
		end
		if s and session == s and s.name == "move" then
			exit()
		end
		if what == "sell" then
			Bridge.sound:Fire("sell")
			Bridge.toast:Fire("reward", Facts.removed(def.name, def, 1))
		else
			Bridge.sound:Fire("place")
			Bridge.toast:Fire("good", stashed)
		end
	end
	if dear then
		Selling.ask(def, 1, true, function()
			task.spawn(go)
		end)
	else
		task.spawn(go)
	end
end

-- `moved` = the building being moved, so there is nothing to move and the price is known.
quickKeys = function(moved)
	local list: { ContextBar.Action } = {}
	for _, key in { { "Move", "F", "dew" }, { "Stash", "C", "bark" }, { "Remove", "X", "berry" } } do
		if not moved or key[1] ~= "Move" then
			local function run()
				PlacementController.quick(if key[1] == "Remove" then "sell" else key[1]:lower())
			end
			local text = if moved and key[1] == "Remove" then Facts.removes(moved, 1) else key[1]
			table.insert(list, { text = text, key = key[2], tone = key[3], mouseOnly = true, run = run })
		end
	end
	return list
end

---------------------------------------------------------------- input

local function onAction(
	name: string,
	state: Enum.UserInputState,
	input: InputObject
): Enum.ContextActionResult
	local s = session
	if not s then
		return Enum.ContextActionResult.Pass
	end
	if name == "WorldTouch" then
		local grabbed = s.drag ~= nil and (s.drag :: any)(input, state == Enum.UserInputState.Begin)
		return if grabbed then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end
	if
		(name == "WorldRotate" and not s.rotate)
		or (name == "WorldLand" and not s.land)
		or (name == "WorldConfirm" and not s.tap)
	then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		if name == "WorldCancel" then
			(s.cancel or exit)()
		elseif name == "WorldLand" and s.land then
			s.land()
		elseif name == "WorldRotate" and s.rotate then
			s.rotate()
		elseif name == "WorldConfirm" and s.name == "place" and s.confirm and learning() then
			s.confirm() -- the same as Build!
		elseif name == "WorldConfirm" and s.tap then
			s.tap(Pointer.ray())
		end
	end
	return Enum.ContextActionResult.Sink
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function onTap(input: InputObject)
	local ray = Pointer.rayAt(input.Position)
	local s = session
	if s then
		if s.tap then
			s.tap(ray)
		end
	else
		tapWorld(ray)
	end
end

-- For a mode that lives elsewhere: it shares the taps, the keys and the ways out of the others. Bridge.cancel ends it.
function PlacementController.enter(name: string, detail: string?): Session
	return enter(name, detail)
end

function PlacementController.mode(): string?
	return if session then session.name else nil
end

-- Puts a building into the player's hand without a word, for the tutorial. Not while one is on its way to the server.
function PlacementController.hand(id: string)
	local def = Buildings.byId[id]
	if State.ready and def and not session and #pending == 0 and (State.me.inventory[id] or 0) > 0 then
		startGhost("place", def, nil)
	end
end

-- Where that building is now.
function PlacementController.spot(): Vector3?
	return if session then session.spot else nil
end

function PlacementController.Init()
	Bridge.place:Connect(function(id)
		local def = Buildings.byId[id]
		if not State.ready or not def then
			return
		elseif (State.me.inventory[id] or 0) - pendingCount(id) <= 0 then
			scold("You have none left. Buy more at the Market Log.")
			return
		end
		startGhost("place", def, nil)
	end)
	Bridge.move:Connect(function(uid)
		local b = if State.ready then State.me.buildings[uid] else nil
		if b then
			startGhost("move", Buildings.get(b.id), uid)
		end
	end)
	Bridge.buyLand:Connect(function()
		if State.ready then
			startLand(nil)
		end
	end)
	Bridge.hammer:Connect(function(on)
		if on then
			startHammer()
		elseif session and session.name == "hammer" then
			exit()
		end
	end)
	Bridge.cancel:Connect(exit)
	Bridge.open:Connect(function(screen, detail)
		if
			screen
			and session
			and (
				session.name == "place"
				or session.name == "move"
				or session.name == "spell"
				or session.name == "watch" and detail ~= "spells" -- the choice of spells lies over it
			)
		then
			exit()
		end
	end)
	Bridge.selected:Connect(onSelected)
	Bridge.mode:Connect(function(mode)
		-- the session is live exactly while its keys are bound
		for _, name in { "WorldCancel", "WorldRotate", "WorldLand", "WorldConfirm", "WorldTouch" } do
			ContextActionService:UnbindAction(name)
		end
		if mode then
			local function bind(name: string, ...: any)
				ContextActionService:BindActionAtPriority(name, onAction, false, PRIORITY, ...)
			end
			bind("WorldCancel", Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
			bind("WorldRotate", Enum.KeyCode.R, Enum.KeyCode.ButtonX)
			bind("WorldLand", Enum.KeyCode.G, Enum.KeyCode.ButtonY)
			bind("WorldConfirm", Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
			bind("WorldTouch", Enum.UserInputType.Touch)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape then
			exit() -- the Roblox menu always claims Escape, so it arrives as processed
		elseif not processed and isPointer(input) and not Tap.echo(input) then
			presses[input] = { at = os.clock(), position = input.Position }
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local press = presses[input]
		presses[input] = nil
		local slow = session ~= nil and session.name == "place" and learning()
		if
			press
			and os.clock() - press.at <= (if slow then SLOW_TIME else TAP_TIME)
			and (input.Position - press.position).Magnitude <= (if slow then SLOW_SLOP else TAP_SLOP)
		then
			onTap(input)
		end
	end)
end

function PlacementController.Start()
	State.observe("me.buildings", function()
		settleArrived()
		if selected and not State.me.buildings[selected] then
			Bridge.selected:Fire(nil)
		end
	end)
	local sign = LandSign(Workspace, function(cx, cz)
		Bridge.sound:Fire("click")
		Bridge.landTapped:Fire(cx, cz, Grid.chunkPrice(State.me.land, State.me.derived.landMult), true)
	end)
	local signIn, reachIn = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local s = session
		signIn -= dt
		reachIn -= dt
		if reachIn <= 0 and State.ready then
			reachIn = REACH_EVERY
			showReach()
		end
		if signIn <= 0 and State.ready then
			signIn = SIGN_EVERY
			local quiet = s ~= nil
				or CameraController.isOverhead()
				or Facts.tutorial(State.me, State.world, BuildingRenderer.mySlot()) ~= nil
			sign.update(
				plotFrame(),
				if quiet then nil else feet(),
				State.me.land,
				Grid.chunkPrice(State.me.land, State.me.derived.landMult),
				State.me.sugar
			)
		end
		if s then
			s.step(dt)
			ContextBar.step()
		elseif outlined then
			mark(selected) -- follows model rebuilds, e.g. when a dig finishes while selected
		end
	end)
	local player = Players.LocalPlayer :: Player
	player.CharacterRemoving:Connect(exit)
end
return PlacementController
