--!strict
-- A big present on the back of an ant, who waits beside the gate. Front to -Z, about 11 studs wide and 15 high.
local Kit = require(script.Parent.Kit)

local RED, GOLD, ANT = Kit.rgb(226, 62, 66), Kit.rgb(255, 204, 70), Kit.rgb(122, 58, 34)
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles

return function(): Model
	local m = Kit.model("GroupGift")
	local ant = { color = ANT }
	local dark = { color = Kit.shade(ANT, -0.45), shadow = false }
	-- the ant
	Kit.egg(m, C(0, 3, 1.6), V(6.4, 3.6, 7.4), ant)
	Kit.egg(m, C(0, 3.1, -4.4), V(4.6, 4, 4), ant)
	for _, s in { -1, 1 } do
		Kit.ball(m, C(s * 1.35, 3.8, -5.8), 1.3, { color = Color3.new(1, 1, 1), shadow = false })
		Kit.ball(m, C(s * 1.35, 3.8, -6.3), 0.7, { color = Kit.rgb(24, 18, 22), shadow = false })
		Kit.limb(m, V(s * 0.9, 4.8, -5), V(s * 2.4, 7, -6.6), 0.45, dark)
		Kit.limb(m, V(s * 2.4, 7, -6.6), V(s * 3.2, 6.9, -8), 0.4, dark)
		Kit.limb(m, V(s * 0.8, 2, -6), V(s * 0.35, 1.5, -7.2), 0.6, dark)
		for i = -1, 1 do
			local z = i * 2.6 + 0.4
			Kit.limb(m, V(s * 2.6, 2.8, z), V(s * 4.8, 3.6, z + i * 0.8), 0.7, dark)
			Kit.limb(m, V(s * 4.8, 3.6, z + i * 0.8), V(s * 5.6, 0.2, z + i * 1.4), 0.6, dark)
		end
	end
	-- the present
	local box = C(0, 7.6, 1)
	Kit.block(m, box, V(8.4, 6, 8.4), { color = RED, collide = true })
	Kit.block(m, box, V(1.9, 6.08, 8.56), { color = GOLD, shadow = false })
	Kit.block(m, box, V(8.56, 6.08, 1.9), { color = GOLD, shadow = false })
	local lid = box * C(0, 3.6, 0)
	Kit.block(m, lid, V(9.4, 1.6, 9.4), Kit.studded({ color = Kit.shade(RED, 0.16) }))
	Kit.block(m, lid, V(1.9, 1.74, 9.56), { color = GOLD, shadow = false })
	Kit.block(m, lid, V(9.56, 1.74, 1.9), { color = GOLD, shadow = false })
	for _, s in { -1, 1 } do
		Kit.egg(
			m,
			lid * C(s * 1.9, 1.8, 0) * A(0, 0, s * 0.5),
			V(4, 2.2, 1.9),
			{ color = Kit.shade(GOLD, 0.15) }
		)
	end
	Kit.ball(m, lid * C(0, 1.5, 0), 1.9, { color = GOLD })
	return m
end
