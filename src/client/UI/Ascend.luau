--!strict
-- The moment of a prestige: the player stands at home, a pillar of light rises from the mound, the screen turns gold, and
-- then a card says what the colony is worth from now on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Prestige = require(Shared.Logic.Prestige)
local Kit = require(Shared.Models.Kit)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Actions = require(script.Parent.Actions)
local Facts = require(script.Parent.Facts)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Ui = require(script.Parent.Ui)

local GOLD = Color3.fromRGB(255, 214, 110)
local BRIGHT, FADE = 0.5, 1.6 -- seconds until the screen is gold, and until it is clear again
local TALL, WIDE, SHINE = 260, 60, 6 -- of the pillar, in studs; seconds it stands

local Ascend = {}

local function pillar()
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if not slot then
		return
	end
	local at = Territories.plotCFrame(tonumber(slot) :: number).Position
	local part = Kit.cylinder(
		Workspace,
		CFrame.new(at + Vector3.new(0, TALL / 2, 0)),
		TALL,
		WIDE,
		{ color = GOLD, material = Enum.Material.Neon, transparency = 0.35, shadow = false }
	)
	part.Name = "Ascend"
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	TweenService
		:Create(
			part,
			TweenInfo.new(SHINE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Transparency = 1 }
		)
		:Play()
	task.delay(SHINE, function()
		part:Destroy()
	end)
end

function Ascend.play(layer: Instance, level: number)
	Bridge.sound:Fire("prestige")
	Actions.send(nil, function()
		Bridge.arrived:Fire()
	end, "Teleport", "home")
	if not Motion.still() then
		pillar()
		local flash = Ui.frame({
			Name = "Ascend",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = GOLD,
			BackgroundTransparency = 1,
			ZIndex = 50,
			Parent = layer,
		})
		Ui.tween(flash, BRIGHT, { BackgroundTransparency = 0.1 })
		task.wait(BRIGHT)
		Ui.tween(flash, FADE, { BackgroundTransparency = 1 })
		task.wait(FADE)
		flash:Destroy()
	end
	if not layer.Parent then
		return -- the phone was turned meanwhile
	end
	local items: { Popups.Reward } = {}
	for _, perk in Prestige.perks(level) do
		table.insert(items, { icon = perk.icon, text = perk.value })
	end
	Popups.rewards(
		layer,
		`Prestige {level}!`,
		"prestige",
		"A new mound with better boosts. Your kept buildings are in the Stash!",
		items
	)
end
return Ascend
