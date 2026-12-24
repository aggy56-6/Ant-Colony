--!strict
-- Amber that fell on the player's own land (derived.drop): a spinning gem under a shaft of light. A tap from nearby or
-- running over it picks it up. The tokens of the Amber Rain are in AmberRain. The server decides where it lies and what it holds; this only draws it and asks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Bonus = require(Shared.Config.Bonus)
local Territories = require(Shared.Config.Territories)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Facts = require(Client.UI.Facts)
local Icons = require(Client.UI.Icons)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Labels = require(script.Parent.Labels)
local Sight = require(script.Parent.Sight)

local SIZE = 6 -- studs across
local HOVER = 4.6 -- height it floats at
local FALL = 90 -- studs it comes down from
local TOUCH = 7 -- studs at which running past is enough
local RETRY = 0.6 -- seconds between two tries to pick it up
local HURRY = 15 -- seconds before it fades at which it starts to blink
local GLOW = Color3.fromRGB(255, 176, 52)
local LIGHT = { color = GLOW, material = Enum.Material.Neon, shadow = false, transparency = 0.55 }

local AmberDrop = {}
type Shown = {
	drop: Types.AmberDrop,
	at: Vector3, -- on the ground
	folder: Folder,
	gui: BillboardGui,
	gem: { BasePart },
	offsets: { CFrame }, -- of the gem's parts from its middle
	shaft: BasePart,
	landed: boolean,
	hovers: boolean, -- was drawn at its place at least once
	triedAt: number,
}
local shown: Shown? = nil
local templates: { [number]: Model } = {}

-- The gem around the origin, `across` studs wide.
function AmberDrop.gem(across: number): Model
	if not templates[across] then
		local m = Icons.model("amber")
		local middle, size = m:GetBoundingBox()
		local k = across / math.max(size.X, size.Y, size.Z)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				local part = d :: BasePart
				local at = part.CFrame
				part.Size *= k
				part.CFrame = at.Rotation + (at.Position - middle.Position) * k
				part.Anchored = true
				part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			end
		end
		templates[across] = m
	end
	return templates[across]:Clone() :: Model
end

local function gapTo(at: Vector3): number
	local character = (Players.LocalPlayer :: Player).Character
	if not character then
		return math.huge
	end
	return ((character:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude
end

local function remove()
	local s = shown
	shown = nil
	if s then
		s.gui:Destroy()
		s.folder:Destroy()
	end
end

local function take(tapped: boolean)
	local s = shown
	local now = os.clock()
	if not s or not s.landed or now - s.triedAt < RETRY then
		return
	elseif gapTo(s.at) > Bonus.drops.reach then
		if tapped then
			s.triedAt = now
			Bridge.toast:Fire("bad", "Run closer to pick it up")
		end
		return
	end
	s.triedAt = now
	task.spawn(function()
		local ok, got = Net.request("TakeDrop", s.drop.id)
		if ok then
			local top = s.at + Vector3.new(0, HOVER, 0)
			Particles.burst("spark", top, GLOW, 16, 1.6)
			Movers.ring(s.at + Vector3.new(0, 0.4, 0), 9, GLOW, 0.5, 0, 0.35)
			Labels.gain(top + Vector3.new(0, 2, 0), got.amber, Theme.amber)
			Bridge.sound:Fire("amberget")
			if shown == s then
				remove()
			end
		elseif tapped then
			Bridge.toast:Fire("bad", if type(got) == "string" then got else "That didn't work")
		end
	end)
end

local parts: { BasePart }, frames: { CFrame } = {}, {}
local function step()
	local s = shown
	if not s then
		return
	end
	local now = Clock.now()
	local age = now - s.drop.at
	local fall = math.clamp(age / Bonus.drops.settle, 0, 1)
	if fall >= 1 and not s.landed then
		s.landed = true
		if age < Bonus.drops.settle + 1 then -- seen falling, not found on joining
			Bridge.soundAt:Fire("amberland", s.at)
			Particles.burst("dust", s.at + Vector3.new(0, 0.5, 0), Color3.fromRGB(196, 158, 110), 10, 2)
			Movers.ring(s.at + Vector3.new(0, 0.4, 0), 12, GLOW, 0.6, 0, 0.4)
		end
	end
	if s.landed and gapTo(s.at) < TOUCH then
		take(false)
	end
	Sight.look()
	if s.hovers and not Sight.sees(s.at + Vector3.new(0, HOVER, 0), SIZE + 4) then
		return
	end
	s.hovers = s.landed
	local still = Motion.still()
	local t = now % 1000
	local height = HOVER + (1 - fall * fall) * FALL + (if still then 0 else math.sin(t * 2.4) * 0.6)
	local middle = CFrame.new(s.at + Vector3.new(0, height, 0))
		* CFrame.Angles(0, if still then 0 else t * 1.6, 0)
	table.clear(parts)
	table.clear(frames)
	for i, part in s.gem do
		parts[i] = part
		frames[i] = middle * s.offsets[i]
	end
	Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- blinks before it goes
	local dim = s.drop.gone - now < HURRY and math.floor(t * 3) % 2 == 0
	local see = if dim then 0.93 else LIGHT.transparency
	if s.shaft.Transparency ~= see then
		s.shaft.Transparency = see
	end
end

local function show(drop: Types.AmberDrop?)
	if shown and drop and shown.drop.id == drop.id then
		return
	end
	remove()
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if not drop or not slot then
		return
	end
	local at = (Territories.plotCFrame(tonumber(slot) :: number) * Grid.tileCFrame(drop.x, drop.z)).Position
	local folder = Instance.new("Folder")
	folder.Name = "AmberDrop"
	local model = AmberDrop.gem(SIZE)
	model.Parent = folder
	local own: { BasePart }, offsets: { CFrame } = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			table.insert(own, part)
			table.insert(offsets, part.CFrame)
		end
	end
	local upright = CFrame.new(at)
	local shaft = Kit.cylinder(folder, upright * CFrame.new(0, 42, 0), 66, 1.8, LIGHT)
	local pool = Kit.cylinder(folder, upright * CFrame.new(0, 0.3, 0), 0.1, 10, LIGHT)
	for _, part in { shaft, pool } do
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	end
	folder.Parent = Workspace.CurrentCamera -- local, and never streamed

	local gui = Instance.new("BillboardGui")
	gui.Name = "AmberDrop"
	gui.Adornee = pool
	gui.Size = UDim2.fromScale(11, 12)
	gui.StudsOffsetWorldSpace = Vector3.new(0, HOVER + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 320
	gui.ResetOnSpawn = false
	local button = Instance.new("TextButton")
	button.Name = "Take"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Selectable = false
	button.Size = UDim2.fromScale(1, 1)
	button.Parent = gui
	button.Activated:Connect(function()
		take(true)
	end)
	Ui.title(`+{drop.amber}`, 60, "gold", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 0.26),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = button,
	}, 4)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local fresh: Shown = {
		drop = drop,
		at = at,
		folder = folder,
		gui = gui,
		gem = own,
		offsets = offsets,
		shaft = shaft :: BasePart,
		landed = false,
		hovers = false,
		triedAt = 0,
	}
	shown = fresh
	step()
end

function AmberDrop.Start()
	State.observe("me.derived.drop", show)
	RunService.Heartbeat:Connect(step)
end
return AmberDrop
