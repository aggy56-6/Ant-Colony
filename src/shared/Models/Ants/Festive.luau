--!strict
-- The peacock spider, the champion of the reward calendar: a jumping spider with huge eyes and a fan of seven colours
-- over its back. The fan hangs on a joint of its own, so it can be thrown open, folded and shaken.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK = Rigger.INK
local NEON: Kit.Look = { material = Enum.Material.Neon }
local FUR: Kit.Look = { material = Enum.Material.Fabric }
local FUR_BIG: Kit.Look = { material = Enum.Material.Fabric, shadow = true }
-- from the middle feather outwards
local FEATHERS = { rgb(44, 150, 255), rgb(38, 214, 196), rgb(255, 202, 52), rgb(255, 82, 74) }

local function peacock(r: R)
	local coat, soft, cuff = rgb(48, 64, 136), rgb(96, 128, 216), rgb(252, 244, 232)
	local y = 1.4
	local face, front = V(0, y + 0.1, -0.75), V(1.9, 1.3, 1.5)
	r.block(BODY, face, front, coat, "keep", FUR_BIG)
	r.block(BODY, face + V(0, 0.7, 0.1), V(1.3, 0.2, 1.0), FEATHERS[4], nil, FUR) -- a red cap, worn with pride
	for side = -1, 1, 2 do
		-- a jumping spider is mostly eyes
		local at = face + V(side * 0.47, 0.14, -0.76)
		r.block(BODY, at, V(0.78, 0.82, 0.3), rgb(70, 226, 214), nil, NEON)
		r.block(BODY, at + V(0, 0, -0.14), V(0.5, 0.56, 0.22), INK)
		local root = V(side * 0.36, y - 0.3, -1.4)
		local feeler = r.joint(K.Arm, root, BODY, { side = side, amp = 0.9 })
		r.block(feeler, root + V(0, -0.14, -0.18), V(0.34, 0.6, 0.36), cuff, nil, FUR)
	end
	local aj = r.joint(K.Abdomen, V(0, y + 0.1, 0.1), BODY, { amp = 0.2 })
	r.block(aj, V(0, y + 0.25, 1.15), V(1.7, 1.2, 1.9), coat, nil, FUR_BIG)
	r.block(aj, V(0, y + 0.28, 1.0), V(1.84, 1.3, 0.62), r.colony, "colony", FUR)
	-- seven feathers round the end of its back, each a step behind the one inside it
	local hub = V(0, y + 0.55, 1.75)
	local fan = r.joint(K.Arm, hub, aj, { amp = 1 })
	for i = -3, 3 do
		local n = math.abs(i)
		local lean = turn(0.16, 0, 0) * turn(0, 0, -i * 0.44)
		local long, back = 3.1 - n * 0.16, n * 0.16
		r.block(
			fan,
			hub + lean * V(0, long / 2, back),
			V(0.98, long, 0.13),
			FEATHERS[n + 1],
			if n % 2 == 0 then "keep" else nil,
			if n == 0 then { shadow = true } else nil,
			lean
		)
		if n % 2 == 1 then -- every other one ends in an eye
			r.block(
				fan,
				hub + lean * V(0, long - 0.5, back - 0.1),
				V(0.58, 0.58, 0.14),
				rgb(255, 246, 200),
				nil,
				NEON,
				lean * turn(0, 0, math.pi / 4)
			)
		end
	end
	for i, l in
		{
			{ V(0.7, y, -1.15), V(1.75, 2.5, -1.9), V(2.2, 0, -2.8) },
			{ V(0.8, y, -0.75), V(1.95, 2.35, -1.0), V(2.85, 0, -1.3) },
			{ V(0.8, y, -0.4), V(1.95, 2.35, 0.2), V(2.85, 0, 0.6) },
			{ V(0.65, y, 0), V(1.6, 2.4, 1.1), V(2.2, 0, 2.2) },
		}
	do
		r.leg({
			hip = l[1],
			knee = l[2],
			foot = l[3],
			thick = 0.32,
			color = if i == 1 then soft else coat,
			shin = if i == 1 then cuff else soft,
			toe = if i == 1 then FEATHERS[4] else cuff,
			phase = if i % 2 == 1 then 0 else 0.5,
		})
	end
	return r.finish(3.8, 1, 0.24, { bob = 0.2, lift = 0.6 })
end

return { builders = { peacock = peacock } :: { [string]: (R) -> Pose.Rig } }
