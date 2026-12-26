-- Takes pictures of a running game: writes everything a player has on the screen (<id>.ui.json), the world behind it
-- (.world.json), the camera (.camera) and every word that can be read (.txt). See walk.sh for what makes a picture of them.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local surfaces = require("../surfaces")
local V2, UD2 = roblox.Vector2, roblox.UDim2

-- `folders`: names of folders in the Workspace whose labels are wanted too
return function(visit, h, p, env, out, wide, high, touch, folders)
	local camera = h:service("Workspace").CurrentCamera
	local REACH = 420 -- studs from the camera that are drawn
	local function yard()
		local parts = {}
		local eye = camera.CFrame
		local function arr(v)
			return { v.X, v.Y, v.Z }
		end
		local function walk(inst)
			if inst:IsA("BasePart") and inst.Transparency < 1 then
				local size, shape, offset = inst.Size, "block", nil
				if inst.ClassName == "Part" then
					shape = string.lower(inst.Shape.Name)
				elseif inst.ClassName ~= "MeshPart" then
					shape = "wedge"
				end
				local mesh = inst:FindFirstChildWhichIsA("SpecialMesh")
				if mesh then
					shape = if mesh.MeshType.Name == "Sphere" then "egg" else shape
					size, offset = size * mesh.Scale, arr(mesh.Offset)
				end
				local at = eye:PointToObjectSpace(inst.Position)
				local reach = size.Magnitude / 2
				if at.Magnitude - reach < REACH and at.Z - reach < 0 then
					table.insert(parts, {
						s = shape,
						z = arr(size),
						m = { inst.CFrame:GetComponents() },
						c = { inst.Color.R, inst.Color.G, inst.Color.B },
						t = inst.Transparency,
						r = 0,
						mat = inst.Material.Name,
						u = surfaces(inst),
						o = offset,
					})
				end
			end
			for _, child in inst:GetChildren() do
				walk(child)
			end
		end
		walk(h:service("Workspace"))
		return parts
	end

	-- Labels hang in the world; here they become part of the screen.
	local function billboards()
		local new = env.genv.Instance.new
		local made = {}
		local signs = p.PlayerGui:GetChildren()
		for _, name in folders or {} do
			for _, d in h:service("Workspace")[name]:GetDescendants() do
				table.insert(signs, d)
			end
		end
		for _, gui in signs do
			if gui:IsA("BillboardGui") and gui.Enabled and (gui.Adornee or gui.Parent:IsA("BasePart")) then
				local at = (gui.Adornee or gui.Parent).Position + gui.StudsOffset
				local spot, seen = camera:WorldToScreenPoint(at)
				if seen and spot.Z > 0 and (gui.MaxDistance == 0 or spot.Z < gui.MaxDistance) then
					local stud = high
						/ 2
						/ math.tan(math.rad(camera.FieldOfView) / 2)
						/ (
							if gui.DistanceUpperLimit > 0
								then math.min(spot.Z, gui.DistanceUpperLimit)
								else spot.Z
						)
					local w = gui.Size.X.Scale * stud + gui.Size.X.Offset
					local t = gui.Size.Y.Scale * stud + gui.Size.Y.Offset
					local screen = new("ScreenGui")
					screen.Name, screen.DisplayOrder = "World", 0
					local box = new("Frame")
					box.BackgroundTransparency = 1
					box.AnchorPoint = V2.new(0.5, 0.5)
					box.Position, box.Size = UD2.fromOffset(spot.X, spot.Y), UD2.fromOffset(w, t)
					box.Parent = screen
					for _, child in gui:GetChildren() do
						child.Parent = box
					end
					table.insert(made, { gui = gui, box = box, tree = visit(screen) })
				end
			end
		end
		local trees = {}
		for _, m in made do
			for _, child in m.box:GetChildren() do
				child.Parent = m.gui
			end
			table.insert(trees, m.tree)
		end
		return trees
	end

	local function words(guis)
		local lines = {}
		local function walk(node)
			if node.p.Visible == false or node.p.Enabled == false then
				return
			end
			local text = node.p.Text
			if
				text
				and #text > 1
				and (node.p.TextTransparency or 0) < 0.5
				and not table.find(lines, text)
			then
				table.insert(lines, text)
			end
			for _, kid in node.kids do
				walk(kid)
			end
		end
		for _, gui in guis do
			walk(gui)
		end
		return lines
	end

	-- A place with a darkness of its own (Weather.lend): its lamps, and what render.mjs needs for its light.
	local Lighting = h:service("Lighting")
	local function gloom()
		if not (Lighting.FogEnd and Lighting.FogEnd < 1000) then
			return {}, ""
		end
		local lights = {}
		for _, d in h:service("Workspace"):GetDescendants() do
			if d:IsA("PointLight") and (d.Parent.Position - camera.CFrame.Position).Magnitude < REACH then
				local p, c = d.Parent.Position, d.Color
				table.insert(lights, { p = { p.X, p.Y, p.Z }, c = { c.R, c.G, c.B }, range = d.Range })
			end
		end
		local c = Lighting.Ambient
		local most = math.max(c.R, c.G, c.B)
		local tint = roblox.Color3.new(c.R / most, c.G / most, c.B / most)
		-- as bright, next to an ordinary day, as Roblox has it
		local force = 0.85 * most + 0.19 * Lighting.Brightness
		return lights,
			` --haze #{Lighting.FogColor:ToHex()},{Lighting.FogStart},{Lighting.FogEnd} --sun #{tint:ToHex()},{force}`
	end

	return function(id)
		local guis = billboards()
		for _, gui in p.PlayerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Enabled then
				table.insert(guis, visit(gui))
			end
		end
		fs.writeFile(
			`{out}/{id}.ui.json`,
			serde.encode("json", { { name = id, width = wide, height = high, touch = touch, guis = guis } })
		)
		fs.writeFile(`{out}/{id}.txt`, table.concat(words(guis), "\n"))
		local lights, light = gloom()
		fs.writeFile(
			`{out}/{id}.world.json`,
			serde.encode("json", { { name = "", parts = yard(), lights = lights } })
		)
		local at, look = camera.CFrame.Position, camera.CFrame.LookVector
		at -= look * 0.01
		local to = at + look * 10
		fs.writeFile(
			`{out}/{id}.camera`,
			`--view {at.X},{at.Y},{at.Z} --look {to.X},{to.Y},{to.Z} --fov {camera.FieldOfView} --w {wide} --h {high}{light}`
		)
	end
end
