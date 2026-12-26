--!strict
-- One branch of the Instinct Tree as a living nest: the heart, chambers, tunnels, light and ants on a canvas. It shows
-- State.me.research and reports what was tapped; what to do about it is the screen's business.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local State = require(Client.State)
local Layout = require(Shared.Config.ResearchLayout)
local Research = require(Shared.Config.Research)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Facts = require(script.Parent.Parent.Facts)
local Icons = require(script.Parent.Parent.Icons)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local View = require(script.Parent.Parent.View)
local Ants = require(script.Parent.Ants)
local Canvas = require(script.Parent.Canvas)
local Chamber = require(script.Parent.Chamber)
local Shapes = require(script.Parent.Shapes)
local Tunnel = require(script.Parent.Tunnel)
local Worlds = require(script.Parent.Worlds)

local MARGIN = 230 -- free ground round the outermost chambers
local AHEAD = 60 -- things this far out of view are already drawn
local SOON = 90 -- and this far out they get built
local FIRST = 230 -- built at once; the rest follows a few a frame
local NEAR = 34 -- a tap this close to a chamber still means it, in pixels of the view
local GROW, STAGGER = 0.32, 0.1 -- seconds one chamber takes to appear, and between two steps from the heart
local HEART_BEADS = 20

export type Options = {
	parent: Instance,
	width: number,
	height: number,
	inset: number, -- pixels at the right that the card covers to begin with
	trove: Trove.Trove,
	later: (() -> ()) -> (),
	branch: string,
	start: string, -- looks here first
	covered: (Vector2) -> boolean,
	picked: (string?) -> (), -- a chamber, or nil for empty ground
}
export type Nest = {
	canvas: Canvas.Canvas,
	refresh: () -> (), -- after State.me.research, Sugar or the queue changed
	tick: () -> (), -- now and then, for the clocks
	select: (string?) -> (),
	look: (string) -> (), -- moves the view there
	home: () -> (), -- moves the view to what matters now
	button: (string) -> TextButton?,
}
type Link = { tunnel: Tunnel.Tunnel, from: string?, to: string }

-- What a player opening this branch wants to see: what is being learned, else what can be, else what is next.
local WORTH = { active = 3, ready = 2, poor = 1, done = 0, locked = 0 } :: { [string]: number }
local function useful(branch: string): string
	local best: Types.ResearchDef? = nil
	local score = -1
	for _, def in Research.list do
		if def.branch == branch then
			local worth = WORTH[Facts.researchState(State.me, def)]
			if worth > score or worth == score and best and def.cost < best.cost then -- the cheapest of them
				best, score = def, worth
			end
		end
	end
	return (best :: Types.ResearchDef).id
end
-- Learned, and how many there are.
local function count(branch: string): (number, number)
	local done, all = 0, 0
	for _, def in Research.list do
		if def.branch == branch then
			all += 1
			done += if State.me.research.done[def.id] then 1 else 0
		end
	end
	return done, all
end

local Nest = { useful = useful, count = count }

