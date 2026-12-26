--!strict
-- The leaderboard at the top right: every colony in the yard with its Sugar, Power and land, the richest first.
-- Wild colonies stand at the end, marked, with their land only: nobody counts the rest of what they have.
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
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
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
local FACE = 28 -- the round portrait
local NAME = 38 + FACE -- where names begin
local MEDALS = { Color3.fromRGB(255, 214, 74), Color3.fromRGB(214, 226, 240), Color3.fromRGB(236, 154, 92) }
-- right edge and width of the numbers in a row
local COLUMNS = {
	{ title = "★", right = 184, width = 40 }, -- prestige
	{ title = "Sugar", right = 112, width = 72 },
	{ title = "Power", right = 52, width = 58 },
	{ title = "Land", right = 8, width = 40 },
}

function Ranking.mount(trove: Trove.Trove): Ranking
	local compact = View.compact
	local WIDTH = if compact then 490 else 394 -- the longest names have to fit in letters a phone can show
	local rowHeight = if compact then 40 else 37
	local gold = Theme.tones.honey
	local localId = tostring((Players.LocalPlayer :: Player).UserId)
	local root = Ui.frame({
		Name = "Ranking",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(WIDTH, 0),
	})
	local isOpen, folded, forced = if chosen == nil then not compact else chosen, false, false
	local rowsShown = 0
	local panel = Ui.frame({
		Name = "Panel",
		Position = UDim2.fromOffset(0, if compact then View.touch + 10 else 0),
		Size = UDim2.new(1, 0, 0, HEAD),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = if compact then 0.1 else 0.25,
		Parent = root,
	}, { Ui.corner(18), Ui.stroke(3.5) })
	Ui.frame({
		Name = "Head",
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 0, HEAD - 10),
		BackgroundColor3 = Theme.white,
		Parent = panel,
	}, { Ui.corner(14), Ui.stroke(2.5), Ui.gloss(gold.light, gold.face, gold.lip) })
	local list = Ui.frame({
		Name = "Rows",
		Position = UDim2.fromOffset(6, HEAD),
		Size = UDim2.new(1, -12, 1, -HEAD),
		Parent = panel,
	})
	for _, c in COLUMNS do
		Ui.label(c.title, 18, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -c.right - 6, 0, 14),
			Size = UDim2.fromOffset(c.width, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
			Parent = panel,
		}, 2)
	end
	local title = Ui.label("", 24, {
		Name = "Title",
		Position = UDim2.fromOffset(16, 9),
		Size = UDim2.new(1, -252, 0, HEAD - 18),
		ZIndex = 3,
		Parent = panel,
	}, 3)

	-- The player's own Power, from the head of its column down to their row
	local power = Ui.frame({ Name = "OwnPower", Visible = false, Parent = panel })
	Guide.mark("power", power)

	local place: TextLabel? = nil -- the phone's button shows the player's own place
	local lay: () -> ()
	local function toggle()
		isOpen = not isOpen
		chosen = isOpen
		Bridge.did:Fire("ranking")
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
		Guide.mark("ranking", button)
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
		Guide.mark("ranking", button)
	end

	-- Folding away for a moment does not count, so what hangs below stays where it is.
	local function height(): number
		return if compact
			then View.touch
			else HEAD + (if isOpen or forced then rowsShown * rowHeight + 6 else 0)
	end
	lay = function()
		local open = (isOpen or forced) and not folded
		power.Visible = open
		panel.Visible = open or not compact
		list.Visible = open
		panel.Size = UDim2.new(1, 0, 0, HEAD + (if open then rowsShown * rowHeight + 6 else 0))
		title.Text = if compact then "Colonies" elseif open then "▼ Colonies" else "► Colonies"
	end

	type Line = {
		root: Frame,
		plate: UIGradient,
		place: TextLabel,
		face: ImageLabel,
		name: TextLabel,
		numbers: { TextLabel },
		look: string,
		sign: Instance?, -- only for subscribers
		badge: Instance?, -- only for wild colonies
	}
	local lines: { Line } = {} -- one per place, reused: the order changes all the time
	local function lineAt(i: number): Line
		local medal = MEDALS[i]
		local number = Ui.label(tostring(i), if medal then 25 else 20, {
			Name = "Place",
			Size = UDim2.new(0, 32, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = medal or Theme.textDim,
			ZIndex = 2,
		}, 2.5)
		-- a flat portrait on the colony's colour: a 3D emblem in every row costs more than the rest of the board
		local face = Instance.new("ImageLabel")
		Ui.apply(face, {
			Name = "Face",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 32, 0.5, 0),
			Size = UDim2.fromOffset(FACE, FACE),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, { Ui.round(), Ui.stroke(2.5) })
		local name = Ui.fit("", 21, {
			Position = UDim2.fromOffset(NAME, 3),
			Size = UDim2.new(1, -NAME - 226, 1, -6),
			ZIndex = 2,
		}, 2.5)
		local plate = Ui.gradient(Theme.white, Theme.white)
		local row = Ui.frame({
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, (i - 1) * rowHeight),
			Size = UDim2.new(1, 0, 0, rowHeight - 4),
			BackgroundColor3 = Theme.white,
			Parent = list,
		}, { Ui.corner(11), plate, number, face, name } :: { any })
		local numbers: { TextLabel } = {}
		for j, c in COLUMNS do
			numbers[j] = Ui.label("", 21, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -c.right, 0, 0),
				Size = UDim2.new(0, c.width, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 2,
				Parent = row,
			}, 2.5)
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
			local values: { string } = if row.wild
				then { "", if row.level then Raids.rank(row.level).word else "Wild", "", tostring(row.land) }
				else {
					if row.prestige > 0 then `★{row.prestige}` else "-",
					Format.short(row.sugar),
					Format.short(row.power),
					tostring(row.land),
				}
			for j, value in values do
				write(line.numbers[j], value)
			end
			local look = `{row.id} {row.color} {row.mine} {row.member} {row.level}`
			if look ~= line.look then
				line.look = look
				local color = Palette.colony[row.color] or Palette.neutral
				-- the player's own row is gold; the others fade from their colour into the board
				line.root.BackgroundTransparency = if row.mine then 0 else 0.62
				line.plate.Color = if row.mine
					then Ui.glossy(gold.light, gold.face, gold.lip)
					else ColorSequence.new(color, Theme.soilDark)
				line.plate.Rotation = if row.mine then 90 else 0
				line.name.TextColor3 = if row.wild then Theme.textDim else Theme.white
				line.numbers[1].TextColor3 = if row.mine then Theme.white else Theme.spark
				line.numbers[2].TextColor3 = if row.wild
					then (if row.level then Ui.shade(Raids.rank(row.level).color, 0.25) else Theme.textDim)
					elseif row.mine then Theme.white
					else Theme.sugar
				line.face.BackgroundColor3 = color
				if line.sign and not row.member then
					line.sign:Destroy()
					line.sign = nil
				elseif row.member and not line.sign then
					line.sign = Ui.label(Members.SIGN, 22, {
						Name = "Premium",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(0, 32 + FACE, 0, 8),
						Size = UDim2.fromOffset(24, 24),
						TextXAlignment = Enum.TextXAlignment.Center,
						ZIndex = 4,
						Parent = line.root,
					}, 2.5)
				end
				if line.badge then
					line.badge:Destroy()
					line.badge = nil
				end
				if row.level then
					line.badge = WildBadge.build(row.level, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(0, 32 + FACE / 2, 0.5, 0),
						Size = UDim2.fromOffset(FACE + 8, FACE + 8),
						ZIndex = 4,
						Parent = line.root,
					})
				end
				line.face.Image = if row.wild
					then ""
					else `rbxthumb://type=AvatarHeadShot&id={row.id}&w=48&h=48`
			end
			if row.mine then
				local c = COLUMNS[3]
				power.Position = UDim2.new(1, -c.right - c.width, 0, 8) -- the light leaves some room around it
				power.Size = UDim2.fromOffset(c.width - 6, HEAD - 8 + i * rowHeight - 4)
			end
			if place and row.mine then
				write(place, `#{i}`)
			end
			if row.mine then
				if mine and i < mine then -- overtook somebody
					Motion.sweep(line.root, 11)
					Motion.burst(line.root, Theme.spark, 11)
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
		height = height,
		open = function()
			return (isOpen or forced) and not folded
		end,
	}
end
return Ranking
