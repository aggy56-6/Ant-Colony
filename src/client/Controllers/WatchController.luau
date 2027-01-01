--!strict
-- Watching an army: the view from above that spells are aimed from, but it goes where the soldiers go. A mode of
-- PlacementController's, so a window, a film or the fall of the avatar end it, and its trove gives everything back. Spells
-- are SpellController's: it takes over the view where the army is and hands it back here afterwards.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Lineup = require(Shared.Logic.Lineup)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)
local March = require(Client.UI.March)
local Motion = require(Client.UI.Motion)
local ContextBar = require(Client.World.ContextBar)
local CameraController = require(script.Parent.CameraController)
local PlacementController = require(script.Parent.PlacementController)
local UnitRenderer = require(script.Parent.UnitRenderer)

local PRIORITY = 3300 -- above the keys every mode has
local LOOK_EVERY = 0.25 -- seconds between two looks at who belongs to the group, and what it does
local START, FIRST = 170, 75 -- studs from the soldiers at first; for the first army of all
local EASE = 3 -- how fast the middle follows the group, per second
local CELL = 24 -- studs; soldiers in neighbouring squares are one group
local LOYAL = 1.5 -- how much bigger another group must be before the view goes there
local NEAR_GROUP = 40 -- studs from the last middle that still count as the same group
local HOME = Game.PLOT_TILES * Game.TILE / 2 + 6 -- from the middle of the plot to just outside
local SPREAD = 12 -- studs around a place that soldiers there may stand
local CLOSE = 22 -- studs at which enemies on the way mean a fight
local STEADY = 2 -- seconds a word about who is winning stays at least
local CLOSE_CALL = 0.75 -- one side has so much less strength than the other: then it is no longer close
local LAST = 2.5 -- seconds the last line stays
local MOST_ARMIES = 4
-- The first army of all runs to a camp close by. The view goes there ahead of it, so that the fight is seen whole, in the
-- middle of what the card at the top and the buttons at the bottom leave.
local AHEAD, THERE = 90, 40 -- studs from the camp where the view begins to turn to it, and has arrived
local CENTRE = 0.47 -- how far down the screen that middle is

local WatchController = {}
type Unit = UnitRenderer.Unit
type Group = { members: { Unit }, middle: Vector3, away: boolean }
type Watch = { army: string, at: () -> Vector3 }
local watching: Watch? = nil
local fighting = false

local function plot(): CFrame?
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	return if slot then Territories.plotCFrame(tonumber(slot) :: number) else nil
end

local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

---------------------------------------------------------------- who is in it

local function goal(key: string): Facts.Target?
	local army = State.me.armies[key]
	local id = army and army.target
	return if id then Facts.target(State.world, id) else nil
end

