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

-- Light and face colour of a plate.
function Chamber.colors(world: Worlds.World, state: string, far: number): (Color3, Color3)
	local tone = world.tone
	if state == "done" then
		return tone.light, tone.face
	elseif state == "active" then
		return Theme.tones.dew.light, Theme.tones.dew.face
	elseif state == "ready" then
		return Theme.white, tone.light:Lerp(Theme.white, 0.25)
	elseif state == "poor" then
		return tone.face:Lerp(world.dug, 0.35), tone.lip:Lerp(world.dug, 0.25)
	elseif far <= 1 then
		return world.floor:Lerp(world.deep, 0.42), world.floor:Lerp(world.deep, 0.62)
	end
	local fade = math.min(1, 0.45 + far * 0.12)
	return world.dug:Lerp(world.deep, fade * 0.5), world.dug:Lerp(world.deep, fade)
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

	-- light on the earth around it
	local pool = Ui.frame({ Name = "Light", Position = spot, ZIndex = 0, Parent = ground })
	local pools = { Shapes.disc(pool, 0, 0, r * 5.4), Shapes.disc(pool, 0, 0, r * 3.7) }
	for _, disc in pools do
		disc.BackgroundColor3 = world.trail
	end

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
	local outline = Shapes.plate(world.shape, r, big, 6, { ZIndex = 1, Parent = body })
	local plate = Shapes.plate(world.shape, r, big, 0, { Name = "Face", ZIndex = 2, Parent = body })
	local dishSize = r * (if big then 1.5 else 1.36)
	local dish = Shapes.disc(body, 0, 0, dishSize)
	dish.Name, dish.ZIndex = "Dish", 3
	Ui.stroke(2.5, Theme.white, 0.6).Parent = dish
	local rim = dish:FindFirstChildWhichIsA("UIStroke") :: UIStroke
	local chip = Ui.frame({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -17),
		Size = UDim2.fromOffset(86, 28),
		BackgroundColor3 = Theme.ink,
		ZIndex = 7,
		Parent = body,
	}, { Ui.round(), Ui.stroke(2.5, Theme.ink) })
	local price = Ui.fit("", 22, {
		Position = UDim2.fromOffset(8, 3),
		Size = UDim2.new(1, -16, 1, -6),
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
			local ring = Shapes.disc(body, 0, 0, r * 3)
			ring.ZIndex, ring.BackgroundTransparency = 0, 1
			Ui.stroke(4, Theme.white).Parent = ring
			return ring
		end,
		Halo = function()
			local halo = Shapes.disc(body, 0, 0, r * 2.7)
			halo.ZIndex = 0
			return halo
		end,
		Shroud = function()
			local shroud = Shapes.disc(body, 0, 0, dishSize)
			shroud.ZIndex, shroud.BackgroundColor3 = 5, world.deep
			return shroud
		end,
		Unknown = function()
			return Ui.label("?", r * 1.1, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = world.floor:Lerp(world.deep, 0.25),
				ZIndex = 6,
				Parent = body,
			})
		end,
		Place = function() -- in line
			return Ui.frame({
				AnchorPoint = middle,
				Position = UDim2.new(1, 0, 0, 4),
				Size = UDim2.fromOffset(34, 34),
				BackgroundColor3 = Theme.tones.dew.face,
				ZIndex = 8,
				Parent = body,
			}, {
				Ui.round(),
				Ui.stroke(3),
				Ui.fit("", 24, {
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5) :: any,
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
				local a = (i - 1) / BEADS * 2 * math.pi - math.pi / 2
				local bead = Shapes.disc(body, math.cos(a) * r * 1.42, math.sin(a) * r * 1.42, 13)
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
				bead.BackgroundColor3 = if i <= now then Theme.tones.dew.light else Theme.soilDark
			end
		end
	end

	function self.paint(look)
		self.look = look
		local state, far = look.state, look.far
		local light, face = Chamber.colors(world, state, far)
		plate.paint(light, face)
		extra("Chosen", look.selected)
		local edge = if state == "locked" and far > 1 then world.deep:Lerp(Theme.ink, 0.4) else Theme.ink
		outline.paint(edge, edge)
		button.ZIndex = if look.selected then 7 elseif state == "active" then 6 else 5
		dish.BackgroundColor3 = if state == "ready"
			then world.tone.lip
			else (if state == "locked" then world.deep else Theme.ink)
		dish.BackgroundTransparency = if state == "locked" then 0.2 elseif state == "ready" then 0.1 else 0.42
		rim.Transparency = if state == "locked" then 0.88 else 0.5

		-- the light goes out step by step; what lies deep in the dark is only guessed at
		local hidden = far >= 3 and not look.selected
		local shroud = extra("Shroud", state == "locked")
		if shroud then
			shroud.BackgroundTransparency = if hidden and not big then 0 elseif far >= 2 then 0.32 else 0.62
		end
		extra("Unknown", hidden and not big)
		name.Visible = not hidden or big
		name.TextColor3 = if state == "ready"
			then world.tone.light:Lerp(Theme.white, 0.4)
			elseif state ~= "locked" then Theme.white
			else Theme.textDim:Lerp(world.floor, math.min(0.8, far * 0.24))
		ink.Color = if far > 1 then world.deep:Lerp(Theme.ink, 0.5) else Theme.ink

		chip.Visible = state ~= "done" and far <= 1
		if state ~= "active" then
			price.Text = Format.short(def.cost)
		end
		price.TextColor3 = if state == "active"
			then Theme.white
			elseif state == "ready" then Theme.good
			elseif state == "poor" then Theme.bad
			else Theme.textDim
		chip.BackgroundColor3 = if state == "active" then Theme.tones.dew.lip else Theme.ink

		local badge = extra("Place", look.line ~= nil)
		if badge then
			(badge:FindFirstChildWhichIsA("TextLabel") :: TextLabel).Text = tostring(look.line)
		end
		local glow = if state == "done" then 0.93 elseif state == "locked" then 1 else 0.89
		for i, disc in pools do
			disc.BackgroundTransparency = glow
			disc.Visible = glow < 1 and (i == 1 or state ~= "poor")
		end
		local halo = extra("Halo", state == "ready" or state == "active")
		if halo then
			halo.BackgroundColor3 = if state == "active" then Theme.tones.dew.light else world.trail
			self.breathe(0)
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
			button.Visible, pool.Visible = on, on
		end
	end
	function self.picture()
		if not pictured then
			pictured = true
			Chamber.picture(def, r * (if big then 1.9 else 1.42), {
				AnchorPoint = middle,
				Position = UDim2.fromScale(0.5, if big then 0.46 else 0.5),
				ZIndex = 4,
				Parent = body,
			})
		end
	end
	function self.breathe(t)
		local wave = 0.5 + 0.5 * math.sin(t * 3.2 + place.x)
		local d = r * (2.7 + 0.42 * wave)
		local halo = extras.Halo
		if halo then
			halo.Size = UDim2.fromOffset(d, d)
			halo.BackgroundTransparency = 0.62 + 0.22 * wave
		end
		local bead = beads[lit + 1]
		if bead then -- the one being filled
			local s = 11 + 6 * wave
			bead.Size = UDim2.fromOffset(s, s)
			bead.BackgroundColor3 = Theme.soilDark:Lerp(Theme.tones.dew.light, wave)
		end
	end
	function self.grow(share)
		size.set(share)
		name.TextTransparency = 1 - share
		ink.Transparency = 1 - share
		pool.Visible = seen and share > 0.5
	end
	function self.pop()
		size.kick(5)
	end
	function self.burst()
		size.kick(9)
		Motion.burst(body, world.trail, r)
		Motion.burst(dish, Theme.white, r)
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
			Motion.burst(body, Theme.spark, r)
			pressed()
		end
	end)
	button.Parent = ground
	return self
end
return Chamber
