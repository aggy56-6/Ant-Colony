--!strict
-- The crowned queens standing at every Queen's Court in view, for everybody to see: the first before the throne, two more
-- on the steps. Who is crowned comes with the public plot. Out of view they cost nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Queens = require(ReplicatedStorage.Shared.Models.Queens)
local Config = require(ReplicatedStorage.Shared.Config.Queens)
local Pace = require(Client.Pace)
local State = require(Client.State)
local BuildingView = require(script.Parent.BuildingView)
local Sight = require(script.Parent.Sight)
type View = BuildingView.View

type Guest = {
	id: string,
	rig: Queens.Rig,
	plain: boolean,
	place: number,
	enteredAt: number?, -- while she makes her entrance
	posedAt: CFrame?, -- the building's frame when she was last moved
}
type Hall = {
	view: View,
	guests: { [number]: Guest },
	distance: number,
	known: boolean, -- complete once; whoever comes later makes an entrance
}

local COURTS = 2 -- the nearest ones only
local REACH, REACH_LOW = 170, 70 -- studs
local FULL = 60 -- studs within which the first queen has all her pieces
local STICK = 1.15
local ROOM = 8 -- studs around the building that wings and floating things reach
-- Ground frame of each place, in studs from the middle of the building; size on top of her own stature.
local PLACES = {
	{ at = CFrame.new(0, 2.24, -2.5), size = 0.98 },
	{ at = CFrame.new(-3.7, 0.91, -6.9) * CFrame.Angles(0, -0.12, 0), size = 0.7 },
	{ at = CFrame.new(3.7, 0.91, -6.9) * CFrame.Angles(0, 0.12, 0), size = 0.7 },
}

local Court = { PLACES = PLACES }
local halls: { [View]: Hall } = {}
local folder: Folder
local lowDetail = false
local frame = 0

local function dismiss(hall: Hall, place: number)
	local guest = hall.guests[place]
	if guest then
		guest.rig.model:Destroy()
		hall.guests[place] = nil
	end
end

local function close(view: View)
	local hall = halls[view]
	if hall then
		for place in PLACES do
			dismiss(hall, place)
		end
		halls[view] = nil
	end
end
Court.forget = close

-- Brings one hall up to date, one new queen at a time so nothing stutters. True when a queen was built.
local function receive(hall: Hall): boolean
	local plot = State.world.plots[hall.view.slot]
	local crowned: { string } = if plot and plot.queens then plot.queens else {}
	for place, spot in PLACES do
		local id: string? = crowned[place]
		if id and not Config.byId[id] then
			id = nil -- a newer server may know queens this client doesn't
		end
		local guest = hall.guests[place]
		local plain = place > 1
			or lowDetail
			or hall.distance > FULL * (if guest and not guest.plain then STICK else 1)
		local same = guest ~= nil and guest.id == id
		if guest and not (same and guest.plain == plain) then
			dismiss(hall, place)
		end
		if id and not hall.guests[place] then
			local rig = Queens.build(id, Queens.stature(id) * spot.size, plain)
			rig.model.Parent = folder
			hall.guests[place] = {
				id = id,
				rig = rig,
				plain = plain,
				place = place,
				enteredAt = if same then guest.enteredAt elseif hall.known then os.clock() else nil,
			}
			return true
		end
	end
	hall.known = true
	return false
end

-- `wishes` are all buildings, nearest first.
function Court.update(wishes: { any })
	local reach = if lowDetail then REACH_LOW else REACH
	local near: { [View]: boolean } = {}
	local count, busy = 0, false
	for _, w in wishes do
		if count == COURTS or w.distance > reach * STICK then
			break
		end
		local v: View = w.view
		if v.def.tag == "queens" and v.built and v.tier >= 2 and (halls[v] ~= nil or w.distance < reach) then
			count += 1
			near[v] = true
			local hall: Hall = halls[v] or { view = v, guests = {}, distance = 0, known = false } :: Hall
			halls[v] = hall
			hall.distance = w.distance
			busy = busy or receive(hall)
		end
	end
	for v in halls do
		if not near[v] then
			close(v)
		end
	end
end

local out: { CFrame } = {}
function Court.step(now: number, parts: { BasePart }, frames: { CFrame })
	frame += 1
	for view, hall in halls do
		local shown = not view.hidden and Sight.sees(view.cframe.Position, view.half + view.height + ROOM)
		for place, guest in hall.guests do
			local model = guest.rig.model
			if view.hidden == ((model.Parent :: any) ~= nil) then -- the ghost is out instead
				(model :: any).Parent = if view.hidden then nil else folder
			end
			local fresh = guest.posedAt ~= view.cframe
			if not fresh and (not shown or hall.distance > Pace.smooth and (frame + place) % 3 ~= 0) then
				continue
			end
			guest.posedAt = view.cframe
			local act: Queens.Act?, progress = nil, 0
			local entered = guest.enteredAt
			if entered then
				act = guest.rig.enter
				progress = (now - entered) / guest.rig.enter.seconds
				if progress >= 1 then
					guest.enteredAt, act = nil, nil
				end
			end
			Queens.pose(guest.rig, view.cframe * PLACES[place].at, now, out, act, progress, place)
			for i, part in guest.rig.parts do
				table.insert(parts, part)
				table.insert(frames, out[i])
			end
		end
	end
end

function Court.setLowDetail(on: boolean)
	lowDetail = on
end

function Court.Start(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Queens"
	folder.Parent = parent
end
return Court
