--!strict
-- The wishing well as one sees it. It glows brighter with every coin of the yard, and shows the coins others throw. Who
-- makes a wish gets a view of their own: the camera glides to the water, follows each coin down and circles closer the
-- faster they throw. The server decides about coins and luck (WellService); the counter is UI/WellCard.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Well)
local Model = require(Shared.Models.World.WishingWell)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local CameraController = require(Client.Controllers.CameraController)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local WellCard = require(Client.UI.WellCard)

local BLUE, GOLD, LUCKY =
	Color3.fromRGB(74, 196, 232), Color3.fromRGB(255, 208, 72), Color3.fromRGB(255, 226, 130)
local FOAM = Color3.fromRGB(214, 250, 255)
local COIN: Movers.Style = { shape = "cylinder", size = Vector3.new(0.35, 2, 2), color = GOLD, neon = true }
local GEM: Movers.Style =
	{ shape = "block", size = Vector3.new(1.3, 1.6, 1.3), color = Color3.fromRGB(255, 150, 30), neon = true }
local SEEN = 260 -- studs from the camera within which it lives
local GLIDE, BACK = 0.9, 0.45 -- seconds to the water, and home again
local FAR, CLOSE, OPEN = 25, 15, 62 -- studs from the water, calm and in a frenzy; field of view
local SIGN = { high = 25, seen = 170, size = UDim2.new(12, 210, 3.4, 60) } -- studs, and pixels on top, so it can be read from the shop
local BESIDE = 0.55 -- radians from its front: the shop stays in the picture
local JUMP = 25 -- studs: whoever is that far from where they stood was taken elsewhere
local PRIORITY = Enum.RenderPriority.Camera.Value + 2
local NAME = "WishingWell"

local WishingWell = {}
type Yard = { water: BasePart, gleam: BasePart, light: PointLight?, at: CFrame, top: Vector3 }
local yard: Yard? = nil
local glow, wanted = 0, 0 -- 0..1 with the luck in it
local flash = -100
local open: (() -> ())? = nil -- closes the view

-- Over the clover, for whoever stands at the shop: what it is and what it is good for. Made here, so that saved yards
-- have it too.
local function sign(at: CFrame): (coins: number) -> ()
	local anchor = Instance.new("Part")
	anchor.Name = "WellAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at * Vector3.new(0, SIGN.high, 0)
	anchor.Parent = Workspace.CurrentCamera -- local, and never streamed
	local gui = Instance.new("BillboardGui")
	gui.Name = "WellSign"
	gui.Adornee = anchor
	local big = math.clamp((Workspace.CurrentCamera :: Camera).ViewportSize.Y / 600, 1, 1.8)
	local size = SIGN.size
	gui.Size = UDim2.new(size.X.Scale, size.X.Offset * big, size.Y.Scale, size.Y.Offset * big)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = SIGN.seen
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	local set = WishingWell.draw(gui)
	Bridge.cinema:Connect(function(on)
		gui.Enabled = not on
	end)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") -- not in a folder, which a respawn would empty
	return set
end

-- Draws the sign into a frame of any size; the answer writes how lucky the next restock is.
function WishingWell.draw(parent: Instance): (coins: number) -> ()
	local plate = Ui.frame({
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = 0.15,
		Parent = parent,
	}, { Ui.corner(14), Ui.stroke(3, Theme.tones.honey.face) })
	local function line(text: string, size: number, y: number, tall: number, color: Color3): TextLabel
		return Ui.fit(text, size, {
			Position = UDim2.fromScale(0.03, y),
			Size = UDim2.fromScale(0.94, tall),
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = plate,
		}, 2.5)
	end
	line(Config.NAME, 60, 0.03, 0.5, Theme.spark)
	local tells = line("", 44, 0.54, 0.4, Theme.white)
	return function(coins)
		tells.Text = if coins > 0
			then `{WellCard.percent(coins)} luck at the next restock!`
			else "Throw coins for better shop luck!"
	end
end

local function later(seconds: number, run: () -> ())
	task.delay(seconds, run)
end

