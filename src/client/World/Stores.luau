--!strict
-- Labels over the player's own buildings and the collecting of what foragers made and granaries
-- gathered, by hand: a tap on the panel or the building, or the collect key next to it.
local GuiService = game:GetService("GuiService")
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
local Crowding = require(script.Parent.Crowding)
local Glow = require(script.Parent.Glow)
local Haul = require(script.Parent.Haul)
local Labels = require(script.Parent.Labels)
local Pointer = require(script.Parent.Pointer)
local Guide = require(Client.UI.Guide)
local UiView = require(Client.UI.View)
type View = BuildingView.View

local SHOW = 110 -- studs from the camera within which labels show whole
local DOTS_SHOW, FULL_SHOW = 330, 700 -- and as round pictures: from anywhere on the plot; what is full from the market too
local ABOVE, ABOVE_SHOW = 90, 1400 -- a camera this high looks down on the plot, from the War Table or while building
local WHOLES, WHOLES_SMALL = 10, 6 -- at once, on a computer and on a phone
local DOTS, DOTS_SMALL = 24, 16
local TALLEST = 15 -- studs: over a taller building the label hangs before it, or one would never see it from below
local REACH = 12 -- studs from a footprint to the avatar for the collect key
local RETRY = 1.5

local Stores = { only = nil :: string? } -- during the tutorial: the one building whose label may show
local labels: { [string]: Labels.Label } = {}
local staffing: { [string]: string } = {} -- what each panel says about its workers
local busyUntil: { [string]: number } = {}
local near: View? = nil -- what the collect key would empty
local keyed: string? = nil -- whose panel shows the key
local mode: string? = nil
local away = false -- a film or a minigame has the screen
type Shown = {
	view: View,
	kind: string,
	icon: string, -- on its round picture
	text: string,
	share: number,
	level: Labels.Level,
	stored: number, -- what a tap would bring
	distance: number,
	diggers: number?, -- at work on this site
}
Bridge.mode:Connect(function(value: string?)
	mode = value
end)
Bridge.cinema:Connect(function(on: boolean)
	away = on
end)
Bridge.play:Connect(function(on: boolean)
	away = on
end)

local function drop(uid: string)
	if labels[uid] then
		labels[uid].destroy()
		if keyed and (labels[uid] :: any).key then
			keyed = "" -- shown again on whichever panel is due
		end
		labels[uid] = nil
		staffing[uid] = nil
	end
end

local function top(v: View): Vector3
	return v.cframe.Position + Vector3.new(0, math.min(v.height, TALLEST) + 2, 0)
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
		local function tap()
			Bridge.did:Fire("label")
			Stores.collect(v)
		end
		if kind == "dig" then
			label = Labels.dig(top(v))
		elseif kind == "dot" then
			label = Labels.dot(top(v), tap)
		else
			label = Labels.forager(top(v), v.def, tap)
		end
		labels[uid] = label
	end
	label.anchor.Position = top(v)
	return label
end

local function show(label: Labels.Label, text: string, fraction: number, level: Labels.Level)
	local key = `{text}|{math.floor(fraction * 60)}|{level}`
	if label.last ~= key then
		label.last = key
		label.set(text, fraction, level)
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

-- What a label says. `waiting` is Production.waiting: a forager stops when the colony has all of its goods that it has
-- room for.
local function forager(s: Shown, output: Types.Output?, waiting: { [string]: number })
	local v, stored = s.view, s.stored
	local material = v.def.material :: string
	s.kind, s.icon, s.level = "forager", "m:" .. material, "ok"
	-- without anybody at work the old limit means nothing
	local working = output ~= nil and output.rate > 0
	if not working then
		s.icon = "worker" -- that is what it needs
		s.text = if stored < 1 then "Not working" else `{Format.short(math.floor(stored))} left`
		s.share = if stored < 1 then 0 else 1
		return
	end
	local cap = math.max(if output then output.cap else stored, 1)
	s.share = stored / cap
	if Facts.colonyHas(State.me, material, waiting).level == "full" then
		s.level, s.share = "full", 1
		s.text = if stored >= 1
			then `Full! {Format.short(math.floor(stored))}`
			elseif (State.me.materials[material] or 0) > 0 then `Full: sell {Materials.byId[material].name}`
			else "Full: empty Granary"
	else
		s.text = `{Format.short(math.floor(stored))}/{Format.short(cap)}`
		s.level = if stored >= 1 and s.share >= Facts.NEAR then "near" else "ok"
	end
end

-- A granary with something in it. Full when nothing more of what it holds is made.
local function granary(s: Shown, waiting: { [string]: number })
	local full = true
	for _, pile in Facts.granary(State.me.buildings[s.view.uid]) do
		full = full and Facts.colonyHas(State.me, pile.id, waiting).level == "full"
	end
	s.kind, s.icon = "granary", "stash"
	s.share = if full then 1 else math.min(1, s.stored / State.me.derived.storageCap)
	s.level = if full then "full" elseif s.share >= Facts.NEAR then "near" else "ok"
	s.text = `{if full then "Full! " else ""}{Format.short(s.stored)}`
end

local function staff(uid: string, label: Labels.Forager)
	local crew, jobs = Facts.crew(State.me, uid)
	local text = `{crew}/{jobs}`
	if staffing[uid] ~= text then
		staffing[uid] = text
		label.crew(crew, jobs)
	end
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
		if (label :: any).key then
			(label :: Labels.Forager).key(if other == uid then name else nil)
		end
	end
