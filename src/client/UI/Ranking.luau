--!strict
-- The leaderboard at the top right: every colony in the yard with its prestiges, Sugar, Power and land, the richest
-- first. On a phone the button with the own place opens it. Wild colonies stand at the end with how hard they are:
-- nobody counts what they have.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Bridge = require(script.Parent.Parent.Bridge)
local State = require(script.Parent.Parent.State)
local Members = require(Shared.Config.Members)
local Palette = require(Shared.Config.Palette)
local Raids = require(Shared.Config.Raids)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Guide = require(script.Parent.Guide)
local HudParts = require(script.Parent.HudParts)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local View = require(script.Parent.View)
local WildBadge = require(script.Parent.WildBadge)

export type Row = {
	id: string,
	name: string,
	color: number,
	wild: boolean,
	level: number?, -- of a wild one
	member: boolean,
	mine: boolean,
	prestige: number,
	sugar: number,
	power: number,
	land: number,
}
export type Ranking = {
	root: Frame,
	paint: () -> (), -- draws what changed; call it a few times a second
	force: (boolean) -> (), -- open whatever the player chose, for a lesson
	fold: (boolean) -> (), -- out of the way of something else, without forgetting the player's choice
	toggle: () -> (),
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
		local level = WildBadge.level(plot)
		if leader or level then
			table.insert(out, {
				id = id,
				-- "Wild Hollowroot II": its badge says the rest, and the row has little room
				name = if leader
					then leader.name
					else ((plot.name or "Colony"):gsub("^Wild ", ""):gsub(" [IV]+$", "")),
				color = plot.color or 0,
				wild = wild,
				level = level,
				member = plot.member == true,
				mine = id == localId,
				prestige = if leader then leader.prestige or 0 else 0,
				sugar = if id == localId then math.floor(me.sugar) elseif leader then leader.sugar else 0,
				power = if id == localId then me.derived.power elseif leader then leader.power or 0 else 0,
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

-- The place of a player among the people here.
function Ranking.place(me: Types.PlayerState, world: Types.WorldState, localId: string): number?
	for i, row in Ranking.rows(me, world, localId) do
		if row.mine then
			return i
		end
	end
	return nil
end

local HEAD = 50
local NAME_MOST = 11 -- letters
local FACE = 26
local NAME = 62 -- where names begin
type Column = { key: string, title: string, right: number, width: number } -- right edge and width of the numbers in a row
local SHORT: { Column } = { -- a computer's is always there, so it is slim
	{ key = "prestige", title = "★", right = 186, width = 36 },
	{ key = "sugar", title = "Sugar", right = 118, width = 66 },
	{ key = "power", title = "Power", right = 52, width = 64 },
	{ key = "land", title = "Land", right = 10, width = 42 },
}
local LONG: { Column } = {
	{ key = "prestige", title = "★", right = 208, width = 44 },
	{ key = "sugar", title = "Sugar", right = 130, width = 76 },
	{ key = "power", title = "Power", right = 62, width = 66 },
	{ key = "land", title = "Land", right = 10, width = 46 },
}
Ranking.WIDE = 408 -- on a computer

-- `ceiling`: where the cards at the top end; on a phone the board opens under them.
function Ranking.mount(trove: Trove.Trove, ceiling: number): Ranking
	local compact = View.compact
	local WIDTH = if compact then 500 else Ranking.WIDE
	local COLUMNS: { Column } = if compact then LONG else SHORT
	local rowHeight = if compact then 42 else 36
	local localId = tostring((Players.LocalPlayer :: Player).UserId)
	local root = Ui.frame({
		Name = "Ranking",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, if compact then ceiling + 2 else 6),
		Size = UDim2.fromOffset(WIDTH, 0),
	})
	local isOpen, folded, forced = if chosen == nil then not compact else chosen, false, false
	local rowsShown = 0
	local panel = Ui.frame({
		Name = "Panel",
		Size = UDim2.new(1, 0, 0, HEAD),
		ZIndex = 2,
		Parent = root,
	})
	HudParts.panel(panel, Theme.soil)
	-- its head is a band in the colour of the cup
	Ui.slab(Theme.tones.honey.lip, 5, {
		Name = "Head",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, HEAD - 16),
		Parent = panel,
	})
	local list = Ui.frame({
		Name = "Rows",
		Position = UDim2.fromOffset(8, HEAD + 1),
		Size = UDim2.new(1, -16, 1, -HEAD),
		Parent = panel,
	})
	local heads: { TextLabel } = {}
	for i, c in ipairs(COLUMNS) do
		heads[i] = Ui.label(c.title, 17, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -c.right - 6, 0, 17),
			Size = UDim2.fromOffset(c.width, 24),
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
			Parent = panel,
		})
	end
	Ui.label("Colonies", 23, {
		Name = "Title",
		Position = UDim2.fromOffset(52, 11),
		Size = UDim2.fromOffset(100, HEAD - 20),
		TextColor3 = Theme.light,
		ZIndex = 3,
		Parent = panel,
	})

	Motion.bob(
		Marks.at(
			"trophy",
			24,
			{ Position = UDim2.fromOffset(16, 14), ZIndex = 3, Parent = panel },
			Marks.held("trophy")
		),
		1
	)

	local sign = Ui.label("-", 26, { -- a press on the head folds it
		Name = "Fold",
		Position = UDim2.fromOffset(142, 11),
		Size = UDim2.fromOffset(22, HEAD - 20),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = panel,
	})

	-- The player's own Power, from the head of its column down to their row
	local power = Ui.frame({ Name = "OwnPower", Visible = false, Parent = panel })
	Guide.mark("power", power)

	local lay: () -> ()
	local function toggle()
		isOpen = not isOpen
		chosen = isOpen
		Bridge.did:Fire("ranking")
		lay()
	end
	-- Its head folds it. On a phone a button of the HUD opens it.
	local button = Ui.pressable({
		Name = "RankingButton",
		Size = UDim2.new(1, 0, 0, if compact then View.touch else HEAD),
		ZIndex = 5,
		Parent = panel,
	}, toggle)
	button.Name = "RankingButton"
	Guide.mark("ranking", button)

	lay = function()
		local open = (isOpen or forced) and not folded
		local tall = HEAD + (if open then rowsShown * rowHeight + 12 else 0)
		power.Visible = open
		if open then
			Guide.mark("ranking", button) -- on a phone the way here had the name until now
		end
		panel.Visible = open or not compact
		list.Visible = open
		sign.Text = if open then "-" else "+"
		for _, head in heads do
			head.Visible = open
		end
		panel.Size = UDim2.new(1, 0, 0, tall)
		root.Size = UDim2.fromOffset(WIDTH, if compact and not open then 0 else tall)
	end

	type Line = {
		root: Frame,
		plate: Frame,
		place: TextLabel,
		face: ImageLabel,
		name: TextLabel,
		numbers: { TextLabel },
		look: string,
		sign: Instance?, -- only for subscribers
	}
	local lines: { Line } = {} -- one per place, reused: the order changes all the time
	local function lineAt(i: number): Line
		local number = Ui.label(tostring(i), 21, {
			Name = "Place",
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(0, 18, 1, 0),
			ZIndex = 2,
		})
		local face = Instance.new("ImageLabel") -- whose colony it is, on the colour it has on the map
		face.Name = "Face"
		face.AnchorPoint = Vector2.new(0, 0.5)
		face.Position = UDim2.new(0, 29, 0.5, 0)
		face.Size = UDim2.fromOffset(FACE, FACE)
		face.BorderSizePixel = 0
		face.ZIndex = 2
		local name = Ui.fit("", 21, {
			Position = UDim2.fromOffset(NAME, 3),
			Size = UDim2.new(1, -NAME - COLUMNS[1].right - COLUMNS[1].width - 4, 1, -6),
			ZIndex = 2,
		})
		local plate = Ui.slab(Theme.textDim, 5)
		local row = Ui.frame({
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, (i - 1) * rowHeight),
			Size = UDim2.new(1, 0, 0, rowHeight - 2),
			Parent = list,
		}, { plate, number, face, name } :: { any })
		local numbers: { TextLabel } = {}
		for j, c in ipairs(COLUMNS) do
			numbers[j] = Ui.label("", 20, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -c.right, 0, 0),
				Size = UDim2.new(0, c.width, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 2,
				Parent = row,
			})
		end
		return {
			root = row,
			plate = plate,
			place = number,
			face = face,
			name = name,
			numbers = numbers,
			look = "",
		}
	end
	-- A long name ends in dots, or it would shrink until nobody could read it.
	local function short(name: string): string
		local cut = utf8.offset(name, NAME_MOST)
		return if cut and utf8.offset(name, NAME_MOST + 2)
			then string.sub(name, 1, cut - 1) .. "…"
			else name
	end
	local function write(label: TextLabel, text: string)
		if label.Text ~= text then
			label.Text = text
		end
	end

	local mine: number? = nil -- the place the player had last time
	local dirty = true
	for _, path in { "me.sugar", "me.derived", "world.leaders", "world.plots", "world.territories" } do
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
			write(line.name, short(row.name))
			local values: { [string]: string } = if row.wild
				then {
					prestige = "",
					sugar = if row.level then Raids.rank(row.level).word else "Wild",
					power = "",
					land = tostring(row.land),
				}
				else {
					prestige = if row.prestige > 0 then `★{row.prestige}` else "-",
					sugar = Format.short(row.sugar),
					power = Format.short(row.power),
					land = tostring(row.land),
				}
			for j, c in ipairs(COLUMNS) do
				write(line.numbers[j], values[c.key])
			end
			local look = `{row.id} {row.color} {row.mine} {row.member} {row.level}`
			if look ~= line.look then
				line.look = look
				-- the player's own row is a light slab with dark words
				line.plate.Visible = row.mine
				local ink = if row.mine then Theme.ink elseif row.wild then Theme.textDim else Theme.light
				line.name.TextColor3 = ink
				line.place.TextColor3 = if row.mine then Theme.ink else Theme.amber
				line.face.BackgroundColor3 = Palette.colony[row.color] or Palette.neutral
				line.face.Image = if row.wild
					then ""
					else `rbxthumb://type=AvatarHeadShot&id={row.id}&w=48&h=48`
				for _, number in line.numbers do
					number.TextColor3 = ink
				end
				if line.sign and not row.member then
					line.sign:Destroy()
					line.sign = nil
				elseif row.member and not line.sign then
					line.sign = Ui.label(Members.SIGN, 17, {
						Name = "Premium",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, NAME, 0.5, 0),
						Size = UDim2.fromOffset(18, 20),
						TextTruncate = Enum.TextTruncate.None,
						ZIndex = 4,
						Parent = line.root,
					})
				end
				if line.sign then
					(line.sign :: TextLabel).TextColor3 = ink
				end
				local shift = if row.member then 20 else 0
				line.name.Position = UDim2.fromOffset(NAME + shift, 3)
				line.name.Size = UDim2.new(1, -NAME - shift - COLUMNS[1].right - COLUMNS[1].width - 4, 1, -6)
			end
			if row.mine then
				local c = COLUMNS[3]
				power.Position = UDim2.new(1, -c.right - c.width, 0, 8) -- the light leaves some room around it
				power.Size = UDim2.fromOffset(c.width - 6, HEAD - 8 + i * rowHeight - 4)
			end
			if row.mine then
				if mine and i < mine then -- overtook somebody
					Motion.sweep(line.root)
					Motion.burst(line.root, Theme.spark)
				end
				mine = i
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
		force = function(on)
			if on ~= forced then
				forced = on
				lay()
			end
		end,
		toggle = toggle,
		open = function()
			return (isOpen or forced) and not folded
		end,
	}
end
return Ranking
