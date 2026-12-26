--!strict
-- Move mode: over every one of the player's buildings a plate with its name, rarity and kind, so the plot reads like a
-- plan. World/Crowding thins them out; the building under the pointer, open or picked up has a full card.
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local UiView = require(Client.UI.View)
local BuildingView = require(script.Parent.BuildingView)
local Crowding = require(script.Parent.Crowding)
local Labels = require(script.Parent.Labels)

export type Tags = {
	update: (views: { [string]: BuildingView.View }, focus: string?) -> (),
	carry: (def: Types.BuildingDef, at: CFrame, height: number) -> (), -- what is held; follows it every frame
	destroy: () -> (),
}

local PLATES, PLATES_SMALL = 12, 6 -- at once, on a computer and on a phone
local DOTS, DOTS_SMALL = 24, 14
local SHOW, FAR = 160, 700 -- studs from the camera, for plates and for round pictures
local TALLEST = 15 -- as in Stores
local HELD = "held"

return function(): Tags
	local shown: { [string]: Labels.Label } = {}
	local held: { def: Types.BuildingDef, at: Vector3 }? = nil

	local function drop(uid: string)
		if shown[uid] then
			shown[uid].destroy()
			shown[uid] = nil
		end
	end
	local function put(uid: string, def: Types.BuildingDef, at: Vector3, form: string)
		local label = shown[uid]
		if label and label.kind ~= "tag:" .. form then
			drop(uid)
			label = nil :: any
		end
		if not label then
			label = Labels.tag(at, def, form)
			shown[uid] = label
		end
		if label.anchor.Position ~= at then
			label.anchor.Position = at
		end
	end

	return {
		update = function(views, focus)
			local camera = Workspace.CurrentCamera :: Camera
			local eye, screen = camera.CFrame.Position, camera.ViewportSize
			local focal = screen.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
			local items: { Crowding.Item } = {}
			local defs: { [string]: Types.BuildingDef }, places: { [string]: Vector3 } = {}, {}
			local wide, tall = Labels.tagSize("plate")
			local fullWide, fullTall = Labels.tagSize("full")
			local dot = Labels.tagSize("dot")
			local function add(uid: string, def: Types.BuildingDef, at: Vector3, first: boolean)
				local distance = (at - eye).Magnitude
				local p = camera.CFrame:PointToObjectSpace(at)
				local x, y = p.X * focal / math.max(0.1, -p.Z), -p.Y * focal / math.max(0.1, -p.Z)
				if
					p.Z >= 0
					or distance > FAR
					or math.abs(x) > screen.X * 0.6
					or math.abs(y) > screen.Y * 0.6
				then
					return
				end
				defs[uid], places[uid] = def, at
				local old = shown[uid]
				table.insert(items, {
					key = uid,
					x = x,
					y = y,
					distance = distance,
					wide = if first then fullWide else wide,
					tall = if first then fullTall else tall,
					dot = dot,
					urgent = 0,
					first = first,
					whole = first or distance < SHOW,
					was = if not old then nil elseif old.kind == "tag:dot" then "dot" else "whole",
				})
			end
			if held then
				add(HELD, held.def, held.at, true)
			end
			for uid, v in views do
				if not v.hidden then
					local top = v.cframe.Position + Vector3.new(0, math.min(v.height, TALLEST) + 2, 0)
					add(uid, v.def, top, uid == focus)
				end
			end
			local plan = Crowding.arrange(
				items,
				if UiView.compact then PLATES_SMALL else PLATES,
				if UiView.compact then DOTS_SMALL else DOTS
			)
			for uid in shown do
				if not plan[uid] then
					drop(uid)
				end
			end
			for uid, form in plan do
				put(
					uid,
					defs[uid],
					places[uid],
					if form == "dot" then "dot" elseif uid == HELD or uid == focus then "full" else "plate"
				)
			end
		end,
		carry = function(def, at, height)
			local top = at.Position + Vector3.new(0, math.min(height, TALLEST) + 2, 0)
			held = { def = def, at = top }
			local label = shown[HELD]
			if label then
				label.anchor.Position = top
			end
		end,
		destroy = function()
			for uid in shown do
				drop(uid)
			end
		end,
	}
end
