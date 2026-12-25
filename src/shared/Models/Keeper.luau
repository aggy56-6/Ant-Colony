--!strict
-- What the creatures who keep a stall are made of: a tree of hinges, square eyes with lids, jointed arms. For those of the
-- Market Log and the one with the group's gift; client/World/Keepers/Rig moves them.
local Kit = require(script.Parent.Kit)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb

local Keeper = {}

-- Dark square corner eyes with a glint, as on the walking ants. `head` is the size of the block they sit on.
function Keeper.eyes(m: Instance, cf: CFrame, head: Vector3, size: number)
	for _, x in { -1, 1 } do
		local at = cf * C(x * (head.X / 2 - size * 0.4), head.Y * 0.08, -head.Z / 2 + size * 0.4)
		Kit.block(m, at, V(size, size * 1.12, size), { color = rgb(24, 20, 26), shadow = false })
		Kit.block(
			m,
			at * C(x * size * 0.1, size * 0.24, -size * 0.36),
			V(0.46, 0.46, 0.36) * size,
			{ color = rgb(255, 252, 244), shadow = false }
		)
	end
end

function Keeper.bar(m: Instance, a: Vector3, b: Vector3, thick: number, color: Color3)
	local up = (b - a).Unit
	local cf = CFrame.fromMatrix((a + b) / 2, up:Cross(Vector3.yAxis).Unit, up)
	Kit.block(m, cf, V(thick, (b - a).Magnitude, thick), { color = color })
end

-- A piece that can move on its own: its pivot is the hinge. Client/World/Keepers/Rig moves these by name, so a keeper is a
-- tree of them; parts directly in the keeper are its body.
function Keeper.joint(parent: Instance, name: string, hinge: CFrame): Model
	local j = Kit.model(name)
	j.WorldPivot = hinge
	j.Parent = parent
	return j
end

-- Shoulder, elbow and hand, for the right side; `x` = -1 mirrors it. Returns the hand, for things to hold.
function Keeper.arm(
	keeper: Model,
	cf: CFrame,
	x: number,
	points: { Vector3 },
	thick: number,
	color: Color3
): Model
	local side = if x < 0 then "L" else "R"
	local flip = V(x, 1, 1)
	local shoulder, elbow, tip = points[1] * flip, points[2] * flip, points[3] * flip
	local upper = Keeper.joint(keeper, "Arm" .. side, cf * C(shoulder))
	Keeper.bar(upper, cf * shoulder, cf * elbow, thick, color)
	local fore = Keeper.joint(upper, "Fore" .. side, cf * C(elbow))
	Keeper.bar(fore, cf * elbow, cf * tip, thick * 0.86, Kit.shade(color, -0.12))
	local hand = Keeper.joint(fore, "Hand" .. side, cf * C(tip))
	Kit.block(hand, cf * C(tip), V(1.3, 1.3, 1.3) * thick, { color = color, shadow = false })
	return hand
end

-- Eyelids wait inside the head, where nobody sees them, and jump out to the eyes for a blink.
function Keeper.lids(headJoint: Model, cf: CFrame, head: Vector3, size: number, color: Color3)
	for _, x in { -1, 1 } do
		local lid = Keeper.joint(headJoint, if x < 0 then "LidL" else "LidR", cf)
		Kit.block(lid, cf * C(x * 1.2, 0, 0), V(1.1, 1.2, 1.1) * size, { color = color, shadow = false })
	end
end

return Keeper
