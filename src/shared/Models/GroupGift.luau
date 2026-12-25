--!strict
-- The stand with the group's gift, beside the gate: a wrapped present on a block and the ant who looks after it, in party
-- hat and bow tie. Front to -Z, 15 studs wide and as high. `Ant` and `Present` are trees of hinges (see Models/Keeper),
-- which client/World/GiftPoses moves; everything else stands still.
local Keeper = require(script.Parent.Keeper)
local Kit = require(script.Parent.Kit)
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, shade = Kit.rgb, Kit.shade
local joint, bar = Keeper.joint, Keeper.bar
local WOOD = Enum.Material.Wood

local RED, GOLD, CREAM = rgb(226, 62, 66), rgb(255, 204, 70), rgb(255, 246, 226)
local SKIN, DARK = rgb(232, 146, 66), rgb(112, 60, 38)
local PLANK, TRIM = rgb(236, 192, 132), rgb(160, 110, 68)

local GroupGift = {
	ANT = C(-3.7, 1, 0.2),
	PRESENT = C(3.5, 2.4, -0.6), -- the middle of its underside
	HEAD = V(5.4, 4.4, 4.6),
	EYE = 1.55,
	TALL = 7, -- the present, up to the bow
}

local function stand(m: Model)
	Kit.block(m, C(0, 0.45, 0.4), V(15, 0.9, 11), { color = TRIM, material = WOOD, collide = true })
	Kit.block(m, C(0, 0.75, 0.4), V(14, 0.5, 10), { color = PLANK, studs = "top", collide = true })
	Kit.block(m, C(3.5, 1.7, -0.6), V(7, 1.4, 7), { color = CREAM, studs = "top", collide = true })
	Kit.block(m, C(3.5, 1.35, -0.6), V(7.3, 0.5, 7.3), { color = RED, shadow = false })
	-- bunting between two poles
	local high = 12.4
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 6.75, 6.9, 5.15), V(0.8, 12.4, 0.8), { color = TRIM, material = WOOD })
		Kit.block(m, C(x * 6.75, 13.4, 5.15), V(1.3, 1.3, 1.3), { color = GOLD })
	end
	local COLORS = { RED, GOLD, CREAM, GOLD, RED }
	local function hang(x: number): Vector3 -- the string sags
		return V(x, high - 1.5 * (1 - (x / 6.6) ^ 2), 5.15)
	end
	for i = 0, 5 do
		local from, to = hang(-6.6 + i * 2.2), hang(-4.4 + i * 2.2)
		bar(m, from, to, 0.24, TRIM)
		local color = COLORS[i]
		if color then
			Kit.block(m, C(from) * C(0, -1.05, 0) * A(0, 0, from.X * 0.04), V(1.5, 2, 0.3), { color = color })
		end
	end
end

local function present(parent: Model)
	local m = joint(parent, "Present", GroupGift.PRESENT)
	local at = GroupGift.PRESENT
	local ribbon = { color = GOLD, shadow = false }
	Kit.block(m, at * C(0, 2.2, 0), V(5.6, 4.4, 5.6), { color = RED, studs = "all", collide = true })
	Kit.block(m, at * C(0, 2.2, 0), V(1.4, 4.38, 5.96), ribbon)
	Kit.block(m, at * C(0, 2.2, 0), V(5.96, 4.38, 1.4), ribbon)
	-- what shines out when the lid comes up
	Kit.block(m, at * C(0, 4.42, 0), V(4.8, 0.2, 4.8), {
		color = rgb(255, 236, 150),
		material = Enum.Material.Neon,
		shadow = false,
	})
	local lid = joint(m, "Lid", at * C(0, 4.56, 3)) -- on its back edge
	local top = at * C(0, 5.26, 0)
	Kit.block(lid, top, V(6.4, 1.4, 6.4), { color = shade(RED, 0.16), studs = "top" })
	Kit.block(lid, top, V(1.4, 1.7, 6.7), ribbon)
	Kit.block(lid, top, V(6.7, 1.7, 1.4), ribbon)
	local bow = joint(lid, "Bow", top * C(0, 0.8, 0))
	for _, x in { -1, 1 } do
		local loop = top * C(x * 1.5, 1.55, 0) * A(0, 0, x * 0.5)
		Kit.block(bow, loop, V(2.3, 1.7, 1.3), { color = shade(GOLD, 0.12) })
		Kit.block(
			bow,
			loop * C(x * 0.1, 0, 0),
			V(1.2, 0.7, 1.4),
			{ color = shade(GOLD, -0.35), shadow = false }
		)
	end
	Kit.block(bow, top * C(0, 1.3, 0), V(1.2, 1.2, 1.6), { color = GOLD })
