--!strict
-- Points at a place in the yard: a bouncing arrow seen through everything, a ring on the ground, and a trail of lights
-- running there from the player's feet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local HudParts = require(Client.UI.HudParts)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)

local GOLD = Color3.fromRGB(255, 214, 70)
local DOTS, SPACING, FLOW = 14, 4.5, 14 -- lights, studs apart, studs a second
local NEAR = 14 -- closer than this nobody needs a trail
local PARK = CFrame.new(0, 9000, 0)
local LOOK = { color = GOLD, material = Enum.Material.Neon, shadow = false }

export type Target = { at: Vector3, height: number, radius: number }
export type Beacon = { aim: (Target?) -> (), step: (number) -> (), destroy: () -> () }

return function(parent: Instance): Beacon
	local folder = Instance.new("Folder")
	folder.Name = "Beacon"
	folder.Parent = parent
	local function quiet(part: BasePart): BasePart
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		return part
	end
	local anchor = quiet(Kit.block(folder, PARK, Vector3.one * 0.2, { transparency = 1, shadow = false }))
	local ring = quiet(Kit.cylinder(folder, PARK, 0.1, 1, LOOK))
	ring.Transparency = 0.6
	local flat = ring.CFrame - ring.Position -- how a cylinder lies on its side
	local dots: { BasePart } = {}
	for i = 1, DOTS do
		dots[i] = quiet(Kit.ball(folder, PARK, 0.8, LOOK))
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BeaconArrow"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(116, 116)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Enabled = false
	Ui.label("▼", 104, {
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Parent = gui,
	}, 5)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local target: Target? = nil
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for i, dot in dots do
		parts[i] = dot
	end
	parts[DOTS + 1], parts[DOTS + 2] = ring, anchor
	local parked = true
	local function move()
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return {
		aim = function(to: Target?)
			target = to
			gui.Enabled = to ~= nil
			if to then
				local across = to.radius * 2
				if ring.Size.Y ~= across then
					ring.Size = Vector3.new(ring.Size.X, across, across)
				end
			end
		end,
		step = function(t: number)
			local to = target
			if not to then
				if not parked then
					parked = true
					for i = 1, DOTS + 2 do
						frames[i] = PARK
					end
					move()
				end
				return
			end
			parked = false
			local beat = if Motion.still() then 0 else math.abs(math.sin(t * 4))
			local ground = Vector3.new(to.at.X, 0.4, to.at.Z)
			ring.Transparency = 0.5 + 0.3 * beat
			frames[DOTS + 1] = CFrame.new(ground) * flat
			local over = Vector3.new(to.at.X, to.height + 3 + 1.6 * beat, to.at.Z)
			frames[DOTS + 2] = CFrame.new(over)
			-- the strip of the interface would leave only its tip in sight
			local measures = HudParts.measure()
			local spot = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(over)
			gui.Enabled = spot.Z < 0 or spot.Y > (measures.ceiling + measures.goal + 20) * View.scale
			local character = (Players.LocalPlayer :: Player).Character
			local feet = if character then character:GetPivot().Position else ground
			local from = Vector3.new(feet.X, 0.7, feet.Z)
			local way = ground + Vector3.new(0, 0.3, 0) - from
			local length = way.Magnitude - to.radius
			for i = 1, DOTS do
				local along = 3 + ((i - 1) * SPACING + t * FLOW) % (DOTS * SPACING)
				frames[i] = if length > NEAR and along < length
					then CFrame.new(from + way.Unit * along)
					else PARK
			end
			move()
		end,
		destroy = function()
			gui:Destroy()
			folder:Destroy()
		end,
	}
end
