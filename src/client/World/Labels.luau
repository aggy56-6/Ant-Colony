--!strict
-- Billboards over the player's own buildings: dig countdowns, and a panel per forager or granary (tap to collect).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Cards = require(Client.UI.Cards)
local Icons = require(Client.UI.Icons)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Types = require(ReplicatedStorage.Shared.Types)
local Materials = require(ReplicatedStorage.Shared.Config.Materials)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Pointer = require(script.Parent.Pointer)

export type Label = {
	kind: string,
	gui: BillboardGui,
	anchor: BasePart,
	last: string,
	set: (text: string, fraction: number, level: Level) -> (),
	destroy: () -> (),
}
export type Level = "ok" | "near" | "full" -- how full it is, as in Facts.fill
export type Dot = Label & { show: (icon: string, level: Level, size: number) -> () }
export type Forager = Label & {
	key: (name: string?) -> (),
	crew: (here: number, wanted: number) -> (),
}

-- A label shrinks with distance like what it belongs to, but only between these two distances (studs): right in front of
-- the camera it would fill the screen, and far away nobody could read it. Under a finger a panel is a quarter bigger, about
-- 75 x 37 pixels on a phone at its smallest.
local NEAR, FAR = 24, 45
local FINGER, FINGER_FAR = 1.25, 36
local PANEL_WIDE, PANEL_TALL, GRANARY_TALL = 8, 4, 2.9 -- studs
local DIG_WIDE, DIG_TALL = 9, 1.9
-- A round picture is the same size from everywhere: pixels on a screen 900 high, and never less than this
local DOT, DOT_LEAST = { ok = 34, near = 44, full = 54 }, 24
local DOT_FAR, DOT_SHARE = 220, 0.65 -- beyond so many studs it gets a little smaller, down to this share
local COME, GO = 0.18, 0.14 -- seconds to grow and to shrink away

local Labels = {}

local function billboard(at: Vector3, size: UDim2): (BillboardGui, BasePart)
	local anchor = Instance.new("Part")
	anchor.Name = "LabelAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at
	anchor.Parent = Workspace.CurrentCamera -- local, and never saved or streamed
	local gui = Instance.new("BillboardGui")
	gui.Adornee = anchor
	gui.Size = size
	gui.SizeOffset = Vector2.new(0, 0.5) -- stands on its place, so it doesn't sink into the roof when it stays large
	gui.DistanceLowerLimit = NEAR
	gui.DistanceUpperLimit = FAR
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	-- PlayerGui, because buttons in a BillboardGui only take clicks from there; and directly in it, because a folder
	-- would be emptied with the character.
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return gui, anchor
end

-- `whole` = everything in the billboard. It grows out of its middle and shrinks back into it.
local function finish(kind: string, gui: BillboardGui, anchor: BasePart, whole: GuiObject, set: any): Label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.5
	scale.Parent = whole
	whole.AnchorPoint, whole.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	Ui.tween(scale, COME, { Scale = 1 }, Enum.EasingStyle.Back)
	return {
		kind = kind,
		gui = gui,
		anchor = anchor,
		last = "",
		set = set,
		destroy = function()
			gui.Name = "Leaving"
			Ui.tween(scale, GO, { Scale = 0 })
			task.delay(GO, function()
				gui:Destroy()
				anchor:Destroy()
			end)
		end,
	}
end

-- What the labels of a kind take up on this screen, in pixels, seen from `distance`: width, height, and of the dot.
function Labels.size(kind: string, distance: number, camera: Camera, level: Level): (number, number, number)
	local high = camera.ViewportSize.Y
	local touch = Pointer.kind() == "touch" and kind ~= "dig"
	local stud = high
		/ 2
		/ math.tan(math.rad(camera.FieldOfView) / 2)
		/ math.clamp(distance, NEAR, if touch then FINGER_FAR else FAR)
		* (if touch then FINGER else 1)
	local share = math.floor(math.clamp(DOT_FAR / distance, DOT_SHARE, 1) * 10 + 0.5) / 10 -- in steps, to rest between
	local dot = math.round(DOT[level] * math.clamp(high / 900, DOT_LEAST / DOT.ok, 1.4) * share)
	if kind == "dig" then
		return DIG_WIDE * stud, DIG_TALL * stud, dot
	end
	return PANEL_WIDE * stud, (if kind == "granary" then GRANARY_TALL else PANEL_TALL) * stud, dot