-- The biggest bunch of them. Whoever hatches at home does not count while others are out.
local function group(list: { Unit }, home: CFrame, last: Vector3?): Group?
	local out: { Unit } = {}
	for _, u in list do
		local p = home:PointToObjectSpace(u.position)
		if math.max(math.abs(p.X), math.abs(p.Z)) > HOME then
			table.insert(out, u)
		end
	end
	local away = #out > 0
	local from: { Unit } = if away then out else list
	if #from == 0 then
		return nil
	end
	local cells: { [string]: { Unit } } = {}
	local spots: { [string]: Vector3 } = {}
	for _, u in from do
		local x, z = u.position.X // CELL, u.position.Z // CELL
		local name = `{x},{z}`
		local cell = cells[name]
		if not cell then
			cell = {}
			cells[name], spots[name] = cell, Vector3.new(x, 0, z)
		end
		table.insert(cell, u)
	end
	local best: { Unit }, most = {}, -1
	for name, spot in spots do
		local bunch: { Unit } = {}
		for dx = -1, 1 do
			for dz = -1, 1 do
				local cell: { Unit } = cells[`{spot.X + dx},{spot.Z + dz}`] or {}
				for _, u in cell do
					table.insert(bunch, u)
				end
			end
		end
		local at = (spot + Vector3.new(0.5, 0, 0.5)) * CELL
		local worth = #bunch + #cells[name] / 1000
		if last and (at - last).Magnitude < NEAR_GROUP then
			worth *= LOYAL
		end
		if worth > most then
			best, most = bunch, worth
		end
	end
	local sum = Vector3.zero
	for _, u in best do
		sum += flat(u.position)
	end
	return { members = best, middle = sum / #best, away = away }
end

local function living(key: string): number
	return #UnitRenderer.own(key)
end

-- The army that is under way, or else the first with soldiers.
local function choose(): string?
	local first: string? = nil
	for i = 1, MOST_ARMIES do
		local key = tostring(i)
		if State.me.armies[key] and living(key) > 0 then
			if State.me.armies[key].target then
				return key
			end
			first = first or key
		end
	end
	return first
end

local function nextArmy(key: string): string?
	local now = tonumber(key) or 1
	for step = 1, MOST_ARMIES - 1 do
		local other = tostring((now - 1 + step) % MOST_ARMIES + 1)
		if State.me.armies[other] and living(other) > 0 then
			return other
		end
	end
	return nil
end

---------------------------------------------------------------- what it does

local function some(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

local function enemies(at: Vector3, radius: number): number
	local n = 0
	for _, nid in UnitRenderer.near(at, radius) do
		if UnitRenderer.side(nid) == "enemy" then
			n += 1
		end
	end
	return n
end

-- Who has the upper hand there, by what stands at the place right now. Against a garrison far too strong for the colony
-- the first bugs that fall prove nothing: more of them come than it can beat.
local said, saidAt = "", 0
local function verdict(at: Vector3, radius: number, target: Facts.Target?): string
	if Calm.learning() or target and target.id == March.BOSS_PLACE and State.world.boss then
		return "" -- the first camp cannot be lost, and nobody has to beat a boss alone
	elseif os.clock() - saidAt < STEADY then
		return said
	end
	local ours, theirs = 0, 0
	for _, nid in UnitRenderer.near(at, radius) do
		local u = UnitRenderer.get(nid)
		if u and UnitRenderer.side(nid) == "enemy" then
			theirs += Lineup.power(u.def)
		elseif u then
			ours += Lineup.power(u.def)
		end
	end
	local land = if target then State.world.territories[target.id] else nil
	local wild = target and target.kind and target.kind.kind ~= "Home" and land and not land.owner
	local hard = wild and Facts.odds(State.me, (target :: any).kind, (land :: any).guards).level == "bad"
	local text = if ours == 0 or ours < theirs * CLOSE_CALL
		then " You are losing!"
		elseif hard and theirs > 0 then " It could go either way!"
		elseif hard then " More bugs are coming!"
		elseif ours * CLOSE_CALL > theirs then " You are winning!"
		else " It could go either way!"
	if text ~= said then
		said, saidAt = text, os.clock()
	end
	return text
end

local function news(key: string, g: Group): string
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	local target = goal(key)
	local def = if target then Territories.byId[target.id] else nil
	local radius = (if def then def.radius else 30) + SPREAD
	local there = target ~= nil and (g.middle - flat(target.position)).Magnitude <= radius
	local land = if target and there then State.world.territories[target.id] else nil
	local foes =
		enemies(if there and target then target.position else g.middle, if there then radius else CLOSE)
	-- between two bugs of the same place it is still that fight
	fighting = g.away and (foes > 0 or there and fighting)
	if foes > 0 and g.away then
		local wild = land ~= nil and land.owner == nil and def ~= nil and def.kind ~= "Home"
		local at = if there and target then target.position else g.middle
		return `Fighting! {if wild then some(foes, "bug", "bugs") else some(foes, "enemy", "enemies")} left.{verdict(
			at,
			if there then radius else CLOSE,
			if there then target else nil
		)}`
	elseif not target then
		return if g.away then "Walking home" else "At home, waiting for your orders"
	elseif not there then
		-- the first ones may be at it while the rest, or the newly hatched, are still on their way
		local ahead = State.world.territories[target.id]
		if ahead and ahead.owner == me then
			return if ahead.capturer and ahead.capturer ~= me
				then `They are taking {target.name} back!`
				else `You hold {target.name}. More ants are coming!`
		elseif ahead and ahead.capturer == me and ahead.progress > 0 then
			return `Flag at {target.name}: {math.floor(ahead.progress * 100)}%.{verdict(
				flat(target.position),
				radius,
				target
			)}`
		end
		return `Marching to {target.name}`
	elseif land and land.capturer == me and land.owner ~= me and land.progress > 0 then
		return `Your flag goes up: {math.floor(land.progress * 100)}%`
	elseif land and land.owner == me then
		return `Guarding {target.name}`
	end
	return `At {target.name}`
end

---------------------------------------------------------------- the mode

local function leave()
	Bridge.cancel:Fire()
end

-- What the middle of the view is on, for soldiers there.
local function framed(key: string, soldiers: Vector3): Vector3
	if not Calm.learning() then
		return soldiers
	end
	local target = goal(key)
	local at = soldiers
	if target then
		local camp = flat(target.position)
		local far = (camp - soldiers).Magnitude
		at = soldiers:Lerp(camp, math.clamp((AHEAD - far) / (AHEAD - THERE), 0, 1))
	end
	local camera = Workspace.CurrentCamera :: Camera
	local up = flat(camera.CFrame.UpVector)
	local open = 2 * math.tan(math.rad(camera.FieldOfView) / 2) * (CameraController.zoom() or FIRST)
	return if up.Magnitude > 0.1 then at - up.Unit * (0.5 - CENTRE) * open else at
end

-- A single queen casts at once; of several the player picks one in the window they know, over the view.
local function spell()
	local crowned: { string } = {}
	for _, id in State.me.queens.equipped do
		if Spells.byQueen[id] then
			table.insert(crowned, id)
		end
	end
	local problem = if #crowned == 0
		then "Crown a queen first. Queens cast spells!"
		else Facts.spellTrouble(State.me, crowned[1], Clock.now())
	if problem then
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("bad", problem)
	elseif #crowned == 1 then
		Bridge.aim:Fire(crowned[1])
	else
		Bridge.sound:Fire("click")
		Bridge.open:Fire("colony", "spells")
	end
end

function WatchController.watch(wanted: string?, zoom: number?)
	local home = plot()
	if not State.ready or Calm.away or not home or not (Players.LocalPlayer :: Player).Character then
		return
	end
	local key = if wanted and State.me.armies[wanted] and living(wanted) > 0 then wanted else choose()
	local now = if key then group(UnitRenderer.own(key), home, nil) else nil
	if not key or not now then
		local barracks = false
		for i = 1, MOST_ARMIES do
			barracks = barracks or Facts.squad(State.me, tostring(i)) > 0
		end
		Bridge.sound:Fire("error")
		Bridge.toast:Fire(
			"bad",
			if barracks
				then "No soldiers right now. New ones hatch soon!"
				else "You have no soldiers yet. Dig a Soldier Den!"
		)
		return
	end
	if not zoom then
		Bridge.open:Fire(nil)
		Bridge.selected:Fire(nil)
	end
	local s = PlacementController.enter("watch", key)
	local members, middle = now.members, now.middle
	local mine: Watch = {
		army = key,
		at = function()
			return middle
		end,
	}
	watching, fighting = mine, false
	CameraController.eagle(framed(key, middle), zoom or (if Calm.learning() then FIRST else START))
	GuiService.SelectedObject = nil :: any -- the button that was pressed is gone, or a gamepad would go on in it
	s.trove:add(function()
		if watching == mine then
			watching = nil
		end
		CameraController.eagle(nil)
	end)
	local been = now.away -- it left home: once it is back without an order there is nothing more to see
	local over: number? = nil
	local covered = false
	local buttons = ""
	local since = LOOK_EVERY

	local function retreat()
		if goal(key) and not over then
			Actions.send(nil, nil, "SendArmy", key)
			Bridge.sound:Fire("travel")
		end
	end
	local function switch()
		local other = nextArmy(key)
		if other then
			Bridge.sound:Fire("click")
			WatchController.watch(other, CameraController.zoom())
		end
	end
	local function bar(text: string, count: string)
		local plain = over ~= nil or Calm.learning() -- in the tutorial there is only the way back
		local target, other = goal(key) ~= nil and not plain, nextArmy(key) ~= nil and not plain
		local kind = `{target}{other}{plain}`
		if kind == buttons then
			ContextBar.setTitle("mode", text)
			ContextBar.setCount("mode", count)
			return
		end
		buttons = kind
		local actions: { ContextBar.Action } = {}
		if not plain then
			table.insert(
				actions,
				{ text = "Spell", key = "E", pad = "X", tone = "dew", mark = "watch:spell", run = spell }
			)
		end
		if other then
			table.insert(actions, {
				text = "Next army",
				key = "T",
				pad = "Right",
				tone = "honey",
				mark = "watch:next",
				run = switch,
			})
		end
		if target then
			table.insert(actions, {
				text = "Retreat",
				key = "R",
				pad = "Y",
				tone = "bark",
				mark = "watch:retreat",
				run = retreat,
			})
		end
		table.insert(actions, {
			text = "Stop",
			key = "Q",
			pad = "B",
			tone = "berry",
			mark = "watch:stop",
			run = leave,
		})
		ContextBar.show("mode", text, actions, true, nil, count)
	end

	local function look()
		if Calm.beaten then
			leave() -- "Keep attacking or retreat?" waits for the player to be back
			return
		end
		local all = UnitRenderer.own(key)
		local g = group(all, home, middle)
		if g then
			members = g.members
			been = been or g.away
		end
		local text: string
		if not g then
			local target = goal(key)
			text = if target then `Your soldiers fell at {target.name}!` else "Your soldiers fell!"
			over = over or os.clock()
		elseif been and not g.away and not goal(key) then
			text = "Your army is home again"
			over = over or os.clock()
		else
			over = nil -- new ones hatched in time
			text = news(key, g)
		end
		local several = 0
		for i = 1, MOST_ARMIES do
			several += if Facts.squad(State.me, tostring(i)) > 0 then 1 else 0
		end
		bar(
			if several > 1 then `{State.me.armies[key].name}: {text}` else text,
			`{#all}/{math.max(#all, Facts.squad(State.me, key))}`
		)
		if over and os.clock() - over > LAST then
			leave()
		end
	end

	s.cancel = function()
		if Motion.menu or covered then
			Bridge.open:Fire(nil)
		else
			leave()
		end
	end
	s.step = function(dt)
		covered = Motion.menu
		if not CameraController.focus() then
			leave() -- a new body or a teleport took the view away
			return
		end
		since += dt
		if since >= LOOK_EVERY then
			since = 0
			look()
			if watching ~= mine then
				return
			end
		end
		local sum, n = Vector3.zero, 0
		for _, u in members do
			if UnitRenderer.get(u.nid) == u then
				sum += flat(u.position)
				n += 1
			end
		end
		if n > 0 then
			middle = middle:Lerp(sum / n, 1 - math.exp(-EASE * dt))
		end
		CameraController.follow(framed(key, middle))
	end
	local function bind(name: string, run: () -> (), ...: Enum.KeyCode)
		ContextActionService:BindActionAtPriority(name, function(_name, state)
			if Motion.menu or Calm.learning() then
				return Enum.ContextActionResult.Pass
			elseif state == Enum.UserInputState.Begin then
				run()
			end
			return Enum.ContextActionResult.Sink
		end, false, PRIORITY, ...)
		s.trove:add(function()
			ContextActionService:UnbindAction(name)
		end)
	end
	bind("WatchSpell", spell, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	bind("WatchNext", switch, Enum.KeyCode.T, Enum.KeyCode.DPadRight)
	bind("WatchRetreat", retreat, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
	look()
	if not zoom then
		Bridge.sound:Fire("travel")
		Bridge.did:Fire("watch", key)
	end
end

-- Whether the soldiers one watches are in a fight.
function WatchController.fighting(): boolean
	return watching ~= nil and fighting
end

-- For a spell that is about to take the view: where the army is, and how to come back to it. Nil when nobody watches.
function WatchController.lend(): (Vector3?, (() -> ())?)
	local w = watching
	if not w then
		return nil, nil
	end
	local zoom = CameraController.zoom()
	return w.at(), function()
		WatchController.watch(w.army, zoom)
	end
end

function WatchController.Init()
	Bridge.watch:Connect(function(key)
		WatchController.watch(key)
	end)
	local function away(on: boolean) -- a film or an Ant Game takes the screen
		if on and PlacementController.mode() == "watch" then
			leave()
		end
	end
	Bridge.play:Connect(away)
	Bridge.cinema:Connect(away)
end

return WatchController
