--!strict
-- A handful of butterflies wandering over the lawn near the camera.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)

type Fly = { parts: { BasePart }, at: Vector3, to: Vector3, yaw: number, phase: number }
local COLORS =
	{ Kit.rgb(255, 168, 60), Kit.rgb(120, 180, 255), Kit.rgb(255, 224, 96), Kit.rgb(240, 140, 214) }
local COUNT, RANGE, SPEED = 5, 90, 9
local V = Vector3.new

local Butterflies = {}
local flies: { Fly } = {}
local folder: Folder
local rng = Random.new()

local function spot(eye: Vector3): Vector3
	local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(18, RANGE)
	return V(eye.X + math.sin(a) * r, rng:NextNumber(7, 22), eye.Z + math.cos(a) * r)
end

local parts: { BasePart }, cframes: { CFrame } = {}, {}
local function step(dt: number)
	if #flies == 0 then
		return
	end
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local t = os.clock()
	for i, f in flies do
		local delta = f.to - f.at
		if (f.at - eye).Magnitude > RANGE * 2 then
			f.at = spot(eye) -- the player went somewhere else
			f.to = spot(eye)
		elseif delta.Magnitude < 2 then
			f.to = spot(eye)
		else
			f.at += delta.Unit * SPEED * dt
			local turn = (math.atan2(-delta.X, -delta.Z) - f.yaw + math.pi) % (2 * math.pi) - math.pi
			f.yaw += turn * math.min(1, dt * 2.5)
		end
		local bob = math.sin(t * 3 + f.phase) * 1.4
		local body = CFrame.new(f.at + V(0, bob, 0)) * CFrame.Angles(0, f.yaw, 0)
		local flap = 0.25 + 0.95 * math.abs(math.sin(t * 8 + f.phase))
		local n = (i - 1) * 3
		cframes[n + 1] = body
		cframes[n + 2] = body * CFrame.Angles(0, 0, flap) * CFrame.new(1.1, 0, 0)
		cframes[n + 3] = body * CFrame.Angles(0, 0, -flap) * CFrame.new(-1.1, 0, 0)
	end
	Workspace:BulkMoveTo(parts :: { any }, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function Butterflies.show(on: boolean)
	if on == (#flies > 0) then
		return
	end
	folder:ClearAllChildren()
	flies = {}
	table.clear(parts)
	table.clear(cframes)
	if not on then
		return
	end
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	for i = 1, COUNT do
		local color = COLORS[i % #COLORS + 1]
		local own = {
			Kit.egg(folder, CFrame.new(), V(0.4, 0.4, 2), { color = Kit.rgb(60, 46, 50), shadow = false }),
			Kit.egg(folder, CFrame.new(), V(2.3, 0.14, 2.4), { color = color, shadow = false }),
			Kit.egg(folder, CFrame.new(), V(2.3, 0.14, 2.4), { color = color, shadow = false }),
		} :: { BasePart }
		for _, part in own do
			table.insert(parts, part)
		end
		table.insert(flies, { parts = own, at = spot(eye), to = spot(eye), yaw = 0, phase = i * 1.7 })
	end
end

function Butterflies.Start(parent: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Butterflies"
	folder.Parent = parent
	RunService.PreRender:Connect(step)
end
return Butterflies
