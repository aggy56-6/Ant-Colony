--!strict
-- What a player's screen is made of, and how each piece of it travels to the owner who watches. Sender writes it, Screen
-- reads it. A frame is a JSON text in a buffer, which Roblox packs tightly by itself:
--   n  a fresh start: forget everything that came before
--   c  camera { x, y, z, rx, ry, rz, fov }      v  size of the screen { w, h }      k  "mouse" | "touch" | "gamepad"
--   p  where they point { x, y, pressed }, ...
--   m  models shown inside the interface { number, parts }, each sent once
--   a  new pieces { id, parent id, class, { property, value, ... } }
--   s  changed ones { id, property, value, ... }      r  ids of those that are gone
--   f  screens' own places { id, x, y, w, h }          b  where a panel in the yard hangs { id, x, y, z }
--   q  a model picture { id, model number, x, y, z, rx, ry, rz, fov }
--   w  parts only that player has in the yard { id, part }; x moved or changed ones alike; y ids of those gone
local HttpService = game:GetService("HttpService")

export type Spec = { name: string, kind: string }
export type Frame = {
	n: boolean?,
	c: { number }?,
	v: { number }?,
	k: string?,
	p: { { any } }?,
	m: { { any } }?,
	a: { { any } }?,
	s: { { any } }?,
	r: { number }?,
	f: { { number } }?,
	b: { { number } }?,
	q: { { number } }?,
	w: { { any } }?,
	x: { { any } }?,
	y: { number }?,
}

local Codec = {}

local function specs(text: string): { Spec }
	local out: { Spec } = {}
	for name, kind in text:gmatch("(%w+):(%w+)") do
		table.insert(out, { name = name :: string, kind = kind :: string })
	end
	return out
end
local function join(...: { Spec }): { Spec }
	local out: { Spec } = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end

local gui = specs([[Name:plain AnchorPoint:v2 Position:u2 Size:u2 Rotation:num BackgroundColor3:color
	BackgroundTransparency:num BorderSizePixel:num Visible:plain ZIndex:num LayoutOrder:num ClipsDescendants:plain
	AutomaticSize:enum]])
-- The wrap comes before the scaling: Roblox switches the one with the other.
local text =
	specs([[Text:plain TextColor3:color TextTransparency:num TextSize:num TextWrapped:plain TextScaled:plain
	TextXAlignment:enum TextYAlignment:enum TextTruncate:enum FontFace:font RichText:plain LineHeight:num
	TextStrokeColor3:color TextStrokeTransparency:num MaxVisibleGraphemes:num]])
local image = specs([[Image:plain ImageColor3:color ImageTransparency:num ImageRectOffset:v2 ImageRectSize:v2
	ScaleType:enum SliceCenter:rect SliceScale:num TileSize:u2]])