end

local function ant(parent: Model)
	local cf = GroupGift.ANT
	local m = joint(parent, "Ant", cf)
	for _, x in { -1, 1 } do
		Kit.block(m, cf * C(x * 1.1, 0.5, -0.5), V(1.4, 1, 2.2), { color = DARK })
	end
	Kit.block(m, cf * C(0, 3, 0.1), V(3.8, 4.2, 3.2), { color = SKIN })
	Kit.block(m, cf * C(0, 2.8, -1.5), V(2.7, 3, 0.5), { color = rgb(255, 214, 150), shadow = false })
	local behind = cf * C(0, 3, 3) * A(-0.35, 0, 0)
	local tail = joint(m, "Tail", cf * C(0, 2.8, 1.4))
	Kit.block(tail, behind, V(4.6, 4.2, 3), { color = shade(SKIN, 0.08) })
	Kit.block(tail, behind * C(0, 0, 0.7), V(4.84, 4.44, 0.7), { color = DARK, shadow = false })
	Kit.block(tail, behind * C(0, -0.1, 2), V(3.3, 3, 1.4), { color = shade(SKIN, -0.14) })

	local top = joint(m, "Head", cf * C(0, 5.2, 0))
	local face = cf * C(0, 7.4, -0.5)
	Kit.block(top, face, GroupGift.HEAD, { color = SKIN })
	Keeper.eyes(top, face, GroupGift.HEAD, GroupGift.EYE)
	Keeper.lids(top, face, GroupGift.HEAD, GroupGift.EYE, shade(SKIN, -0.25))
	Kit.block(top, face * C(0, -1.1, -2.3), V(1.7, 0.45, 0.24), { color = rgb(120, 40, 36), shadow = false })
	for _, x in { -1, 1 } do
		Kit.block(top, face * C(x * 0.95, -0.85, -2.3), V(0.45, 0.5, 0.24), {
			color = rgb(120, 40, 36),
			shadow = false,
		})
		Kit.block(top, face * C(x * 1.9, -1.05, -2.3), V(0.9, 0.6, 0.16), {
			color = rgb(255, 140, 120),
			shadow = false,
		})
		local root, elbow = V(x * 1.9, 9.4, -1.4), V(x * 3.2, 11.9, -2)
		local feeler = joint(top, if x < 0 then "AntL" else "AntR", cf * C(root))
		bar(feeler, cf * root, cf * elbow, 0.55, DARK)
		bar(feeler, cf * elbow, cf * V(x * 4.4, 12, -4), 0.48, DARK)
	end
	-- a pointed hat, worn askew
	local seat = cf * C(0.5, 9.55, 0.1) * A(0, 0, -0.14)
	local hat = joint(top, "Hat", seat)
	for i, size in { 3.2, 2.3, 1.4 } do
		Kit.block(hat, seat * C(0, i * 1.25 - 0.55, 0), V(size, 1.25, size), {
			color = if i == 2 then CREAM else RED,
		})
	end
	Kit.block(hat, seat * C(0, 4.2, 0), V(1.1, 1.1, 1.1), { color = GOLD })
	-- the bow tie
	for _, x in { -1, 1 } do
		Kit.block(m, cf * C(x * 0.95, 4.65, -1.75) * A(0, 0, x * 0.25), V(1.4, 1.2, 0.5), { color = RED })
	end
	Kit.block(m, cf * C(0, 4.65, -1.85), V(0.7, 0.8, 0.6), { color = GOLD, shadow = false })

	local reach = { V(2, 4.2, -0.5), V(4, 2.9, -1.7), V(2.5, 3.4, -4) }
	Keeper.arm(m, cf, -1, reach, 0.85, SKIN)
	local hand = Keeper.arm(m, cf, 1, reach, 0.85, SKIN)
	Kit.block(hand, cf * C(reach[3]) * C(0.1, 0, -0.65), V(1.9, 1.9, 0.4), { -- a cloth to polish with
		color = rgb(150, 214, 236),
		material = Enum.Material.Fabric,
		shadow = false,
	})
end

function GroupGift.build(): Model
	local m = Kit.model("GroupGift")
	stand(m)
	present(m)
	ant(m)
	return m
end
return GroupGift