end

-- What the interface has in the upper half, from the middle of the screen: no label lies under it.
local function bars(screen: Vector2): { Crowding.Box }
	local out: { Crowding.Box } = {}
	local inset = (GuiService:GetGuiInset())
	for _, name in Guide.BARS do
		local target = Guide.find(name)
		if target then
			local looks = Guide.looks(target)
			local at, size = looks.AbsolutePosition + inset - screen / 2, looks.AbsoluteSize
			if size.X < screen.X then -- or it has not been laid out yet
				table.insert(out, { x1 = at.X, y1 = at.Y, x2 = at.X + size.X, y2 = at.Y + size.Y })
			end
		end
	end
	return out
end

local URGENT: { [string]: number } = { ok = 0, near = 1, full = 2 }

-- Called a few times a second with the player's own buildings.
function Stores.update(views: { [string]: View })
	local now = Clock.now()
	local camera = Workspace.CurrentCamera :: Camera
	local eye, screen = camera.CFrame.Position, camera.ViewportSize
	local focal = screen.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	local above = eye.Y > ABOVE
	local body = feet()
	local nearest: View?, nearestGap = nil, REACH
	local output = State.me.derived.output
	local waiting = Production.waiting(State.me.buildings, output, now)
	local crews = Digging.crews(State.me)
	local planning = mode == "hammer" or mode == "move" -- World/Tags has the space over the buildings
	local said: { [string]: Shown } = {}
	local glowing: { Glow.Spot } = {}
	for uid, v in views do
		local b = State.me.buildings[uid]
		if not b or v.hidden or away or planning or Stores.only and Stores.only ~= uid then
			continue
		end
		local s: Shown = {
			view = v,
			kind = "dig",
			icon = "shovel",
			text = "In line",
			share = 0,
			level = "ok",
			stored = 0,
			distance = (top(v) - eye).Magnitude,
		}
		if not v.built then
			s.share = Digging.progress(b, v.def, now)
			BuildingView.setProgress(v, s.share)
			s.text = Facts.digLeft(b, now) or s.text
			s.diggers = if b.doneAt then crews[uid] else 0
		elseif v.def.material then
			s.stored = Production.stored(b, output[uid], now)
			forager(s, output[uid], waiting)
		elseif v.def.tag == "storage" then
			local _, total = Facts.granary(b)
			if total < 1 then
				continue
			end
			s.stored = total
			granary(s, waiting)
		else
			continue
		end
		said[uid] = s
		if s.level ~= "ok" and s.stored >= 1 then -- nothing to fetch, nothing to light up
			table.insert(glowing, {
				key = uid,
				at = v.cframe.Position,
				height = v.height,
				half = v.half,
				full = s.level == "full",
			})
		end
		if v.built and body and s.stored >= 1 and (busyUntil[uid] or 0) <= now then
			local p = v.cframe:PointToObjectSpace(body)
			local gap = math.max(math.abs(p.X), math.abs(p.Z)) - v.half
			if gap < nearestGap and math.abs(p.Y) < 40 then
				nearest, nearestGap = v, gap
			end
		end
	end
	near = nearest
	table.sort(glowing, function(a, b)
		if a.full ~= b.full then
			return a.full
		end
		local da, db = said[a.key].distance, said[b.key].distance
		return if da == db then a.key < b.key else da < db
	end)
	Glow.show(glowing)

	local items: { Crowding.Item } = {}
	local dots: { [string]: number } = {}
	for uid, s in said do
		local reach = if above then ABOVE_SHOW elseif s.level == "ok" then DOTS_SHOW else FULL_SHOW
		local p = camera.CFrame:PointToObjectSpace(top(s.view))
		local depth = math.max(0.1, -p.Z)
		local x, y = p.X * focal / depth, -p.Y * focal / depth
		-- a little beyond the edges, so turning the camera finds the labels there already
		if s.distance > reach or p.Z >= 0 or math.abs(x) > screen.X * 0.7 or math.abs(y) > screen.Y * 0.7 then
			continue
		end
		local wide, tall, dot = Labels.size(s.kind, s.distance, camera, s.level)
		dots[uid] = dot
		local old = labels[uid]
		table.insert(items, {
			key = uid,
			x = x,
			y = y,
			distance = s.distance,
			wide = wide,
			tall = tall,
			dot = dot,
			urgent = URGENT[s.level],
			first = s.view == nearest or Stores.only == uid,
			whole = s.distance < SHOW,
			was = if not old then nil elseif old.kind == "dot" then "dot" else "whole",
		})
	end
	local plan = Crowding.arrange(
		items,
		if UiView.compact then WHOLES_SMALL else WHOLES,
		if UiView.compact then DOTS_SMALL else DOTS,
		if Stores.only then nil else bars(screen), -- what a lesson is about shows in any case
		screen.X / 2
	)
	for uid in labels do
		if not plan[uid] then
			drop(uid)
		end
	end
	for uid, form in plan do
		local s = said[uid]
		if form == "dot" then
			(want(uid, s.view, "dot") :: Labels.Dot).show(s.icon, s.level, dots[uid])
		else
			local label = want(uid, s.view, s.kind)
			if s.view.built and s.view.def.material then
				staff(uid, label :: Labels.Forager)
			end
			if s.kind == "dig" then
				(label :: Labels.Dig).crew(s.diggers or 0)
			end
			show(label, s.text, s.share, s.level)
		end
	end
	hint(if nearest then nearest.uid else nil)
end
return Stores
