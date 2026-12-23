-- lune run tools/preview/export <out.json> <scene>
-- A scene is a file under tools/preview/scenes/<scene>.luau returning function(h, env) -> { { name, instance } }.
-- `env.require` loads game modules; build models with them and return a list. Then: node tools/preview/render.mjs out.json out.png
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Harness = require("../../tests/harness")
local surfaces = require("./surfaces")

local out, scene = process.args[1], process.args[2]
local h = Harness.new({ verbose = true })
local env = h:env("client", h:join("Preview", 1))
local build = require("./scenes/" .. scene) -- outside the game thread: Lune's require yields
local items
local thread = env.spawn(function()
	items = build(h, env, table.unpack(process.args, 3))
end)
h:advance(15)
if #h.errors > 0 then
	for _, e in h.errors do
		print(e)
	end
	process.exit(1)
end
assert(items, "scene did not finish building")

local function arr(v)
	return { v.X, v.Y, v.Z }
end
local result = {}
for _, item in items do
	local parts, lights = {}, {}
	local function visit(inst)
		if inst:IsA("BasePart") and inst.Transparency < 1 then
			local shape = "block"
			local size = inst.Size
			local offset = nil
			if inst.ClassName == "Part" then
				shape = string.lower(inst.Shape.Name)
			elseif inst.ClassName == "WedgePart" then
				shape = "wedge"
			elseif inst.ClassName == "CornerWedgePart" then
				shape = "cornerwedge"
			end
			local mesh = inst:FindFirstChildWhichIsA("SpecialMesh")
			if mesh then
				if mesh.MeshType.Name == "Sphere" then
					shape = "egg"
				elseif mesh.MeshType.Name == "Cylinder" then
					shape = "cylinder"
				end
				size = size * mesh.Scale
				offset = arr(mesh.Offset)
			end
			local c = inst.Color
			table.insert(parts, {
				s = shape,
				z = arr(size),
				m = { inst.CFrame:GetComponents() },
				c = { c.R, c.G, c.B },
				t = inst.Transparency,
				r = inst.Reflectance,
				mat = inst.Material.Name,
				u = surfaces(inst),
				o = offset,
				ns = if inst.CastShadow then nil else true,
			})
			local light = inst:FindFirstChildWhichIsA("PointLight")
			if light then
				table.insert(lights, {
					p = arr(inst.Position),
					c = { light.Color.R, light.Color.G, light.Color.B },
					range = light.Range,
				})
			end
		end
		for _, child in inst:GetChildren() do
			visit(child)
		end
	end
	visit(item[2])
	table.insert(result, { name = item[1], parts = parts, lights = lights })
	print(string.format("%-28s %4d parts", item[1], #parts))
end
fs.writeFile(out, serde.encode("json", result))
