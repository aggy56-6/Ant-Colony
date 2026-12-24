--!strict
-- Labels over the player's own buildings and the collecting of what foragers made and granaries
-- gathered, by hand: a tap on the panel or the building, or the collect key next to it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Facts = require(Client.UI.Facts)
local Types = require(Shared.Types)
local Materials = require(Shared.Config.Materials)
local Digging = require(Shared.Logic.Digging)
local Production = require(Shared.Logic.Production)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local BuildingView = require(script.Parent.BuildingView)
local Haul = require(script.Parent.Haul)
local Labels = require(script.Parent.Labels)
local Pointer = require(script.Parent.Pointer)
type View = BuildingView.View

local SHOW = 110 -- studs from the camera
local PANELS = 8 -- forager panels at once, the nearest ones
local REACH = 12 -- studs from a footprint to the avatar for the collect key
local RETRY = 1.5

local Stores = { only = nil :: string? } -- during the tutorial: the one building whose label may show
local labels: { [string]: Labels.Label } = {}
local staffing: { [string]: string } = {} -- what each panel says about its workers
local busyUntil: { [string]: number } = {}
local near: View? = nil -- what the collect key would empty
local keyed: string? = nil -- whose panel shows the key
local mode: string? = nil
type Shown = { view: View, distance: number, stored: number } -- stored = what a tap would bring
local shown: { Shown } = {} -- reused between updates
Bridge.mode:Connect(function(value: string?)
	mode = value
end)

local function drop(uid: string)
	if labels[uid] then
		labels[uid].destroy()
		if keyed and labels[uid].kind ~= "dig" then
			keyed = "" -- shown again on whichever panel is due
		end
		labels[uid] = nil
		staffing[uid] = nil
	end
end

local function top(v: View): Vector3
	return v.cframe.Position + Vector3.new(0, v.height + 2, 0)
end

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then character:GetPivot().Position else nil
end

function Stores.collect(v: View)
	local now = Clock.now()
	if (busyUntil[v.uid] or 0) > now then
		return
	end
	busyUntil[v.uid] = now + RETRY
	task.spawn(function()
		local ok, got = Net.request("Collect", v.uid)
		if ok and type(got) == "table" then
			BuildingView.spring(v, "collect", os.clock())
			for id, amount in got :: { [string]: number } do
				Haul.fly(id, amount, v.cframe.Position + Vector3.new(0, v.height * 0.7, 0), function()
					Bridge.sound:Fire("collect")
				end, function(flew)
					local at = if flew then feet() else nil
					Labels.gain(
						if at then at + Vector3.new(0, 3, 0) else top(v),
						amount,
						Materials.byId[id].color
					)
				end)
			end
		elseif not ok and got ~= "Nothing to collect yet" and Facts.stash(State.me).level ~= "ok" then
			Bridge.sound:Fire("error")
			Bridge.toast:Fire("bad", tostring(got))
		end
	end)
end

-- Drops everything that belongs to a removed or unloaded building.
function Stores.forget(uid: string)
	drop(uid)
	busyUntil[uid] = nil
end

local function want(uid: string, v: View, kind: string): Labels.Label
	local label = labels[uid]
	if label and label.kind ~= kind then
		drop(uid)
		label = nil :: any
	end
	if not label then
		if kind == "dig" then
			label = Labels.dig(top(v))
		else
			label = Labels.forager(top(v), v.def, function()
				Bridge.did:Fire("label")
				Stores.collect(v)
			end)
		end
		labels[uid] = label
	end
	label.anchor.Position = top(v)
	return label
end

local function show(label: Labels.Label, text: string, fraction: number, full: boolean)
	local key = `{text}|{math.floor(fraction * 60)}`
	if label.last ~= key then
		label.last = key
		label.set(text, fraction, full)
	end
end

local function up(screen: string, name: string): boolean
	local gui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"):FindFirstChild(screen)
	return if gui then gui:FindFirstChild(name, true) :: any ~= nil else false
end

-- A window or a question covers the world, so keys must not act on what is behind it.
function Stores.covered(): boolean
	return up("Windows", "Shade") or up("Overlay", "Dialog")
end

-- For the collect key. False when there is nothing in reach or something else has the floor.
function Stores.collectNearest(): boolean
	if not near or mode or Stores.covered() then
		return false
	end
	Bridge.did:Fire("collectKey")
	Stores.collect(near)
	return true
end

local function closer(a: Shown, b: Shown): boolean
	return a.distance < b.distance
end

