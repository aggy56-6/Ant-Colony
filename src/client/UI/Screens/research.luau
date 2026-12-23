--!strict
-- The Instinct Tree: one tab per branch, nodes laid out by the config's col and row.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Research = require(Shared.Config.Research)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Icons = require(UI.Icons)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Store = require(UI.Store)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local NODE_W, NODE_H = 214, 88
local GAP_X, GAP_Y = 26, 38
local STEP_X, STEP_Y = NODE_W + GAP_X, NODE_H + GAP_Y
local MARGIN = 20
local NEXT = 12 -- space between the tree and the "Up next" strip
local BRANCH_TONE = { Foraging = "leaf", Swarm = "berry", Colony = "honey" } :: { [string]: string }

type Look = { light: Color3, face: Color3, line: Color3 }
local LOOKS: { [string]: Look } = {
	done = { light = Theme.tones.leaf.light, face = Theme.tones.leaf.face, line = Theme.tones.leaf.face },
	active = { light = Theme.tones.dew.light, face = Theme.tones.dew.face, line = Theme.tones.dew.face },
	ready = { light = Theme.tones.honey.light, face = Theme.tones.honey.face, line = Theme.tones.leaf.face },
	poor = { light = Theme.paper, face = Theme.paperDim, line = Theme.tones.leaf.face },
	locked = { light = Theme.tones.stone.light, face = Theme.tones.stone.face, line = Theme.paperEdge },
}

