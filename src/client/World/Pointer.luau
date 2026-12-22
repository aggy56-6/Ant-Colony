--!strict
-- Where the player is aiming: the mouse, a finger, or the middle of the screen on a gamepad.
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Pointer = {}

function Pointer.kind(): "mouse" | "touch" | "gamepad"
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "touch"
	elseif last == Enum.UserInputType.Gamepad1 then
		return "gamepad"
	elseif UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return "touch" -- a phone also reports typing and focus changes as its last input
	end
	return "mouse"
end

-- Ray under the mouse, or through the screen centre on a gamepad.
function Pointer.ray(): Ray
	local camera = Workspace.CurrentCamera :: Camera
	if Pointer.kind() == "gamepad" then
		local size = camera.ViewportSize
		return camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	end
	local at = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(at.X, at.Y)
end

-- Ray through an InputObject.Position, which unlike GetMouseLocation leaves out the top bar.
function Pointer.rayAt(position: Vector3): Ray
	return (Workspace.CurrentCamera :: Camera):ScreenPointToRay(position.X, position.Y)
end

-- The yard is flat, so aiming uses the y = 0 plane: a raycast would make the ghost climb over rooftops.
function Pointer.ground(ray: Ray): Vector3?
	local origin, direction = ray.Origin, ray.Direction
	if direction.Y > -0.01 or origin.Y <= 0 then
		return nil
	end
	return origin + direction * (-origin.Y / direction.Y)
end
return Pointer
