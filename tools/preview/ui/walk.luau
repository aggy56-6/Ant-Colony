-- lune run tools/preview/ui/walk <out dir> [WxH[t]] [bare, or a pattern of step names, or "colony"]
-- "colony": no tutorial, but a grown base with labels, glow and hotbar, from several places.
-- Plays the first minutes for real, server and client together in the real yard, the way someone would who does what the
-- screen asks. Writes what is on the screen at every step (<n>_<step>.ui.json), the yard behind it (.world.json), the
-- camera (.camera) and every word that can be read (.txt). tools/preview/ui/walk.sh turns that into pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Harness = require("../../../tests/harness")
local arrange = require("../../../tests/support/layout")
local surfaces = require("../surfaces")
local visit = require("./tree")(Harness)
local V2, V3, UD2, Enum = roblox.Vector2, roblox.Vector3, roblox.UDim2, roblox.Enum

local out = process.args[1]
local wide, high, touch = (process.args[2] or "812x375t"):match("(%d+)x(%d+)(t?)")
wide, high, touch = tonumber(wide), tonumber(high), touch == "t"
local only = process.args[3]
fs.writeDir(out)

local h =
	Harness.new({ fresh = true, motion = true, world = true, bots = false, viewport = V2.new(wide, high) })
local input = h:service("UserInputService")._props
input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = touch, not touch, not touch
h:runScripts("server")
h:advance(0.1)
local p = h:join("Maple", 7)
h:advance(0.5)
local env = h:env("client", p)
local sheets = h:shared("Config/Pictures", env).sheets
for i in sheets do
	sheets[i] = i -- as if they were uploaded
end
h:runScripts("client", p)
local function client(path)
	return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
end
local State, Facts, Guide = client("State"), client("UI/Facts"), client("UI/Guide")
local camera = h:service("Workspace").CurrentCamera
local slot = "1"
local function step()
	return Facts.tutorial(State.me, State.world, slot)
end

---------------------------------------------------------------- taking the picture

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
	for _, gui in p.PlayerGui:GetChildren() do
		if gui:IsA("BillboardGui") and gui.Enabled and gui.Adornee then
			local at = gui.Adornee.Position
			local spot, seen = camera:WorldToScreenPoint(at)
			if seen and spot.Z > 0 and (gui.MaxDistance == 0 or spot.Z < gui.MaxDistance) then
				local stud = high
					/ 2
					/ math.tan(math.rad(camera.FieldOfView) / 2)
					/ (
						math.max(
							gui.DistanceLowerLimit,
							if gui.DistanceUpperLimit > 0
								then math.min(spot.Z, gui.DistanceUpperLimit)
								else spot.Z
						)
					)
				local w = gui.Size.X.Scale * stud + gui.Size.X.Offset
				local t = gui.Size.Y.Scale * stud + gui.Size.Y.Offset
				local screen = new("ScreenGui")
				screen.Name, screen.DisplayOrder = "World", 0
				local box = new("Frame")
				box.BackgroundTransparency = 1
				box.AnchorPoint = V2.new(0.5, 0.5)
				box.Position, box.Size =
					UD2.fromOffset(spot.X, spot.Y - gui.SizeOffset.Y * t), UD2.fromOffset(w, t)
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
		if text and #text > 1 and (node.p.TextTransparency or 0) < 0.5 and not table.find(lines, text) then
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

local count = 0
local function shot(name)
	count += 1
	local id = string.format("%02d_%s", count, name)
	print(string.format("%5.1f s  %s", h.time, id))
	if only and (only == "bare" or not id:find(only)) then
		return
	end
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
	fs.writeFile(
		`{out}/{id}.world.json`,
		serde.encode("json", { { name = "", parts = yard(), lights = {} } })
	)
	local at, look = camera.CFrame.Position, camera.CFrame.LookVector
	at -= look * 0.01
	local to = at + look * 10
	fs.writeFile(
		`{out}/{id}.camera`,
		`--view {at.X},{at.Y},{at.Z} --look {to.X},{to.Y},{to.Z} --fov {camera.FieldOfView} --w {wide} --h {high}`
	)
end

---------------------------------------------------------------- playing

local function settle(seconds) -- lets the interface come to rest, with everything where it would be
	for _ = 1, 3 do
		arrange(h, p)
		h:advance(seconds / 3, 1 / 30)
	end
