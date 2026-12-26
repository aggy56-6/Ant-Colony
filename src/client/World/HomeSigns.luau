--!strict
-- Who lives where: the owner's face and name over every player's base, to be seen from anywhere in the yard. Your own
-- is bigger, says so, and steps aside once you are in the middle of your base. A wild colony has its level instead of a
-- face, and how hard it is under its name.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Palette = require(Shared.Config.Palette)
local Raids = require(Shared.Config.Raids)
local Territories = require(Shared.Config.Territories)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Icons = require(Client.UI.Icons)
local Members = require(Shared.Config.Members)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local WildBadge = require(Client.UI.WildBadge)

export type Who = {
	id: number,
	name: string,
	username: string?,
	color: Color3,
	mine: boolean,
	safe: boolean?,
	prestige: number?,
	member: boolean?,
	level: number?, -- of a wild colony
}
type Sign = { key: string, mine: boolean, at: Vector3, left: Vector3, gui: BillboardGui, anchor: BasePart }

local MINE = 210 -- pixels on a screen 900 high
local OTHERS, OTHERS_FAR = 130, 100 -- the same for other people's, near and across the yard; never under LEAST
local LEAST = 84 -- pixels at which a name can still be read
local FAR_AT = 900
local LEARNING = 200 -- studs within which your own sign stays away during the tutorial: it hangs over the first building
local INSIDE, GATE = 118, 150 -- studs from the middle of the base: hidden also at the gate, where it would hang over the buildings; full size
-- Low from the gate, where little sky fits on the screen; high from afar, where buildings and hedges are in the way.
local LOW, HIGH, LOW_AT, HIGH_AT = 3, 62, 135, 420
-- Looking down on it from the War Table your own sign would lie over the buildings and what they have to say.
local ABOVE, ABOVE_NEAR = 90, 520 -- height of the camera, and its distance from the base
local MAP = 300 -- from this high up other signs name the bases
local SIDE, DOWN, SMALL = 50, 11, 0.7 -- on phones it stands this far left and lower when near: the goal bar fills the middle

local HomeSigns = {}
local signs: { [string]: Sign } = {}
local cinema = false

-- Height above the ground and share of the full size, seen from `distance` studs away.
function HomeSigns.pose(distance: number): (number, number)
	local far = math.clamp((distance - LOW_AT) / (HIGH_AT - LOW_AT), 0, 1)
	return LOW + (HIGH - LOW) * far, math.clamp((distance - INSIDE) / (GATE - INSIDE), 0, 1)
end

-- Pixels of somebody else's sign on a screen of this scale.
function HomeSigns.size(distance: number, screen: number): number
	local far = math.clamp((distance - GATE) / (FAR_AT - GATE), 0, 1)
	return math.max(LEAST, (OTHERS + (OTHERS_FAR - OTHERS) * far) * screen)
end

-- Draws a sign into a square. Everything is in shares of it, so it can be any size.
function HomeSigns.draw(parent: Instance, who: Who)
	local centre = Vector2.new(0.5, 0)
	local function line(text: string, size: number, y: number, height: number, color: Color3): TextLabel
		return Ui.fit(text, size, {
			AnchorPoint = centre,
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(1.3, height),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = color,
			ZIndex = 4,
			Parent = parent,
		}, 3)
	end
	Ui.frame({ -- the pin's point
		Name = "Point",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromScale(0.2, 0.2),
		Rotation = 45,
		BackgroundColor3 = who.color,
		Parent = parent,
	}, { Ui.stroke(4) })
	if who.level then
		local rank = Raids.rank(who.level)
		WildBadge.build(who.level, {
			AnchorPoint = centre,
			Position = UDim2.fromScale(0.5, -0.02),
			Size = UDim2.fromScale(0.64, 0.64),
			ZIndex = 2,
			Parent = parent,
		})
		line(who.name, 60, 0.62, 0.2, Theme.white)
		line(rank.word, 44, 0.81, 0.17, Ui.shade(rank.color, 0.3))
		return
	end
	Ui.frame({
		Name = "Face",
		AnchorPoint = centre,
		Position = UDim2.fromScale(0.5, 0.01),
		Size = UDim2.fromScale(0.58, 0.58),
		BackgroundColor3 = Theme.white,
		ZIndex = 2,
		Parent = parent,
	}, { Ui.round(), Ui.stroke(4), Ui.gradient(Ui.shade(who.color, 0.35), Ui.shade(who.color, -0.1)) })
	local plate = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.49, 0.49),
		BackgroundColor3 = Ui.shade(who.color, 0.7),
		ZIndex = 3,
		Parent = parent,
	}, { Ui.round(), Ui.stroke(2.5) })
	-- the initial shows until the picture has loaded, or if it never does
	Ui.fit(string.upper(who.name:match(utf8.charpattern) or "?"), 90, {
		Position = UDim2.fromScale(0.15, 0.15),
		Size = UDim2.fromScale(0.7, 0.7),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = plate,
	}, 3)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Avatar"
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.ZIndex = 2
	picture.Image = `rbxthumb://type=AvatarHeadShot&id={who.id}&w=150&h=150`
	local round = Ui.round()
	round.Parent = picture
	picture.Parent = plate
	if who.mine then
		Ui.frame({
			Name = "Ribbon",
			AnchorPoint = centre,
			Position = UDim2.fromScale(0.5, 0.51),
			Size = UDim2.fromScale(0.86, 0.17),
			BackgroundColor3 = Theme.white,
			ZIndex = 5,
			Parent = parent,
		}, {
			Ui.round(),
			Ui.stroke(4),
			Ui.gradient(Theme.tones.honey.light, Theme.tones.honey.face),
			Ui.fit("YOUR BASE", 44, {
				Position = UDim2.fromScale(0.06, 0.08),
				Size = UDim2.fromScale(0.88, 0.84),
				TextXAlignment = Enum.TextXAlignment.Center,
			}, 3),
		})
	end
	if who.member then -- subscribes to Roblox Plus or Premium
		Ui.fit(Members.SIGN, 90, {
			Name = "Premium",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.22, 0.14),
			Size = UDim2.fromScale(0.3, 0.3),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 6,
			Parent = parent,
		}, 4)
	end
	if who.safe then -- a new player other players can't attack yet
		Icons.view("shield", {
			Name = "Safe",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.78, 0.14),
			Size = UDim2.fromScale(0.3, 0.3),
			ZIndex = 6,
			Parent = parent,
		})
	end
	line(
		(if who.prestige then `★{who.prestige} ` else "") .. who.name,
		60,
		if who.mine then 0.69 else 0.64,
		0.2,
		Theme.white
	)
	if who.username and who.username ~= who.name then
		line("@" .. who.username, 36, if who.mine then 0.88 else 0.83, 0.12, Color3.fromRGB(216, 228, 242))
	end
