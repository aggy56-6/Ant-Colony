--!strict
-- Rays of light behind something, as on the label of a matchbox.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Model3D = require(script.Parent.Model3D)
local Ui = require(script.Parent.Ui)

local CF, V = CFrame.new, Vector3.new
local function flat(color: Color3): Kit.Look
	return { color = color, material = Enum.Material.Neon } -- unlit, like cut paper
end

local Scenery = {}
-- Beams of light from one point, `x` and `y` across and down the picture. They turn when `spin` is given.
function Scenery.rays(color: Color3, aspect: number, at: Vector2, spin: number?, props: Ui.Props?): Frame
	local cx, cy = (at.X - 0.5) * 2 * aspect, (0.5 - at.Y) * 2
	local far = 1 / math.tan(math.rad(Model3D.fov / 2))
	local reach = math.ceil(math.sqrt((aspect + math.abs(cx)) ^ 2 + (1 + math.abs(cy)) ^ 2)) + 1
	local view = Model3D.lazy(`rays:{color:ToHex()}:{reach}`, function()
		local m = Kit.model("rays")
		local BEAMS = 10
		local wide = reach * math.tan(math.pi / BEAMS)
		-- a wedge's thin edge sits at the centre and it widens outwards
		local base = CFrame.fromMatrix(Vector3.zero, V(0, 0, 1), V(0, 1, 0), V(-1, 0, 0))
		for i = 1, BEAMS do
			Kit.wedge(
				m,
				CFrame.Angles(0, 0, (i + 0.25) / BEAMS * 2 * math.pi) * base * CF(0, wide / 2, reach / 2),
				V(0.05, wide, reach),
				flat(color)
			)
		end
		return m
	end, {
		eye = CFrame.lookAt(V(cx, -cy, -far), V(cx, -cy, 0)),
		spin = spin,
	}, props)
	view:SetAttribute("Color", color) -- what words over it have to stand out from, see tests/support/contrast
	return view
end
return Scenery
