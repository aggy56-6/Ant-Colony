--!strict
-- One instinct as a chamber of the nest: its plate, picture, name, price and place in line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Bridge = require(Client.Bridge)
local Buildings = require(Shared.Config.Buildings)
local Layout = require(Shared.Config.ResearchLayout)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
local Cards = require(script.Parent.Parent.Cards)
local Icons = require(script.Parent.Parent.Icons)
local Model3D = require(script.Parent.Parent.Model3D)
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local View = require(script.Parent.Parent.View)
local Shapes = require(script.Parent.Shapes)
local Worlds = require(script.Parent.Worlds)

local BEADS = 16 -- round the instinct being learned

export type Look = {
	state: string, -- see Facts.researchState
	far: number, -- 0 = open now, 1 = next, 2 and more = further into the dark
	selected: boolean,
	line: number?, -- place in the queue
}
export type Chamber = {
	def: Types.ResearchDef,
	x: number,
	y: number,
	radius: number,
	button: TextButton,
	look: Look?,
	paint: (Look) -> (),
	progress: (number, string) -> (), -- 0..1 and the time left
	see: (boolean) -> (),
	picture: () -> (), -- fetches the 3D picture, once
	breathe: (number) -> (), -- by the clock
	grow: (number) -> (), -- 0..1, how much of it is there
	pop: () -> (),
	burst: () -> (),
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
	["goods"] = "gift",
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
-- A modifier's subject decides the picture.
local function iconFor(def: Types.ResearchDef): string
	local first = def.modifiers[1]
	if not first then
		return "swarm"
	end
	for prefix, icon in STAT_ICON do
		if first.stat:sub(1, #prefix) == prefix then
			return icon
		end
	end
	return "research"
end

local Chamber = {}

function Chamber.picture(def: Types.ResearchDef, size: number, props: Ui.Props): Frame
	local unlocked = def.unlocks[1]
	props.Size = UDim2.fromOffset(size, size)
	if unlocked and Buildings.byId[unlocked] then
		return Model3D.building(unlocked, Cards.colonyColor(), props)
	end
	return Icons.view(iconFor(def), props)
end

-- Face and lower edge of a plate.
function Chamber.colors(world: Worlds.World, state: string, far: number): (Color3, Color3)
	local tone = world.tone
	if state == "done" then
		return tone.face, tone.lip
	elseif state == "active" then
		return Theme.amber, Theme.bands[1]
	elseif state == "ready" then
		return Theme.light, Theme.clay
	elseif state == "poor" then
		return world.floor, world.dug
	elseif far <= 1 then
		return world.dug, world.stone
	end
	return world.stone, world.deep:Lerp(Theme.ink, 0.5)
end

function Chamber.new(
	ground: Frame,
	world: Worlds.World,
	def: Types.ResearchDef,
	pressed: () -> (),
	dragged: () -> boolean
): Chamber
	local place = Layout.places[def.id]
	local r, big = Layout.radius(def.id), place.big == true
	local spot = UDim2.fromOffset(place.x, place.y)
	local middle = Vector2.new(0.5, 0.5)

	local wide, tall = Layout.LABEL_WIDTH - 14, r * 2 + 74
	local button = Instance.new("TextButton")
	Ui.apply(button, {
		Name = def.id,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = spot + UDim2.fromOffset(0, -r - 8),
		Size = UDim2.fromOffset(wide, tall),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 5,
	})
	local scale = Instance.new("UIScale")
	local body = Ui.frame({
		Name = "Body",
		AnchorPoint = middle,
		Position = UDim2.new(0.5, 0, 0, r + 8),
		Size = UDim2.fromOffset(r * 2, r * 2),
		Parent = button,
	}, { scale })
	local outline = Shapes.plate(r, 5, { ZIndex = 1, Parent = body })
	local plate = Shapes.plate(r, 0, { Name = "Face", ZIndex = 2, Parent = body })
	local dishSize = r * (if big then 1.56 else 1.46)
	local dish = Shapes.block(body, 0, -1, dishSize) -- the dark room the picture stands in
	dish.Name, dish.ZIndex, dish.BackgroundColor3 = "Dish", 3, Theme.ink
	local chip = Ui.frame({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, dishSize / 2 - 1),
		Size = UDim2.fromOffset(dishSize, 25),
		BackgroundColor3 = Theme.ink,
		ZIndex = 7,
		Parent = body,
	})
	local price = Ui.fit("", 22, {
		Position = UDim2.fromOffset(1, 0),
		Size = UDim2.new(1, -2, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = chip,
	})
	local name = Ui.fit(def.name, if View.compact then 25 else 22, {
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, r * 2 + 22),
		Size = UDim2.new(1, 0, 0, 48),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
		Parent = button,
	}, 3)
	local ink = name:FindFirstChildWhichIsA("UIStroke") :: UIStroke

	-- What only some chambers show is made when it is first needed.
	local extras: { [string]: GuiObject } = {}
	local make: { [string]: () -> GuiObject } = {
		Chosen = function()
			local ring = Shapes.block(body, 0, 3, r * 2.5)
			ring.ZIndex, ring.BackgroundTransparency = 0, 1
			Ui.stroke(5, Theme.light).Parent = ring
			return ring
		end,
		Shroud = function()
			local shroud = Shapes.block(body, 0, -1, dishSize)
			shroud.ZIndex, shroud.BackgroundColor3 = 5, world.deep
			return shroud
		end,
		Unknown = function()
			return Ui.label("?", r * 1.1, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = world.floor,
				ZIndex = 6,
				Parent = body,
			})
		end,
		Place = function() -- in line
			return Ui.frame({
				AnchorPoint = middle,
				Position = UDim2.new(1, 0, 0, 4),
				Size = UDim2.fromOffset(34, 34),
				BackgroundColor3 = Theme.amber,
				ZIndex = 8,
				Parent = body,
			}, {
				Ui.stroke(3),
				Ui.fit("", 26, {
					Size = UDim2.fromScale(1, 1),
					TextColor3 = Theme.ink,
					TextXAlignment = Enum.TextXAlignment.Center,
				}) :: any,
			})
		end,
	}
	local function extra(which: string, on: boolean): GuiObject?
		local it: GuiObject? = extras[which]
		if on and not it then
			local new = make[which]()
			new.Name = which
			extras[which] = new
			it = new
		end
		if it then
			it.Visible = on
		end
		return if on then it else nil
	end

	local self = { def = def, x = place.x, y = place.y, radius = r, button = button, look = nil } :: Chamber
	local size = Motion.spring(button, 1, 3, 0.42, function(value)
		scale.Scale = math.max(0.01, value)
	end)
	local beads: { Frame } = {}
	local lit = -1

	function self.progress(share, left)
		price.Text = left
		if #beads == 0 then
			for i = 1, BEADS do
				local at = Shapes.round(i, BEADS, r * 1.25)
				local bead = Shapes.block(body, at.X, at.Y + 3, 12)
				bead.Name, bead.ZIndex = "Bead", 4
				Ui.stroke(2.5).Parent = bead
				beads[i] = bead
			end
			lit = -1
		end
		local now = math.floor(math.clamp(share, 0, 1) * BEADS)
		if now ~= lit then
			lit = now
			for i, bead in beads do
				bead.BackgroundColor3 = if i <= now then Theme.light else Theme.paperEdge
			end
		end
	end

	function self.paint(look)
		self.look = look
		local state, far = look.state, look.far
		plate.paint(Chamber.colors(world, state, far))
		extra("Chosen", look.selected and state ~= "active") -- one ring is enough
		outline.paint(Theme.ink, Theme.ink)
		button.ZIndex = if look.selected then 7 elseif state == "active" then 6 else 5

		-- the light goes out step by step; what lies deep in the dark is only guessed at
		local hidden = far >= 3 and not look.selected
		local shroud = extra("Shroud", state == "locked")
		if shroud then
			shroud.BackgroundTransparency = if hidden and not big then 0 elseif far >= 2 then 0.32 else 0.62
		end
		extra("Unknown", hidden and not big)
		name.Visible = not hidden or big
		name.TextColor3 = if state ~= "locked"
			then Theme.light
			else Theme.textDim:Lerp(world.floor, math.min(0.6, far * 0.2))

		chip.Visible = state ~= "done" and far <= 1
		if state ~= "active" then
			price.Text = Format.short(def.cost)
		end
		price.TextColor3 = if state == "active"
			then Theme.amber
			elseif state == "ready" then Theme.light
			elseif state == "poor" then Theme.bad
			else Theme.textDim

		local badge = extra("Place", look.line ~= nil)
		if badge then
			(badge:FindFirstChildWhichIsA("TextLabel") :: TextLabel).Text = tostring(look.line)
		end
		if state ~= "active" and #beads > 0 then
			for _, bead in beads do
				bead:Destroy()
			end
			table.clear(beads)
		end
	end

	local seen, pictured = true, false
	function self.see(on)
		if on ~= seen then
			seen = on
			button.Visible = on
		end
	end
	function self.picture()
		if not pictured then
			pictured = true
			Chamber.picture(def, r * (if big then 1.62 else 1.4), {
				AnchorPoint = middle,
				Position = UDim2.fromScale(0.5, 0.44),
				ZIndex = 4,
				Parent = body,
			})
		end
	end
	function self.breathe(t)
		local wave = 0.5 + 0.5 * math.sin(t * 3.2 + place.x)
		local bead = beads[lit + 1]
		if bead then -- the one being filled
			bead.BackgroundColor3 = Theme.paperEdge:Lerp(Theme.light, wave)
		end
	end
	function self.grow(share)
		size.set(share)
		name.TextTransparency = 1 - share
		ink.Transparency = 1 - share
	end
	function self.pop()
		size.kick(5)
	end
	function self.burst()
		size.kick(9)
		Motion.burst(body, world.trail)
		Motion.burst(dish, Theme.light)
	end

	local function focus()
		size.to(1.09)
		Bridge.sound:Fire("hover")
	end
	local function blur()
		size.to(1)
	end
	button.MouseEnter:Connect(focus)
	button.SelectionGained:Connect(focus)
	button.MouseLeave:Connect(blur)
	button.SelectionLost:Connect(blur)
	button.MouseButton1Down:Connect(function()
		size.to(0.92)
	end)
	button.MouseButton1Up:Connect(blur)
	button.Activated:Connect(function()
		if not dragged() then
			Bridge.sound:Fire("click")
			Motion.burst(body, Theme.spark)
			pressed()
		end
	end)
	button.Parent = ground
	return self
end
return Chamber
