--!strict
-- The group's gift beside the player's own gate: a present on a small stand and the ant who looks after it. While it is
-- ready it hops under a shaft of light and says so; otherwise it counts down and the ant polishes it, or dozes. Drawn on this device alone; the server decides (GroupGiftService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Gift = require(Shared.Config.GroupGift)
local Territories = require(Shared.Config.Territories)
local Kit = require(Shared.Models.Kit)
local Stand = require(Shared.Models.GroupGift)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Particles = require(Client.Effects.Particles)
local Pace = require(Client.Pace)
local Facts = require(Client.UI.Facts)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local View = require(Client.UI.View)
local Ui = require(Client.UI.Ui)
local GiftPoses = require(script.Parent.GiftPoses)
local Rig = require(script.Parent.Keepers.Rig)
local Sight = require(script.Parent.Sight)

local GLOW = Color3.fromRGB(255, 206, 84)
local LIGHT = { color = GLOW, material = Enum.Material.Neon, shadow = false, transparency = 0.6 }
local TALL = 16 -- studs up to the hat
local WIDE, HIGH = 270, 84 -- the label, in pixels on a screen 900 high
local FAR = 150
local REACH, REACH_LOW = 220, 110 -- studs from the camera within which it moves
local NOTICE, GREET, FORGET = 44, 26, 36 -- studs to the player: looks up, says hello, may do so again
local HEARD = 70 -- studs from the camera within which its hops are heard
local HELLO, MANNERS = 2.6, 14 -- seconds a greeting lasts, and before the next one
local PARTY, PEEK = 3, 0.8 -- seconds of joy, and of them before the card with the prizes covers it

local BAR = 58 -- real pixels of Roblox's top bar
local GroupGift = {}
type Shown = {
	slot: string,
	ant: Rig.Rig,
	present: Rig.Rig,
	folder: Folder,
	shaft: BasePart,
	pool: BasePart,
	at: CFrame,
	prompt: ProximityPrompt,
	gui: BillboardGui,
	label: TextLabel,
	ready: boolean?,
	rested: boolean, -- stands as it was built
	senses: GiftPoses.Senses,
	near: boolean,
	greetedAt: number,
	partyAt: number,
	landed: number, -- hops of the present so far
}
local shown: Shown? = nil
local busy = false
local hidden = false -- a film or a game is on

-- Asks the server; `asked` = the card with what to do was already on the screen.
function GroupGift.open(asked: boolean?)
	local s = shown
	if not s or busy or not asked and Calm.covered(true) then -- never over a window or another card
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
			s.partyAt = os.clock()
			Bridge.sound:Fire("giftopen")
			Bridge.sound:Fire("cheer")
			local over = (s.at * Stand.PRESENT * CFrame.new(0, Stand.TALL, 0)).Position
			Particles.burst("spark", over, GLOW, 28, 2.4)
			if not Motion.still() then
				task.wait(PEEK)
			end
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
	local model = Stand.build()
	model:PivotTo(at)
	model.Parent = folder
	local shaft = Kit.cylinder(folder, at * Stand.PRESENT * CFrame.new(0, 45, 0), 90, 3, LIGHT) :: BasePart
	local pool = Kit.cylinder(folder, at * CFrame.new(0, 0.3, 0.4), 0.12, 21, LIGHT) :: BasePart
	local handle =
		Kit.block(folder, at * CFrame.new(0, 6, -5), Vector3.one, { transparency = 1, shadow = false })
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
	gui.StudsOffsetWorldSpace = Vector3.new(0, TALL - 6, 0)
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
	}, { Ui.stroke(3, GLOW) })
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
		ant = Rig.new(model:FindFirstChild("Ant") :: Model),
		present = Rig.new(model:FindFirstChild("Present") :: Model),
		folder = folder,
		shaft = shaft,
		pool = pool,
		at = at,
		prompt = prompt,
		gui = gui,
		label = label,
		ready = nil,
		rested = true,
		senses = { yaw = 0, near = 0, ready = 0 },
		near = false,
		greetedAt = -math.huge,
		partyAt = -math.huge,
		landed = 0,
	}