end

-- A round picture for whatever is too far away or too crowded for more. Nearly full it is warm and hops, full it is
-- large and says so. A tap does the same as on the panel.
function Labels.dot(at: Vector3, onTap: () -> ()): Dot
	local gui, anchor = billboard(at, UDim2.fromOffset(DOT.ok, DOT.ok))
	gui.Name = "BuildingDot"
	gui.Active = true
	local button = Instance.new("TextButton")
	button.Name = "Collect"
	button.Text = ""
	button.AutoButtonColor, button.Selectable = false, false
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.Activated:Connect(onTap)
	button.Parent = gui
	local label = finish("dot", gui, anchor, button, function() end) :: any
	label.show = function(icon: string, level: Level, size: number)
		if gui.Size.X.Offset ~= size then
			gui.Size = UDim2.fromOffset(size, size)
		end
		local key = `{icon}|{level}`
		if label.last == key then
			return
		end
		label.last = key
		for _, child in button:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local tone = Theme.tones[if level == "full" then "berry" else "honey"]
		local disc = Ui.frame({
			Name = "Disc",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.88, 0.88),
			BackgroundColor3 = if level == "ok" then Theme.soilDark else tone.face,
			BackgroundTransparency = if level == "ok" then 0.35 else 0,
			Parent = button,
		}, {
			Ui.round(),
			if level == "ok" then Ui.stroke(1.5, Theme.white, 0.5) else Ui.stroke(3, Theme.tones.honey.light),
			Icons.flat(icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, if level == "full" then 0.4 else 0.5),
				Size = UDim2.fromScale(0.86, 0.86),
				ZIndex = 2,
			}),
		})
		if level == "full" then
			Ui.fit("FULL", 16, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1.02),
				Size = UDim2.fromScale(1.1, 0.4),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
				Parent = disc,
			}, 2.5)
		end
		if level ~= "ok" then
			Motion.bob(
				disc,
				size * (if level == "full" then 0.09 else 0.06),
				if level == "full" then 0.9 else 1.6
			)
		end
	end
	return label
end

