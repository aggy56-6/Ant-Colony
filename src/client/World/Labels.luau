--!strict
-- Billboards over the player's own buildings: dig countdowns, and a panel per forager or granary (tap to collect).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Cards = require(Client.UI.Cards)
local Icons = require(Client.UI.Icons)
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
	set: (text: string, fraction: number, full: boolean) -> (),
	destroy: () -> (),
}
export type Forager = Label & {
	key: (name: string?) -> (),
	crew: (here: number, wanted: number) -> (),
}

-- A panel is a button. Under a finger it is a quarter bigger, and stops shrinking this many studs away, where it is
-- about 75 x 37 pixels on a phone.
local FINGER, FINGER_FAR = 1.25, 36

local Labels = {}

local function billboard(at: Vector3, size: UDim2, reach: number): (BillboardGui, BasePart)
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
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = reach
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	-- PlayerGui, because buttons in a BillboardGui only take clicks from there; and directly in it, because a folder
	-- would be emptied with the character.
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return gui, anchor
end

local function finish(kind: string, gui: BillboardGui, anchor: BasePart, set: any): Label
	return {
		kind = kind,
		gui = gui,
		anchor = anchor,
		last = "",
		set = set,
		destroy = function()
			gui:Destroy()
			anchor:Destroy()
		end,
	}
end

function Labels.dig(at: Vector3): Label
	local gui, anchor = billboard(at, UDim2.fromScale(9, 1.9), 220)
	-- scale-sized so the bar shrinks with distance like the site it belongs to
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
	Ui.frame({
		Size = UDim2.fromScale(0.96, 0.8),
		Position = UDim2.fromScale(0.02, 0.1),
		BackgroundColor3 = Theme.soilDark,
		Parent = gui,
	}, { Ui.round(), Ui.stroke(2), fill, text })
	return finish("dig", gui, anchor, function(value: string, fraction: number, _full: boolean)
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
	local PANEL, TALL = 2.9, 4
	local tall = if material then TALL else PANEL
	local touch = Pointer.kind() == "touch"
	local grow = if touch then FINGER else 1
	local gui, anchor = billboard(at, UDim2.fromScale(8 * grow, tall * grow), 130)
	if touch then
		gui.DistanceUpperLimit = FINGER_FAR
	end
	gui.Name = if material then "ForagerPanel" else "GranaryPanel"
	gui.Active = true
	local button, whole =
		Ui.pressable({ Size = UDim2.fromScale(1, 1), Parent = gui, Selectable = false }, onTap, "")
	local body = Ui.frame({ Name = "Upper", Size = UDim2.fromScale(1, PANEL / tall), Parent = whole })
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
	Icons.view(if material then "m:" .. material else "stash", {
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
	local label = finish(
		if material then "forager" else "granary",
		gui,
		anchor,
		function(value: string, fraction: number, full: boolean)
			local before = fill.Size.X.Scale
			local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
			if before - size.X.Scale > 0.05 then
				Ui.tween(fill, 0.25, { Size = size }) -- emptied
			else
				fill.Size = size
			end
			fill.Visible = fraction > 0.02
			fill.BackgroundColor3 = if full then Theme.tones.berry.face else color
			rim.Color = if full then Theme.tones.honey.light else Theme.ink
			text.Text = value
		end
	) :: any
	-- The key that collects from here, or nil.
	label.key = function(name: string?)
		key.Visible = name ~= nil
		letter.Text = name or ""
	end
	-- Who works here: calm when every job is filled, orange when some are free, red when nobody came.
	label.crew = function(here: number, wanted: number)
		staff.Text = if here < wanted
			then `Needs {wanted - here} more workers`
			else `{here}/{wanted} workers`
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
	local gui, anchor = billboard(at, UDim2.fromScale(7, 2.6), 200)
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
