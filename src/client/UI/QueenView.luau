--!strict
-- A queen who lives inside the interface: breathes, looks about and has something to do on demand. Each one moves a
-- hundred parts a step, so a screen shows a few at most; everywhere else Icons.queen is enough.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Queens = require(ReplicatedStorage.Shared.Models.Queens)
local Config = require(ReplicatedStorage.Shared.Config.Queens)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

export type Doing = "enter" | "crowned" | "own"
export type View = { root: Frame, act: (Doing) -> () }

local QueenView = {}
QueenView.options = { yaw = -33, pitch = 9, zoom = 0.96, figure = true } :: Model3D.Options

function QueenView.new(id: string, props: Ui.Props, aspect: number, first: Doing?): View
	local rig = Queens.build(id)
	local options = table.clone(QueenView.options)
	options.aspect = aspect
	local root = Model3D.view(rig.model, options, props)
	local frames: { CFrame } = {}
	local doing: Queens.Act? = if first then (rig :: any)[first] else nil
	local since: number? = nil
	Motion.add(root, function(t)
		local act, progress = doing, 0
		if Motion.still() then
			act, t = nil, 0.9 -- a good portrait
		elseif act then
			since = since or t
			progress = (t - (since :: number)) / act.seconds
			if progress >= 1 then
				doing, act = nil, nil
			end
		end
		Queens.pose(rig, CFrame.identity, t, frames, act, progress)
		for i, part in rig.parts do
			part.CFrame = frames[i]
		end
	end)
	return {
		root = root,
		act = function(what: Doing)
			doing, since = (rig :: any)[what], nil
		end,
	}
end

-- Her level as a row of dots, `size` high. Returns the row and a function that lights the first so many.
function QueenView.dots(size: number, props: Ui.Props): (Frame, (number) -> ())
	local dots: { Frame } = {}
	for i = 1, Config.LEVELS do
		dots[i] = Ui.frame({
			LayoutOrder = i,
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = Theme.soilDark,
		}, { Ui.round(), Ui.stroke(2.5) })
	end
	local row =
		Ui.frame({ Name = "Level", Size = UDim2.fromOffset(Config.LEVELS * (size + 5) - 5, size) }, dots)
	Ui.list("x", 5).Parent = row
	return Ui.apply(row, props),
		function(level: number)
			for i, dot in dots do
				dot.BackgroundColor3 = if i <= level then Theme.tones.honey.light else Theme.soilDark
			end
		end
end
return QueenView