function Labels.dig(at: Vector3): Label
	local gui, anchor = billboard(at, UDim2.fromScale(DIG_WIDE, DIG_TALL))
	local fill = Ui.frame(
		{ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.tones.honey.face },
		{ Ui.round() }
	)
	local text = Ui.fit("", 60, {
		Size = UDim2.fromScale(0.94, 0.86),
		Position = UDim2.fromScale(0.03, 0.07),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local bar = Ui.frame({
		Size = UDim2.fromScale(0.96, 0.8),
		BackgroundColor3 = Theme.soilDark,
		Parent = gui,
	}, { Ui.round(), Ui.stroke(2), fill, text })
	return finish("dig", gui, anchor, bar, function(value: string, fraction: number, _level: Level)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		fill.Visible = fraction > 0.04
		text.Text = value
	end)
end

-- Name, what it makes, a bar that fills from left to right, and for a forager who works there. The whole panel is the
-- button that empties it.
function Labels.forager(at: Vector3, def: Types.BuildingDef, onTap: () -> ()): Forager
	local material = def.material
	local color = if material then Materials.byId[material].color else Theme.tones.honey.face
	local tall = if material then PANEL_TALL else GRANARY_TALL
	local touch = Pointer.kind() == "touch"
	local grow = if touch then FINGER else 1
	local gui, anchor = billboard(at, UDim2.fromScale(PANEL_WIDE * grow, tall * grow))
	if touch then
		gui.DistanceUpperLimit = FINGER_FAR
	end
	gui.Name = if material then "ForagerPanel" else "GranaryPanel"
	gui.Active = true
	local button, whole =
		Ui.pressable({ Size = UDim2.fromScale(1, 1), Parent = gui, Selectable = false }, onTap, "")
	local body = Ui.frame({ Name = "Upper", Size = UDim2.fromScale(1, GRANARY_TALL / tall), Parent = whole })
	-- words only: a 3D ant on every panel would cost as much as the panel itself
	local staff = Ui.fit("", 60, {
		Name = "Crew",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.99),
		Size = UDim2.fromScale(0.8, 0.27),
		BackgroundColor3 = Theme.soilDark,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = material ~= nil,
		Parent = whole,
	}, 2.5)
	Ui.round().Parent = staff
	button.Name = "Collect"
	Ui.fit(def.name, 60, {
		Name = "Title",
		Position = UDim2.fromScale(0.02, 0),
		Size = UDim2.fromScale(0.96, 0.4),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.shade(Cards.tint(def.rarity), 0.25),
		ZIndex = 4,
		Parent = body,
	}, 2.5)
	local fill = Ui.frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		ZIndex = 2,
	}, { Ui.round() })
	local shine = Ui.frame({
		Position = UDim2.fromScale(0.04, 0.14),
		Size = UDim2.fromScale(0.92, 0.2),
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.6,
		ZIndex = 3,
		Parent = fill,
	}, { Ui.round() })
	shine.Name = "Shine"
	local text = Ui.fit("", 60, {
		Name = "Count",
		Size = UDim2.fromScale(0.7, 0.84),
		Position = UDim2.fromScale(0.12, 0.08),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	}, 2.5)
	local rim = Ui.stroke(2.5) :: any
	Ui.frame({
		Name = "Bar",
		Position = UDim2.fromScale(0.15, 0.44),
		Size = UDim2.fromScale(0.84, 0.46),
		BackgroundColor3 = Theme.soilDark,
		Parent = body,
	}, { Ui.round(), rim, fill, text })
	local picture = Icons.flat(if material then "m:" .. material else "stash", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.66),
		Size = UDim2.fromScale(0.22, 0.64),
		ZIndex = 6,
		Parent = body,
	})
	local letter = Ui.fit("E", 50, {
		Size = UDim2.fromScale(0.8, 0.8),
		Position = UDim2.fromScale(0.1, 0.08),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.ink,
		ZIndex = 8,
	}, 0)
	local key = Ui.frame({
		Name = "Key",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.67),
		Size = UDim2.fromScale(0.2, 0.56),
		BackgroundColor3 = Theme.white,
		Visible = false,
		ZIndex = 7,
		Parent = body,
	}, { Ui.corner(8), Ui.stroke(2.5), letter })
	local warm = false -- worth a trip: its goods hop until they are fetched
	local up = -1
	Motion.add(picture, function(t)
		local hop = if warm then math.abs(math.sin(t * 4)) * 0.16 else 0
		if hop ~= up then
			up = hop
			picture.Position = UDim2.fromScale(0, 0.66 - hop)
		end
	end)
	local label = finish(
		if material then "forager" else "granary",
		gui,
		anchor,
		button,
		function(value: string, fraction: number, level: Level)
			local before = fill.Size.X.Scale
			local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
			if before - size.X.Scale > 0.05 then
				Ui.tween(fill, 0.25, { Size = size }) -- emptied
			else
				fill.Size = size
			end
			fill.Visible = fraction > 0.02
			fill.BackgroundColor3 = if level == "ok" then color else Theme.level[level]
			rim.Color = if level == "ok" then Theme.ink else Theme.tones.honey.light
			text.Text = value
			warm = level ~= "ok"
		end
	) :: any
	-- The key that collects from here, or nil.
	label.key = function(name: string?)
		key.Visible = name ~= nil
		letter.Text = name or ""
	end
	-- Who works here: calm when every job is filled, orange when some are free, red when nobody came.
	label.crew = function(here: number, wanted: number)
		staff.Text = if here < wanted then `Needs {wanted - here} more workers` else `{here}/{wanted} workers`
		staff.TextColor3 = if here >= wanted then Theme.white else Theme.tones.honey.light
		staff.BackgroundColor3 = if here == 0
			then Theme.tones.berry.face
			elseif here < wanted then Theme.tones.honey.lip
			else Theme.soilDark
		staff.BackgroundTransparency = if here < wanted then 0 else 0.25
	end
	return label
end

-- "+120" drifting up from a collected forager.
function Labels.gain(at: Vector3, amount: number, color: Color3)
	local gui, anchor = billboard(at, UDim2.fromScale(7, 2.6))
	Ui.fit("+" .. Format.short(amount), 64, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.shade(color, 0.35),
		Parent = gui,
	}, 3)
	Ui.tween(gui, 0.9, { StudsOffsetWorldSpace = Vector3.new(0, 5, 0) })
	task.delay(0.9, function()
		gui:Destroy()
		anchor:Destroy()
	end)
end
return Labels
