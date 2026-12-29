--!strict
-- A closer look at one place while a new player reads about it: the camera glides there and back. It lets go as soon as
-- the player walks, so nobody ever loses the view.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Motion = require(script.Parent.Parent.UI.Motion)

local THERE, BACK = 0.9, 0.45 -- seconds
local STILL = 0.6 -- seconds of standing after which it comes back
local WALKED, JUMPED = 0.1, 25 -- of the stick; studs in one frame, which is a teleport

-- `centre`, `share`: where in the height of the screen the place goes, and how much of it, as the card leaves the rest.
-- `slope`: how steeply it looks down, in radians. `again`: it comes back once the player stands still again.
export type Target = {
	key: string,
	at: Vector3,
	tall: number,
	centre: number,
	share: number,
	slope: number,
	again: boolean?,
}
export type Closeup = { aim: (Target?) -> (), step: (number) -> (), drop: () -> () }

return function(): Closeup
	local target: Target? = nil
	local shown: Target? = nil -- what the camera is on, or coming back from
	local refused: string? = nil -- the player walked off; not again for the same place
	local from, home, away = CFrame.identity, CFrame.identity, false
	local stood = Vector3.zero
	local rested = 0 -- seconds since the last step
	local time = 0

	local function drop()
		local camera = Workspace.CurrentCamera
		if shown and camera and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
		end
		shown, away = nil, false
	end
	local function view(t: Target, camera: Camera, eye: Vector3): CFrame
		local open = 2 * math.tan(math.rad(camera.FieldOfView) / 2)
		local far = t.tall / (t.share * open)
		local middle = t.at + Vector3.new(0, t.tall / 2, 0)
		local flat = Vector3.new(eye.X - t.at.X, 0, eye.Z - t.at.Z)
		flat = if flat.Magnitude > 1 then flat.Unit else Vector3.zAxis
		local spot = middle + flat * far * math.cos(t.slope) + Vector3.new(0, far * math.sin(t.slope), 0)
		return CFrame.lookAt(spot, middle) * CFrame.Angles(-math.atan((0.5 - t.centre) * open), 0, 0)
	end
	local function turnBack(camera: Camera)
		from, away, time = camera.CFrame, true, 0
	end

	return {
		aim = function(to: Target?)
			target = to
			if not to then
				refused = nil
			end
		end,
		drop = drop,
		step = function(dt: number)
			local camera = Workspace.CurrentCamera :: Camera
			local character = (Players.LocalPlayer :: Player).Character
			local humanoid = character and (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
			if not character or not humanoid then
				drop()
				return
			end
			local feet = character:GetPivot().Position
			local walks = humanoid.MoveDirection.Magnitude > WALKED
			local to = target
			rested = if walks then 0 else rested + dt
			if to and to.again and refused == to.key and rested > STILL then
				refused = nil
			end
			if
				shown
				and (camera.CameraType ~= Enum.CameraType.Scriptable or (feet - stood).Magnitude > JUMPED)
			then
				drop() -- a new body or another place: the game's camera is right already
				return
			elseif shown and not away and (walks or not to or to.key ~= shown.key) then
				if walks and to then
					refused = to.key
				end
				turnBack(camera)
			elseif
				not shown
				and to
				and not walks
				and refused ~= to.key
				and camera.CameraType ~= Enum.CameraType.Scriptable
			then
				shown, away, time = to, false, 0
				from, home, stood = camera.CFrame, camera.CFrame, feet
				camera.CameraType = Enum.CameraType.Scriptable
			end
			local now = shown
			if not now then
				return
			end
			time += dt
			local a = if Motion.still() then 1 else math.min(1, time / (if away then BACK else THERE))
			local smooth = a * a * (3 - 2 * a)
			if away then
				camera.CFrame = from:Lerp(home + (feet - stood), smooth)
				if a >= 1 then
					drop()
				end
			else
				camera.CFrame = from:Lerp(view(now, camera, home.Position), smooth)
			end
		end,
	}
end
