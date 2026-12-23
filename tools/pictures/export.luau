-- lune run tools/pictures/export <out.json>   Lays every interface model out on sheets and writes Config/PictureNames.
-- Then render and shrink the sheets, see docs/PICTURES.md.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Harness = require("../../tests/harness")
local visit = require("../preview/ui/tree")(Harness)
local UDim2 = roblox.UDim2

local h = Harness.new()
local player = h:join("Maple", 1)
local env = h:env("client", player)
local function client(name)
	return h:find("StarterPlayer/StarterPlayerScripts/Client/UI/" .. name, env)
end
local function shared(name)
	return h:shared("Config/" .. name, env)
end
local Icons, Model3D, Pictures = client("Icons"), client("Model3D"), shared("Pictures")
local uploaded = table.clone(Pictures.sheets)
for i in Pictures.sheets do
	Pictures.sheets[i] = 0 -- live models only
end
local OUTLINE = 0.05
local size = Pictures.CELL
local order, makers = {}, {}
local function add(name, make)
	table.insert(order, name)
	table.insert(makers, make)
end
for _, name in Icons.names() do
	add("icon:" .. name, function(props)
		return Icons.view(name, props, OUTLINE)
	end)
end
local blue = roblox.Color3.fromRGB(64, 156, 255)
for _, def in shared("Buildings").list do
	add("building:" .. def.id, function(props)
		return Model3D.building(def.id, blue, props, { outline = OUTLINE })
	end)
end
for _, queen in shared("Queens").list do
	add("queen:" .. queen.id, function(props)
		return Icons.queen(queen.id, props)
	end)
end

-- What already has a place keeps it, so uploaded sheets stay right; new things go to the end.
local known, make = shared("PictureNames"), {}
for i, name in order do
	make[name] = makers[i]
end
local sorted = {}
for _, name in known do
	if name:find("^retired:") then -- its picture is no longer used, but the sheet it is on is already uploaded
		make[name] = function() end
	end
	assert(make[name], `{name} is gone. Remove it from PictureNames and upload every sheet again`)
	table.insert(sorted, name)
end
local first = #sorted + 1
for _, name in order do
	if not table.find(known, name) then
		table.insert(sorted, name)
	end
end
-- A sheet that is uploaded stays as it is: new things would be empty cells on phones. They start on a new one.
local full = Pictures.PER_ROW * Pictures.PER_ROW
if first <= #sorted and (uploaded[(first - 1) // full + 1] or 0) > 0 then
	local retired = 0
	for _, name in known do
		retired += if name:find("^retired:") then 1 else 0
	end
	for i = 1, -(first - 1) % full do
		local name = `retired:{retired + i}`
		make[name] = function() end
		table.insert(sorted, first, name)
		first += 1
	end
end
order = sorted
for i, name in order do
	makers[i] = make[name]
end

local each, per = Pictures.PER_ROW * Pictures.PER_ROW, Pictures.PER_ROW
local new = env.genv.Instance.new
local shots = {}
for first = 1, #order, each do
	local gui = new("ScreenGui")
	gui.Parent = player.PlayerGui
	for i = first, math.min(first + each - 1, #order) do
		local spot = i - first
		local cell = new("Frame")
		cell.BackgroundTransparency = 1
		cell.ClipsDescendants = true
		cell.Size = UDim2.fromOffset(size, size)
		cell.Position = UDim2.fromOffset(spot % per * size, spot // per * size)
		cell.Parent = gui
		makers[i]({
			AnchorPoint = roblox.Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Pictures.MARGIN, Pictures.MARGIN),
			Parent = cell,
		})
	end
	h:advance(1, 1 / 60)
	table.insert(
		shots,
		{ name = `sheet_{#shots + 1}`, width = size * per, height = size * per, guis = { visit(gui) } }
	)
	gui:Destroy()
end
fs.writeFile(process.args[1], serde.encode("json", shots))
local lines = {
	"--!strict",
	"-- Written by tools/pictures/export: what is on the sheets, row by row, 25 to a sheet.",
	"return {",
}
for _, name in order do
	table.insert(lines, `\t"{name}",`)
end
table.insert(lines, "} :: { string }\n")
fs.writeFile("src/shared/Config/PictureNames.luau", table.concat(lines, "\n"))
print(`{#order} pictures on {#shots} sheets`)
