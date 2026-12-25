--!strict
-- What grows on the mound of a wild colony, so its level can be seen from across the yard: nothing at level I, thorns
-- round the foot from II, a second ring from III, a crown and a glowing crater from IV, great horns at V. The pivot is
-- that of the mound itself (World/Layout.mound); every piece grows out of a storey of it.
local Raids = require(script.Parent.Parent.Config.Raids)
local Kit = require(script.Parent.Kit)

local C, V = CFrame.new, Vector3.new
local THORN = Kit.rgb(134, 74, 66)
local DOOR = 40 -- degrees left and right of the doorway that stay free
local WildMound = {}

-- Curves upwards and gets thinner; `out` is the way it grows, seen from above.
local function thorn(model: Model, foot: Vector3, out: Vector3, length: number, thick: number, tip: Color3?)
	local from = foot
	for i = 1, 4 do
		local rise = math.rad(12 + i * 13)
		local to = from + (out * math.cos(rise) + V(0, math.sin(rise), 0)) * length / 4
		local size = thick * (1.18 - i * 0.24)
		local glows = i == 4 and tip ~= nil
		Kit.block(
			model,
			CFrame.lookAt((from + to) / 2, to, Vector3.yAxis),
			V(size, size, length / 4 + size * 0.4),
			{
				color = if glows then tip else Kit.shade(THORN, i * 0.09 - 0.12),
				material = if glows then Enum.Material.Neon else nil,
				shadow = i < 3,
			}
		)
		from = to
	end
end

local function ring(
	model: Model,
	row: { y: number, radius: number, count: number, free: number },
	length: number,
	thick: number,
	tip: Color3?
)
	for i = 1, row.count do
		local turn = (i - 0.5) * 360 / row.count
		if math.min(turn, 360 - turn) >= row.free then
			local a = math.rad(turn)
			local out = V(math.sin(a), 0, -math.cos(a))
			-- every second one is shorter, or it looks like a cogwheel
			thorn(
				model,
				out * row.radius + V(0, row.y, 0),
				out,
				length * (if i % 2 == 0 then 0.72 else 1),
				thick,
				tip
			)
		end
	end
end

function WildMound.build(level: number): Model
	local model = Kit.model("WildMound")
	local color = Raids.rank(level).color
	local tip = if level >= 3 then color else nil
	if level >= 2 then
		ring(model, { y = 2.4, radius = 36, count = 12, free = DOOR }, 16 + level * 2, 4.2 + level * 0.4, tip)
	end
	if level >= 3 then
		ring(model, { y = 13.6, radius = 26, count = 10, free = 0 }, 12 + level * 2, 3.4 + level * 0.3, tip)
	end
	if level >= 4 then
		ring(model, { y = 30.5, radius = 10, count = 8, free = 0 }, 12 + level * 2, 3.8, tip)
		local glow = Kit.block(
			model,
			C(0, 33.6, 0),
			V(13, 0.8, 13),
			{ color = color, material = Enum.Material.Neon, shadow = false }
		)
		Kit.light(glow, color, 50, 1.6)
	end
	if level >= 5 then
		for _, x in { -1, 1 } do -- over the doorway, like jaws
			thorn(model, V(x * 11, 13, -40), V(x * 0.94, 0, -0.34).Unit, 34, 6, tip)
		end
	end
	return model
end
return WildMound
