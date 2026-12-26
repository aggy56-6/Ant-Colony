--!strict
-- What a stall of the market can be opened with: a big plate over its counter with the key to press, which is also a
-- button, and a press on the stall or its keeper. The words come from Config/Kiosks, whatever a saved yard says.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Kiosks = require(ReplicatedStorage.Shared.Config.Kiosks)
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Territories = require(ReplicatedStorage.Shared.Config.Territories)
local Bridge = require(Client.Bridge)
local Market = require(Client.UI.Market)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)

local WIDE, HIGH = 380, 92 -- virtual pixels
local LOW = 3.4 -- studs over the ground: over the counter's front, under the keeper's face
-- the first two as their buttons at the top of the screen
local TONES = { shop = "dew", sell = "berry", nightMarket = "plum", queens = "plum", passes = "honey" }
local NEAR, LEAST = 34, 0.45 -- studs from the camera from which a plate shrinks like the stall, and how small it gets
local BODY = Vector3.new(19, 17, 15) -- of a stall, for presses on it

local Stalls = {}
local prompts: { [string]: ProximityPrompt } = {}
local far: string? = nil -- the stall whose prompt reaches through the whole market
type Plate = { id: string, gui: BillboardGui, scale: UIScale, at: BasePart, nudge: () -> () }
local plate: Plate? = nil

local function idOf(prompt: Instance): string?
	local screen = prompt:GetAttribute("Screen")
	for _, kiosk in Kiosks.list do
		if kiosk.screen == screen then
			return kiosk.id
		end
	end
	return nil
end

local function hide()
	if plate then
		plate.gui:Destroy()
		plate = nil
	end
end

-- A billboard is as big on the screen from any distance: seen from far away it would hide the market.
local function fit()
	local camera = Workspace.CurrentCamera
	if plate and camera then
		local away = (camera.CFrame.Position - plate.at.Position).Magnitude
		plate.scale.Scale = View.scale * math.clamp(NEAR / math.max(away, 1), LEAST, 1)
	end
end

-- The plate alone, also for the previews. `key`: what stands on the key cap, nil = a finger does it.
function Stalls.draw(parent: Instance, id: string, key: string?): () -> ()
	local kiosk = Kiosks.byId[id]
	local zoom = Instance.new("UIScale")
	local cap = if key then 62 else 0
	local button = Ui.button("", TONES[id], {
		Name = "Glint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, HIGH),
		Parent = parent,
	}, function()
		Market.visit(id)
	end)
	button.root.Selectable = false -- a gamepad has its own key for it
	zoom.Parent = button.root
	local words = Ui.frame({
		Name = "Words",
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 1, -20),
		ZIndex = 6,
		Parent = button.root,
	})
	if key then
		Ui.frame({
			Name = "Key",
			Size = UDim2.fromOffset(cap, 62),
			Position = UDim2.fromOffset(0, 2),
			BackgroundColor3 = Theme.white,
			Parent = words,
		}, {
			Ui.stroke(4),
			Ui.label(key, 42, {
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Theme.ink,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}),
		})
	end
	local left = if key then cap + 12 else 0
	local across = if key then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	Ui.fit(kiosk.act, 38, {
		Position = UDim2.fromOffset(left, 0),
		Size = UDim2.new(1, -left, 0, 38),
		TextXAlignment = across,
		Parent = words,
	}, 3.5)
	Ui.fit(kiosk.keeper, 23, {
		Position = UDim2.fromOffset(left, 36),
		Size = UDim2.new(1, -left, 0, 32),
		TextXAlignment = across,
		Parent = words,
	}, 2.5)
	local pop = Motion.spring(button.root, 1, 3, 0.35, function(value)
		zoom.Scale = math.max(0.01, value)
	end)
	pop.set(0.4)
	pop.to(1)
	return function()
		pop.set(1.3)
		pop.to(1)
	end
end

local function show(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
	local id = idOf(prompt)
	if not id then
		return
	end
	hide()
	local gui = Instance.new("BillboardGui")
	gui.Name = "StallPrompt"
	gui.Adornee = prompt.Parent :: any
	gui.StudsOffsetWorldSpace = Vector3.new(0, LOW - (prompt.Parent :: BasePart).Position.Y, 0)
	gui.Size = UDim2.fromOffset(WIDE * 1.15, HIGH * 1.4)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Active = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	local layer = Ui.frame({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDE, HIGH),
		Parent = gui,
	}, { scale })
	local key = if input == Enum.ProximityPromptInputType.Touch
		then nil
		elseif input == Enum.ProximityPromptInputType.Gamepad then "X"
		else "E"
	local nudge = Stalls.draw(layer, id, key)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	plate = { id = id, gui = gui, scale = scale, at = prompt.Parent :: any, nudge = nudge }
	fit()
end

-- A stall has arrived: its prompt gets our words, and the whole of it can be pressed.
local function dress(prompt: ProximityPrompt)
	local id = idOf(prompt)
	if not id then
		return
	end
	local kiosk = Kiosks.byId[id]
	prompt.ObjectText, prompt.ActionText = kiosk.keeper, kiosk.act
	prompts[id] = prompt
	prompt.MaxActivationDistance = if far == id then Kiosks.CALL else Kiosks.REACH
	prompt.Style = Enum.ProximityPromptStyle.Custom
	local body = Kit.block(
		Workspace.CurrentCamera :: any, -- local, and never streamed
		Territories.MARKET * kiosk.front * CFrame.new(0, BODY.Y / 2, BODY.Z / 2),
		BODY,
		{ transparency = 1, shadow = false, name = "Press_" .. id }
	)
	body.CanQuery = true
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = Kiosks.TAP
	detector.Parent = body
	detector.MouseClick:Connect(function()
		Market.visit(id)
	end)
end

function Stalls.open(piece: Instance)
	for _, d in piece:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			dress(d :: any)
		end
	end
end

-- The stall a button led to answers from the middle of the market, until the player goes elsewhere.
local function stretch()
	local id = Market.called()
	if id == far then
		return
	end
	local old, new = if far then prompts[far] else nil, if id then prompts[id] else nil
	far = id
	if old then
		old.MaxActivationDistance = Kiosks.REACH
	end
	if new then
		new.MaxActivationDistance = Kiosks.CALL
	end
end

function Stalls.Start()
	task.spawn(function()
		while true do
			stretch()
			task.wait(0.25)
		end
	end)
	RunService.Heartbeat:Connect(fit)
	ProximityPromptService.PromptShown:Connect(show)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if plate and idOf(prompt) == plate.id then
			hide()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local id = idOf(prompt)
		if id then
			Market.visit(id)
		end
	end)
	Bridge.stall:Connect(function(id: string)
		stretch()
		if plate and plate.id == id then
			plate.nudge()
		end
	end)
end
return Stalls
