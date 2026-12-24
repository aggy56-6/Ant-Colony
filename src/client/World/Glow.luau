--!strict
-- A warm pillar of light over the player's buildings that are nearly full, brighter and quicker once they are. It can be
-- seen across the plot by day and by night. Roblox moves the light by itself, so nothing runs here between changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Motion = require(Client.UI.Motion)
local Ui = require(Client.UI.Ui)

export type Spot = { key: string, at: Vector3, height: number, half: number, full: boolean }
type Pillar = { part: Part, full: boolean }

local MOST = 10 -- pillars at once
local LAMPS = 5 -- of them that also light up the ground
local RISE = 34 -- studs above the building
local LOOKS = {
	near = { color = Color3.fromRGB(255, 190, 70), from = 0.86, to = 0.72, seconds = 1.7, lamp = 0.9 },
	full = { color = Color3.fromRGB(255, 120, 40), from = 0.72, to = 0.45, seconds = 0.9, lamp = 1.8 },
}

local Glow = {}
local pillars: { [string]: Pillar } = {}
local home: Folder? = nil

local function put(spot: Spot, lit: boolean): Pillar
	local folder = home or Instance.new("Folder")
	if not home then
		folder.Name = "FullGlow"
		folder.Parent = Workspace
		home = folder
	end
	local look = if spot.full then LOOKS.full else LOOKS.near
	local foot = spot.height * 0.5 -- begins inside the building, so there is no edge in the air
	local tall = spot.height - foot + RISE
	local part = Kit.cylinder(
		folder,
		CFrame.new(spot.at + Vector3.new(0, foot + tall / 2, 0)),
		tall,
		spot.half * 0.8,
		{
			color = look.color,
			material = Enum.Material.Neon,
			transparency = 1,
			shadow = false,
		}
	)
	part.Name = "Pillar"
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	if lit then
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Brightness, lamp.Range = look.color, look.lamp, 26
		lamp.Parent = part
	end
	if Motion.still() then
		part.Transparency = (look.from + look.to) / 2
	else
		part.Transparency = look.from
		TweenService:Create(
			part,
			TweenInfo.new(look.seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = look.to }
		):Play()
	end
	return { part = part, full = spot.full }
end

local function drop(key: string)
	local part = pillars[key].part
	pillars[key] = nil
	Ui.tween(part, 0.25, { Transparency = 1 }) -- takes over from the pulse
	task.delay(0.25, function()
		part:Destroy()
	end)
end

-- The buildings that should glow now, the most important first.
function Glow.show(spots: { Spot })
	local wanted: { [string]: boolean } = {}
	for i, spot in spots do
		if i > MOST then
			break
		end
		wanted[spot.key] = true
		local old = pillars[spot.key]
		if old and old.full ~= spot.full then
			drop(spot.key)
			old = nil :: any
		end
		if old then
			local p = old.part.Position
			if math.abs(p.X - spot.at.X) + math.abs(p.Z - spot.at.Z) > 0.1 then -- it was moved
				old.part.Position = Vector3.new(spot.at.X, p.Y, spot.at.Z)
			end
		else
			pillars[spot.key] = put(spot, i <= LAMPS)
		end
	end
	for key in pillars do
		if not wanted[key] then
			drop(key)
		end
	end
end
return Glow
