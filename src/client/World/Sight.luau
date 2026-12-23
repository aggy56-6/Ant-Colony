--!strict
-- What the camera can see, so nobody spends a frame moving what is behind the player. Call `look` once before asking.
local Workspace = game:GetService("Workspace")

local Sight = {}
local eye = CFrame.identity
local tanX, tanY, slantX, slantY = 1, 1, 1, 1

function Sight.look(): Vector3
	local camera = Workspace.CurrentCamera :: Camera
	local screen = camera.ViewportSize
	eye = camera.CFrame
	tanY = math.tan(math.rad(camera.FieldOfView) / 2)
	tanX = tanY * screen.X / math.max(1, screen.Y)
	slantX, slantY = math.sqrt(1 + tanX * tanX), math.sqrt(1 + tanY * tanY)
	return eye.Position
end

-- Is any of a ball in view? Leave room in `radius` for shadows and for how far the view turns in one frame.
function Sight.sees(at: Vector3, radius: number): boolean
	local delta = at - eye.Position
	local depth = delta:Dot(eye.LookVector)
	return depth > -radius
		and math.abs(delta:Dot(eye.RightVector)) < depth * tanX + radius * slantX
		and math.abs(delta:Dot(eye.UpVector)) < depth * tanY + radius * slantY
end
return Sight
