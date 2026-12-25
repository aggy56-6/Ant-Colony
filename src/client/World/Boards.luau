--!strict
-- What is written on the Market Log's two big boards: today's prices and the colony ranking.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Materials = require(Shared.Config.Materials)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local State = require(Client.State)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

local PIXELS = 30 -- per stud
local Boards = {}

local function surface(part: BasePart): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0.3
	gui.MaxDistance = 260
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	return gui
end

local function cell(
	text: string,
	size: number,
	x: number,
	w: number,
	align: Enum.TextXAlignment,
	parent: Instance
): TextLabel
	return Ui.fit(text, size, {
		Position = UDim2.fromScale(x, 0.04),
		Size = UDim2.fromScale(w, 0.92),
		TextXAlignment = align,
		TextColor3 = Theme.text,
		Parent = parent,
	})
end

function Boards.change(multiplier: number): (string, Color3)
	local pct = math.round((multiplier - 1) * 100)
	if pct == 0 then
		return "=", Theme.textDim
	end
	return string.format("%+d%%", pct), if pct > 0 then Theme.sugar else Theme.tones.berry.light
end

function Boards.prices(part: BasePart)
	local gui = surface(part)
	Ui.fit("TODAY AT THE LOG", 54, {
		Position = UDim2.fromScale(0.03, 0.015),
		Size = UDim2.fromScale(0.62, 0.085),
		TextColor3 = Theme.tones.honey.light,
		Parent = gui,
	})
	local timer = Ui.fit("", 34, {
		Position = UDim2.fromScale(0.66, 0.025),
		Size = UDim2.fromScale(0.31, 0.065),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.textDim,
		Parent = gui,
	})
	local perColumn = math.ceil(#Materials.list / 2)
	local rows: { [string]: { price: TextLabel, change: TextLabel } } = {}
	for i, def in Materials.list do
		local column, slot = (i - 1) // perColumn, (i - 1) % perColumn
		local row = Ui.frame({
			Position = UDim2.fromScale(0.02 + column * 0.49, 0.115 + slot * 0.875 / perColumn),
			Size = UDim2.fromScale(0.47, 0.875 / perColumn - 0.006),
			BackgroundColor3 = if slot % 2 == 0 then Theme.soil else Theme.soilDark,
			Parent = gui,
		}, { Ui.corner(8) })
		Ui.frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = def.color,
			Parent = row,
		}, { Ui.round(), Ui.stroke(3) })
		cell(def.name, 32, 0.1, 0.42, Enum.TextXAlignment.Left, row)
		rows[def.id] = {
			price = cell("", 32, 0.53, 0.23, Enum.TextXAlignment.Right, row),
			change = cell("", 30, 0.78, 0.19, Enum.TextXAlignment.Right, row),
		}
	end
	State.observe("world.market.prices", function(prices: { [string]: number }?)
		for id, row in rows do
			local multiplier = if prices then prices[id] or 1 else 1
			row.price.Text = Format.short(Materials.byId[id].price * multiplier)
			row.change.Text, row.change.TextColor3 = Boards.change(multiplier)
		end
	end)
	task.spawn(function()
		while gui.Parent do
			timer.Text = `Changes in {Format.time(State.world.market.nextAt - Clock.now())}`
			task.wait(1)
		end
	end)
end

function Boards.ranked(leaders: { [string]: Types.LeaderRow }): { Types.LeaderRow }
	local list = {}
	for _, row in leaders do
		table.insert(list, row)
	end
	table.sort(list, function(a, b)
		if a.sugar ~= b.sugar then
			return a.sugar > b.sugar
		end
		return a.name < b.name
	end)
	return list
end

function Boards.leaders(part: BasePart)
	local gui = surface(part)
	Ui.fit("GREATEST COLONIES", 64, {
		Position = UDim2.fromScale(0.05, 0.02),
		Size = UDim2.fromScale(0.9, 0.11),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.tones.honey.light,
		Parent = gui,
	})
	local columns = {
		{ title = "Colony", x = 0.13, w = 0.27, align = Enum.TextXAlignment.Left },
		{ title = "Prestige", x = 0.41, w = 0.15, align = Enum.TextXAlignment.Right },
		{ title = "Sugar", x = 0.57, w = 0.14, align = Enum.TextXAlignment.Right },
		{ title = "Kills", x = 0.72, w = 0.12, align = Enum.TextXAlignment.Right },
		{ title = "Land", x = 0.84, w = 0.13, align = Enum.TextXAlignment.Right },
	}
	local head = Ui.frame({
		Position = UDim2.fromScale(0.03, 0.14),
		Size = UDim2.fromScale(0.94, 0.07),
		Parent = gui,
	})
	for _, c in columns do
		cell(c.title, 32, c.x, c.w, c.align, head).TextColor3 = Theme.textDim
	end
	type Line = { root: Frame, cells: { TextLabel } }
	local lines: { Line } = {} -- one per place, reused: the ranking changes all the time
	local function lineAt(i: number): Line
		local root = Ui.frame({
			Position = UDim2.fromScale(0.03, 0.22 + (i - 1) * 0.125),
			Size = UDim2.fromScale(0.94, 0.115),
			BackgroundColor3 = if i == 1 then Theme.tones.honey.lip else Theme.soil,
			Parent = gui,
		}, { Ui.corner(12) })
		cell(tostring(i), 44, 0.02, 0.09, Enum.TextXAlignment.Center, root)
		local cells = {}
		for j, c in columns do
			cells[j] = cell("", 40, c.x, c.w, c.align, root)
		end
		lines[i] = { root = root, cells = cells }
		return lines[i]
	end
	State.observe("world.leaders", function(leaders: { [string]: Types.LeaderRow }?)
		local ranked = Boards.ranked(leaders or {})
		for i, row in ranked do
			local line = lines[i] or lineAt(i)
			line.root.Visible = true
			local level = row.prestige or 0
			local values = {
				row.name,
				if level > 0 then `★{level}` else "-",
				Format.short(row.sugar),
				Format.short(row.kills),
				tostring(row.conquered),
			}
			for j, value in values do
				line.cells[j].Text = value
			end
		end
		for i = #ranked + 1, #lines do
			lines[i].root.Visible = false
		end
	end)
end
return Boards