end

-- On a phone a sign high up would slide under Roblox's own buttons and our menus.
local function underBar(gui: BillboardGui): boolean
	if not View.compact then
		return false
	end
	local camera = Workspace.CurrentCamera :: Camera
	local handle = gui.Adornee :: BasePart
	local spot = camera:WorldToViewportPoint(handle.Position + gui.StudsOffsetWorldSpace)
	return spot.Z > 0 and spot.Y - gui.Size.Y.Offset < BAR
end

-- Whether it is there at all, and what it says.
local function look()
	local me = State.me
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if
		not slot
		or me.derived.giftGroup == nil
		or Calm.opening() -- it would pop up right beside a beginner who is being shown something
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
			Bridge.sound:Fire("giftready") -- the card with the way there is NoticeController's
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
	s.gui.Enabled = not hidden and not underBar(s.gui)
end

-- Eases from one mood to another and notices the player; they alone can see any of this.
local function feel(s: Shown, t: number, dt: number)
	local senses = s.senses
	local character = (Players.LocalPlayer :: Player).Character
	local to = if character
		then (s.at * Stand.ANT):PointToObjectSpace(character:GetPivot().Position)
		else Vector3.new(0, 0, math.huge)
	local far = to.Magnitude
	local yaw = math.atan2(-to.X, -to.Z)
	local seen = far < NOTICE and math.abs(yaw) < 1.9 -- not somebody behind its back
	local k = math.min(1, dt * 4)
	senses.yaw += ((if seen then math.clamp(yaw, -0.9, 0.9) else 0) - senses.yaw) * k
	senses.near += ((if seen then 1 else 0) - senses.near) * k
	senses.ready += ((if s.ready then 1 else 0) - senses.ready) * k
	if s.near then
		s.near = far < FORGET
	elseif seen and far < GREET then
		s.near = true
		if t - s.greetedAt > MANNERS then
			s.greetedAt = t
			Bridge.soundAt:Fire("invite", s.at.Position)
		end
	end
	local hello, party = (t - s.greetedAt) / HELLO, (t - s.partyAt) / PARTY
	senses.hello = if hello < 1 then hello else nil
	senses.party = if party < 1 then party else nil
end

local frame, late = 0, 0
local function step(dt: number)
	local s = shown
	if not s or hidden then
		return
	end
	if Motion.still() then
		if not s.rested then
			s.rested = true
			Rig.rest(s.ant)
			Rig.rest(s.present)
		end
		return
	end
	local middle = s.at.Position + Vector3.new(0, 7, 0)
	local far = (middle - Sight.look()).Magnitude
	local lowDetail = State.me.settings.lowDetail == true
	if far > (if lowDetail then REACH_LOW else REACH) or not Sight.sees(middle, 14) then
		return
	end
	frame += 1
	late += dt
	if frame % (if far > Pace.smooth then 3 elseif lowDetail then 2 else 1) ~= 0 then
		return
	end
	local t = os.clock()
	feel(s, t, late)
	local landed = GiftPoses.landings(t)
	if landed ~= s.landed then
		s.landed = landed
		if s.ready and far < HEARD and s.senses.party == nil then
			Bridge.soundAt:Fire("gifthop", s.at.Position)
		end
	end
	late = 0
	s.rested = false
	Rig.place(s.present, GiftPoses.present(s.present, t, s.senses))
	Rig.place(s.ant, GiftPoses.ant(s.ant, t, s.senses))
end

function GroupGift.Start()
	Bridge.play:Connect(function(on)
		hidden = on
	end)
	Bridge.cinema:Connect(function(on)
		hidden = on
	end)
	RunService.PreRender:Connect(step)
	task.spawn(function()
		while true do
			look()
			task.wait(0.5)
		end
	end)
end
return GroupGift
