--!strict
-- The leaderboard at the top right: every colony in the yard with its Sugar and Power, the richest first; on a phone,
-- where it opens from "More", with prestiges and land too. Wild colonies stand at the end with how hard they are:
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

local HEAD = 50
local NAME_MOST = 11 -- letters
local NAME = 48 -- where names begin
type Column = { key: string, title: string, tone: string, right: number, width: number } -- right edge and width of the numbers in a row
local SHORT: { Column } = { -- beside the strip of a computer there is little room
	{ key = "sugar", title = "Sugar", tone = "dew", right = 78, width = 66 },
	{ key = "power", title = "Power", tone = "berry", right = 10, width = 64 },
}
local LONG: { Column } = {
	{ key = "prestige", title = "★", tone = "honey", right = 208, width = 44 },
	{ key = "sugar", title = "Sugar", tone = "dew", right = 130, width = 76 },
	{ key = "power", title = "Power", tone = "berry", right = 62, width = 66 },
	{ key = "land", title = "Land", tone = "leaf", right = 10, width = 46 },
}
Ranking.WIDE = 308 -- on a computer

-- `ceiling`: how far down the strip reaches; the board hangs from it as one more piece of the same earth.
function Ranking.mount(trove: Trove.Trove, ceiling: number): Ranking
	local compact = View.compact
	local WIDTH = if compact then 500 else Ranking.WIDE
	local COLUMNS: { Column } = if compact then LONG else SHORT
	local rowHeight = if compact then 42 else 36
	local localId = tostring((Players.LocalPlayer :: Player).UserId)
	local top = if compact then ceiling - 6 else 6
	local root = Ui.frame({
		Name = "Ranking",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(WIDTH, 0),
	})
	local isOpen, folded, forced = if chosen == nil then not compact else chosen, false, false
	local rowsShown = 0
	local draw = HudParts.earth(root, { left = true, bottom = true }, 5)
	local panel = Ui.frame({
		Name = "Panel",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 0, HEAD),
		ZIndex = 2,
		Parent = root,
	})
	local list = Ui.frame({
		Name = "Rows",
		Position = UDim2.fromOffset(8, HEAD),
		Size = UDim2.new(1, -14, 1, -HEAD),
		Parent = panel,
	})
	local heads: { TextLabel } = {}
	for i, c in ipairs(COLUMNS) do
		heads[i] = Ui.label(c.title, 17, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -c.right - 6, 0, 17),
			Size = UDim2.fromOffset(c.width, 24),
			TextColor3 = Theme.tones[c.tone].light,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
			Parent = panel,
		})
	end
	Ui.label("Colonies", 23, {
		Name = "Title",
		Position = UDim2.fromOffset(52, 11),
		Size = UDim2.fromOffset(100, HEAD - 20),
		TextColor3 = Theme.amber,
		ZIndex = 3,
		Parent = panel,
	})

	Ui.slab(Theme.tones.honey.lip, 5, { -- a cup in its hole
		Name = "Den",
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(32, 32),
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
	-- Its head folds it. On a phone it opens from "More", see the HUD.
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
		local tall = HEAD + (if open then rowsShown * rowHeight + 8 else 0)
		power.Visible = open
		panel.Visible = open or not compact
		list.Visible = open
		for _, head in heads do
			head.Visible = open
		end
		panel.Size = UDim2.new(1, 0, 0, tall)
		-- folded it is no lower than the strip beside it
		root.Size = UDim2.fromOffset(WIDTH, if compact and not open then 0 else math.max(top + tall, ceiling))
		draw(if compact and not open then Vector2.zero else Vector2.new(WIDTH, root.Size.Y.Offset))
	end

	type Line = {
		root: Frame,
		plate: Frame,
		place: TextLabel,
		stripe: Frame,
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
		local stripe = Ui.frame({ -- in the colony's colour, as on the map
			Name = "Stripe",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 32, 0.5, 0),
			Size = UDim2.fromOffset(8, 20),
			BackgroundColor3 = Theme.light,
			ZIndex = 2,
		})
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
		}, { plate, number, stripe, name } :: { any })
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
			stripe = stripe,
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
				line.place.TextColor3 = if row.mine then Theme.rust else Theme.amber
				line.stripe.BackgroundColor3 = Palette.colony[row.color] or Palette.neutral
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
				local c = COLUMNS[if compact then 3 else 2]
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
