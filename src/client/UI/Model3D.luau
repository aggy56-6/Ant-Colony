--!strict
-- Shows code-built 3D models inside the interface. Templates are built once and cloned, a few per frame so opening a full
-- shop tab does not hitch, and inside a scrolling list only the cards near the visible part hold a model at all.
-- On phones Roblox draws such models in few pixels, so there an uploaded image takes their place where there is one
-- (Config/Pictures).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Motion = require(script.Parent.Motion)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Pictures = require(Shared.Config.Pictures)
local BuildingModels = require(Shared.Models.Buildings)

export type Options = {
	yaw: number?, -- degrees; 0 looks at the front
	pitch: number?,
	zoom: number?, -- above 1 crops in
	aspect: number?, -- width / height of the space it is shown in
	outline: number?, -- dark rim as a share of the size
	silhouette: boolean?, -- solid black shape
	eye: CFrame?, -- fixed camera, for backdrops; nothing is measured
	spin: number?, -- turns a per second around the line of sight
	corner: number?, -- round the picture itself
	flat: boolean?, -- the image on a computer too: for tiny ones, where a model shows nothing more but costs a lot
	figure: boolean?, -- somebody standing: framed by the outline, feet at the bottom
}

local FOV = 26
local PER_FRAME = 2
local LOOK = 0.15 -- seconds between checks of what has scrolled into view
local FILL_AHEAD, KEEP = 0.35, 1 -- in heights of the list
-- Pieces smaller than this share of a building's size are under a pixel or two on a card.
local SPECK, SPECK_RIM = 0.045, 0.16
local Model3D = { fov = FOV }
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

-- Frames a figure by its real outline instead of its box, which wings and staffs blow up: feet on the lower edge, and
-- pieces that hover around it ("Bob") are free to leave the picture.
local function aimFigure(model: Model, dir: Vector3, options: Options): CFrame
	local view = CFrame.lookAt(dir, Vector3.zero)
	local right, up = view.RightVector, view.UpVector
	local low, high, near = Vector2.one * math.huge, Vector2.one * -math.huge, -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Bob" then
			local cf, s = (d :: BasePart).CFrame, (d :: BasePart).Size / 2
			local x, y, z = cf.RightVector * s.X, cf.UpVector * s.Y, cf.LookVector * s.Z
			local at = Vector2.new(cf.Position:Dot(right), cf.Position:Dot(up))
			local reach = Vector2.new(
				math.abs(x:Dot(right)) + math.abs(y:Dot(right)) + math.abs(z:Dot(right)),
				math.abs(x:Dot(up)) + math.abs(y:Dot(up)) + math.abs(z:Dot(up))
			)
			low, high = low:Min(at - reach), high:Max(at + reach)
			near = math.max(near, cf.Position:Dot(dir))
		end
	end
	local size = high - low
	local half = math.max(size.X / (options.aspect or 1), size.Y) / 2 / (options.zoom or 1)
	local middle = right * ((low.X + high.X) / 2) + up * (low.Y + half * 0.96)
	local eye = middle + dir * (half / math.tan(math.rad(FOV / 2)) + near)
	return CFrame.lookAt(eye, eye - dir)
end

-- Camera that frames the model's bounding box tightly from the given angle.
local function aim(model: Model, options: Options): CFrame
	local box, size = model:GetBoundingBox()
	local yaw, pitch = math.rad(options.yaw or 32), math.rad(options.pitch or 24)
	local dir =
		Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	if options.figure then
		return aimFigure(model, dir, options)
	end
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

local function fill(viewport: ViewportFrame, model: Model, cf: CFrame): Camera
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = cf
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	model.Parent = viewport
	return camera
end

