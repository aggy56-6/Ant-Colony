--!strict
-- What a player's colony has built on the mound behind its base, see Config/MoundGrowth. Every stage is a piece of its
-- own that is added to those before: pennants by the door; a terrace between two chimneys; roofed turrets on the
-- shoulders; a tower out of the crater; a golden crown with the flag, back spires and strings of lamps.
-- The pivot is that of the mound itself (World/Layout.mound). Nothing stands on the ground where somebody may walk.
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.World.Props)

local C, V, A = CFrame.new, Vector3.new, CFrame.Angles
local M = Enum.Material
local SOIL = Kit.rgb(184, 134, 88)
local GOLD, LAMP = Kit.rgb(255, 196, 66), Kit.rgb(255, 214, 128)
local WOOD = Kit.shade(Props.BARK, 0.2)
local SIDES = { -1, 1 }

local ColonyMound = {}

local function lit(parent: Instance, at: CFrame, size: Vector3, color: Color3?): Part
	return Kit.block(parent, at, size, { color = color or LAMP, material = M.Neon, shadow = false })
end

-- A window looking towards the gate; `at` is on the wall.
local function window(parent: Instance, at: CFrame, size: number)
	Kit.block(parent, at, V(size + 1.6, size + 1.8, 1), { color = WOOD, material = M.Wood, shadow = false })
	lit(parent, at, V(size, size + 0.2, 1.6))
end

-- Cloth in the colony's colour with a golden hem, hanging down from `at`.
local function banner(parent: Instance, at: CFrame, width: number, length: number, color: Color3)
	Kit.block(parent, at * C(0, -length / 2, 0), V(width, length, 0.5), { color = color, shadow = false })
	Kit.block(parent, at * C(0, -length + 0.6, 0), V(width + 0.5, 1.4, 0.9), { color = GOLD, shadow = false })
end

-- A stepped roof; its foot is at `at`. Returns how high it ends.
local function roof(parent: Instance, at: CFrame, widths: { number }, step: number, color: Color3): number
	for i, w in widths do
		Kit.block(
			parent,
			at * C(0, (i - 0.5) * step, 0),
			V(w, step, w),
			{ color = Kit.shade(color, (i - 1) * 0.09), studs = "top", shadow = i == 1 }
		)
	end
	return #widths * step
end