Codec.classes = {
	ScreenGui = specs("Name:plain Enabled:plain DisplayOrder:num"),
	BillboardGui = specs(
		[[Name:plain Enabled:plain Size:u2 SizeOffset:v2 StudsOffset:v3 StudsOffsetWorldSpace:v3
		ExtentsOffset:v3 ExtentsOffsetWorldSpace:v3 AlwaysOnTop:plain LightInfluence:num Brightness:num MaxDistance:num
		DistanceLowerLimit:num DistanceUpperLimit:num ClipsDescendants:plain]]
	),
	Frame = gui,
	CanvasGroup = join(gui, specs("GroupColor3:color GroupTransparency:num")),
	TextLabel = join(gui, text),
	TextButton = join(gui, text),
	TextBox = join(gui, text),
	ImageLabel = join(gui, image),
	ImageButton = join(gui, image),
	ScrollingFrame = join(
		gui,
		specs([[CanvasSize:u2 CanvasPosition:v2 AutomaticCanvasSize:enum ScrollBarThickness:num
			ScrollBarImageColor3:color ScrollBarImageTransparency:num ScrollingDirection:enum
			VerticalScrollBarInset:enum HorizontalScrollBarInset:enum VerticalScrollBarPosition:enum]])
	),
	ViewportFrame = join(
		gui,
		specs("Ambient:color LightColor:color LightDirection:v3 ImageColor3:color ImageTransparency:num")
	),
	UICorner = specs("CornerRadius:u1"),
	UIStroke = specs(
		"Color:color Thickness:num Transparency:num ApplyStrokeMode:enum LineJoinMode:enum Enabled:plain"
	),
	UIGradient = specs("Color:colors Transparency:nums Rotation:num Offset:v2 Enabled:plain"),
	UIScale = specs("Scale:num"),
	UIPadding = specs("PaddingLeft:u1 PaddingRight:u1 PaddingTop:u1 PaddingBottom:u1"),
	UIListLayout = specs(
		[[Padding:u1 FillDirection:enum HorizontalAlignment:enum VerticalAlignment:enum SortOrder:enum
		Wraps:plain HorizontalFlex:enum VerticalFlex:enum ItemLineAlignment:enum]]
	),
	UIGridLayout = specs([[CellPadding:u2 CellSize:u2 FillDirection:enum FillDirectionMaxCells:num
		HorizontalAlignment:enum VerticalAlignment:enum SortOrder:enum StartCorner:enum]]),
	UIAspectRatioConstraint = specs("AspectRatio:num AspectType:enum DominantAxis:enum"),
	UISizeConstraint = specs("MinSize:v2 MaxSize:v2"),
	UITextSizeConstraint = specs("MinTextSize:num MaxTextSize:num"),
} :: { [string]: { Spec } }

-- Folders in the yard, or on the camera, that only the player's own client has: trails, what is being placed, the games.
Codec.personal = {
	Beacon = true,
	Ghost = true,
	LandPlates = true,
	Reach = true,
	AmberDrop = true,
	MiniGame = true,
	Trial = true,
	Cutscene = true,
} :: { [string]: boolean }

---------------------------------------------------------------- values

local HUGE = 1e9 -- JSON has no infinity
local function num(v: number): number
	if v ~= v then
		return 0
	end
	return math.round(math.clamp(v, -HUGE, HUGE) * 1000) / 1000
end
Codec.num = num

local function hex(c: Color3): string
	return c:ToHex()
end

local function sequence(v: any, value: (any) -> any): { any }
	local out = {}
	for _, point in v.Keypoints do
		table.insert(out, num(point.Time))
		table.insert(out, value(point.Value))
	end
	return out
end

local write: { [string]: (any) -> any } = {
	plain = function(v)
		return v
	end,
	num = num,
	enum = function(v)
		return v.Name
	end,
	color = hex,
	v2 = function(v)
		return { num(v.X), num(v.Y) }
	end,
	v3 = function(v)
		return { num(v.X), num(v.Y), num(v.Z) }
	end,
	u1 = function(v)
		return { num(v.Scale), num(v.Offset) }
	end,
	u2 = function(v)
		-- finer than the rest: a thousandth of a screen is two pixels
		return {
			math.round(v.X.Scale * 1e5) / 1e5,
			num(v.X.Offset),
			math.round(v.Y.Scale * 1e5) / 1e5,
			num(v.Y.Offset),
		}
	end,
	rect = function(v)
		return { num(v.Min.X), num(v.Min.Y), num(v.Max.X), num(v.Max.Y) }
	end,
	font = function(v)
		return { v.Family, v.Weight.Name, v.Style.Name }
	end,
	colors = function(v)
		return sequence(v, hex)
	end,
	nums = function(v)
		return sequence(v, num)
	end,
}