local STAT_ICON: { [string]: string } = {
	["unit.damage"] = "mandibles",
	["unit.hp"] = "heart",
	["unit.speed"] = "speed",
	["unit.range"] = "flag",
	["army"] = "swarm",
	["soldiers"] = "soldier",
	["forage"] = "m:leaves",
	["storage"] = "stash",
	["shop"] = "shop",
	["sell"] = "sell",
	["offline"] = "night",
	["workers"] = "worker",
	["majors"] = "worker",
	["diggers"] = "shovel",
	["land"] = "home",
	["craft"] = "craft",
	["research"] = "research",
	["ally"] = "allies",
	["conquer"] = "flag",
	["queen"] = "queens",
	["walk"] = "speed",
	["quest"] = "quests",
	["amber"] = "amber",
}
-- A modifier's subject decides the node's picture.
local function iconFor(def: Types.ResearchDef): string
	local first = def.modifiers[1]
	if not first then
		return "swarm"
	end
	local stat = first.stat
	for prefix, icon in STAT_ICON do
		if stat:sub(1, #prefix) == prefix then
			return icon
		end
	end
	return "research"
end

local function picture(def: Types.ResearchDef, size: number, at: UDim2, layer: number): Frame
	local unlocked = def.unlocks[1]
	if unlocked and Buildings.byId[unlocked] then
		return Model3D.building(
			unlocked,
			Cards.colonyColor(),
			{ Size = UDim2.fromOffset(size, size), Position = at, ZIndex = layer }
		)
	end
	return Icons.at(iconFor(def), size, { Position = at, ZIndex = layer })
end

local function build(ctx: Window.Context)
	local branch = ctx.tab
	local tone = Theme.tones[BRANCH_TONE[branch]]
	local sideWidth = if View.compact then 360 else 340
	local heroHeight = if View.compact then 96 else 124
	local facts = heroHeight + (if View.compact then 78 else 84) -- where the plates with cost and time begin
	local below = facts + (if View.compact then 46 else 88)
	local tree = Instance.new("ScrollingFrame")
	Ui.apply(tree, {
		Name = "Tree",
		Size = UDim2.new(1, -sideWidth - 14, 1, 0),
		ScrollingDirection = Enum.ScrollingDirection.XY,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = tone.light,
		BackgroundColor3 = Theme.soilDark:Lerp(tone.lip, 0.35),
		BorderSizePixel = 0,
		Selectable = false,
		Parent = ctx.body,
	}, { Ui.corner(16), Ui.stroke(3, tone.face:Lerp(Theme.ink, 0.35)) })
	local side = Ui.card({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, sideWidth, 1, 0),
		BackgroundColor3 = Theme.paper:Lerp(tone.lip, 0.4),
		Parent = ctx.body,
	})
	Art.dress(side, tone.face, sideWidth, ctx.height, { sign = "•", rim = 0.6 })

	local defs: { Types.ResearchDef } = {}
	local cols, rows = 0, 0
	for _, def in Research.list do
		if def.branch == branch then
			table.insert(defs, def)
			cols, rows = math.max(cols, def.col), math.max(rows, def.row)
		end
	end
	tree.CanvasSize = UDim2.fromOffset(cols * STEP_X - GAP_X + MARGIN * 2, rows * STEP_Y - GAP_Y + MARGIN * 2)

	if not Motion.plain then -- roots and spores behind the nodes
		local wide = math.max(tree.CanvasSize.X.Offset, ctx.width - sideWidth - 14)
		local tall = math.max(tree.CanvasSize.Y.Offset, ctx.height)
		local wall = Ui.frame({ Size = UDim2.fromOffset(wide, tall), ZIndex = 0, Parent = tree })
		Motion.pattern(wall, "•", 34, 0.93, wide, tall)
	end

	local function corner(def: Types.ResearchDef): (number, number)
		return MARGIN + (def.col - 1) * STEP_X, MARGIN + (def.row - 1) * STEP_Y
	end

	---------------------------------------------------------------- what is in line, under the tree
	local strip = Ui.frame({
		Name = "UpNext",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -sideWidth - 14, 0, View.touch + 8),
		BackgroundColor3 = Theme.soilDark,
		Visible = false,
		Parent = ctx.body,
	}, { Ui.corner(16), Ui.stroke(3, Theme.tones.dew.lip) })
	local inLine = Ui.frame({
		Position = UDim2.fromOffset(140, 4),
		Size = UDim2.new(1, -146, 1, -8),
		Parent = strip,
	}, { Ui.list("x", 6) })
	Ui.fit("Up next", 23, {
		Name = "Heading",
		Position = UDim2.fromOffset(12, 5),
		Size = UDim2.new(0, 122, 0.5, -5),
		Parent = strip,
	}, 2.5)
	local reason = Ui.fit("", 17, {
		Name = "Reason",
		Position = UDim2.fromScale(0, 0.5) + UDim2.fromOffset(12, 1),
		Size = UDim2.new(0, 122, 0.5, -6),
		FontFace = Theme.body,
		Parent = strip,
	}, 2)

	---------------------------------------------------------------- connectors
	local lines: { [string]: { Frame } } = {}
	local function segment(child: string, x1: number, y1: number, x2: number, y2: number)
		local thick = 9
		local f = Ui.frame({
			Position = UDim2.fromOffset(math.min(x1, x2) - thick / 2, math.min(y1, y2) - thick / 2),
			Size = UDim2.fromOffset(math.abs(x2 - x1) + thick, math.abs(y2 - y1) + thick),
			BackgroundColor3 = Theme.paperEdge,
			Parent = tree,
		}, { Ui.round(), Ui.stroke(2.5) })
		lines[child] = lines[child] or {}
		table.insert(lines[child], f)
	end
	for _, def in defs do
		for _, id in def.requires do
			local parent = Research.byId[id]
			local px, py = corner(parent)
			local x, y = corner(def)
			local enter = x + NODE_W / 2
			if parent.branch ~= branch then
				continue
			elseif parent.col == def.col and parent.row == def.row - 1 then
				segment(def.id, enter, py + NODE_H, enter, y)
			else
				-- Leave the parent sideways and run down the gutter, so lines never cross another node.
				local gutter = if parent.col <= def.col then x - GAP_X / 2 else x + NODE_W + GAP_X / 2
				local from = if gutter < px then px elseif gutter > px + NODE_W then px + NODE_W else gutter
				local startY = py + NODE_H / 2
				segment(def.id, from, startY, gutter, startY)
				segment(def.id, gutter, startY, gutter, y + NODE_H / 2)
				segment(def.id, gutter, y + NODE_H / 2, if gutter < x then x else x + NODE_W, y + NODE_H / 2)
			end
		end
	end

	---------------------------------------------------------------- details
	local selected = defs[1].id
	for _, def in defs do
		if State.me.research.active[def.id] then
			selected = def.id
			break
		elseif Facts.researchState(State.me, def) == "ready" then
			selected = def.id
			break
		end
	end
	if ctx.detail and Research.byId[ctx.detail] and Research.byId[ctx.detail].branch == branch then
		selected = ctx.detail
	end
	local queue = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
		Size = UDim2.new(1, -28, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = side,
	}, { Ui.list("y", 6) })
	local detail = Ui.frame({ Size = UDim2.fromScale(1, 1), Parent = side })
	local activeBars: { [string]: Ui.Bar } = {}

	local function paintBars()
		for id, bar in activeBars do
			local doneAt = State.me.research.active[id]
			if doneAt then
				local left = doneAt - Clock.now()
				bar.set(1 - left / math.max(1, Research.byId[id].time), Format.time(left))
			end
		end
	end
	local function paintQueue()
		Ui.clear(queue)
		table.clear(activeBars)
		local slots = State.me.derived.researchSlots
		Ui.fit(`Learning {Facts.count(State.me.research.active)} of {slots}`, 21, {
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 24),
			TextColor3 = Theme.textDim,
			Parent = queue,
		})
		local order = 0
		for id in State.me.research.active do
			order += 1
			Ui.fit(Research.byId[id].name, 20, {
				LayoutOrder = order * 2 - 1,
				Size = UDim2.new(1, 0, 0, 22),
				Parent = queue,
			})
			local bar = Ui.bar(Theme.tones.dew.face, {
				LayoutOrder = order * 2,
				Size = UDim2.new(1, 0, 0, 26),
				Parent = queue,
			}, 18)
			activeBars[id] = bar
		end
		paintBars()
	end

	local pickNode: (string) -> ()
	local lineKey = ""
	local function paintLine()
		local line = Facts.queue(State.me)
		local waits = Facts.queueWaits(State.me)
		local key = `{waits}{table.concat(line, " ")}`
		if key == lineKey then
			return
		end
		lineKey = key
		strip.Visible = #line > 0
		tree.Size = UDim2.new(1, -sideWidth - 14, 1, if #line > 0 then -strip.Size.Y.Offset - NEXT else 0)
		reason.Text = if waits then "Waiting for Sugar" else `{#line} of {Game.RESEARCH_QUEUE}`
		reason.TextColor3 = if waits then Theme.tones.honey.light else Theme.textDim
		Ui.clear(inLine)
		for i, id in line do
			local def = Research.byId[id]
			local _, body = Ui.pressable({
				Name = "Next_" .. id,
				LayoutOrder = i,
				Size = UDim2.new(1 / Game.RESEARCH_QUEUE, -6, 1, 0),
				Parent = inLine,
			}, function()
				if def.branch == branch then
					pickNode(id)
				else
					Bridge.open:Fire("research", id)
				end
			end)
			local look = Theme.tones[BRANCH_TONE[def.branch]]
			Ui.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = look.lip, Parent = body }, {
				Ui.corner(12),
				Ui.stroke(2.5),
				Ui.fit(`{i}. {def.name}`, 19, {
					Position = UDim2.fromOffset(7, 3),
					Size = UDim2.new(1, -14, 1, -6),
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2),
			})
		end
	end

	local function paintDetail()
		Ui.clear(detail)
		local def = Research.byId[selected]
		local state = Facts.researchState(State.me, def)
		local look = LOOKS[state]
		local hero = Ui.frame({
			Size = UDim2.new(1, 0, 0, heroHeight),
			BackgroundColor3 = Theme.white,
			Parent = detail,
		}, {
			Ui.corner(16),
			Ui.stroke(3.5),
			Ui.gradient(look.light, look.face),
			picture(def, heroHeight - 4, UDim2.fromOffset(4, 2), 3) :: any,
			Ui.fit(def.name, 31, {
				Position = UDim2.fromOffset(heroHeight + 6, 10),
				Size = UDim2.new(1, -heroHeight - 16, 1, -20),
				TextWrapped = true,
				ZIndex = 3,
			}, 3.5),
		})
		Art.dress(hero, look.face, sideWidth, heroHeight, {
			light = Vector2.new(heroHeight / 2 / sideWidth, 0.5),
			rim = 0.35,
		})
		Motion.drift(hero, 16, 6, 0.2)
		Ui.body(def.desc, 25, {
			Position = UDim2.fromOffset(16, heroHeight + 8),
			Size = UDim2.new(1, -32, 0, facts - heroHeight - 14),
			Parent = detail,
		})
		local function fact(y: number, icon: string, text: string, color: Color3?, half: number?)
			Ui.frame(
				{
					Position = UDim2.new(half or 0, if half == 0.5 then 4 else 12, 0, y),
					Size = UDim2.new(if half then 0.5 else 1, if half then -16 else -24, 0, 38),
					BackgroundColor3 = Theme.ink,
					BackgroundTransparency = 0.4,
					Parent = detail,
				},
				{
					Ui.corner(12),
					Ui.stroke(2, color or Theme.white, 0.6),
					Icons.at(icon, 34, { Position = UDim2.fromOffset(5, 2) }),
					Ui.fit(text, 25, {
						Position = UDim2.fromOffset(46, 4),
						Size = UDim2.new(1, -56, 0, 30),
						TextColor3 = color or Theme.text,
					}, 2.5),
				} :: { any }
			)
		end
		if state == "done" then
			fact(facts, "queens", "Learned", Theme.good)
			return
		end
		fact(
			facts,
			"sugar",
			Format.short(def.cost),
			if State.me.sugar >= def.cost then Theme.good else Theme.bad,
			if View.compact then 0 else nil -- a phone has room for one line only
		)
		if View.compact then
			fact(facts, "clock", Format.time(def.time), nil, 0.5)
		else
			fact(facts + 44, "clock", Format.time(def.time))
		end
		local action = UDim2.new(0, 14, 0, below + 4)
		local wide = UDim2.new(1, -28, 0, View.touch + 4)
		local full = Facts.count(State.me.research.active) >= State.me.derived.researchSlots
		local line = Facts.queue(State.me)
		if table.find(line, def.id) then
			Ui.button("Remove from queue", "bark", {
				Position = action,
				Size = wide,
				TextSize = 26,
				Parent = detail,
			}, function(self)
				Actions.send(self, nil, "QueueResearch", def.id, false)
			end)
		elseif Facts.canQueue(State.me, def) and (full or state == "locked") then
			local room = #line < Game.RESEARCH_QUEUE
			local skip = full and Store.live("finish_research") ~= nil
			Ui.button(if room then "Queue" else "Queue is full", "dew", {
				Position = action,
				Size = if skip then UDim2.new(0.5, -18, 0, View.touch + 4) else wide,
				TextSize = 28,
				Parent = detail,
			}, function(self)
				Actions.send(self, function()
					Bridge.sound:Fire("click")
				end, "QueueResearch", def.id, true)
			end).setEnabled(room)
			if skip then
				Store.button(Store.product("finish_research"), {
					Position = UDim2.new(0.5, 4, 0, below + 4),
					Size = UDim2.new(0.5, -18, 0, View.touch + 4),
					TextSize = 22,
					Parent = detail,
				}, "Finish", "honey")
			end
		elseif state == "locked" then
			local missing: { string } = {}
			for _, id in def.requires do
				if not State.me.research.done[id] then
					table.insert(missing, Research.byId[id].name)
				end
			end
			fact(below, "lock", "Needs " .. table.concat(missing, ", "), Theme.textDim)
		elseif state == "active" then
			fact(below, "research", "Learning now", Theme.tones.dew.light)
			local skip = Store.live("finish_research")
			if skip then
				Store.button(skip, {
					Position = UDim2.new(0, 14, 0, below + 46),
					Size = UDim2.new(1, -28, 0, View.touch),
					TextSize = 27,
					Parent = detail,
				}, "Finish now", "honey")
			end
		else
			local button = Ui.button("Learn", "leaf", {
				Position = action,
				Size = wide,
				TextSize = 30,
				Parent = detail,
			}, function(self)
				Actions.send(self, function()
					Bridge.sound:Fire("reward")
				end, "StartResearch", def.id)
			end)
			button.setEnabled(state == "ready")
			if state == "poor" then
				button.setText("Not enough Sugar")
			end
		end
	end

	---------------------------------------------------------------- nodes
	type Node = {
		face: Frame,
		gradient: UIGradient,
		stroke: UIStroke,
		sub: TextLabel,
		badge: Frame,
		number: TextLabel,
	}
	local nodes: { [string]: Node } = {}
	local states: { [string]: string } = {}
	local function paintNodes()
		for id, node in nodes do
			local def = Research.byId[id]
			local state = Facts.researchState(State.me, def)
			local look = LOOKS[state]
			states[id] = state
			node.gradient.Color = Ui.glossy(look.light, look.face)
			node.stroke.Color = if id == selected then Theme.white else Theme.ink
			node.stroke.Thickness = if id == selected then 6 else 3
			local place = table.find(Facts.queue(State.me), id)
			node.badge.Visible = place ~= nil
			node.number.Text = if place then tostring(place) else ""
			node.sub.Text = if state == "done"
				then "Learned"
				elseif state == "active" then Format.time(State.me.research.active[id] - Clock.now())
				else Format.short(def.cost)
			local links: { Frame } = lines[id] or {}
			for _, line in links do
				line.BackgroundColor3 = look.line
				line.ZIndex = if state == "locked" then 1 else 2
			end
		end
	end
	pickNode = function(id)
		selected = id
		paintNodes()
		paintDetail()
	end
	for _, def in defs do
		local x, y = corner(def)
		local button, body = Ui.pressable({
			Name = def.id,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(NODE_W, NODE_H),
			ZIndex = 5,
			Parent = tree,
		}, function()
			pickNode(def.id)
		end)
		local gradient = Ui.gradient(Theme.white, Theme.white)
		local stroke = Ui.stroke(3) :: UIStroke
		local sub =
			Ui.fit("", 20, { Position = UDim2.fromOffset(74, 58), Size = UDim2.new(1, -82, 0, 21) }, 2.5)
		local face = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(18),
			gradient,
			stroke,
			Art.rim(18, 3, 0.45) :: any,
			Ui.frame({
				Position = UDim2.fromOffset(9, 11),
				Size = UDim2.fromOffset(60, 60),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.5,
			}, { Ui.corner(14) }),
			picture(def, 68, UDim2.fromOffset(5, 7), 3),
			Ui.fit(def.name, 21, {
				Position = UDim2.fromOffset(74, 9),
				Size = UDim2.new(1, -82, 0, 44),
				TextWrapped = true,
			}, 2.5),
			sub,
		})
		local number = Ui.fit("", 24, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2.5)
		local badge = Ui.frame({ -- its place in line
			Name = "Place",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 9, 0, -9),
			Size = UDim2.fromOffset(34, 34),
			BackgroundColor3 = Theme.tones.dew.face,
			Visible = false,
			ZIndex = 6,
			Parent = body,
		}, { Ui.round(), Ui.stroke(3), number })
		nodes[def.id] =
			{ face = face, gradient = gradient, stroke = stroke, sub = sub, badge = badge, number = number }
		button.LayoutOrder = def.row
	end

	ctx.observe("me.research", function()
		paintNodes()
		paintDetail()
		paintQueue()
		paintLine()
	end)
	ctx.observe("me.derived.researchSlots", paintQueue)
	ctx.observe("me.sugar", function()
		paintLine()
		-- Only when a node changes state: sugar ticks constantly and the details hold a button.
		for _, def in defs do
			if states[def.id] ~= Facts.researchState(State.me, def) then
				paintNodes()
				paintDetail()
				break
			end
		end
	end)
	ctx.tick(function()
		paintBars()
		for id in State.me.research.active do
			if nodes[id] then
				nodes[id].sub.Text = Format.time(State.me.research.active[id] - Clock.now())
			end
		end
	end)
end

return {
	title = "Instinct Tree",
	icon = "research",
	width = 1340,
	height = 800,
	tabs = {
		{ id = "Foraging", label = "Foraging", icon = "m:leaves", tone = "leaf" },
		{ id = "Swarm", label = "Swarm", icon = "soldier", tone = "berry", sign = "x" },
		{ id = "Colony", label = "Colony", icon = "home", tone = "honey", sign = "o" },
	},
	tabOf = function(detail)
		local def = Research.byId[detail]
		return if def then def.branch else nil
	end,
	build = build,
} :: Window.Screen
