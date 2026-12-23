--!strict
-- Labels over the player's own buildings and the collecting of forager output: by tap, or by walking close.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Materials = require(Shared.Config.Materials)
local Digging = require(Shared.Logic.Digging)
local Production = require(Shared.Logic.Production)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local BuildingView = require(script.Parent.BuildingView)
local Labels = require(script.Parent.Labels)
type View = BuildingView.View

local SHOW = 110 -- studs from the camera
local REACH = 7 -- studs from a footprint to the avatar
local SPACING = 0.09 -- seconds between walk-by requests; the server allows 20 a second
local RETRY = 1.5
local WORTH = 0.04 -- share of storage worth picking up in passing

local Stores = {}
local labels: { [string]: Labels.Label } = {}
local busyUntil: { [string]: number } = {}
local nextWalk = 0

local function drop(uid: string)
	if labels[uid] then
		labels[uid].destroy()
		labels[uid] = nil
	end
end

local function top(v: View): Vector3
	return v.cframe.Position + Vector3.new(0, v.height + 2.5, 0)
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
			Bridge.sound:Fire("collect")
			BuildingView.spring(v, "collect", os.clock())
			for id, amount in got :: { [string]: number } do
				Labels.gain(top(v), amount, Materials.byId[id].color)
			end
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
		elseif kind == "idle" then
			label = Labels.idle(top(v))
		else
			label = Labels.output(top(v), Materials.byId[v.def.material :: string].color, function()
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

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then character:GetPivot().Position else nil
end

-- Called a few times a second with the player's own buildings.
function Stores.update(views: { [string]: View })
	local now = Clock.now()
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local body = feet()
	local nearest: View?, nearestGap = nil, REACH
	local output = State.me.derived.output
	for uid, v in views do
		local b = State.me.buildings[uid]
		if not b or v.hidden then
			drop(uid)
			continue
		end
		local visible = (v.cframe.Position - eye).Magnitude < SHOW
		if not v.built then
			local progress = Digging.progress(b, v.def, now)
			BuildingView.setProgress(v, progress)
			if visible then
				local text = if b.doneAt then Format.time(b.doneAt - now) else "In line"
				show(want(uid, v, "dig"), text, progress, false)
			else
				drop(uid)
			end
		elseif v.def.material then
			local stored = Production.stored(b, output[uid], now)
			local cap = if output[uid] then output[uid].cap else math.max(stored, 1)
			if visible and stored >= 1 then
				show(want(uid, v, "output"), Format.short(math.floor(stored)), stored / cap, stored >= cap)
			elseif visible and not output[uid] then
				want(uid, v, "idle")
			else
				drop(uid)
			end
			if body and stored >= math.max(1, cap * WORTH) and (busyUntil[uid] or 0) <= now then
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
	if nearest and now >= nextWalk then
		nextWalk = now + SPACING
		Stores.collect(nearest)
	end
end
return Stores
