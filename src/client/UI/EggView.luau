--!strict
-- Queen eggs inside the interface: a still picture for lists, and one that lives and can crack open for a stage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Models.Eggs)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Ui = require(script.Parent.Ui)

export type View = { root: Frame, crack: (number) -> () }

local OPTIONS: Model3D.Options = { yaw = 24, pitch = 12, zoom = 0.94 }
local EggView = {}

function EggView.picture(kind: string, props: Ui.Props?): Frame
	return Model3D.lazy(`egg:{kind}`, function()
		return Eggs.build(kind)
	end, OPTIONS, props)
end

-- `crack` goes from 0, whole, to 1, open.
function EggView.new(kind: string, props: Ui.Props): View
	local model = Eggs.build(kind)
	local root = Model3D.view(model, OPTIONS, props)
	local open = 0
	Motion.add(root, function(t)
		Eggs.pose(model, t, open)
	end)
	return {
		root = root,
		crack = function(k: number)
			open = k
			if Motion.still() then
				Eggs.pose(model, 0, k)
			end
		end,
	}
end
return EggView