-- Drops what is too small to be seen. The rim needs even less: only what shapes the silhouette.
local function sift(model: Model, share: number)
	local _, size = model:GetBoundingBox()
	local least = math.max(size.X, size.Y, size.Z) * share
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local s = (d :: BasePart).Size
			if math.max(s.X, s.Y, s.Z) < least then
				d:Destroy()
			end
		elseif d:IsA("Light") then
			d:Destroy() -- lights do nothing in here
		end
	end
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
	local cf = o.eye or aim(model, o)
	local root = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	local middle = if o.eye then Vector3.zero else model:GetBoundingBox().Position
	local cameras: { Camera } = {}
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
		local shape = model:Clone() :: Model
		sift(shape, SPECK_RIM)
		table.insert(cameras, fill(back, shape, cf))
	end
	local front = frame({ ZIndex = 2, Parent = root })
	if o.silhouette then
		front.ImageColor3 = Color3.new()
	end
	if o.corner then
		Ui.corner(o.corner).Parent = front
	end
	table.insert(cameras, fill(front, model, cf))
	local spin = o.spin
	if spin and not Motion.plain then
		local camera = cameras[1]
		Motion.add(root, function(t)
			camera.CFrame = CFrame.Angles(0, 0, t * spin * 2 * math.pi) * cf
		end)
	end
	Motion.turners[root] = function(degrees: number)
		local pivot = CFrame.new(middle) * CFrame.Angles(0, math.rad(degrees), 0)
		local around = pivot * CFrame.new(middle):Inverse() * cf
		for _, camera in cameras do
			camera.CFrame = around
		end
	end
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

---------------------------------------------------------------- images

local failed: { [number]: boolean } = {} -- sheets that did not load; their models are drawn live
-- Fetches the sheets early, so that no window opens with empty frames.
function Model3D.preload()
	if not (View.compact or View.jump > 0) then
		return
	end
	for i, id in Pictures.sheets do
		if id > 0 then
			task.spawn(function()
				ContentProvider:PreloadAsync(
					{ `rbxassetid://{id}` } :: { any },
					function(_, status: Enum.AssetFetchStatus)
						failed[i] = status == Enum.AssetFetchStatus.Failure
					end
				)
			end)
		end
	end
end

local function picture(key: string, options: Options?, props: Ui.Props?): Frame?
	local cell = if View.compact or View.jump > 0 or options and options.flat then Pictures.find(key) else nil
	if not cell or failed[cell.sheet] or options and (options.eye or options.spin) then
		return nil
	end
	local root = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	-- An icon's own zoom is in its picture already; a building's comes from the card it is on.
	local grow = (if options and key:sub(1, 9) == "building:" then options.zoom or 1 else 1) / Pictures.MARGIN
	image.Size = UDim2.fromScale(grow, grow)
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = `rbxassetid://{Pictures.sheets[cell.sheet]}`
	image.ImageRectOffset = Vector2.new(cell.x, cell.y)
	image.ImageRectSize = Vector2.new(Pictures.CELL, Pictures.CELL)
	if options and options.silhouette then
		image.ImageColor3 = Color3.new()
	end
	image.ZIndex = 2
	image.Parent = root
	Motion.turners[root] = function() end
	return Ui.apply(root, props)
end

-- Shows a cached template, a few frames later when many are requested at once.
function Model3D.lazy(key: string, build: () -> Model, options: Options?, props: Ui.Props?): Frame
	local flat = picture(key, options, props)
	if flat then
		return flat
	end
	local holder = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	Ui.apply(holder, props)
	local slot: Slot = {
		holder = holder,
		key = key,
		build = build,
		options = options,
		list = nil,
		placed = false,
		shown = nil,
		wanted = false,
	}
	table.insert(slots, slot)
	Motion.turners[holder] = function(degrees: number)
		local turner = if slot.shown then Motion.turners[slot.shown] else nil
		if turner then
			turner(degrees)
		end
	end
	sinceLook = LOOK -- look on the very next frame
	pump = pump or RunService.Heartbeat:Connect(step)
	return holder
end

function Model3D.building(id: string, colony: Color3, props: Ui.Props?, options: Options?): Frame
	return Model3D.lazy(`building:{id}:{colony:ToHex()}`, function()
		local model = BuildingModels.build(id, colony)
		sift(model, SPECK)
		return model
	end, options, props)
end
return Model3D
