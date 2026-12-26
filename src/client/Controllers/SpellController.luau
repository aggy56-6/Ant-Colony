--!strict
-- Casting a queen's spell: the view from high above, the circle in the middle of it, and the watch until it has landed.
-- The mode is PlacementController's, so a window, the fall of the avatar or Bridge.cancel end it like any other, and its
-- trove gives the camera, the controls and the interface back.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Protection = require(Shared.Logic.Protection)
local SpellMark = require(Shared.Models.SpellMark)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Casts = require(Client.Effects.Casts)
local Facts = require(Client.UI.Facts)
local Motion = require(Client.UI.Motion)
local ContextBar = require(Client.World.ContextBar)
local Pointer = require(Client.World.Pointer)
local CameraController = require(script.Parent.CameraController)
local PlacementController = require(script.Parent.PlacementController)
local UnitRenderer = require(script.Parent.UnitRenderer)
local WatchController = require(script.Parent.WatchController)

local PRIORITY = 3300 -- above the keys every mode has
local COUNT_EVERY = 0.2 -- seconds between looks at who is in the circle
local WATCH = 2.6 -- seconds the view stays after it has landed
local THINK = 0.5
local JOLT = 3 -- studs the view shakes

local SpellController = {}

local function localId(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end

---------------------------------------------------------------- where to begin

-- Where help is wanted most: where an army fights, where enemies come, or the nearest place that isn't a friend's.
local function start(from: Vector3): Vector3
	local world, me = State.world, localId()
	for _, key in { "1", "2", "3", "4" } do
		local army = State.me.armies[key]
		local target = if army and army.target then Facts.target(world, army.target) else nil
		if target then
			return target.position
		end
	end
	for _, raid in world.raids do
		local def = Territories.byId[raid.place]
		if raid.victim == me and def then
			return def.position
		end
	end
	if world.boss then
		return Territories.byId.picnic.position
	end
	local allies: { [string]: boolean } = world.allies[me] or {}
	local best, near = from, math.huge
	for _, def in Territories.list do
		local land = world.territories[def.id]
		local away = (def.position - from).Magnitude
		if
			def.kind ~= "Home"
			and land
			and land.defenders > 0
			and not land.protectedUntil
			and not Protection.isAttack(world, me, def.id)
			and land.owner ~= me
			and not (land.owner and allies[land.owner])
			and away < near
		then
			best, near = def.position, away
		end
	end
	return best
end

local function headcount(spots: { Vector3 }, spell: Spells.Spell): number
	local seen: { [number]: boolean } = {}
	local n = 0
	for _, at in spots do
		for _, nid in UnitRenderer.near(at, spell.radius) do
			if not seen[nid] and (UnitRenderer.side(nid) == "enemy") ~= (spell.helps == true) then
				seen[nid] = true
				n += 1
			end
		end
	end
	return n
end

---------------------------------------------------------------- aiming

local function aim(queen: string)
	local spell = Spells.byQueen[queen]
	local problem = if State.ready then Facts.spellTrouble(State.me, queen, Clock.now()) else ""
	if not spell or problem then
		if problem and problem ~= "" then
			Bridge.sound:Fire("error")
			Bridge.toast:Fire("bad", problem)
		end
		return
	end
	local character = (Players.LocalPlayer :: Player).Character
	local slot = Facts.slotOf(State.world, localId())
	if not character or not slot then
		return
	end
	local army, resume = WatchController.lend()
	Bridge.open:Fire(nil)
	Bridge.selected:Fire(nil)
	local home = Territories.plotCFrame(tonumber(slot) :: number).Position
	local s = PlacementController.enter("spell", queen)
	CameraController.eagle(army or start(character:GetPivot().Position))
	s.trove:add(function()
		CameraController.eagle(nil)
	end)
	local marks: { SpellMark.Mark } = {}
	for i = 1, if spell.line then spell.line.count else 1 do
		local mark = SpellMark(spell.radius, spell.color)
		mark.model.Parent = Workspace
		marks[i] = mark
	end
	local function clear()
		for _, mark in marks do
			mark.destroy()
		end
		table.clear(marks)
	end
	s.trove:add(clear)
	local over = false
	s.trove:add(function()
		over = true
	end)
	local sending, watching = false, false
	local time, counted, count = 0, 0, -1

	local function leave()
		Bridge.cancel:Fire()
	end
	local function back() -- to the army, if it was being watched
		if not over then
			leave()
			if resume then
				resume()
			end
		end
	end
	s.cancel = back
	local cast: (defy: boolean?) -> ()
	function cast(defy)
		local at = CameraController.focus()
		if sending or watching or over or not at then
			return
		end
		sending = true
		task.spawn(function()
			local ok, reason = Net.request("CastSpell", queen, at.X, at.Z, defy)
			sending = false
			if ok then
				Bridge.did:Fire("CastSpell", queen)
				if over then
					return
				end
				watching = true
				clear() -- the warning takes its place
				ContextBar.show("mode", `{spell.name}!`, {
					{ text = "Back", key = "Q", pad = "B", tone = "bark", run = back },
				}, true)
				CameraController.glide(at)
				task.delay(Spells.DELAY + WATCH, function()
					back()
				end)
			elseif over then
				return
			elseif reason == Protection.ENDS then
				Bridge.ask:Fire({
					title = "End your protection?",
					icon = "shield",
					text = "This attacks another player, so your protection ends for good. Then everyone can attack you too.",
					yes = "Cast it!",
					tone = "berry",
					onYes = function()
						cast(true)
					end,
				})
			else
				Bridge.sound:Fire("error")
				Bridge.toast:Fire("bad", if type(reason) == "string" then reason else "That didn't work")
				if State.me.spells.readyAt > Clock.now() then
					back()
				end
			end
		end)
	end

	s.tap = function(ray)
		if watching then
			return
		elseif Pointer.kind() == "gamepad" then
			cast()
			return
		end
		local at = Pointer.ground(ray)
		if at then
			Bridge.sound:Fire("click")
			CameraController.glide(at)
		end
	end
	s.step = function(dt)
		local at = CameraController.focus()
		if not at then
			leave() -- a new body or a teleport took the view away
			return
		end
		local camera = Workspace.CurrentCamera :: Camera
		if Casts.jolt > 0.02 and not Motion.still() and State.me.settings.cameraShake ~= false then
			local t = os.clock() * 24
			local push = Casts.jolt * JOLT
			camera.CFrame *= CFrame.new(math.noise(t, 0.5) * push, math.noise(0.5, t) * push, 0)
		end
		Casts.jolt *= math.exp(-6 * dt)
		if watching then
			return
		end
		time += dt
		counted -= dt
		local spots = Spells.spots(spell, at.X, at.Z, home.X, home.Z)
		for i, mark in marks do
			mark.show(spots[i], time, 0)
		end
		if counted <= 0 then
			counted = COUNT_EVERY
			local n = headcount(spots, spell)
			if n ~= count then
				count = n
				local who = if spell.helps
					then (if n == 1 then "soldier" else "soldiers")
					else (if n == 1 then "enemy" else "enemies")
				ContextBar.setTitle("mode", `{spell.name}: {n} {who} in the circle`)
			end
		end
	end

	ContextActionService:BindActionAtPriority("SpellCast", function(_name, state)
		if state == Enum.UserInputState.Begin then
			cast()
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, Enum.KeyCode.E, Enum.KeyCode.Return)
	s.trove:add(function()
		ContextActionService:UnbindAction("SpellCast")
	end)
	ContextBar.show("mode", spell.name, {
		{
			text = "Cast here",
			key = "E",
			pad = "A",
			tone = "leaf",
			mark = "spell:cast",
			run = function()
				cast()
			end,
		},
		{ text = "Cancel", key = "Q", pad = "B", tone = "berry", run = back },
	}, true)
	Casts.jolt = 0
	Bridge.sound:Fire("travel")
	Bridge.did:Fire("spellview", queen)
end

function SpellController.Init()
	Bridge.aim:Connect(aim)
	local function away(on: boolean) -- a film or an Ant Game takes the screen
		if on and PlacementController.mode() == "spell" then
			Bridge.cancel:Fire()
		end
	end
	Bridge.play:Connect(away)
	Bridge.cinema:Connect(away)
end

-- Says so once when it can be cast again.
function SpellController.Start()
	local waiting = State.me.spells.readyAt > Clock.now()
	while true do
		task.wait(THINK)
		local rests = State.me.spells.readyAt > Clock.now()
		if waiting and not rests and next(State.me.queens.equipped) then
			Bridge.sound:Fire("spellready")
		end
		waiting = rests
	end
end
return SpellController
