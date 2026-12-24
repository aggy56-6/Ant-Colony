--!strict
-- The group's gift beside the player's own gate: an ant with a big present. While it is ready it hops under a shaft of
-- light and says so; otherwise it counts down. Drawn on this device alone; the server decides (GroupGiftService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Gift = require(Shared.Config.GroupGift)
local Territories = require(Shared.Config.Territories)
local Kit = require(Shared.Models.Kit)
local build = require(Shared.Models.GroupGift)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Particles = require(Client.Effects.Particles)
local Facts = require(Client.UI.Facts)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Sight = require(script.Parent.Sight)

local GLOW = Color3.fromRGB(255, 206, 84)
local LIGHT = { color = GLOW, material = Enum.Material.Neon, shadow = false, transparency = 0.6 }
local TALL = 14 -- studs up to the bow
local WIDE, HIGH = 270, 84 -- the label, in pixels on a screen 900 high
local FAR = 460

local GroupGift = {}
type Shown = {
	slot: string,
	model: Model,
	folder: Folder,
	shaft: BasePart,
	pool: BasePart,
	at: CFrame,
	prompt: ProximityPrompt,
	gui: BillboardGui,
	label: TextLabel,
	ready: boolean?,
	moved: boolean,
}
local shown: Shown? = nil
local busy = false
local hidden = false -- a film or a game is on

-- Asks the server; `asked` = the card with what to do was already on the screen.
function GroupGift.open(asked: boolean?)
	local s = shown
	if not s or busy then
		return
	end
	local left = State.me.groupGift.readyAt - Clock.now()
	if left > 0 then
		Bridge.toast:Fire("info", `Your next gift is ready in {Format.time(math.ceil(left))}`)
		return
	elseif not asked and State.me.groupGift.count == 0 then
		Bridge.groupGift:Fire(nil) -- the first time everybody sees what it is for
		return
	end
	busy = true
	task.spawn(function()
		local ok, got = Net.request("ClaimGroupGift")
		busy = false
		if ok then
			Particles.burst("spark", (s.at * CFrame.new(0, 9, 0)).Position, GLOW, 28, 2.4)
			Bridge.groupGift:Fire(got)
		elseif got == "join" then
			Bridge.groupGift:Fire(nil)
			if asked then
				Bridge.toast:Fire("bad", "Join our group first, then open the gift")
			end
		else
			Bridge.sound:Fire("error")
			Bridge.toast:Fire("bad", if type(got) == "string" then got else "That didn't work")
		end
	end)
end

local function remove()
	local s = shown
	shown = nil
	if s then
		s.gui:Destroy()
		s.folder:Destroy()
	end
end

local function put(slot: string)
	local at = Territories.plotCFrame(tonumber(slot) :: number)
		* CFrame.new(Gift.AT)
		* CFrame.Angles(0, Gift.TURN, 0)
	local folder = Instance.new("Folder")
	folder.Name = "GroupGift"
	local model = build()
	model:PivotTo(at)
	model.Parent = folder
	local shaft = Kit.cylinder(folder, at * CFrame.new(0, 60, 0), 90, 3, LIGHT) :: BasePart
	local pool = Kit.cylinder(folder, at * CFrame.new(0, 0.3, 0), 0.12, 15, LIGHT) :: BasePart
	local handle =
		Kit.block(folder, at * CFrame.new(0, 6, -3), Vector3.one, { transparency = 1, shadow = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Group gift"
	prompt.ActionText = "Open"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	prompt.Triggered:Connect(function()
		GroupGift.open()
	end)
	folder.Parent = Workspace.CurrentCamera -- local, and never streamed

	local gui = Instance.new("BillboardGui")
	gui.Name = "GroupGift"
	gui.Adornee = handle
	gui.StudsOffsetWorldSpace = Vector3.new(0, TALL - 1, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = FAR
	gui.ResetOnSpawn = false
	local screen = math.clamp((Workspace.CurrentCamera :: Camera).ViewportSize.Y / 900, 0.62, 1.4)
	gui.Size = UDim2.fromOffset(WIDE * screen, HIGH * screen)
	local plate = Ui.frame({
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.15,
		Parent = gui,
	}, { Ui.corner(14), Ui.stroke(3, GLOW) })
	Ui.fit("Group gift", 26, {
		Position = UDim2.fromScale(0.05, 0.05),
		Size = UDim2.fromScale(0.9, 0.38),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = plate,
	}, 2.5)
	local label = Ui.fit("", 34, {
		Name = "State",
		Position = UDim2.fromScale(0.05, 0.42),
		Size = UDim2.fromScale(0.9, 0.52),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = plate,
	}, 3)
	local button = Instance.new("TextButton")
	button.Name = "Open"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Selectable = false
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 5
	button.Parent = plate
	button.Activated:Connect(function()
		GroupGift.open()
	end)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	shown = {
		slot = slot,
		model = model,
		folder = folder,
		shaft = shaft,
		pool = pool,
		at = at,
		prompt = prompt,
		gui = gui,
		label = label,
		ready = nil,
		moved = false,
	}
end

-- Whether it is there at all, and what it says.
local function look()
	local me = State.me
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if
		not slot
		or me.derived.giftGroup == nil
		or (tonumber(me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE
	then
		remove()
		return
	end
	if not shown or shown.slot ~= slot then
		remove()
		put(slot)
	end
	local s = shown :: Shown
	local left = me.groupGift.readyAt - Clock.now()
	local ready = left <= 0
	if s.ready ~= ready then
		if ready and s.ready == false then
			Bridge.toast:Fire("info", "Your group gift is ready, beside your gate!")
			Bridge.sound:Fire("notify")
		end
		s.ready = ready
		s.shaft.Transparency = if ready then LIGHT.transparency else 1
		s.pool.Transparency = if ready then LIGHT.transparency else 1
		s.prompt.Enabled = ready
		s.label.TextColor3 = if ready then Theme.sugar else Theme.white
	end
	local text = if ready then "Ready to collect!" else Format.time(math.ceil(left))
	if s.label.Text ~= text then
		s.label.Text = text
	end
	s.gui.Enabled = not hidden
end

-- It hops while it waits to be opened.
local function step()
	local s = shown
	if not s or not s.ready and not s.moved then
		return
	end
	local eye = Sight.look()
	if (s.at.Position - eye).Magnitude > FAR or not Sight.sees(s.at.Position + Vector3.new(0, 8, 0), 14) then
		return
	end
	local hop, tilt = 0, 0
	if s.ready and not Motion.still() then
		local t = Clock.now() % 1000
		hop = math.abs(math.sin(t * 4)) * 1.6 * (if t % 3.2 < 1.57 then 1 else 0)
		tilt = math.sin(t * 9) * 0.05 * (if hop > 0 then 1 else 0)
	end
	s.moved = hop > 0
	s.model:PivotTo(s.at * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, tilt))
end

function GroupGift.Start()
	Bridge.play:Connect(function(on)
		hidden = on
	end)
	Bridge.cinema:Connect(function(on)
		hidden = on
	end)
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			look()
			task.wait(0.5)
		end
	end)
end
return GroupGift
