--!strict
-- Shows a player where to press without words: a bouncing arrow and a pulsing frame on any marked part of the interface,
-- and short cheers when something went well.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local Guide = { aimed = nil :: string? } -- what the arrow is on
local GOLD = Color3.fromRGB(255, 226, 90)
local marked: { [string]: GuiObject } = {}

-- Gives a button a name the tutorial can point at. The newest one with a name counts.
function Guide.mark(name: string, target: GuiObject)
	marked[name] = target
end

-- The marked thing, if the player can see it right now.
function Guide.find(name: string): GuiObject?
	local target = marked[name]
	local at: Instance? = target
	while at do
		if at:IsA("GuiObject") and not (at :: GuiObject).Visible then
			return nil
		elseif at:IsA("ScreenGui") then
			return if (at :: ScreenGui).Enabled then target else nil
		elseif at.Name == "Leaving" then
			return nil
		end
		at = at.Parent
	end
	return nil
end

-- Follows a marked part of the screen with a frame and an arrow from its left, without asking for a press.
export type Note = { aim: (string?) -> (), step: (number) -> () }
function Guide.note(layer: Frame): Note
	local ring = Ui.frame({ Name = "NoteRing", Visible = false, Parent = layer }, { Ui.corner(16) })
	local rim = Ui.stroke(6, GOLD) :: UIStroke
	rim.Parent = ring
	local arrow = Ui.label("►", 84, {
		Name = "NoteArrow",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(110, 100),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Visible = false,
		Parent = layer,
	}, 6)
	Motion.flow(arrow, "gold", 1.4, 90)
	arrow.TextColor3 = Theme.white
	local name: string? = nil
	return {
		aim = function(value)
			name = value
		end,
		step = function(t)
			local inst = if name then Guide.find(name) else nil
			ring.Visible, arrow.Visible = inst ~= nil, inst ~= nil
			if inst then
				local at = (inst.AbsolutePosition - layer.AbsolutePosition) / View.scale
				local size = inst.AbsoluteSize / View.scale
				local beat = if Motion.still() then 0 else math.sin(t * 6)
				ring.Position = UDim2.fromOffset(at.X - 4, at.Y - 4)
				ring.Size = UDim2.fromOffset(size.X + 8, size.Y + 8)
				rim.Transparency = 0.15 + 0.15 * beat
				arrow.Position = UDim2.fromOffset(at.X - 6 + 10 * beat, at.Y + size.Y / 2)
			end
		end,
	}
end

export type Pointer = { aim: (string?) -> boolean, step: (number) -> () }
-- One arrow for the whole tutorial. `aim` returns whether there was something to point at.
-- `small`: a hint nobody has to follow, so it takes less room and leaves a gamepad's selection alone.
function Guide.pointer(layer: Frame, small: boolean?): Pointer
	local scale = if small then 0.55 else 1
	local ring = Ui.frame({ Name = "Ring", Visible = false, Parent = layer }, { Ui.corner(24) })
	local rim = Ui.stroke(if small then 5 else 7, GOLD) :: UIStroke
	rim.Parent = ring
	local arrow = Ui.label("▼", 120 * scale, {
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(150 * scale, 140 * scale),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Visible = false,
		Parent = layer,
	}, 6 * scale)
	Motion.flow(arrow, "gold", 1.4, 90)
	arrow.TextColor3 = Theme.white
	local target: GuiObject? = nil
	local function hide()
		ring.Visible, arrow.Visible = false, false
	end
	return {
		aim = function(name: string?): boolean
			local found = if name then Guide.find(name) else nil
			if found ~= target then
				target = found
				if
					found
					and not small
					and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
				then
					GuiService.SelectedObject = if (found :: any).Selectable then found else nil :: any
				end
			end
			if not small then
				Guide.aimed = if found then name else nil
			end
			if not found then
				hide()
			end
			return found ~= nil
		end,
		step = function(t: number)
			local inst = target
			if not inst or not inst:IsDescendantOf(Players.LocalPlayer :: Player) then
				hide()
				return
			end
			local at = (inst.AbsolutePosition - layer.AbsolutePosition) / View.scale
			local size = inst.AbsoluteSize / View.scale
			local beat = if Motion.still() then 0 else math.sin(t * 6)
			local grow = 10 + 4 * beat
			ring.Position = UDim2.fromOffset(at.X - grow, at.Y - grow)
			ring.Size = UDim2.fromOffset(size.X + grow * 2, size.Y + grow * 2)
			rim.Transparency = 0.15 + 0.15 * beat
			local up = at.Y + size.Y / 2 < View.height * 0.42 -- near the top there is only room underneath
			arrow.Text = if up then "▲" else "▼"
			local gap = (72 + 12 * math.abs(beat)) * scale
			arrow.Position =
				UDim2.fromOffset(at.X + size.X / 2, if up then at.Y + size.Y + gap else at.Y - gap)
			ring.Visible, arrow.Visible = true, true
		end,
	}
end

-- A word in big moving letters that pops up over the game and is gone again. Never in the way of a tap.
function Guide.cheer(layer: Frame, text: string, big: boolean?)
	local old = layer:FindFirstChild("Cheer")
	if old then
		old:Destroy()
	end
	local holder = Ui.frame({
		Name = "Cheer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.new(0.8, 0, 0, if big then 130 else 100),
		Parent = layer,
	})
	if big then
		Motion.halo(holder, 560, GOLD, { ZIndex = 0 })
	end
	Ui.title(text, if big then 112 else 84, if big then "rainbow" else "gold", {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = holder,
	}, 7)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local pop = Motion.spring(holder, 1, 3, 0.38, function(value)
		scale.Scale = math.max(0.01, value)
	end)
	pop.set(0.2)
	pop.to(1)
	task.delay(if big then 2 else 1, function()
		if holder.Parent then
			pop.to(0)
			task.wait(0.35)
			holder:Destroy()
		end
	end)
end
return Guide