-- `waiting` is Production.waiting: a forager stops when the colony has all of its goods that it has room for.
local function panel(v: View, stored: number, output: Types.Output?, waiting: { [string]: number })
	local label = want(v.uid, v, "forager")
	local crew, jobs = Facts.crew(State.me, v.uid)
	local staff = `{crew}/{jobs}`
	if staffing[v.uid] ~= staff then
		staffing[v.uid] = staff;
		(label :: Labels.Forager).crew(crew, jobs)
	end
	-- without anybody at work the old limit means nothing
	local working = output ~= nil and output.rate > 0
	if not working and stored < 1 then
		show(label, "Not working", 0, false)
		return
	end
	local cap = math.max(if output and working then output.cap else stored, 1)
	local material = v.def.material :: string
	local full = working and Facts.colonyHas(State.me, material, waiting).level == "full"
	local text = if not working
		then `{Format.short(math.floor(stored))} left`
		elseif full and stored >= 1 then `Full! {Format.short(math.floor(stored))}`
		elseif
			full and (State.me.materials[material] or 0) > 0
		then `Full: sell {Materials.byId[material].name}`
		elseif full then "Full: empty Granary"
		else `{Format.short(math.floor(stored))}/{Format.short(cap)}`
	show(label, text, if full then 1 else stored / cap, full)
end

-- A granary with something in it. Full when nothing more of what it holds is made.
local function granary(v: View, total: number, waiting: { [string]: number })
	local full = true
	for _, pile in Facts.granary(State.me.buildings[v.uid]) do
		full = full and Facts.colonyHas(State.me, pile.id, waiting).level == "full"
	end
	local text = `{if full then "Full! " else ""}{Format.short(total)}`
	show(want(v.uid, v, "granary"), text, if full then 1 else total / State.me.derived.storageCap, full)
end

local function hint(uid: string?)
	local kind = Pointer.kind()
	local name = if not uid or mode or kind == "touch" then nil elseif kind == "gamepad" then "X" else "E"
	local want = if uid and name then uid .. name else nil
	if want == keyed then
		return
	end
	keyed = want
	for other, label in labels do
		if label.kind ~= "dig" then
			(label :: Labels.Forager).key(if other == uid then name else nil)
		end
	end
end

-- Called a few times a second with the player's own buildings.
function Stores.update(views: { [string]: View })
	local now = Clock.now()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local body = feet()
	local nearest: View?, nearestGap = nil, REACH
	local output = State.me.derived.output
	local count = 0
	for uid, v in views do
		local b = State.me.buildings[uid]
		if not b or v.hidden or Stores.only and Stores.only ~= uid then
			drop(uid)
			continue
		end
		local distance = (v.cframe.Position - eye).Magnitude
		if not v.built then
			local progress = Digging.progress(b, v.def, now)
			BuildingView.setProgress(v, progress)
			if distance < SHOW then
				local text = if b.doneAt then Format.time(b.doneAt - now) else "In line"
				show(want(uid, v, "dig"), text, progress, false)
			else
				drop(uid)
			end
		elseif v.def.material or v.def.tag == "storage" then
			local stored = 0
			if v.def.material then
				stored = Production.stored(b, output[uid], now)
			else
				local _, total = Facts.granary(b)
				stored = total
			end
			if distance < SHOW and (v.def.material or stored >= 1) then
				count += 1
				local s = shown[count]
				if s then
					s.view, s.distance, s.stored = v, distance, stored
				else
					shown[count] = { view = v, distance = distance, stored = stored }
				end
			else
				drop(uid)
			end
			if body and stored >= 1 and (busyUntil[uid] or 0) <= now then
				local p = v.cframe:PointToObjectSpace(body)
				local gap = math.max(math.abs(p.X), math.abs(p.Z)) - v.half
				if gap < nearestGap and math.abs(p.Y) < 40 then
					nearest, nearestGap = v, gap
				end
			end
		else
			drop(uid)
		end
	end
	for i = #shown, count + 1, -1 do
		shown[i] = nil
	end
	if count > PANELS then
		table.sort(shown, closer)
	end
	local waiting = if count > 0 then Production.waiting(State.me.buildings, output, now) else {}
	for i, s in shown do
		local uid = s.view.uid
		if i <= PANELS and s.view.def.material then
			panel(s.view, s.stored, output[uid], waiting)
		elseif i <= PANELS then
			granary(s.view, s.stored, waiting)
		else
			drop(uid)
		end
	end
	near = nearest
	hint(if nearest then nearest.uid else nil)
end
return Stores