-- The coin is in: rings, drops, and with every tenth of the yard a burst of light.
local function splash(y: Yard, at: Vector3, big: boolean)
	flash = os.clock()
	Bridge.soundAt:Fire("splash", at)
	Movers.ring(at, 4.6, FOAM, 0.5, 0, 0.2)
	later(0.12, function()
		Movers.ring(at, 5.2, BLUE, 0.6, 0, 0.35)
	end)
	Particles.burst("splash", at + Vector3.new(0, 0.4, 0), FOAM, 14, 1.3)
	Particles.burst("spark", at + Vector3.new(0, 0.6, 0), GOLD, 7, 0.9)
	for i = 1, 5 do
		local a = i * 1.26 + os.clock() * 3
		Movers.scatter(
			{ shape = "block", size = Vector3.one * 0.55, color = FOAM },
			at + Vector3.new(0, 0.3, 0),
			Vector3.new(math.cos(a) * 5, 11 + i % 3 * 2, math.sin(a) * 5),
			0.7
		)
	end
	if big then
		Movers.beam(y.top, y.top + Vector3.new(0, 60, 0), 5, LUCKY, 1.1, 0)
		Movers.flash(y.top + Vector3.new(0, 2, 0), 12, LUCKY, 0.5, 0)
		Movers.ring(y.top, 15, GOLD, 0.8, 0, 0.3)
		Particles.burst("spark", y.top + Vector3.new(0, 5, 0), GOLD, 40, 2.2)
		Bridge.soundAt:Fire("shower", y.top)
	end
end

-- Somewhere in the water, never twice the same.
local function spot(y: Yard): Vector3
	local a, far = math.random() * math.pi * 2, math.sqrt(math.random()) * Model.MOUTH * 0.6
	return y.top + Vector3.new(math.cos(a) * far, 0, math.sin(a) * far)
end

local function toss(y: Yard, from: Vector3, amber: boolean, high: number, landed: (Vector3) -> ())
	local to = spot(y)
	Movers.throw(if amber then GEM else COIN, from, to, high, 26, 0, function()
		landed(to)
	end)
end

---------------------------------------------------------------- making a wish

-- Where the camera is: `focus` 0..1 = how far it is drawn in, `turn` = how far round it has gone.
function WishingWell.view(at: CFrame, focus: number, turn: number, t: number): (CFrame, number)
	local angle = -BESIDE + turn + math.sin(t * 0.35) * 0.1
	local far = FAR + (CLOSE - FAR) * focus
	local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
	local eye = Vector3.new(0, 11.5 + focus * 3.5 + math.sin(t * 0.7) * 0.25, 0) + out * far
	local look = Vector3.new(0, Model.WATER + 3.6 - focus * 3.2, 0)
	return at * CFrame.lookAt(eye, look), OPEN - focus * 8
end

function WishingWell.open()
	local y = yard
	local character = (Players.LocalPlayer :: Player).Character
	if open or not y or not character then
		return
	end
	local camera = Workspace.CurrentCamera :: Camera
	local home, homeFov, stood = camera.CFrame, camera.FieldOfView, character:GetPivot().Position
	local t, focus, pull, turn, turning, leaving = 0, 0, 0, 0, 0, nil :: number?
	local gone = false
	local links: { RBXScriptConnection } = {}

	Bridge.cinema:Fire(true)
	CameraController.hold(true)
	Bridge.sound:Fire("gameopen")

	-- Whatever happens, the player gets camera, controls and interface back.
	local function finish()
		if gone then
			return
		end
		gone, open = true, nil
		RunService:UnbindFromRenderStep(NAME)
		for _, link in links do
			link:Disconnect()
		end
		WellCard.hide()
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame = home
			camera.CameraType = Enum.CameraType.Custom
		end
		camera.FieldOfView = homeFov
		CameraController.hold(false)
		Bridge.cinema:Fire(false)
	end
	local function leave()
		if not leaving and not gone then
			leaving = 0
			WellCard.hide()
			Bridge.sound:Fire("close")
			if Motion.still() then
				finish()
			end
		end
	end
	open = leave

	local waiting = 0
	local function throw(currency: "sugar" | "amber")
		if leaving or waiting >= 3 then -- as fast as the server lets one
			return
		end
		waiting += 1
		task.spawn(function()
			local ok, got = Net.request("ThrowCoin", currency)
			waiting -= 1
			if gone or leaving then
				return
			elseif not ok then
				WellCard.refuse(if type(got) == "string" then got else "Not so fast!")
				return
			end
			Bridge.did:Fire("ThrowCoin", currency)
			Bridge.sound:Fire("wellthrow")
			pull = math.min(1, pull + 0.34)
			turning += 0.16
			local coins = tonumber(got) or 0
			local hand = camera.CFrame * Vector3.new(0.8, -3.2, -5)
			toss(y, hand, currency == "amber", 5, function(at)
				local big = coins % Config.BIG == 0
				splash(y, at, big)
				Bridge.sound:Fire("wellcoin", 1 + math.min(8, turning) * 0.02)
				WellCard.landed(big)
				if big then
					pull = 1
				end
			end)
		end)
	end

	table.insert(
		links,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Q then
				leave()
			end
		end)
	)
	WellCard.show(throw, leave)
	local from = home
	local function frame(dt: number)
		dt = math.min(dt, 1 / 15)
		t += dt
		local body = (Players.LocalPlayer :: Player).Character
		if not body or (body:GetPivot().Position - stood).Magnitude > JUMP then
			finish() -- a new body, or taken to another place
			return
		end
		pull = math.max(0, pull - dt * 0.42)
		focus += (pull - focus) * math.min(1, dt * 4.5)
		local step = turning * math.min(1, dt * 3)
		turning -= step
		turn += step
		local still = Motion.still()
		local to, fov = WishingWell.view(
			y.at,
			if still then 0 else focus,
			if still then 0 else turn,
			if still then 0 else t
		)
		camera.CameraType = Enum.CameraType.Scriptable
		if leaving then
			leaving += dt
			local k = math.min(1, leaving / BACK)
			k = k * k * (3 - 2 * k)
			camera.CFrame, camera.FieldOfView = to:Lerp(home, k), fov + (homeFov - fov) * k
			if leaving >= BACK then
				finish()
			end
			return
		end
		local k = if still then 1 else math.min(1, t / GLIDE)
		k = 1 - (1 - k) ^ 3
		camera.CFrame, camera.FieldOfView = from:Lerp(to, k), homeFov + (fov - homeFov) * k
		WellCard.step()
	end
	RunService:BindToRenderStep(NAME, PRIORITY, function(dt)
		local ok, problem = pcall(frame :: any, dt)
		if not ok then
			warn("[WishingWell] " .. tostring(problem))
			finish()
		end
	end)
