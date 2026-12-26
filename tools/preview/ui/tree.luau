-- Turns a ScreenGui tree from the headless harness into plain tables for render.mjs.
local surfaces = require("../surfaces")
local COMMON = {
	"AnchorPoint",
	"AutomaticSize",
	"BackgroundColor3",
	"BackgroundTransparency",
	"ClipsDescendants",
	"LayoutOrder",
	"Position",
	"Rotation",
	"Size",
	"Visible",
	"ZIndex",
}
local TEXT = {
	"FontFace",
	"LineHeight",
	"RichText",
	"Text",
	"TextColor3",
	"TextScaled",
	"TextSize",
	"TextTransparency",
	"TextTruncate",
	"TextWrapped",
	"TextXAlignment",
	"TextYAlignment",
}
local PROPS = {
	TextBox = { "PlaceholderText", "PlaceholderColor3" },
	ScrollingFrame = {
		"AutomaticCanvasSize",
		"CanvasPosition",
		"CanvasSize",
		"ScrollBarImageColor3",
		"ScrollBarThickness",
		"VerticalScrollBarInset",
	},
	ViewportFrame = { "Ambient", "ImageColor3", "ImageTransparency", "LightColor", "LightDirection" },
	ImageLabel = {
		"Image",
		"ImageColor3",
		"ImageRectOffset",
		"ImageRectSize",
		"ImageTransparency",
		"ScaleType",
	},
	CanvasGroup = { "GroupTransparency" },
	ScreenGui = { "DisplayOrder", "Enabled" },
	UICorner = { "CornerRadius" },
	UIStroke = { "ApplyStrokeMode", "Color", "Enabled", "LineJoinMode", "Thickness", "Transparency" },
	UIGradient = { "Color", "Enabled", "Offset", "Rotation", "Transparency" },
	UIPadding = { "PaddingBottom", "PaddingLeft", "PaddingRight", "PaddingTop" },
	UIListLayout = {
		"FillDirection",
		"HorizontalAlignment",
		"HorizontalFlex",
		"Padding",
		"SortOrder",
		"VerticalAlignment",
		"Wraps",
	},
	UIGridLayout = {
		"CellPadding",
		"CellSize",
		"FillDirection",
		"FillDirectionMaxCells",
		"HorizontalAlignment",
		"SortOrder",
		"VerticalAlignment",
	},
	UIScale = { "Scale" },
	UIAspectRatioConstraint = { "AspectRatio", "DominantAxis" },
	UISizeConstraint = { "MaxSize", "MinSize" },
	UITextSizeConstraint = { "MaxTextSize", "MinTextSize" },
}

local ORNAMENT = { UICorner = true, UIStroke = true, UIGradient = true }

return function(Harness)
	-- Nothing to read in it, nothing hidden behind it, and nobody makes room for it.
	local function ornament(inst)
		if ORNAMENT[inst.ClassName] or inst.Name == "Bricks" or inst.Name == "Pattern" then
			return true
		elseif not inst:IsA("GuiObject") then
			return false
		elseif not inst.Visible then
			return true
		end
		local parent = inst.Parent
		if
			parent:FindFirstChildWhichIsA("UILayout")
			or parent:IsA("GuiObject") and parent.AutomaticSize.Name ~= "None"
			or parent:IsA("ScrollingFrame")
		then
			return false
		end
		local function matters(d)
			return d:IsA("GuiObject")
					and (d.BackgroundTransparency < 0.4 or d:IsA("GuiLabel") and d._info.p.Text)
				or d:IsA("GuiButton")
		end
		if matters(inst) then
			return false
		end
		for _, d in inst:GetDescendants() do
			if matters(d) then
				return false
			end
		end
		return true
	end
	local function finite(n)
		return math.clamp(n, -1e9, 1e9)
	end
	local function plain(v)
		local kind = Harness.typeof(v)
		if kind == "UDim2" then
			return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
		elseif kind == "UDim" then
			return { v.Scale, v.Offset }
		elseif kind == "Vector2" then
			return { finite(v.X), finite(v.Y) }
		elseif kind == "Vector3" then
			return { v.X, v.Y, v.Z }
		elseif kind == "Color3" then
			return { v.R, v.G, v.B }
		elseif kind == "EnumItem" then
			return v.Name
		elseif kind == "Font" then
			return { family = v.Family, weight = v.Weight.Name }
		elseif kind == "ColorSequence" or kind == "NumberSequence" then
			local out = {}
			for i, k in v.Keypoints do
				out[i] = { k.Time, plain(k.Value) }
			end
			return out
		end
		return v
	end
	local function parts(viewport)
		local out = {}
		for _, d in viewport:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local shape, size, offset = "block", d.Size, nil
				if d.ClassName == "Part" then
					shape = string.lower(d.Shape.Name)
				elseif d.ClassName ~= "MeshPart" then
					shape = "wedge"
				end
				local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
				if mesh then
					shape = if mesh.MeshType.Name == "Sphere" then "egg" else shape
					size *= mesh.Scale
					offset = { mesh.Offset.X, mesh.Offset.Y, mesh.Offset.Z }
				end
				table.insert(out, {
					s = shape,
					z = { size.X, size.Y, size.Z },
					m = { d.CFrame:GetComponents() },
					o = offset,
					c = plain(d.Color),
					t = d.Transparency,
					mat = d.Material.Name,
					u = surfaces(d),
				})
			end
		end
		return out
	end

	-- `bare`: only what decides where words stand and what lies over them, for checking text
	local function visit(inst, bare)
		local p = {}
		local lists = { PROPS[inst.ClassName] or {} }
		if inst:IsA("GuiObject") then
			table.insert(lists, COMMON)
		end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			table.insert(lists, TEXT)
		end
		for _, names in lists do
			for _, name in names do
				p[name] = plain(inst[name])
			end
		end
		local node = { class = inst.ClassName, name = inst.Name, p = p, kids = {} }
		if inst:IsA("ViewportFrame") then
			local camera = inst.CurrentCamera
			if camera and not bare then
				node.camera = { m = { camera.CFrame:GetComponents() }, fov = camera.FieldOfView }
				node.parts = parts(inst)
			end
		else
			for _, child in inst:GetChildren() do
				if (child:IsA("GuiBase2d") or child:IsA("UIBase")) and not (bare and ornament(child)) then
					table.insert(node.kids, visit(child, bare))
				end
			end
		end
		return node
	end
	return visit
end