local stages: { (Model, Color3) -> () } = {
	function(m, color)
		for _, x in SIDES do
			Kit.block(m, C(x * 21, 8, -43.4), V(1.2, 17, 1.2), { color = WOOD, material = M.Wood })
			Kit.block(
				m,
				C(x * 21, 15.2, -44.2),
				V(8, 1, 1),
				{ color = WOOD, material = M.Wood, shadow = false }
			)
			banner(m, C(x * 21, 14.6, -44.3), 6, 9, color)
		end
	end,
	function(m, color)
		-- the terrace over the door
		Kit.block(m, C(0, 17.2, -28.2), V(37, 1.2, 11), { color = WOOD, material = M.Wood })
		Kit.block(
			m,
			C(0, 21.4, -33.2),
			V(38, 0.9, 1),
			{ color = Kit.shade(WOOD, 0.2), material = M.Wood, shadow = false }
		)
		for i = -2, 2 do
			Kit.block(
				m,
				C(i * 9, 19.4, -33.2),
				V(1.3, 4.4, 1.3),
				{ color = WOOD, material = M.Wood, shadow = false }
			)
		end
		for i = -1.5, 1.5 do
			Kit.block(
				m,
				C(i * 9, 18.8, -34.1),
				V(6, 4.4, 0.5),
				{ color = if i % 1 == 0.5 and math.abs(i) == 0.5 then color else GOLD, shadow = false }
			)
		end
		for _, x in SIDES do
			lit(m, C(x * 18, 23, -33.2), V(2.4, 2.6, 2.4))
			-- a crooked chimney
			Kit.block(m, C(x * 20, 27, 2), V(8, 13, 8), { color = SOIL, studs = "all" })
			Kit.block(
				m,
				C(x * 21, 37.5, 2.6),
				V(6.4, 9, 6.4),
				{ color = Kit.shade(SOIL, 0.12), studs = "all" }
			)
			Kit.block(m, C(x * 21.6, 42.6, 2.8), V(8, 2, 8), { color = Kit.shade(SOIL, 0.24), studs = "top" })
			lit(m, C(x * 21.6, 43.3, 2.8), V(5, 1.4, 5), Kit.rgb(255, 150, 60))
		end
	end,
	function(m, color)
		for _, x in SIDES do
			local at = C(x * 36, 0, -6)
			Props.tier(m, at * C(0, 3, 0), 18, 18, { color = Kit.shade(SOIL, -0.04), studs = "all" })
			Props.tier(m, at * C(0, 20, 0), 9, 15, { color = Kit.shade(SOIL, 0.1), studs = "top" })
			Kit.block(m, at * C(0, 21, 0), V(19.4, 1.6, 19.4), { color = WOOD, material = M.Wood })
			window(m, at * C(0, 25.2, -7.5), 4)
			banner(m, at * C(0, 20, -9.4), 7, 12, color)
			local top = 29 + roof(m, at * C(0, 29, 0), { 19, 13.5, 8 }, 3.4, color)
			lit(m, at * C(0, top + 1.6, 0) * A(0, math.pi / 4, 0), V(3.2, 3.2, 3.2), GOLD)
		end
	end,
	function(m, color)
		Props.tier(m, C(0, 32, 0), 15, 20, { color = SOIL, studs = "all" })
		Props.tier(m, C(0, 47, 0), 13, 16, { color = Kit.shade(SOIL, 0.12), studs = "top" })
		Kit.block(m, C(0, 47.4, 0), V(25, 1.6, 25), { color = WOOD, material = M.Wood })
		window(m, C(0, 53.4, -8), 5)
		for _, x in SIDES do
			window(m, C(x * 5.2, 39, -10), 3)
			lit(m, C(x * 11, 49.9, -11), V(2.4, 3.4, 2.4))
			lit(m, C(x * 11, 49.9, 11), V(2.4, 3.4, 2.4))
			banner(m, C(x * 10.4, 46.4, 0) * A(0, math.pi / 2, 0), 9, 11, color)
			for _, z in SIDES do
				Kit.block(
					m,
					C(x * 6.6, 62.6, z * 6.6),
					V(4.6, 4.4, 4.6),
					{ color = Kit.shade(SOIL, 0.24), studs = "top", shadow = false }
				)
			end
		end
		Kit.block(m, C(0, 58.6, 0), V(17.4, 2.2, 17.4), { color = color, shadow = false })
	end,
	function(m, color)
		local top = 64 + roof(m, C(0, 64, 0), { 19, 14, 9 }, 3.6, GOLD)
		local gem = lit(m, C(0, top + 3, 0) * A(0, math.pi / 4, 0), V(6, 6, 6), Kit.rgb(255, 160, 48))
		Kit.light(gem, GOLD, 60, 1.4)
		Kit.block(m, C(0, top + 14, 0), V(1.4, 17, 1.4), { color = WOOD, material = M.Wood })
		for i = 0, 2 do -- the flag, a little further back with every piece
			Kit.block(
				m,
				C(3.4 + i * 5.4, top + 17 - i * 0.7, i * 0.7),
				V(5.6, 9 - i * 1.4, 0.6),
				{ color = Kit.shade(color, i % 2 * 0.14), shadow = false }
			)
		end
		lit(m, C(0, top + 23.4, 0), V(2.6, 2.6, 2.6), GOLD)
		for _, x in SIDES do
			-- spires behind the shoulders
			local at = C(x * 25, 0, 23)
			Kit.block(m, at * C(0, 26, 0), V(11, 34, 11), { color = Kit.shade(SOIL, 0.05), studs = "all" })
			Kit.block(m, at * C(0, 39, 0), V(11.8, 2.4, 11.8), { color = color, shadow = false })
			local tip = 43 + roof(m, at * C(0, 43, 0), { 13.4, 9, 4.6 }, 3.6, GOLD)
			lit(m, at * C(0, tip + 1, 0), V(2, 2, 2))
			-- lamps on a string from the tower's balcony to the turret
			local last = V(x * 12, 48, -9)
			for i = 1, 4 do
				local u = i / 4
				local to = V(x * (12 + 23 * u), 48 - 7.6 * u - 16 * u * (1 - u), -9 + 1.5 * u)
				local mid = (last + to) / 2
				Kit.block(
					m,
					CFrame.lookAt(mid, to),
					V(0.5, 0.5, (to - last).Magnitude + 0.3),
					{ color = WOOD, shadow = false }
				)
				if i < 4 then
					lit(m, C(to - V(0, 1.4, 0)), V(2, 2.4, 2), if i == 2 then color else nil)
				end
				last = to
			end
		end
	end,
}
ColonyMound.STAGES = #stages
ColonyMound.TOP = { 17, 44, 43, 65, 100 } -- how high each piece reaches, in studs

-- Only what this stage adds.
function ColonyMound.build(stage: number, color: Color3): Model
	local _, _, value = color:ToHSV()
	local model = Kit.model("ColonyMound" .. stage)
	stages[stage](model, if value < 0.5 then Kit.shade(color, 0.3) else color)
	return model
end
return ColonyMound
