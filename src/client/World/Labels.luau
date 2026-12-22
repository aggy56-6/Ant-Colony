--!strict
-- Billboards over the player's own buildings: dig countdowns, waiting output (tap to collect) and idle foragers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Format = require(ReplicatedStorage.Shared.Util.Format)

export type Label = {
	kind: string,
	gui: BillboardGui,
	anchor: BasePart,
	last: string,
	set: (text: string, fraction: number, full: boolean) -> (),
	destroy: () -> (),
}

local Labels = {}
local folder: Folder? = nil

-- PlayerGui rather than the world: buttons in a BillboardGui only take clicks from there.
local function home(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "WorldLabels"
		f.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
		folder = f
	end
	return folder :: Folder
end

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
	gui.ResetOnSpawn = false
	gui.Parent = home()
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

function Labels.idle(at: Vector3): Label
	local gui, anchor = billboard(at, UDim2.fromScale(8, 1.7), 90)
	Ui.frame({
		Size = UDim2.fromScale(0.96, 0.8),
		Position = UDim2.fromScale(0.02, 0.1),
		BackgroundColor3 = Theme.tones.stone.lip,
		Parent = gui,
	}, {
		Ui.round(),
		Ui.stroke(2),
		Ui.fit("Needs a worker", 60, {
			Size = UDim2.fromScale(0.9, 0.8),
			Position = UDim2.fromScale(0.05, 0.1),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2),
	})
	return finish("idle", gui, anchor, function() end)
end

-- A bubble in the material's colour that swells as the forager's storage fills.
function Labels.output(at: Vector3, color: Color3, onTap: () -> ()): Label
	local gui, anchor = billboard(at, UDim2.fromScale(3, 3), 130)
	gui.Active = true
	local amount = Ui.fit("", 70, {
		Size = UDim2.fromScale(0.8, 0.5),
		Position = UDim2.fromScale(0.1, 0.25),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2.5)
	local ball = Ui.frame({
		Size = UDim2.fromScale(0.92, 0.92),
		Position = UDim2.fromScale(0.04, 0.04),
		BackgroundColor3 = Theme.white,
	}, {
		Ui.round(),
		Ui.gradient(Ui.shade(color, 0.3), Ui.shade(color, -0.12)),
	})
	local rim = Ui.stroke(3) :: any
	rim.Parent = ball
	local shine = Ui.frame({
		Size = UDim2.fromScale(0.26, 0.16),
		Position = UDim2.fromScale(0.2, 0.13),
		Rotation = -24,
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.35,
		ZIndex = 2,
	}, { Ui.round() })
	local button, body =
		Ui.pressable({ Size = UDim2.fromScale(1, 1), Parent = gui, Selectable = false }, onTap, "")
	button.Name = "Collect"
	ball.Parent, shine.Parent, amount.Parent = body, body, body
	return finish("output", gui, anchor, function(value: string, fraction: number, full: boolean)
		local s = 2.8 + 2.6 * math.sqrt(math.clamp(fraction, 0, 1))
		gui.Size = UDim2.fromScale(s, s)
		amount.Text = value
		rim.Color = if full then Theme.tones.berry.face else Theme.ink
	end)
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