end
local function colony()
	local own = h:serverModule("Services/ColonyService").get(p)
	own:set({ "settings", "tutorial" }, 100)
	own:set({ "sugar" }, 2e6)
	own:set(
		{ "inventory" },
		{ crumb_pile = 2, egg_chamber = 1, soldier_den = 3, granary = 1, thorn_wall = 2, daisy = 1 }
	)
	local Building = h:serverModule("Services/BuildingService")
	local Grid = h:shared("Logic/Grid")
	for x = 0, Grid.CHUNKS - 1 do
		for z = 0, Grid.CHUNKS - 1 do
			Building.openLand(own, x, z)
		end
	end
	local byId = h:shared("Config/Buildings").byId
	for row, ids in
		{
			{ "crumb_pile", "seed_cache", "clay_pit", "leaf_station", "crumb_pile", "larva_nook" },
			{ "aphid_ranch", "honeypot_vault", "seed_mill", "granary", "seed_mill", "soldier_den" },
			{ "aphid_ranch", "clay_pit", "seed_cache", "honeypot_vault", "nursery", "nursery" },
			{ "nursery", "nursery", "nursery", "nursery", "nursery", "nursery" },
		}
	do
		for i, id in ids do
			own:set({ "inventory", id }, 1)
			local made = Building.digWild(own, id, 4 + i * 12, 16 + row * 14, 0, 1)
			if not made then
				print("no room for " .. id)
			end
		end
	end
	for _, b in own.data.buildings do
		b.work = 0
	end
	h:serverModule("Bus").modifiers:Fire(own)
	h:advance(40, 1 / 10)
	Building.finishDigging(own)
	h:advance(4, 1 / 10)
	local output = State.me.derived.output
	local turn = 0
	for uid, b in own.data.buildings do
		local o = output[uid]
		if o and byId[b.id].material then
			turn += 1
			own:set({ "buildings", uid, "stored" }, o.cap * ({ 0.3, 0.85, 1, 0.1 })[turn % 4 + 1])
		elseif b.id == "granary" then
			own:set({ "buildings", uid, "goods" }, { crumbs = 420, seeds = 90 })
		end
	end
	h:advance(1, 1 / 10)
	local home = h:shared("Config/Territories", env).plotCFrame(1)
	for name, view in
		{
			near = { V3.new(0, 16, 30), V3.new(8, 3, -12) },
			walk = { V3.new(-10, 26, 84), V3.new(4, 0, 0) },
			far = { V3.new(-30, 60, 230), V3.new(0, 0, 0) },
			table = { V3.new(0, 370, 200), V3.new(0, 0, 0) },
		}
	do
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		settle(1.5)
		camera.CFrame = roblox.CFrame.lookAt(home * view[1], home * view[2])
		h:advance(0.6, 1 / 30)
		shot(name)
	end
end
if only == "colony" then
	only = nil
	h:advance(14, 1 / 10)
	return colony()
end
h:advance(2.6, 1 / 30)
shot("loading")
h:advance(2.35, 1 / 30)
shot("loading_melts")
for _, at in { 1.2, 2.2, 2.6 } do
	h:advance(at, 1 / 30)
	shot("film")
end
h:advance(1.1, 1 / 30)
shot("film_ends")

local function press(target)
	h:fire(target, "MouseButton1Down")
	h:fire(target, "MouseButton1Up")
	h:fire(target, "Activated")
end
local last, scene = "", ""
local started = h.time
while h.time - started < 200 do
	local now = step()
	if not now then
		break
	end
	settle(1.5)
	now = step()
	if not now then
		break
	end
	local dialog = p.PlayerGui.Overlay:FindFirstChild("Dialog", true)
	local aimed = Guide.aimed
	local name = now.key
		.. (
			if dialog
				then "_dialog"
				elseif aimed == "confirm" then "_place"
				elseif aimed and aimed:find("^buy:") or aimed == "sellAll" then "_window"
				elseif aimed == "home" then "_home"
				else ""
		)
	if name ~= last then
		last = name
		shot(name)
	end
	if dialog then
		for _, d in dialog:GetDescendants() do
			if d:IsA("TextButton") then
				h:fire(d, "Activated")
			end
		end
	elseif now.answer then
		if now.key == "still" and scene ~= "asked" then
			scene = "asked"
			press(Guide.find("answer:forager"))
			settle(0.9)
			shot("still_wrong_answer")
		end
		press(Guide.find("answer:" .. now.answer))
		settle(0.3)
		shot(now.key .. "_right_answer")
	elseif now.hold then
		h:fire(Guide.find("action"), "MouseButton1Down")
		h:advance(0.6, 1 / 30)
		shot("done_holding")
		h:advance(0.7, 1 / 30)
	elseif aimed and now.key ~= "march" then
		press(Guide.find(aimed))
	elseif now.key == "collect" then
		h:fire(p.PlayerGui:FindFirstChild("Collect", true), "Activated")
	elseif now.key == "march" then
		-- running there: the avatar follows its army
		local camp = h:shared("Config/Territories", env).byId["twig_" .. slot]
		local body = p.Character:GetPivot()
		if (body.Position - camp.position).Magnitude > 25 then
			local to = camp.position + V3.new(0, 3, 0)
			local from = body.Position + (to - body.Position).Unit * 30
			local cf = roblox.CFrame.lookAt(from, V3.new(to.X, from.Y, to.Z))
			p.Character:PivotTo(cf)
			local head = from + V3.new(0, 2, 0)
			local ahead = V3.new(cf.LookVector.X, -0.15, cf.LookVector.Z)
			camera.CFrame = roblox.CFrame.lookAt(head - ahead.Unit * 28, head)
		end
	end
end
settle(2)
shot("free")
for _, e in h.errors do
	print(e)
end