function Nest.new(o: Options): Nest
	local world = Worlds.list[o.branch]
	local defs: { Types.ResearchDef } = {}
	local bounds = { left = 0, right = 0, top = 0, bottom = 0 }
	for _, def in Research.list do
		if def.branch == o.branch then
			table.insert(defs, def)
			local p = Layout.places[def.id]
			bounds.left, bounds.right = math.min(bounds.left, p.x), math.max(bounds.right, p.x)
			bounds.top, bounds.bottom = math.min(bounds.top, p.y), math.max(bounds.bottom, p.y)
		end
	end
	bounds.left -= MARGIN
	bounds.right += MARGIN
	bounds.top -= MARGIN * 0.8
	bounds.bottom += MARGIN
	local whole = math.min(o.width / (bounds.right - bounds.left), o.height / (bounds.bottom - bounds.top))
	local usual = if View.compact then 1.05 else 1

	local chambers: { [string]: Chamber.Chamber } = {}
	local links: { Link } = {}
	local selected: string? = nil
	local slide: (number, number) -> () = function() end
	local self = {} :: Nest

	local function nearest(at: Vector2, within: number): string?
		local best, distance = nil :: string?, within
		for id, c in chambers do
			local dx, dy = at.X - c.x, at.Y - c.y
			if math.abs(dx) < Layout.LABEL_WIDTH / 2 and dy > 0 and dy < c.radius + Layout.LABEL_BELOW then
				return id -- on its name
			end
			local d = math.sqrt(dx * dx + dy * dy) - c.radius
			if d < distance then
				best, distance = id, d
			end
		end
		return best
	end

	-- what is in view, with some ground around it
	local low, high = Vector2.zero, Vector2.zero
	local function inView(at: Vector2): boolean
		return at.X > low.X and at.Y > low.Y and at.X < high.X and at.Y < high.Y
	end
	local function touches(a: Vector2, b: Vector2): boolean
		return a.X < high.X and a.Y < high.Y and b.X > low.X and b.Y > low.Y
	end
	local function cullChamber(c: Chamber.Chamber)
		local at, r = Vector2.new(c.x, c.y), c.radius * 2
		local on = touches(at - Vector2.new(r, r), at + Vector2.new(r, r))
		c.see(on)
		if on then
			c.picture()
		end
	end
	local function parentOf(def: Types.ResearchDef): Vector2 -- where the tunnel to it begins
		local p = Layout.places[def.requires[1] or ""]
		return if p then Vector2.new(p.x, p.y) else Vector2.zero
	end
	local canvas: Canvas.Canvas
	local waiting: { [string]: Types.ResearchDef } = {} -- not built yet, because the view has not been near
	local add: (Types.ResearchDef) -> ()
	local function cull()
		local x, y, zoom = canvas.at()
		local half = Vector2.new(o.width / 2 / zoom + AHEAD, o.height / 2 / zoom + AHEAD)
		low, high = Vector2.new(x, y) - half, Vector2.new(x, y) + half
		for _, c in chambers do
			cullChamber(c)
		end
		for _, link in links do
			link.tunnel.see(touches(link.tunnel.low, link.tunnel.high))
		end
		for id, def in waiting do
			local p = Layout.places[id]
			local from, edge = parentOf(def), Vector2.new(SOON - AHEAD, SOON - AHEAD)
			local at = Vector2.new(p.x, p.y)
			if touches(at:Min(from) - edge, at:Max(from) + edge) then -- it or the tunnel to it
				waiting[id] = nil
				o.later(function()
					add(def)
				end)
			end
		end
		slide(x * zoom, y * zoom)
	end
	canvas = Canvas.new({
		parent = o.parent,
		width = o.width,
		height = o.height,
		trove = o.trove,
		bounds = bounds,
		least = math.clamp(whole, if View.compact then 0.48 else 0.4, 0.6), -- a chamber stays big enough for a finger
		most = if View.compact then 1.9 else 1.6,
		lesson = "tree",
		covered = o.covered,
		tapped = function(at)
			local _, _, zoom = canvas.at()
			o.picked(nearest(at, NEAR / zoom))
		end,
		moved = cull,
	})
	self.canvas = canvas
	local view, ground = canvas.view, canvas.ground
	slide = Worlds.wall(o.branch, view, o.width, o.height)
	for i = 0, 3 do -- the light does not reach the edges
		local upright = i < 2
		local dark = Ui.gradient(Theme.white, Theme.white, if upright then 90 else 0)
		dark.Transparency = if i % 2 == 0 then NumberSequence.new(0.35, 1) else NumberSequence.new(1, 0.35)
		local far = if i % 2 == 0 then 0 else 1
		Ui.frame({
			Name = "Dusk",
			AnchorPoint = if upright then Vector2.new(0, far) else Vector2.new(far, 0),
			Position = if upright then UDim2.fromScale(0, far) else UDim2.fromScale(far, 0),
			Size = if upright then UDim2.new(1, 0, 0, 80) else UDim2.new(0, 80, 1, 0),
			BackgroundColor3 = world.deep:Lerp(Theme.ink, 0.5),
			ZIndex = 3,
			Parent = view,
		}, { dark })
	end

	---------------------------------------------------------------- the heart
	local heart = Ui.frame({ Name = "Heart", ZIndex = 5, Parent = ground })
	local r = Layout.HEART
	local beads: { Frame } = {}
	for _, d in { 6, 4, 2.9 } do
		local aura = Shapes.disc(ground, 0, 0, r * d)
		aura.Name, aura.ZIndex = "Light", 0
		aura.BackgroundColor3, aura.BackgroundTransparency = world.trail, 0.9
	end
	for i = 1, HEART_BEADS do
		local a = (i - 1) / HEART_BEADS * 2 * math.pi - math.pi / 2
		local bead = Shapes.block(heart, math.cos(a) * r * 1.34, math.sin(a) * r * 1.34, 15)
		Ui.stroke(3).Parent = bead
		beads[i] = bead
	end
	Shapes.plate(world.shape, r * 1.08, true, 7, { ZIndex = 2, Parent = heart }).paint(Theme.ink, Theme.ink)
	Shapes.plate(world.shape, r * 1.08, true, 0, { ZIndex = 3, Parent = heart })
		.paint(world.tone.light, world.tone.face)
	local room, floor = Shapes.cut(heart, 0, 0, r * 1.56)
	room.ZIndex = 4
	for _, f in { floor, floor:FindFirstChild("Seam") } :: { any } do
		f.BackgroundColor3 = world.tone.lip
	end
	local edge = floor:FindFirstChildWhichIsA("UIStroke") :: UIStroke
	edge.Color = world.tone.lip
	Motion.bob(
		Icons.at(world.icon, r * 1.2, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, -10),
			ZIndex = 5,
			Parent = heart,
		}),
		3
	)
	local tally = Ui.fit("", 25, {
		Name = "Tally",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, r * 0.78 - 16),
		Size = UDim2.fromOffset(96, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.light,
		ZIndex = 6,
		Parent = heart,
	})

	local grow = Instance.new("UIScale")
	grow.Parent = heart
	local beat = Motion.spring(heart, 1, 3, 0.4, function(value)
		grow.Scale = math.max(0.01, value)
	end)

	---------------------------------------------------------------- state
	local function far(def: Types.ResearchDef): number
		if Facts.researchState(State.me, def) ~= "locked" then
			return 0
		end
		local steps = 0
		for _, id in def.requires do
			if not State.me.research.done[id] then
				steps = math.max(steps, far(Research.byId[id]))
			end
		end
		return steps + 1
	end
	local function lookOf(def: Types.ResearchDef): Chamber.Look
		return {
			state = Facts.researchState(State.me, def),
			far = far(def),
			selected = def.id == selected,
			line = table.find(Facts.queue(State.me), def.id),
		}
	end
	local function kindOf(link: Link): Tunnel.Kind
		local steps = far(Research.byId[link.to])
		if State.me.research.done[link.to] then
			return "lit"
		end
		return if steps == 0 or (link.from and State.me.research.done[link.from])
			then "used"
			elseif steps == 1 then "dug"
			else "traced"
	end
	local function progressOf(def: Types.ResearchDef): (number, string)
		local left = (State.me.research.active[def.id] or 0) - Clock.now()
		return 1 - left / math.max(1, def.time), Format.time(left)
	end
	local function paint(c: Chamber.Chamber)
		c.paint(lookOf(c.def))
		if State.me.research.active[c.def.id] then
			c.progress(progressOf(c.def))
		end
	end
	local learned = -1
	local function paintHeart()
		local done, all = count(o.branch)
		if done ~= learned then
			learned = done
			tally.Text = `{done}/{all}`
			for i, bead in beads do
				bead.BackgroundColor3 = if i <= done / all * HEART_BEADS then world.trail else world.dug
			end
		end
	end

	---------------------------------------------------------------- building it, what is in view first
	local grown: { [string]: number } = {} -- steps from the heart
	local function depth(def: Types.ResearchDef): number
		local known = grown[def.id]
		if known then
			return known
		end
		local steps = 1
		for _, id in def.requires do
			if Research.byId[id].branch == o.branch then
				steps = math.max(steps, depth(Research.byId[id]) + 1)
			end
		end
		grown[def.id] = steps
		return steps
	end
	local grownTo: { [string]: number } = {} -- how much of each chamber is there already
	local growing: number? = nil -- seconds since the nest began to show itself
	local function growth(steps: number): number
		local since = growing
		if not since then
			return 1
		end
		local p = math.clamp((since - steps * STAGGER) / GROW, 0, 1)
		return 1 - (1 - p) ^ 3 + 0.35 * p * (1 - p) -- comes out a little too big and settles
	end
	add = function(def)
		if chambers[def.id] then
			return
		end
		local parents: { string } = if #def.requires > 0 then def.requires else { "" }
		for _, id in parents do
			local from = if id ~= "" then id else nil
			if from and Research.byId[from].branch ~= o.branch then
				continue -- the card names it
			end
			local link: Link = {
				tunnel = Tunnel.new(
					ground,
					world,
					Layout.tunnel(def.id, from),
					Layout.radius(from),
					Layout.radius(def.id)
				),
				from = from,
				to = def.id,
			}
			link.tunnel.paint(kindOf(link))
			link.tunnel.show(growth(depth(def) - 0.5))
			link.tunnel.see(touches(link.tunnel.low, link.tunnel.high))
			table.insert(links, link)
		end
		local c = Chamber.new(ground, world, def, function()
			o.picked(def.id)
		end, canvas.dragged)
		c.button.SelectionGained:Connect(function() -- a controller leads the view along
			self.look(def.id)
		end)
		chambers[def.id] = c
		paint(c)
		if growing then
			c.grow(growth(depth(def)))
		end
		cullChamber(c)
	end

	function self.refresh()
		paintHeart()
		for _, def in defs do
			local c = chambers[def.id]
			local old = if c then c.look else nil
			if not c or not old then
				continue
			end
			local new = lookOf(def)
			local learnedNow = new.state == "done" and old.state ~= "done"
			if
				old.state ~= new.state
				or old.far ~= new.far
				or old.selected ~= new.selected
				or old.line ~= new.line
			then
				local opens = old.state == "locked" and new.state ~= "locked"
				if not opens or Motion.still() then
					paint(c)
				end
				if learnedNow then
					c.burst()
				elseif new.state == "active" then
					c.pop()
				end
				for _, link in links do
					if link.to ~= def.id then
						continue
					elseif opens then -- the light runs there first
						link.tunnel.wash(kindOf(link), function()
							paint(c)
							c.pop()
						end)
					elseif learnedNow then
						link.tunnel.wash("lit", function()
							beat.kick(6) -- the whole nest feels it
						end)
					else
						link.tunnel.paint(kindOf(link))
					end
				end
			end
		end
	end
	function self.tick()
		for id in State.me.research.active do
			local c = chambers[id]
			if c then
				c.progress(progressOf(c.def))
			end
		end
	end
	function self.select(id)
		if id and not chambers[id] then
			add(Research.byId[id])
		end
		selected = id
		self.refresh()
	end
	function self.look(id)
		local p = Layout.places[id]
		local _, _, zoom = canvas.at()
		-- a little below the middle, because the name hangs under a chamber
		canvas.glide(p.x, p.y + 26, math.max(zoom, usual * 0.8))
	end
	function self.home()
		local id = useful(o.branch)
		local p = Layout.places[id]
		canvas.glide(p.x, p.y + 26, usual)
	end
	function self.button(id)
		local c = chambers[id]
		return if c then c.button else nil
	end

	canvas.inset(o.inset)
	local at = Layout.places[o.start]
	if not Motion.still() then
		growing = 0
	end
	canvas.place(at.x, at.y + 26, if growing then usual * 0.82 else usual)
	paintHeart()
	add(Research.byId[o.start])
	for _, def in defs do
		local p = Layout.places[def.id]
		if math.abs(p.x - at.x) < FIRST and math.abs(p.y - at.y) < FIRST then
			add(def)
		else
			waiting[def.id] = def
		end
	end
	cull()
	if growing then
		canvas.glide(at.x, at.y + 26, usual)
		local deepest = 0
		for _, def in defs do
			deepest = math.max(deepest, depth(def))
		end
		-- The way from the heart to where the view starts is out of sight, so that part of the show is skipped.
		local age = math.max(0, depth(Research.byId[o.start]) - 3) * STAGGER
		Motion.run(view, function(dt)
			age += dt
			growing = age
			for id, c in chambers do
				local share = growth(depth(c.def))
				if grownTo[id] ~= share then
					grownTo[id] = share
					c.grow(share)
				end
			end
			for _, link in links do
				link.tunnel.show(math.min(1, growth(depth(Research.byId[link.to]) - 0.5)))
			end
			return age > deepest * STAGGER + GROW
		end, function()
			growing = nil
			for _, c in chambers do
				c.grow(1)
			end
			for _, link in links do
				link.tunnel.show(1)
			end
		end)
	end

	---------------------------------------------------------------- life
	local function route(): Ants.Route?
		local goals: { string } = {}
		for _, def in defs do
			local state = Facts.researchState(State.me, def)
			if state ~= "locked" and chambers[def.id] then
				table.insert(goals, def.id)
				if state == "active" then -- most of them are busy there
					table.insert(goals, def.id)
					table.insert(goals, def.id)
				end
			end
		end
		if #goals == 0 then
			return nil
		end
		local to: string? = goals[math.random(#goals)]
		local parts: { { Vector2 } } = {}
		while to do -- back to the heart
			local from: string? = Research.byId[to].requires[1]
			if from and Research.byId[from].branch ~= o.branch then
				return nil
			end
			table.insert(parts, Layout.tunnel(to, from))
			to = from
		end
		local out: { Vector2 } = {}
		for i = #parts, 1, -1 do
			for _, p in parts[i] do
				table.insert(out, p)
			end
		end
		return out
	end
	if not Motion.plain then
		local many = if View.compact then 3 else 4
		local ants: Ants.Ants? = nil -- they come out when the nest is dug
		local last: number? = nil
		Motion.add(ground, function(t)
			local dt = math.min(0.1, t - (last or t))
			last = t
			if growing then
				return
			end
			local crowd = ants or Ants.new(ground, many, world.ant, world.trail, Layout.STEP, route)
			ants = crowd
			crowd.step(dt, t, inView)
			for _, c in chambers do
				local look = c.look
				if
					look
					and (look.state == "ready" or look.state == "active")
					and inView(Vector2.new(c.x, c.y))
				then
					c.breathe(t)
				end
			end
			for _, link in links do
				local c = chambers[link.to]
				local state = if c and c.look then c.look.state else "locked"
				if state ~= "locked" and state ~= "poor" and touches(link.tunnel.low, link.tunnel.high) then
					link.tunnel.comet(t)
				end
			end
		end)
	end
	return self
end
return Nest
