--!strict
-- Territory and colony flags: a leaf-stem pole with a rippling cloth that can be run up and down.
local Kit = require(script.Parent.Kit)
local Emblems = require(script.Parent.Emblems)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local SEGMENTS = 5
local Flag = {}

export type Flag = {
	model: Model,
	cloth: { BasePart }, -- every part that travels with the flag, emblem included; empty for a neutral pole
	setRaised: (raised: number) -> (), -- 1 = top of the pole, 0 = lying at its foot
}

-- Pivot at the foot of the pole; the cloth flies toward +X and reads from both sides.
-- `colony` nil builds a bare twig nobody has claimed.
function Flag.build(colony: Color3?, emblem: string?, height: number): Flag
	local model = Kit.model("Flag")
	local cloth: { BasePart } = {}
	local thick = math.clamp(height * 0.03, 0.35, 1.2)
	local claimed = colony ~= nil
	local wood: Kit.Look = {
		color = if claimed then Kit.rgb(104, 150, 66) else Kit.rgb(150, 122, 92),
		material = Enum.Material.Wood,
	}
	local knee = V(thick * 0.5, height * 0.5, 0)
	local top = V(0, height, 0)
	Kit.egg(model, C(0, 0, 0), V(thick * 6, thick * 2.4, thick * 6), {
		color = Kit.rgb(148, 104, 68),
		material = Enum.Material.Ground,
	})
	Kit.limb(model, V(0, 0, 0), knee, thick, wood)
	Kit.limb(model, knee - V(0, thick * 0.3, 0), top, thick * 0.85, wood)
	local function leaf(at: Vector3, tip: Vector3, w: number)
		local up = (tip - at).Unit
		local side = up:Cross(Vector3.zAxis).Unit
		Kit.egg(model, CFrame.fromMatrix((at + tip) / 2, side, up), V(w, (tip - at).Magnitude, w * 0.2), {
			color = if claimed then Kit.rgb(98, 164, 68) else Kit.rgb(168, 138, 88),
			material = Enum.Material.Grass,
			shadow = false,
		})
	end
	leaf(V(0, height * 0.08, 0), V(-height * 0.16, height * 0.22, 0), height * 0.07)
	if not colony then
		Kit.limb(model, knee, knee + V(height * 0.12, height * 0.12, 0), thick * 0.6, wood) -- a snapped side twig
		return { model = model, cloth = cloth, setRaised = function() end }
	end

	Kit.ball(
		model,
		C(top),
		thick * 1.9,
		{ color = Kit.rgb(240, 190, 70), material = Enum.Material.Metal, shadow = false }
	)
	leaf(V(0, height * 0.1, 0), V(height * 0.14, height * 0.2, 0), height * 0.06)

	local w, h = height * 0.46, height * 0.32
	local mid = height - thick * 1.6 - h / 2
	local seg = w / SEGMENTS
	local dark = Kit.shade(colony, -0.22)
	for i = 1, SEGMENTS do
		local x = thick * 0.4 + (i - 0.5) * seg
		local wave = math.sin(i * 1.5) * seg * 0.16
		local yaw = math.cos(i * 1.5) * -0.22
		local tall = h * (1 - (i - 1) * 0.045)
		table.insert(
			cloth,
			Kit.block(
				model,
				C(x, mid - (i - 1) * h * 0.012, wave) * A(0, yaw, 0),
				V(seg * 1.08, tall, thick * 0.35),
				{
					color = if i == 1 then dark else colony,
					material = Enum.Material.Fabric,
					name = "Cloth",
				}
			)
		)
	end
	-- leaf-tip fringe closing the fly end
	table.insert(
		cloth,
		Kit.egg(
			model,
			C(thick * 0.4 + w, mid - h * 0.05, math.sin(SEGMENTS * 1.5) * seg * 0.16),
			V(seg * 1.7, h * 0.8, thick * 0.34),
			{ color = colony, material = Enum.Material.Fabric, name = "Cloth", shadow = false }
		)
	)
	if emblem then
		local bright = colony.R * 0.3 + colony.G * 0.59 + colony.B * 0.11
		local ink = if bright > 0.72 then Kit.rgb(70, 58, 62) else Kit.rgb(255, 248, 230)
		local size = h * 0.84
		for _, part in Emblems.build(model, emblem, C(thick * 0.4 + w * 0.56, mid - h * 0.02, 0), size, ink) do
			-- deep enough to show on both faces of the rippled cloth
			part.Size = V(part.Size.X, part.Size.Y, part.Size.Z + thick * 0.35 + seg * 0.4)
			table.insert(cloth, part)
		end
	end

	-- Offsets are kept relative to the pivot so the flag still works after the model is moved.
	local rest: { CFrame } = {}
	for i, part in cloth do
		rest[i] = part.CFrame
	end
	local drop = mid - h / 2 - thick * 1.4
	local function setRaised(raised: number)
		local at = model:GetPivot() * C(0, -drop * (1 - math.clamp(raised, 0, 1)), 0)
		for i, part in cloth do
			part.CFrame = at * rest[i]
		end
	end
	return { model = model, cloth = cloth, setRaised = setRaised }
end

return Flag