end

function WishingWell.close()
	if open then
		open()
	end
end

---------------------------------------------------------------- in the yard

local seen = 0 -- coins in it when this device looked last
local tell: (coins: number) -> () = function() end
local function changed(well: Types.WellState?)
	local y = yard
	local coins = if well then well.coins else 0
	tell(coins)
	wanted = math.clamp(coins / (coins + Config.LUCK.coins), 0, 1)
	if y and well and coins > seen and well.by ~= tostring((Players.LocalPlayer :: Player).UserId) then
		local thrower = Players:GetPlayerByUserId((tonumber(well.by) or 0) :: any)
		local body = if thrower then thrower.Character else nil
		local camera = Workspace.CurrentCamera :: Camera
		if (camera.CFrame.Position - y.top).Magnitude < SEEN then
			local big = coins % Config.BIG == 0
			local from = if body
				then body:GetPivot().Position + Vector3.new(0, 2, 0)
				else y.at * Vector3.new(0, 6, -14)
			toss(y, from, false, 7, function(at)
				splash(y, at, big)
				Bridge.soundAt:Fire("wellcoin", at)
			end)
		end
	end
	seen = coins
end

-- Takes over the well once it has arrived.
function WishingWell.attach(model: Model)
	local water = model:WaitForChild("Water") :: BasePart
	local gleam = model:WaitForChild("Gleam") :: BasePart
	local at = model:GetPivot()
	yard = {
		water = water,
		gleam = gleam,
		light = water:FindFirstChildOfClass("PointLight") :: any,
		at = at,
		top = at * Vector3.new(0, Model.WATER + 0.1, 0),
	}
	seen = State.world.well.coins
	tell = sign(at)
	tell(seen)
	State.observe("world.well", changed)
	local rest, wide, bubble = gleam.CFrame, gleam.Size, 0
	RunService.PreRender:Connect(function(dt: number)
		local y = yard :: Yard
		if ((Workspace.CurrentCamera :: Camera).CFrame.Position - y.top).Magnitude > SEEN then
			return
		end
		local t = os.clock()
		glow += (wanted - glow) * math.min(1, dt * 2)
		local lit = math.max(0, 1 - (t - flash) / 0.6)
		water.Color = BLUE:Lerp(LUCKY, math.clamp(glow * 0.75 + lit * 0.35, 0, 1))
		if y.light then
			y.light.Brightness = 1 + glow * 2.5 + lit * 2
			y.light.Color = water.Color
		end
		if Motion.still() then
			return
		end
		local swell = 1 + math.sin(t * 1.3) * 0.08 + lit * 0.25
		gleam.Size = Vector3.new(wide.X * swell, wide.Y, wide.Z * swell)
		gleam.CFrame = rest + Vector3.new(math.sin(t * 0.6) * 0.5, 0, math.cos(t * 0.5) * 0.5)
		bubble -= dt * (1 + glow * 5)
		if bubble < 0 then -- wishes rise from it, more with more luck
			bubble = 1.1
			Particles.burst("spark", spot(y), if glow > 0.02 then GOLD else FOAM, 1, 0.8 + glow)
		end
	end)
end
return WishingWell
