--!strict
-- What the loading screen is made of, for the interface: light in rings, earth with a ragged edge, roots and ants.
-- Except for the light, all of it is turned blocks, which Roblox does not clip: never inside a scrolling list.
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Earth = {}

local function block(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	turn: number,
	color: Color3,
	z: number
): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		Rotation = turn,
		BackgroundColor3 = color,
		ZIndex = z,
		Parent = parent,
	})
end
local function bar(
	parent: Instance,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	thick: number,
	color: Color3,
	z: number
): Frame
	local dx, dy = bx - ax, by - ay
	return block(
		parent,
		(ax + bx) / 2,
		(ay + by) / 2,
		math.sqrt(dx * dx + dy * dy) + thick * 0.4,
		thick,
		math.deg(math.atan2(dy, dx)),
		color,
		z
	)
end

-- A box full of light that comes from `at` (0..1 across and down): rings from near and bright to far and dark. `reach`
-- is the radius of the sun itself. `bands` run from dark to light.
function Earth.light(props: Ui.Props, at: Vector2, reach: number, bands: { Color3 }?): Frame
	local shades = bands or Theme.bands
	local root = Ui.frame({ Name = "Light", ClipsDescendants = true, BackgroundColor3 = shades[1] })
	for i = 2, if Motion.plain then 1 else #shades do
		local d = reach * 2 * (1 + (#shades - i) * 0.42)
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(at.X, at.Y),
			Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = shades[i],
			Parent = root,
		}, { Ui.round() })
	end
	return Ui.apply(root, props)
end

export type Edge = { upright: boolean?, z: number?, rough: number?, color: Color3?, rim: Color3? }
-- The ragged edge of earth along a straight line from (x, y), `long` pixels to the right, or down when `upright`. `side`
-- says where the light is: 1 below or right of the line, -1 above or left. The earth itself is drawn by its owner.
function Earth.edge(parent: Instance, x: number, y: number, long: number, side: number, props: Edge?)
	local o: Edge = props or {}
	local rough, z = o.rough or 5, o.z or 3
	local count = math.max(3, math.floor(long / 110 + 0.5))
	local each = long / count
	for i = 1, count do
		local wild = (i * 0.618 + long * 0.013) % 1
		local deep, turn = rough * (0.5 + wild), (wild - 0.5) * rough * 0.9
		local along = (i - 0.5) * each
		for layer, color in { o.rim or Theme.rim, o.color or Theme.ink } do
			local off = side * (deep - rough + (if layer == 1 then rough * 0.8 else 0))
			local thick = rough * 2.6
			if o.upright then
				block(parent, x + off, y + along, thick, each + 6, turn, color, z + layer - 1)
			else
				block(parent, x + along, y + off, each + 6, thick, turn, color, z + layer - 1)
			end
		end
	end
end

-- Hangs from (x, y).
function Earth.root(parent: Instance, x: number, y: number, long: number, lean: number?, z: number?)
	local tilt = lean or -0.35
	for i = 1, 3 do
		local nx, ny = x + tilt * long * i * 0.14, y + long / 3
		bar(parent, x, y - 1, nx, ny, math.max(2, long * 0.1 * (1.2 - i * 0.3)), Theme.ink, z or 5)
		x, y = nx, ny
	end
end

local ANT = { -- from, to, thickness; feet at 0, walking right, about 260 long
	{ -128, -62, -72, -62, 46 },
	{ -138, -58, -98, -52, 34 },
	{ -66, -58, -40, -62, 12 },
	{ -44, -66, 14, -68, 30 },
	{ 14, -72, 34, -80, 12 },
	{ 34, -84, 78, -78, 36 },
	{ 74, -92, 98, -122, 6 },
	{ 98, -122, 124, -114, 6 },
	{ 64, -96, 78, -132, 6 },
	{ 78, -132, 104, -136, 6 },
	{ 76, -70, 92, -58, 8 },
	{ -30, -60, -62, -34, 8 },
	{ -62, -34, -84, 0, 7 },
	{ -20, -58, -30, -28, 8 },
	{ -30, -28, -18, 0, 7 },
	{ -10, -58, 20, -34, 8 },
	{ 20, -34, 40, 0, 7 },
	{ 4, -60, 40, -48, 8 },
	{ 40, -48, 66, 0, 7 },
}
local LEAF = { { -160, -190, -60, -214, 40 }, { -120, -212, 40, -214, 56 }, { 20, -204, 84, -160, 36 } }
-- An ant on its way right, her feet at (x, y). She carries a leaf when it is given a colour. 100 is as large as in the
-- loading screen.
function Earth.ant(parent: Instance, x: number, y: number, size: number, load: Color3?, z: number?)
	local k = size / 100
	local function lay(list: { { number } }, color: Color3)
		for _, s in list do
			local part = bar(
				parent,
				x + s[1] * k,
				y + s[2] * k,
				x + s[3] * k,
				y + s[4] * k,
				math.max(1, s[5] * k),
				color,
				z or 6
			)
			if size > 12 then
				Ui.round().Parent = part -- joints, as on the ant of the loading screen
			end
		end
	end
	if load then
		lay(LEAF, load)
		lay({ { -40, -196, 60, -92, 7 } }, Theme.ink)
	end
	lay(ANT, Theme.ink)
end

-- Ants that walk for ever along a line at `y`: out of the earth at `from`, into it again at `to`. The last one carries a
-- leaf. `parent` lies behind the earth that hides them. They stand still where movement is switched off.
local STRIDE = 0.12
function Earth.march(parent: Instance, from: number, to: number, y: number, sizes: { number })
	local long = to - from
	for i, size in sizes do
		local walker = Ui.frame({ Name = "Ant", Size = UDim2.new(), Parent = parent })
		Earth.ant(walker, 0, 0, size, if i == #sizes then Theme.rust else nil)
		local start = long * 0.4 + i * size * 4
		walker.Position = UDim2.fromOffset(from + start, y)
		if Motion.plain then
			continue
		end
		local speed, deep = 20, size * 2.4
		Motion.add(walker, function(t)
			local at = (start + t * speed) % long
			local sunk = math.clamp(1 - math.min(at, long - at) / (size * 2), 0, 1) * deep
			local step = math.floor(t / STRIDE + i) % 2
			walker.Position = UDim2.fromOffset(from + at, y + sunk - step * size * 0.08)
			walker.Rotation = if step == 0 then -3 else 3
		end)
	end
end

-- A root that hangs from (x, y) and sways a little.
function Earth.hang(parent: Instance, x: number, y: number, long: number, lean: number?, z: number?)
	local pin = Ui.frame({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.new(),
		ZIndex = z or 5,
		Parent = parent,
	})
	Earth.root(pin, 0, 0, long, lean, z)
	if not Motion.plain then
		Motion.sway(pin, 4, 5 + long % 3)
	end
end
return Earth
