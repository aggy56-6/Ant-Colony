--!strict
-- Shows code-built 3D models inside the interface. Templates are built once and cloned, a few per frame so opening a full
-- shop tab does not hitch, and inside a scrolling list only the cards near the visible part hold a model at all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Ui = require(script.Parent.Ui)
local BuildingModels = require(Shared.Models.Buildings)

export type Options = {
	yaw: number?, -- degrees; 0 looks at the front
	pitch: number?,
	zoom: number?, -- above 1 crops in
	aspect: number?, -- width / height of the space it is shown in
	outline: number?, -- dark rim as a share of the size
	silhouette: boolean?, -- solid black shape
}

local FOV = 26
local PER_FRAME = 2
local LOOK = 0.15 -- seconds between checks of what has scrolled into view
local FILL_AHEAD, KEEP = 0.35, 1 -- in heights of the list
local Model3D = {}
local templates: { [string]: Model } = {}
type Slot = {
	holder: Frame,
	key: string,
	build: () -> Model,
	options: Options?,
	list: ScrollingFrame?,
	placed: boolean, -- whether `list` has been looked up
	shown: Frame?,
	wanted: boolean,
}
local slots: { Slot } = {} -- waiting to be filled, or in a list and so to be watched
local pump: RBXScriptConnection? = nil
local sinceLook = 0

-- Camera that frames the model's bounding box tightly from the given angle.
local function aim(model: Model, options: Options): CFrame
	local box, size = model:GetBoundingBox()
	local yaw, pitch = math.rad(options.yaw or 32), math.rad(options.pitch or 24)
	local dir =
		Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local view = CFrame.lookAt(box.Position + dir, box.Position)
	local aspect = options.aspect or 1
	local half, depth = 0, 0
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = box * Vector3.new(size.X * x / 2, size.Y * y / 2, size.Z * z / 2)
					- box.Position
				half = math.max(
					half,
					math.abs(corner:Dot(view.RightVector)) / aspect,
					math.abs(corner:Dot(view.UpVector))
				)
				depth = math.max(depth, corner:Dot(dir))
			end
		end
	end
	local distance = half / math.tan(math.rad(FOV / 2)) / (options.zoom or 1) + depth * 0.5
	return CFrame.lookAt(box.Position + dir * distance, box.Position)
end

local function fill(viewport: ViewportFrame, model: Model, cf: CFrame)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = cf
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	model.Parent = viewport
end

local function frame(props: Ui.Props?): ViewportFrame
	local v = Instance.new("ViewportFrame")
	v.BackgroundTransparency = 1
	v.BorderSizePixel = 0
	v.Size = UDim2.fromScale(1, 1)
	v.Ambient = Color3.fromRGB(198, 188, 180)
	v.LightColor = Color3.fromRGB(232, 218, 194)
	v.LightDirection = Vector3.new(0.5, -1, 0.75)
	return Ui.apply(v, props)
end

-- Takes ownership of `model`.
function Model3D.view(model: Model, options: Options?, props: Ui.Props?): Frame
	local o: Options = options or {}
	local cf = aim(model, o)
	local root = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	if o.outline then
		-- A slightly larger silhouette behind the model reads as an ink outline.
		local back = frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(1 + o.outline, 1 + o.outline),
			ImageColor3 = Color3.new(),
			ImageTransparency = 0.15,
			Parent = root,
		})
		fill(back, model:Clone() :: Model, cf)
	end
	local front = frame({ ZIndex = 2, Parent = root })
	if o.silhouette then
		front.ImageColor3 = Color3.new()
	end
	fill(front, model, cf)
	return Ui.apply(root, props)
end

local function near(slot: Slot): boolean
	local list = slot.list
	if not list then
		return true
	end
	local size, view = slot.holder.AbsoluteSize, list.AbsoluteSize
	if size.Y <= 0 or view.Y <= 0 then
		return false -- not laid out yet
	end
	local margin = view.Y * (if slot.shown then KEEP else FILL_AHEAD)
	local top = slot.holder.AbsolutePosition.Y - list.AbsolutePosition.Y
	return top + size.Y > -margin and top < view.Y + margin
end

local function look()
	local kept = 0
	for i, slot in slots do
		local closed = not slot.holder.Parent
		if not closed and not slot.placed then
			slot.placed = true
			slot.list = slot.holder:FindFirstAncestorWhichIsA("ScrollingFrame") :: any
		end
		slots[i] = nil :: any
		if not closed and (slot.list or not slot.shown) then
			slot.wanted = near(slot)
			if slot.shown and not slot.wanted then
				slot.shown:Destroy()
				slot.shown = nil
			end
			kept += 1
			slots[kept] = slot
		end
	end
end

local function step(dt: number)
	sinceLook += dt
	if sinceLook >= LOOK then
		sinceLook = 0
		look()
	end
	local filled = 0
	for _, slot in slots do
		if slot.wanted and not slot.shown and slot.holder.Parent then
			local template = templates[slot.key]
			if not template then
				template = slot.build()
				templates[slot.key] = template
			end
			slot.shown = Model3D.view(template:Clone() :: Model, slot.options, { Parent = slot.holder })
			filled += 1
			if filled == PER_FRAME then
				break
			end
		end
	end
	if #slots == 0 and pump then
		pump:Disconnect()
		pump = nil
	end
end

-- Shows a cached template, a few frames later when many are requested at once.
function Model3D.lazy(key: string, build: () -> Model, options: Options?, props: Ui.Props?): Frame
	local holder = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	Ui.apply(holder, props)
	table.insert(slots, {
		holder = holder,
		key = key,
		build = build,
		options = options,
		list = nil,
		placed = false,
		shown = nil,
		wanted = false,
	})
	sinceLook = LOOK -- look on the very next frame
	pump = pump or RunService.Heartbeat:Connect(step)
	return holder
end

function Model3D.building(
	id: string,
	colony: Color3,
	props: Ui.Props?,
	aspect: number?,
	silhouette: boolean?
): Frame
	return Model3D.lazy(`building:{id}:{colony:ToHex()}`, function()
		return BuildingModels.build(id, colony)
	end, { aspect = aspect, silhouette = silhouette }, props)
end
return Model3D