end

local function remove(slot: string)
	local sign = signs[slot]
	if sign then
		sign.gui:Destroy()
		sign.anchor:Destroy()
		signs[slot] = nil
	end
end

local function put(slot: string, key: string, who: Who)
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	local at = plot.Position
	local anchor = Instance.new("Part")
	anchor.Name = "HomeAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at
	anchor.Parent = Workspace.CurrentCamera -- local, and never streamed
	local gui = Instance.new("BillboardGui")
	gui.Name = "HomeSign"
	gui.Adornee = anchor
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Enabled = false
	HomeSigns.draw(gui, who)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") -- not in a folder, which a respawn would empty
	signs[slot] = { key = key, mine = who.mine, at = at, left = plot.RightVector, gui = gui, anchor = anchor }
end

local function sync()
	local me = Players.LocalPlayer :: Player
	for slot, plot in State.world.plots do
		local level = WildBadge.level(plot)
		if level then
			local key = `{plot.name}\0{level}`
			if not signs[slot] or signs[slot].key ~= key then
				remove(slot)
				put(slot, key, {
					id = 0,
					name = ((plot.name or "Colony"):gsub("^Wild ", ""):gsub(" [IV]+$", "")),
					color = Raids.rank(level).color,
					mine = false,
					level = level,
				})
			end
			continue
		end
		local id = if plot.owner then tonumber(plot.owner) else nil
		if not id then
			remove(slot)
			continue
		end
		local player = Players:GetPlayerByUserId(id :: any)
		local name = plot.ownerName or (player and player.DisplayName) or "Someone"
		local username = if player then player.Name else nil
		local key =
			`{id}\0{name}\0{username}\0{plot.color}\0{plot.protectedUntil ~= nil}\0{plot.prestige}\0{plot.member}`
		if not signs[slot] or signs[slot].key ~= key then
			remove(slot)
			put(slot, key, {
				id = id,
				name = name,
				username = username,
				color = Palette.colony[plot.color or 1] or Palette.colony[1],
				mine = plot.owner == tostring(me.UserId),
				safe = plot.protectedUntil ~= nil,
				prestige = plot.prestige,
				member = plot.member,
			})
		end
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local screen = math.clamp(camera.ViewportSize.Y / 900, 0.6, 1.5)
	local learning = State.me ~= nil and (tonumber(State.me.settings.tutorial) or 0) < 100
	for _, sign in signs do
		local distance = (sign.at - eye).Magnitude
		local height, share = HomeSigns.pose(distance)
		local shown = share > 0.05 and not cinema and (sign.mine or eye.Y < MAP)
		if learning and sign.mine and distance < LEARNING then
			shown = false
		end
		if sign.mine and eye.Y > ABOVE and distance < ABOVE_NEAR then
			shown = false
		end
		if sign.gui.Enabled ~= shown then
			sign.gui.Enabled = shown
		end
		if shown then
			local whole = if sign.mine then MINE * screen else HomeSigns.size(distance, screen)
			local size = math.round(whole * share)
			if sign.gui.Size.Y.Offset ~= size then
				sign.gui.Size = UDim2.fromOffset(size, size)
			end
			local aside = if screen < SMALL then (HIGH - height) / (HIGH - LOW) else 0
			local offset = Vector3.new(0, height - DOWN * aside, 0) + sign.left * SIDE * aside
			if (sign.gui.StudsOffsetWorldSpace - offset).Magnitude > 0.05 then
				sign.gui.StudsOffsetWorldSpace = offset
			end
		end
	end
end

function HomeSigns.Start()
	Bridge.cinema:Connect(function(on)
		cinema = on
	end)
	State.observe("world.plots", sync)
	Players.PlayerAdded:Connect(sync) -- the plot can be known before the player's name is
	RunService.PreRender:Connect(step)
end
return HomeSigns
