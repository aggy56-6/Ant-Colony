--!strict
-- A keeper from Models/World/Market as a tree of hinges. Every Model inside the keeper is one, turning about its own
-- pivot; the parts directly in the keeper are its body. A pose sets `turn` by name, `Rig.place` moves the parts.
local Workspace = game:GetService("Workspace")

export type Joint = { name: string, parent: number, rest: CFrame } -- `rest`: the hinge, seen from the parent's
export type Rig = {
	model: Model,
	base: CFrame, -- where it stands
	joints: { Joint },
	index: { [string]: number },
	parts: { BasePart },
	turn: { [string]: CFrame },
	offsets: { CFrame },
	owner: { number }, -- which joint moves each part
	hinges: { CFrame },
	frames: { CFrame },
}

local Rig = {}
-- Where a part belongs on its hinge. Remembered, because by the time a rig is made again its parts have moved.
local home: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

function Rig.new(model: Model): Rig
	local rig: Rig = {
		model = model,
		base = model:GetPivot(),
		joints = {},
		index = {},
		parts = {},
		turn = {},
		offsets = {},
		owner = {},
		hinges = {},
		frames = {},
	}
	local function visit(group: Model, parent: number, above: CFrame)
		local pivot = group:GetPivot()
		local n = #rig.joints + 1
		rig.joints[n] = { name = group.Name, parent = parent, rest = above:ToObjectSpace(pivot) }
		rig.index[group.Name] = n
		for _, child in group:GetChildren() do
			if child:IsA("BasePart") then
				local part = child :: BasePart
				local at = home[part] or pivot:ToObjectSpace(part.CFrame)
				home[part] = at
				table.insert(rig.parts, part)
				table.insert(rig.offsets, at)
				table.insert(rig.owner, n)
			elseif child:IsA("Model") then
				visit(child :: Model, n, pivot)
			end
		end
	end
	visit(model, 0, rig.base)
	return rig
end

-- Moves every part to the pose in `turn`; `root` is where the body is, seen from where it stands.
function Rig.place(rig: Rig, root: CFrame)
	local hinges = rig.hinges
	for i, joint in rig.joints do
		if joint.parent == 0 then
			hinges[i] = rig.base * root
		else
			local at = hinges[joint.parent] * joint.rest
			local turn = rig.turn[joint.name]
			hinges[i] = if turn then at * turn else at
		end
	end
	for i, offset in rig.offsets do
		rig.frames[i] = hinges[rig.owner[i]] * offset
	end
	Workspace:BulkMoveTo(rig.parts :: { any }, rig.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Rig.rest(rig: Rig)
	table.clear(rig.turn)
	Rig.place(rig, CFrame.identity)
end

local function between(from: Vector3, to: Vector3): CFrame
	local a, b = from.Unit, to.Unit
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1)))
end

-- Puts a hand ("L" or "R") at `target` with the elbow out towards `pole`, all seen from the body. The hand itself keeps
-- the angle `hold`, so that what it carries stays upright however the arm lies.
function Rig.reach(rig: Rig, side: string, target: Vector3, pole: Vector3, hold: CFrame?)
	local upper, fore, hand = rig.index["Arm" .. side], rig.index["Fore" .. side], rig.index["Hand" .. side]
	if not (upper and fore and hand) then
		return
	end
	local shoulder = rig.joints[upper].rest.Position
	local long, short = rig.joints[fore].rest.Position, rig.joints[hand].rest.Position
	local a, b = long.Magnitude, short.Magnitude
	local way = target - shoulder
	local length = math.clamp(way.Magnitude, math.abs(a - b) + 0.05, a + b - 0.02)
	local ahead = way.Unit
	local along = (a * a - b * b + length * length) / (2 * length)
	local out = pole - ahead * pole:Dot(ahead)
	local elbow = ahead * along + out.Unit * math.sqrt(math.max(0, a * a - along * along))
	local first = between(long, elbow)
	local second = between(short, ahead * length - elbow)
	rig.turn["Arm" .. side] = first
	rig.turn["Fore" .. side] = first:Inverse() * second
	rig.turn["Hand" .. side] = second:Inverse() * (hold or CFrame.identity)
end
return Rig