local read: { [string]: (any) -> any } = {
	plain = function(v)
		return v
	end,
	num = function(v)
		return if v >= HUGE then math.huge elseif v <= -HUGE then -math.huge else v
	end,
	color = function(v)
		return Color3.fromHex(v)
	end,
	v2 = function(v)
		return Vector2.new(if v[1] >= HUGE then math.huge else v[1], if v[2] >= HUGE then math.huge else v[2])
	end,
	v3 = function(v)
		return Vector3.new(v[1], v[2], v[3])
	end,
	u1 = function(v)
		return UDim.new(v[1], v[2])
	end,
	u2 = function(v)
		return UDim2.new(v[1], v[2], v[3], v[4])
	end,
	rect = function(v)
		return Rect.new(v[1], v[2], v[3], v[4])
	end,
	font = function(v)
		return Font.new(v[1], (Enum.FontWeight :: any)[v[2]], (Enum.FontStyle :: any)[v[3]])
	end,
	colors = function(v)
		local points = {}
		for i = 1, #v, 2 do
			table.insert(points, ColorSequenceKeypoint.new(v[i], Color3.fromHex(v[i + 1])))
		end
		return ColorSequence.new(points)
	end,
	nums = function(v)
		local points = {}
		for i = 1, #v, 2 do
			table.insert(points, NumberSequenceKeypoint.new(v[i], v[i + 1]))
		end
		return NumberSequence.new(points)
	end,
}

-- What somebody types is theirs until they send it, and Roblox has not filtered it yet: only its length shows.
function Codec.get(inst: any, spec: Spec): any
	local v = inst[spec.name]
	if spec.name == "Text" and inst:IsA("TextBox") then
		if v == "" then
			return inst.PlaceholderText
		end
		return string.rep("•", utf8.len(v) or #v)
	end
	return if v == nil then nil else write[spec.kind](v)
end

-- `inst` is what it is for: an enum travels by its item's name, and which enum it is shows in the value there now.
function Codec.value(spec: Spec, v: any, inst: any): any
	if spec.kind == "enum" then
		local enum = string.split(tostring(inst[spec.name]), ".")[2]
		return (Enum :: any)[enum][v]
	end
	return read[spec.kind](v)
end

---------------------------------------------------------------- places and parts

function Codec.place(cf: CFrame): (number, number, number, number, number, number)
	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	return num(cf.X), num(cf.Y), num(cf.Z), num(rx), num(ry), num(rz)
end
function Codec.cframe(v: { number }, from: number): CFrame
	return CFrame.new(v[from], v[from + 1], v[from + 2])
		* CFrame.fromEulerAnglesXYZ(v[from + 3], v[from + 4], v[from + 5])
end

-- { x, y, z, rx, ry, rz, sx, sy, sz, colour, material, transparency, shape }; shape is a PartType, "Wedge" or "Egg"
function Codec.part(part: BasePart): { any }
	local x, y, z, rx, ry, rz = Codec.place(part.CFrame)
	local size = part.Size
	local shape = if part:IsA("WedgePart")
		then "Wedge"
		elseif part:FindFirstChildWhichIsA("SpecialMesh") then "Egg"
		elseif part:IsA("Part") then (part :: Part).Shape.Name
		else "Block"
	return {
		x,
		y,
		z,
		rx,
		ry,
		rz,
		num(size.X),
		num(size.Y),
		num(size.Z),
		hex(part.Color),
		part.Material.Name,
		num(part.Transparency),
		shape,
	}
end

function Codec.shape(part: BasePart, v: { any })
	part.CFrame = Codec.cframe(v, 1)
	part.Size = Vector3.new(v[7], v[8], v[9])
	part.Color = Color3.fromHex(v[10])
	part.Material = (Enum.Material :: any)[v[11]]
	part.Transparency = v[12]
end

function Codec.build(v: { any }): BasePart
	local shape = v[13]
	local part: any = if shape == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	if shape == "Egg" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif shape ~= "Wedge" then
		part.Shape = (Enum.PartType :: any)[shape]
	end
	Codec.shape(part, v)
	return part
end

---------------------------------------------------------------- frames

function Codec.pack(frame: Frame): buffer
	return buffer.fromstring(HttpService:JSONEncode(frame))
end
-- Nil when it is not one: it comes from somebody else's machine.
function Codec.unpack(packed: any): Frame?
	local ok, frame = pcall(function()
		return HttpService:JSONDecode(buffer.tostring(packed))
	end)
	return if ok and type(frame) == "table" then frame else nil
end
return Codec
