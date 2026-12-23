--!strict
-- The leaderboard at the top right: every colony in the yard with its Sugar, soldiers and land, the richest first.
-- Wild colonies stand at the end, marked, with their land only: nobody counts the rest of what they have.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local State = require(script.Parent.Parent.State)
local Palette = require(Shared.Config.Palette)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Row = {
	id: string,
	name: string,
	color: number,
	emblem: string,
	wild: boolean,
	mine: boolean,
	sugar: number,
	soldiers: number,
	land: number,
}
export type Ranking = {
	root: Frame,
	paint: () -> (), -- draws what changed; call it a few times a second
	fold: (boolean) -> (), -- out of the way of something else, without forgetting the player's choice
	height: () -> number,
	open: () -> boolean,
}

local Ranking = {}
local chosen: boolean? = nil -- what the player last picked; the interface is rebuilt when a phone is turned

-- Everyone in the yard, people by Sugar and then the wild ones by land.
function Ranking.rows(me: Types.PlayerState, world: Types.WorldState, localId: string): { Row }
	local held: { [string]: number } = {}
	for _, territory in world.territories do
		if territory.owner then
			held[territory.owner] = (held[territory.owner] or 0) + 1
		end
	end
	local out: { Row } = {}
	for _, plot in world.plots do
		local id = plot.owner
		if not id then
			continue
		end
		local wild, leader = plot.wild == true, world.leaders[id]
		if leader or wild then
			table.insert(out, {
				id = id,
				-- "Wild Hollowroot Colony": the row says wild already, and it has little room
				name = if leader
					then leader.name
					else ((plot.name or "Colony"):gsub("^Wild ", ""):gsub(" Colony$", "")),
				color = plot.color or 0,
				emblem = plot.emblem or "leaf",
				wild = wild,
				mine = id == localId,
				sugar = if id == localId then math.floor(me.sugar) elseif leader then leader.sugar else 0,
				soldiers = if leader then leader.soldiers or 0 else 0,
				land = if leader then leader.conquered else held[id] or 0,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.wild ~= b.wild then
			return b.wild
		end
		local x, y = if a.wild then a.land else a.sugar, if a.wild then b.land else b.sugar
		return if x == y then a.id < b.id else x > y
	end)
	return out
end

local WIDTH = 344
local HEAD = 44
-- right edge and width of the numbers in a row
local COLUMNS = {
	{ icon = "sugar", right = 104, width = 82 },
	{ icon = "soldier", right = 54, width = 44 },
	{ icon = "flag", right = 8, width = 40 },
}

function Ranking.mount(trove: Trove.Trove): Ranking
	local compact = View.compact
	local rowHeight = if compact then 40 else 34
	local localId = tostring((Players.LocalPlayer :: Player).UserId)
	local root = Ui.frame({
		Name = "Ranking",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(WIDTH, 0),
	})
	local isOpen, folded = if chosen == nil then not compact else chosen, false
	local rowsShown = 0
	local panel = Ui.frame({
		Name = "Panel",
		Position = UDim2.fromOffset(0, if compact then View.touch + 10 else 0),
		Size = UDim2.new(1, 0, 0, HEAD),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = if compact then 0.1 else 0.3,
		Parent = root,
	}, { Ui.corner(16), Ui.stroke(3) })
	local list = Ui.frame({
		Name = "Rows",
		Position = UDim2.fromOffset(6, HEAD),
		Size = UDim2.new(1, -12, 1, -HEAD),
		Parent = panel,
	})
	for _, c in COLUMNS do
		Icons.view(c.icon, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -c.right - 6, 0, 8),
			Size = UDim2.fromOffset(28, 28),
			ZIndex = 3,
			Parent = panel,
		}, 0.1)
	end
	local title = Ui.fit("", 24, {
		Name = "Title",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.new(1, -170, 0, HEAD - 12),
		ZIndex = 3,
		Parent = panel,
	}, 3)

	local place: TextLabel? = nil -- the phone's button shows the player's own place
	local lay: () -> ()
	local function toggle()
		isOpen = not isOpen
		chosen = isOpen
		lay()
	end
	if compact then
		local button, face = Ui.pressable({
			Name = "RankingButton",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(View.touch, View.touch),
			Parent = root,
		}, toggle)
		button.ZIndex = 2
		local label = Ui.fit("", 24, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, -8, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}, 3)
		place = label
		local tone = Theme.tones.honey
		Ui.frame(
			{ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.white, Parent = face },
			{
				Ui.corner(18),
				Ui.stroke(4),
				Ui.gloss(tone.light, tone.face, tone.lip),
				Icons.view("queens", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.4),
					Size = UDim2.fromScale(0.8, 0.8),
					ZIndex = 3,
				}, 0.09) :: any,
				label,
			}
		)
	else
		local button = Ui.pressable({
			Name = "RankingButton",
			Size = UDim2.new(1, 0, 0, HEAD),
			ZIndex = 5,
			Parent = panel,
		}, toggle)
		button.Name = "RankingButton"
	end

	-- Folding away for a moment does not count, so what hangs below stays where it is.
	local function height(): number
		return if compact then View.touch else HEAD + (if isOpen then rowsShown * rowHeight + 6 else 0)
	end
	lay = function()
		local open = isOpen and not folded
		panel.Visible = open or not compact
		list.Visible = open
		panel.Size = UDim2.new(1, 0, 0, HEAD + (if open then rowsShown * rowHeight + 6 else 0))
		title.Text = if compact then "Colonies" elseif open then "▼ Colonies" else "► Colonies"
	end

	type Line = { root: Frame, name: TextLabel, badge: Frame, look: string, numbers: { TextLabel } }
	local lines: { Line } = {} -- one per place, reused: the order changes all the time
	local function lineAt(i: number): Line
		local badge = Ui.frame({
			Position = UDim2.new(0, 5, 0.5, -13),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = Theme.white,
			ZIndex = 2,
		}, { Ui.corner(8), Ui.stroke(2) })
		local name = Ui.fit("", 21, {
			Position = UDim2.fromOffset(38, 3),
			Size = UDim2.new(1, -38 - 190, 1, -6),
			ZIndex = 2,
		}, 2.5)
		local row = Ui.frame({
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, (i - 1) * rowHeight),
			Size = UDim2.new(1, 0, 0, rowHeight - 3),
			BackgroundColor3 = Theme.tones.honey.face,
			BackgroundTransparency = 1,
			Parent = list,
		}, { Ui.corner(10), badge, name })
		local numbers: { TextLabel } = {}
		for j, c in COLUMNS do
			numbers[j] = Ui.fit("", 21, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -c.right, 0, 3),
				Size = UDim2.new(0, c.width, 1, -6),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = if j == 1 then Theme.sugar else Theme.white,
				ZIndex = 2,
				Parent = row,
			}, 2.5)
		end
		return { root = row, name = name, badge = badge, look = "", numbers = numbers }
	end
	local function write(label: TextLabel, text: string)
		if label.Text ~= text then
			label.Text = text
		end
	end

	local dirty = true
	for _, path in { "me.sugar", "world.leaders", "world.plots", "world.territories" } do
		trove:add(State.observe(path, function()
			dirty = true
		end))
	end
	local function paint()
		if not dirty then
			return
		end
		dirty = false
		local rows = Ranking.rows(State.me, State.world, localId)
		for i, row in rows do
			local line = lines[i] or lineAt(i)
			lines[i] = line
			line.root.Visible = true
			write(line.name, row.name)
			local values: { string } = if row.wild
				then { "Wild", "", tostring(row.land) }
				else { Format.short(row.sugar), tostring(row.soldiers), tostring(row.land) }
			for j, value in values do
				write(line.numbers[j], value)
			end
			local look = `{row.color}{row.emblem}{row.wild}{row.mine}`
			if look ~= line.look then
				line.look = look
				line.root.BackgroundTransparency = if row.mine then 0.45 else 1
				line.name.TextColor3 = if row.wild then Theme.textDim else Theme.white
				line.numbers[1].TextColor3 = if row.wild then Theme.textDim else Theme.sugar
				line.badge.BackgroundColor3 = Palette.colony[row.color] or Palette.neutral
				local old = line.badge:FindFirstChild("Emblem")
				if old then
					old:Destroy()
				end
				Icons.emblem(row.emblem, Theme.cream, {
					Name = "Emblem",
					Size = UDim2.fromScale(1, 1),
					ZIndex = 3,
					Parent = line.badge,
				})
			end
			if place and row.mine then
				write(place, `#{i}`)
			end
		end
		for i = #rows + 1, #lines do
			lines[i].root.Visible = false
		end
		if #rows ~= rowsShown then
			rowsShown = #rows
			lay()
		end
	end
	paint()
	lay()
	return {
		root = root,
		paint = paint,
		fold = function(on)
			if on ~= folded then
				folded = on
				lay()
			end
		end,
		height = height,
		open = function()
			return isOpen and not folded
		end,
	}
end
return Ranking
