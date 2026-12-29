--!strict
-- Draws a fight of Logic/Trial: the arena, everybody in it, warnings, sparks, numbers and the camera. It only reads the
-- state and listens to its events. Positions glide between two ticks, creatures are reused, and at most a few new ones
-- are built in one frame, while they are still under the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Trial)
local Buildings = require(Shared.Config.Buildings)
local Queens = require(Shared.Config.Queens)
local Logic = require(Shared.Logic.Trial)
local Kit = require(Shared.Models.Kit)
local Models = require(Shared.Models.Trial)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local Movers = require(Client.Effects.Movers)
local Pace = require(Client.Pace)
local Particles = require(Client.Effects.Particles)
local State = require(Client.State)
local Cards = require(Client.UI.Cards)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Sides = require(Client.World.Sides)

export type View = {
	keep: (Logic.State) -> (), -- before each tick: where everybody was
	listen: (string, number, number, number, string, number) -> (),
	draw: (Logic.State, number, number) -> (), -- how far into the next tick (0..1), seconds since the last frame
	destroy: () -> (),
}
type Actor = {
	rig: Models.Rig,
	kind: string,
	mood: string,
	began: number, -- by the fight's clock
	x: number,
	z: number,
	lit: number, -- white until then
	marker: Models.Marker?,
	markerKind: string,
	seen: number, -- the last frame it was alive in
}
type Follower = {
	rig: Models.Rig,
	x: number,
	z: number,
	struckAt: number,
	lit: number,
	seen: number,
	base: Part,
}
type Burst = {
	piece: Models.Marker,
	key: string,
	at: CFrame,
	t: number,
	seconds: number,
	follow: boolean,
	to: CFrame?,
}
type Corpse = { rig: Models.Rig, kind: string, at: CFrame, t: number, state: Models.State }
type Shown = { piece: Models.Marker, kind: string, seen: number, since: number }
type Number = { host: Part, gui: BillboardGui, label: TextLabel, at: Vector3, t: number }

-- A soldier has the rarity of the first barracks it hatches in.
local RARITY: { [string]: string } = {}
for _, def in Buildings.list do
	if def.unit and not RARITY[def.unit] then
		RARITY[def.unit] = def.rarity
	end
end

local View = {}
-- Far from the yard, on its own level: the sun shines there and nothing of the yard is near enough to be drawn.
View.ORIGIN = Vector3.new(6000, 0, 6000)
local ORIGIN = View.ORIGIN
local PARK = CFrame.new(ORIGIN + Vector3.new(0, 2000, 0))
local TICKS = Config.TICKS
local READY = { nipper = 12, spitter = 3, brute = 2, burster = 3, matriarch = 1 } :: { [string]: number }
local NEW_A_FRAME = 2
local FLASH_REST = 0.3 -- a whole swarm at it must not keep somebody white
local CORPSES = 16
local NUMBERS = 10
local NUMBER_LIFE = 0.75
local WHITE, RED = Color3.new(1, 1, 1), Color3.fromRGB(255, 70, 60)
local ACID, HONEY, CRUMB = Kit.rgb(178, 240, 70), Kit.rgb(255, 178, 40), Kit.rgb(255, 214, 120)
local BLOOD = {
	nipper = Kit.rgb(232, 120, 70),
	spitter = Kit.rgb(170, 220, 80),
	brute = Kit.rgb(150, 96, 70),
	burster = Kit.rgb(255, 150, 50),
	matriarch = Kit.rgb(206, 90, 200),
} :: { [string]: Color3 }

local MINE: Color3, ENEMY: Color3 = (Sides.colors :: any).mine, (Sides.colors :: any).enemy

local FOV = 52
local LOOK = Vector3.new(0, 57, 30) -- from what the camera looks at to the camera
local FOLLOW = 7 -- how quickly it catches up
local SHAKE_FADE, SHAKE_MOST = 6, 1.1

local function world(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x, y, z)
end

function View.camera(focus: Vector3): CFrame
	local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
	-- higher up on an upright screen: it shows so little to the sides that enemies would come out of nowhere
	local far = math.clamp(screen.Y / math.max(1, screen.X), 1, 1.6)
	return CFrame.lookAt(focus + LOOK * far, focus)
end

function View.new(colour: Color3, entry: Logic.Entry): View
	local trove = Trove.new()
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "Trial"
	local arena = Models.arena()
	arena:PivotTo(CFrame.new(ORIGIN))
	arena.Parent = folder
	local cheer = Models.crowd(arena)

	local free: { [string]: { Models.Rig } } = {}
	local actors: { [number]: Actor } = {}
	local corpses: { Corpse } = {}
	local builtNow = 0
	local function build(kind: string): Models.Rig
		local rig = if kind == "queen"
			then Models.queen(entry.queen, colour)
			elseif Config.foes[kind] then Models.rig(kind :: Models.Kind, ENEMY)
			else Models.soldier(kind, MINE)
		rig.at = PARK
		Models.pose(rig, "idle", 0, 0)
		rig.model.Parent = folder
		return rig
	end
	local function hire(kind: string): Models.Rig?
		local spare = if free[kind] then table.remove(free[kind]) else nil
		if spare then
			return spare
		elseif builtNow >= NEW_A_FRAME then
			return nil
		end
		builtNow += 1
		return build(kind)
	end
	-- Back to how it was built, whatever its end did to it.
	local function retire(rig: Models.Rig)
		Models.flash(rig, nil)
		for i, part in rig.parts do
			part.Size, part.Color = rig.sizes[i], rig.colors[i]
		end
		rig.fresh, rig.swollen, rig.state = true, 0, ""
		rig.at = PARK
		Models.pose(rig, "idle", 0, 0)
		free[rig.kind] = free[rig.kind] or {}
		table.insert(free[rig.kind], rig)
	end
	local ability = Config.abilities[entry.queen]
	-- everybody who comes along, and her mirages, before the curtain opens
	local wanted = table.clone(READY)
	for _, recruit in entry.ants do
		wanted[recruit.unit] = (wanted[recruit.unit] or 0) + 1
	end
	for _, part in ability.parts do
		if part.act == "decoys" then
			wanted.queen = part.count or 0
		elseif part.act == "call" then
			wanted.worker_guard = (wanted.worker_guard or 0) + (part.count or 0)
		end
	end
	for kind, count in wanted do
		free[kind] = {}
		for _ = 1, count do
			table.insert(free[kind], build(kind))
		end
	end

	-- warnings, shots and crumbs, reused by kind
	local magic = Queens.byId[entry.queen].color
	magic = magic:Lerp(WHITE, math.max(0, 0.75 - math.max(magic.R, magic.G, magic.B))) -- a dark light is none
	local pieces: { [string]: { Models.Marker } } = {}
	local makers: { [string]: () -> Models.Marker } = {
		line = function()
			return Models.line(
				Config.brute.chargeSpeed * Config.brute.charge / TICKS,
				Config.foes.brute.size * 2 + 1
			)
		end,
		circle = function()
			return Models.circle(Config.burster.blast)
		end,
		stomp = function()
			return Models.circle(9)
		end,
		ring = function()
			return Models.ring(Config.matriarch.ring.reach)
		end,
		glob = function()
			return Models.glob(Config.spitter.glob.size * 2)
		end,
		crumb = function()
			return Models.spark(CRUMB)
		end,
		missile = function()
			return Models.missile(1.5, magic)
		end,
		sting = function()
			return Models.missile(0.8, MINE)
		end,
		bolt = function()
			return Models.bolt(magic)
		end,
		lick = function()
			return Models.mend(3, Theme.good)
		end,
	}
	-- the shapes of an ability come in many sizes: "nova 12"
	local shapes: { [string]: (number) -> Models.Marker } = {
		nova = function(size)
			return Models.nova(size, magic)
		end,
		field = function(size)
			return Models.field(size, magic)
		end,
		mend = function(size)
			return Models.mend(size, magic)
		end,
		dome = function(size)
			return Models.dome(size, magic)
		end,
		gust = function(size)
			return Models.gust(size, 22, magic)
		end,
		streak = function(size)
			return Models.gust(size, 7, magic)
		end,
	}
	local function make(kind: string): Models.Marker
		local shape, size = string.match(kind, "^(%a+) (%d+%.?%d*)$")
		return if shape then shapes[shape :: string](tonumber(size) :: number) else makers[kind]()
	end
	local function lend(kind: string): Models.Marker
		local spare = if pieces[kind] then table.remove(pieces[kind]) else nil
		local piece = spare or make(kind)
		piece.model.Parent = folder
		return piece
	end
	local function giveBack(kind: string, piece: Models.Marker)
		(piece.model :: any).Parent = nil
		pieces[kind] = pieces[kind] or {}
		table.insert(pieces[kind], piece)
	end
	trove:add(function()
		for _, list in pieces do
			for _, piece in list do
				piece.destroy()
			end
		end
	end)
	local things: { [number]: Shown } = {}

	local bursts: { Burst } = {}
	-- A shape that plays once. `follow`: it stays with the queen; `to`: it flies there.
	local function burst(key: string, at: CFrame, seconds: number, follow: boolean?, to: CFrame?)
		table.insert(bursts, {
			piece = lend(key),
			key = key,
			at = at,
			t = 0,
			seconds = seconds,
			follow = follow == true,
			to = to,
		})
	end

	-- the queen and what she carries
	local champion = build("queen")
	-- her outline shows through whoever stands over her
	local outline = Instance.new("Highlight")
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.FillTransparency = 1
	outline.OutlineColor = colour
	outline.Adornee = champion.model
	outline.Parent = champion.model
	local followers: { [number]: Follower } = {}
	local bases: { Part } = {} -- the colour of a soldier's rarity on the ground below it; these are free
	local castAt, rushing, ghostly = -9, 0.3, false
	local current: Logic.State? = nil
	local dome: Models.Marker? = nil
	local domeAt = 0
	local doubles: { [number]: Models.Rig } = {} -- her mirages
	local solid: { number } = {}
	for i, part in champion.parts do
		solid[i] = part.Transparency
	end
	local heroHeading, biteX, biteZ, biteAt, dashAt, heroLit = math.pi, 0, 0, -9, -9, -9
	local overAt: number? = nil
	local heroX, heroZ = 0, 0
	local cloud = Kit.cylinder(folder, PARK, 0.14, 1, {
		color = ACID,
		material = Enum.Material.Neon,
		transparency = 0.78,
		shadow = false,
		name = "Acid",
	})
	local moons: { BasePart } = {}
	local LYING = CFrame.Angles(0, 0, math.pi / 2)

	-- numbers that jump off somebody
	local numbers: { Number } = {}
	for i = 1, NUMBERS do
		local host =
			Kit.block(folder, PARK, Vector3.one * 0.2, { transparency = 1, shadow = false, name = "Number" })
		local gui = Instance.new("BillboardGui")
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Size = UDim2.fromScale(9, 3)
		gui.Enabled = false
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = Theme.display
		label.TextScaled = true
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.ink
		stroke.Thickness = 2.5
		stroke.Parent = label
		label.Parent = gui
		gui.Parent = host
		numbers[i] = { host = host :: any, gui = gui, label = label, at = Vector3.zero, t = 9 }
	end
	local nextNumber = 1
	local function say(x: number, y: number, z: number, text: string, color: Color3)
		local n = numbers[nextNumber]
		nextNumber = nextNumber % NUMBERS + 1
		n.at, n.t = world(x, y, z), 0
		n.label.Text, n.label.TextColor3 = text, color
		n.host.CFrame = CFrame.new(n.at)
		n.gui.Enabled = true
	end

	local now, frame, excitement = 0, 0, 0.2
	local shake, focus = 0, ORIGIN
	local function jolt(push: number)
		if State.me.settings.cameraShake ~= false and not Motion.still() then
			shake = math.min(SHAKE_MOST, math.max(shake, push))
		end
	end
	local function crumbs(x: number, z: number, color: Color3, count: number, size: number, force: number)
		if State.me.settings.lowDetail == true then
			count = math.ceil(count / 3)
		end
		for i = 1, count do
			local a = i * 2.4 + x
			Movers.scatter(
				{ shape = if i % 2 == 0 then "ball" else "block", size = Vector3.one * size, color = color },
				world(x, 1.2, z),
				Vector3.new(math.cos(a) * force, force * 0.9, math.sin(a) * force),
				0.55
			)
		end
	end

	local function bury(id: number)
		local actor = actors[id]
		if not actor then
			return
		end
		actors[id] = nil
		if actor.marker then
			giveBack(actor.markerKind, actor.marker)
			actor.marker = nil
		end
		Models.flash(actor.rig, nil)
		if #corpses >= CORPSES then
			retire((table.remove(corpses, 1) :: Corpse).rig)
		end
		local burst = actor.kind == "burster" and actor.mood == "blast"
		table.insert(corpses, {
			rig = actor.rig,
			kind = actor.kind,
			at = actor.rig.at,
			t = 0,
			state = if burst then "special" else "die",
		})
	end

	local function fall(id: number)
		local f = followers[id]
		if f then
			followers[id] = nil
			f.base.CFrame = PARK
			table.insert(bases, f.base)
			Models.flash(f.rig, nil)
			table.insert(corpses, { rig = f.rig, kind = f.rig.kind, at = f.rig.at, t = 0, state = "die" })
		end
	end

	-- What one part of her ability looks like. Fields, stings and mirages are drawn from the state.
	local function wonder(part: Config.Part, x: number, z: number)
		local s = current
		local at = CFrame.new(world(x, 0, z))
		local aim = if s and s.hero.ax ^ 2 + s.hero.az ^ 2 > 0.1
			then CFrame.lookAt(at.Position, at.Position + Vector3.new(s.hero.ax, 0, s.hero.az))
			else at
		if part.act == "nova" then
			burst(`nova {part.radius}`, at, 0.55)
			jolt(0.35)
		elseif part.act == "gust" then
			burst(`gust {part.length}`, aim, 0.5)
		elseif part.act == "rush" then
			rushing = (part.life or 0) / TICKS
			dashAt = now
			burst("streak 31", aim, 0.55)
			jolt(0.4)
		elseif part.act == "mend" then
			burst(`mend {part.radius}`, at, 1.1, true)
		elseif part.act == "call" or part.act == "frenzy" then
			Particles.burst("dust", world(x, 0.6, z), Kit.rgb(226, 200, 150), 14, 5)
		elseif part.act == "shield" and s then
			for _, ant in s.ants do
				if not ant.down then
					burst("dome 2.5", CFrame.new(world(ant.x, 0, ant.z)), 0.9)
				end
			end
		end
	end

	local function listen(what: string, x: number, z: number, id: number, kind: string, amount: number)
		local actor = actors[id]
		if what == "bite" then
			biteX, biteZ, biteAt = x, z, now
			Bridge.soundAt:Fire("bite", world(x, 1, z))
		elseif what == "hit" then
			-- the big ones cover much of the picture: only a blow of the queen lights them up
			local small = kind ~= "matriarch" and kind ~= "brute"
			local heavy = current ~= nil and amount >= current.hero.power * 0.9
			if actor and now > actor.lit + FLASH_REST and (small or heavy) then
				actor.lit = now + (if small then 0.08 else 0.05)
			end
			if
				(kind == "matriarch" or kind == "brute")
				and current
				and amount >= current.hero.power * 0.5
			then
				say(
					x + (id + frame) % 3 - 1,
					Config.foes[kind].size * 2 + 1,
					z,
					Format.short(math.floor(amount + 0.5)),
					WHITE
				)
			end
		elseif what == "die" then
			excitement = math.min(1, excitement + 0.12)
			crumbs(x, z, BLOOD[kind] or WHITE, if kind == "nipper" then 3 else 7, 0.7, 11)
			if kind == "matriarch" then
				excitement = 1
				jolt(1)
				Movers.ring(world(x, 0.3, z), 26, HONEY, 0.7, 0, 0.3)
				Bridge.sound:Fire("capture")
			elseif kind ~= "nipper" then
				Bridge.soundAt:Fire("splat", world(x, 1, z))
			end
			bury(id)
		elseif what == "hurt" then
			heroLit = now + 0.12
			jolt(0.25 + 2 * amount / (if current then current.hero.most else 100))
			say(x, 6, z, `-{Format.short(math.max(1, math.floor(amount + 0.5)))}`, RED)
			Bridge.sound:Fire("lost", 1.6)
		elseif what == "shielded" then
			Bridge.soundAt:Fire("click", world(x, 1, z))
		elseif what == "cast" then
			castAt = now
			excitement = math.min(1, excitement + 0.4)
			Bridge.sound:Fire("queen")
		elseif what == "act" then
			wonder(ability.parts[id], x, z)
		elseif what == "bolt" then
			burst("bolt", CFrame.new(world(x, 0, z)), 0.4)
			Bridge.soundAt:Fire("zap", world(x, 1, z))
		elseif what == "burst" then
			burst(`nova {amount}`, CFrame.new(world(x, 0, z)), 0.55)
			Bridge.soundAt:Fire("poof", world(x, 1, z))
		elseif what == "nip" or what == "shoot" then
			local f = followers[id]
			if f then
				f.struckAt = now
				Bridge.soundAt:Fire(if what == "shoot" then "helpspit" else "helpbite", world(x, 1, z))
				if what == "shoot" then
					local from = f.rig.at.Position + Vector3.new(0, 1.6, 0)
					local to = world(x, 1.6, z)
					if (to - from).Magnitude > 1 then
						burst("sting", CFrame.lookAt(from, to), 0.12, false, CFrame.lookAt(to, to * 2 - from))
					end
				end
			end
		elseif what == "lick" then
			burst("lick", CFrame.new(world(x, 0, z)), 0.5)
		elseif what == "fall" then
			fall(id)
			crumbs(x, z, MINE, 4, 0.6, 8)
		elseif what == "rally" then
			Movers.ring(world(x, 0.3, z), 4, Theme.good, 0.4, 0, 0.3)
		elseif what == "dash" then
			dashAt, rushing = now, 0.3
			Particles.burst("dust", world(x, 0.6, z), Kit.rgb(226, 200, 150), 8, 2)
			Bridge.sound:Fire("travel", 1.5)
		elseif what == "spit" then
			Bridge.soundAt:Fire("spit", world(x, 1, z))
		elseif what == "splat" then
			crumbs(x, z, ACID, 3, 0.6, 7)
		elseif what == "charge" then
			Bridge.soundAt:Fire("zap", world(x, 1, z))
			Particles.burst("dust", world(x, 0.6, z), Kit.rgb(226, 200, 150), 10, 3)
		elseif what == "slam" then
			jolt(0.8)
			Particles.burst("dust", world(x, 0.6, z), Kit.rgb(226, 200, 150), 18, 4)
			Bridge.soundAt:Fire("slam", world(x, 1, z))
		elseif what == "call" then
			Bridge.soundAt:Fire("roar", world(x, 1, z))
		elseif what == "blast" then
			if actor then
				actor.mood = "blast"
			end
			jolt(0.6)
			Movers.flash(world(x, 1.5, z), amount * 1.5, HONEY, 0.28, 0)
			Movers.ring(world(x, 0.3, z), amount, HONEY, 0.4, 0, 0.35)
			Bridge.soundAt:Fire("poof", world(x, 1, z))
			Bridge.soundAt:Fire("splat", world(x, 1, z))
		elseif what == "eat" then
			say(x, 4, z, `+{Format.short(math.ceil(amount))}`, Theme.good)
			Bridge.sound:Fire("heal")
		elseif what == "clear" then
			excitement = 1
			Movers.ring(world(x, 0.3, z), 30, Kit.rgb(255, 240, 160), 0.6, 0, 0.4)
			Bridge.sound:Fire("reward")
		elseif what == "wave" and amount % Config.matriarch.every == 0 then
			Bridge.sound:Fire("horn", 0.8)
		elseif what == "over" then
			overAt = now
			jolt(1)
			crumbs(x, z, colour, 12, 0.8, 14)
			Bridge.sound:Fire("slam")
		end
	end

	local function warn(actor: Actor, foe: Logic.Foe, at: CFrame, alpha: number)
		local kind = if foe.mood ~= "aim"
			then ""
			elseif foe.move == "charge" then "line"
			elseif foe.move == "burst" then "circle"
			elseif foe.move == "slam" then "stomp"
			else ""
		if actor.marker and actor.markerKind ~= kind then
			giveBack(actor.markerKind, actor.marker)
			actor.marker = nil
		end
		if kind == "" then
			return
		end
		local marker = actor.marker
		if not marker then
			marker = lend(kind)
			actor.marker, actor.markerKind = marker, kind
		end
		local whole = if kind == "line"
			then Config.brute.aim
			elseif kind == "circle" then Config.burster.swell
			else Config.matriarch.aim;
		(marker :: Models.Marker).show(at, 1 - (foe.left - alpha) / whole)
	end

	local function drawFoe(foe: Logic.Foe, alpha: number, clock: number, lazy: boolean)
		local actor = actors[foe.id]
		if not actor then
			local rig = hire(foe.kind)
			if not rig then
				return -- the next frame builds it
			end
			actor = {
				rig = rig :: Models.Rig,
				kind = foe.kind,
				mood = "",
				began = clock,
				x = foe.x,
				z = foe.z,
				lit = -1,
				markerKind = "",
				seen = frame,
			} :: Actor
			actors[foe.id] = actor
		end
		local a = actor :: Actor
		a.seen = frame
		local rig = a.rig
		if a.mood ~= foe.mood then
			a.mood, a.began = foe.mood, clock
			if foe.mood == "rise" then
				if foe.x * foe.x + foe.z * foe.z < (Logic.GATE - 6) ^ 2 then
					Particles.burst("dust", world(foe.x, 0.4, foe.z), Kit.rgb(214, 180, 128), 6, 2.4)
				end
			end
		elseif lazy and a.lit < now and rig.lit == nil then
			return
		end
		local x, z = a.x + (foe.x - a.x) * alpha, a.z + (foe.z - a.z) * alpha
		local dx, dz = foe.x - a.x, foe.z - a.z
		local speed = math.sqrt(dx * dx + dz * dz) * TICKS
		local y = 0
		local t = clock - a.began
		local state: Models.State = if speed > 1.2 then "walk" else "idle"
		if foe.mood == "rise" then
			state = "walk"
			local k = math.clamp(1 - (foe.left - alpha) / Config.wave.rise, 0, 1)
			local out = math.sqrt(foe.x * foe.x + foe.z * foe.z)
			if out > Logic.GATE - 6 then -- in through the gate
				local far = 1 + (1 - k) * 12 / out
				x, z, speed = foe.x * far, foe.z * far, 12 * TICKS / Config.wave.rise
			else
				y, speed = -(rig.height + 1) * (1 - k) * (1 - k), 8
			end
		elseif foe.mood == "aim" then
			local seconds = (
				if foe.kind == "nipper"
					then Config.nipper.aim
					elseif foe.kind == "spitter" then Config.spitter.aim
					elseif foe.kind == "brute" then Config.brute.aim
					elseif foe.kind == "burster" then Config.burster.swell
					else Config.matriarch.aim
			) / TICKS
			if foe.kind == "nipper" then
				state, rig.time.attack = "attack", seconds / Models.STRIKE_AT
			elseif foe.move == "call" then
				state = "cheer"
			else
				state, rig.time.windup = "windup", seconds
			end
		elseif foe.mood == "act" then
			state = "special"
		elseif foe.mood == "rest" then
			if foe.kind == "nipper" then
				local since = t + Config.nipper.aim / TICKS
				if since < rig.time.attack then
					state, t = "attack", since
				end
			elseif foe.kind == "brute" then
				if t < rig.time.hurt then
					state = "hurt" -- it ran out of breath, or into the wall
				end
			elseif foe.move ~= "call" and t < rig.time.special then
				state = "special"
			end
		end
		local at = world(x, y, z)
		local looks = Vector3.new(foe.fx, 0, foe.fz)
		if foe.kind == "spitter" and speed > 3 and foe.mood == "rest" then
			looks = Vector3.new(dx, 0, dz)
		end
		rig.at = if looks.Magnitude > 0.05 then CFrame.lookAt(at, at + looks) else CFrame.new(at)
		Models.flash(rig, if a.lit > now then WHITE else nil)
		Models.pose(rig, state, t, speed)
		warn(a, foe, rig.at, alpha)
	end

	-- One of her swarm.
	local function drawAnt(s: Logic.State, ant: Logic.Ant, alpha: number, lazy: boolean)
		local f = followers[ant.id]
		if not f then
			local rig = hire(ant.unit)
			if not rig then
				return
			end
			local base = table.remove(bases)
				or Kit.block(folder, PARK, Vector3.new(3.2, 0.12, 3.2), { shadow = false, name = "Base" })
			base.Color = Cards.tint(RARITY[ant.unit] or "Common")
			f = { rig = rig, x = ant.x, z = ant.z, struckAt = -9, lit = -1, seen = frame, base = base }
			followers[ant.id] = f
		end
		local a = f :: Follower
		a.seen = frame
		if lazy then
			return
		end
		local rig = a.rig
		local dx, dz = ant.x - a.x, ant.z - a.z
		local fighting = s.phase == "fight"
		local speed = if fighting or s.phase == "cheer" then math.sqrt(dx * dx + dz * dz) * TICKS else 0
		local at = world(a.x + dx * alpha, 0, a.z + dz * alpha)
		local looks = Vector3.new(ant.fx, 0, ant.fz)
		rig.at = if looks.Magnitude > 0.05 then CFrame.lookAt(at, at + looks) else CFrame.new(at)
		a.base.CFrame = rig.at * CFrame.new(0, 0.08, 0)
		-- its blow has landed already, so the move starts just before that
		local since = now - a.struckAt + rig.time.attack * Models.STRIKE_AT * 0.7
		local state: Models.State, t = "idle", now + ant.id
		if since < rig.time.attack then
			state, t = "attack", since
		elseif speed > 1 then
			state = "walk"
		elseif not fighting and s.phase ~= "over" then
			state = "cheer"
		end
		local wild = s.tick < s.hero.frenzy and (now * 5 + ant.id * 0.3) % 1 < 0.35
		Models.flash(rig, if wild then HONEY else nil)
		Models.pose(rig, state, t, speed)
	end

	local function ghost(on: boolean)
		if ghostly ~= on then
			ghostly = on
			for i, part in champion.parts do
				part.Transparency = if on then math.max(solid[i], 0.65) else solid[i]
			end
		end
	end

	-- Her shell of shield or iron, for as long as it holds.
	local function shell(s: Logic.State, at: CFrame)
		local on = s.phase == "fight" and (s.hero.shield > 0 or s.tick < s.hero.iron)
		if on then
			if not dome then
				dome, domeAt = lend("dome 5"), now
			end
			(dome :: Models.Marker).show(at, math.min(0.75, (now - domeAt) / 8))
		elseif dome then
			giveBack("dome 5", dome)
			dome = nil
		end
	end

	local function thing(id: number, kind: string): Shown
		local shown = things[id]
		if not shown then
			shown = { piece = lend(kind), kind = kind, seen = frame, since = now }
			things[id] = shown
		end
		shown.seen = frame
		return shown
	end

	local function drawHero(s: Logic.State, alpha: number, dt: number)
		local hero = s.hero
		local x, z = heroX + (hero.x - heroX) * alpha, heroZ + (hero.z - heroZ) * alpha
		local dx, dz = hero.x - heroX, hero.z - heroZ
		local speed = if s.phase == "choose" or s.phase == "over"
			then 0
			else math.sqrt(dx * dx + dz * dz) * TICKS
		local fx, fz = hero.fx, hero.fz
		local biting = now - biteAt
		local attack = math.min(0.34, hero.bite / TICKS)
		champion.time.attack = attack
		if biting < 0.3 and hero.dash == 0 then
			fx, fz = biteX - x, biteZ - z
		end
		if fx * fx + fz * fz > 0.01 then
			local want = math.atan2(-fx, -fz)
			local gap = (want - heroHeading + math.pi) % (2 * math.pi) - math.pi
			heroHeading += gap * math.min(1, dt * 20)
		end
		local at = world(x, 0, z)
		champion.at = CFrame.new(at) * CFrame.Angles(0, heroHeading, 0)
		if s.phase ~= "over" then
			overAt = nil -- or the server knew better
		end
		local state: Models.State, t = "idle", now
		if overAt then
			state, t = "die", now - overAt
		elseif now - castAt < champion.time.cast then
			state, t = "cast", now - castAt
		elseif now - dashAt < rushing then
			state, t = "special", math.min(now - dashAt, champion.time.special)
		elseif biting < attack then
			state, t = "attack", biting
		elseif s.phase == "cheer" or s.phase == "choose" then
			state = "cheer"
		elseif speed > 1 then
			state = "walk"
		end
		Models.flash(champion, if heroLit > now then RED else nil)
		Models.pose(champion, state, t, speed)
		if now - dashAt < rushing * 0.8 and frame % 2 == 0 then
			Movers.flash(at + Vector3.new(0, 1.4, 0), 2.6, colour:Lerp(WHITE, 0.4), 0.22, 0)
		end
		ghost(s.tick < hero.unseen and s.phase == "fight")
		shell(s, CFrame.new(at))
		cloud.CFrame = if s.ups.acid then CFrame.new(at + Vector3.new(0, 0.1, 0)) * LYING else PARK
		if s.ups.acid then
			local wide = 2 * Logic.cloud(s) * (1 + 0.03 * math.sin(now * 5))
			cloud.Size = Vector3.new(0.14, wide, wide)
		end
		local count = s.ups.moon or 0
		while #moons < count do
			table.insert(
				moons,
				Kit.ball(folder, PARK, Config.effect.moon.size * 1.5, {
					color = HONEY,
					material = Enum.Material.Neon,
					shadow = false,
					name = "Moon",
				})
			)
		end
		for n, moon in moons do
			if n > count then
				moon.CFrame = PARK
			else
				-- as Logic.moon, without its small jumps
				local turn = ((s.tick + alpha) / 2 + (n - 1) * Logic.DIRECTIONS // count)
					/ Logic.DIRECTIONS
					* 2
					* math.pi
				local out = Config.effect.moon.out
				moon.CFrame = CFrame.new(at + Vector3.new(math.sin(turn) * out, 1.8, -math.cos(turn) * out))
			end
		end
		return Vector3.new(x, 0, z)
	end

	local function look(at: Vector3, dt: number)
		-- keeps a little towards the middle, so that near the wall there is more floor than wall in the picture
		local wanted = ORIGIN + at * 0.82
		focus = focus:Lerp(wanted, 1 - math.exp(-FOLLOW * dt))
		local cf = View.camera(focus)
		shake *= math.exp(-SHAKE_FADE * dt)
		if shake > 0.02 then
			local t = now * 26
			cf *= CFrame.new(math.noise(t, 0.5) * shake * 2.4, math.noise(0.5, t) * shake * 2.4, 0)
		end
		local camera = Workspace.CurrentCamera :: Camera
		camera.CameraType = Enum.CameraType.Scriptable -- a spawning avatar takes it back
		camera.CFrame, camera.FieldOfView = cf, FOV
	end

	local function draw(s: Logic.State, alpha: number, dt: number)
		now += dt
		frame += 1
		builtNow = 0
		current = s
		local clock = (s.tick + alpha) / TICKS
		local middle = drawHero(s, alpha, dt)
		-- on a slow device every second one waits a frame
		local slow = Pace.level > 1 or State.me.settings.lowDetail == true
		for i, foe in s.foes do
			drawFoe(foe, alpha, clock, slow and (i + frame) % 2 == 0)
		end
		for i, ant in s.ants do
			if not ant.down then
				drawAnt(s, ant, alpha, slow and (i + frame) % 2 == 0)
			end
		end
		for id, f in followers do
			if f.seen ~= frame then
				fall(id)
			end
		end
		for id, actor in actors do
			if actor.seen ~= frame then -- the server knew better
				bury(id)
			end
		end
		for i = #corpses, 1, -1 do
			local c = corpses[i]
			c.t += dt
			local length = math.min(1.6, c.rig.time[c.state])
			if c.t >= length + 0.35 then
				table.remove(corpses, i)
				retire(c.rig)
			else
				-- sinks into the sand at the end
				c.rig.at = c.at - Vector3.new(0, math.max(0, c.t - length) / 0.35 * (c.rig.height + 1), 0)
				Models.pose(c.rig, c.state, c.t, 0)
			end
		end
		for _, shot in s.shots do
			local shown = thing(shot.id, "glob")
			local at = world(shot.x + shot.vx * (alpha - 1), 2.2, shot.z + shot.vz * (alpha - 1))
			shown.piece.show(CFrame.lookAt(at, at + Vector3.new(shot.vx, 0, shot.vz)), now - shown.since)
		end
		for _, dart in s.darts do
			local shown = thing(dart.id, "missile")
			local at = world(dart.x + dart.vx * (alpha - 1), 2, dart.z + dart.vz * (alpha - 1))
			shown.piece.show(CFrame.lookAt(at, at + Vector3.new(dart.vx, 0, dart.vz)), now - shown.since)
		end
		for _, field in s.fields do
			local part = ability.parts[field.part]
			local kind = if part.queen and not part.damage then "mend" else "field"
			local at = if part.follow then ORIGIN + middle else world(field.x, 0, field.z)
			thing(field.id, `{kind} {math.min(58, part.radius or 0)}`).piece.show(
				CFrame.new(if (part.radius or 0) > 58 then ORIGIN else at),
				1 - (field.left - alpha) / (part.life or 1)
			)
		end
		for _, decoy in s.decoys do
			local double = doubles[decoy.id] or hire("queen")
			if not double then
				continue
			end
			doubles[decoy.id] = double
			double.at = CFrame.new(world(decoy.x, 0, decoy.z)) * CFrame.Angles(0, decoy.id * 2, 0)
			Models.pose(double, "cheer", now + decoy.id, 0)
		end
		for id, double in doubles do
			local there = false
			for _, decoy in s.decoys do
				there = there or decoy.id == id
			end
			if not there then
				doubles[id] = nil
				retire(double)
			end
		end
		for i = #bursts, 1, -1 do
			local b = bursts[i]
			b.t += dt
			local k = b.t / b.seconds
			if k >= 1 then
				table.remove(bursts, i)
				giveBack(b.key, b.piece)
			elseif b.to then
				b.piece.show(b.at:Lerp(b.to, k), b.t)
			else
				b.piece.show(if b.follow then CFrame.new(ORIGIN + middle) else b.at, k)
			end
		end
		for _, ring in s.rings do
			local rule = Config.matriarch.ring
			local radius = ring.radius + rule.speed / TICKS * (alpha - 1)
			thing(ring.id, "ring").piece.show(CFrame.new(world(ring.x, 0, ring.z)), radius / rule.reach)
		end
		for _, crumb in s.crumbs do
			local shown = thing(crumb.id, "crumb")
			if crumb.left > 60 or crumb.left % 10 < 6 then -- blinks before it goes
				shown.piece.show(CFrame.new(world(crumb.x, 0, crumb.z)), now - shown.since)
			else
				shown.piece.show(PARK, 0)
			end
		end
		for id, shown in things do
			if shown.seen ~= frame then
				things[id] = nil
				giveBack(shown.kind, shown.piece)
			end
		end
		for _, n in numbers do
			if n.t < NUMBER_LIFE then
				n.t += dt
				local k = n.t / NUMBER_LIFE
				n.host.CFrame = CFrame.new(n.at + Vector3.new(0, 5 * (1 - (1 - k) ^ 2), 0))
				n.label.TextTransparency = math.max(0, k - 0.6) / 0.4
				if k >= 1 then
					n.gui.Enabled = false
				end
			end
		end
		excitement = math.max(0.15, excitement - dt * 0.4)
		if not slow and not Motion.still() then
			cheer(now, excitement)
		end
		look(middle, dt)
	end

	folder.Parent = Workspace
	return {
		keep = function(s)
			heroX, heroZ = s.hero.x, s.hero.z
			for _, ant in s.ants do
				local f = followers[ant.id]
				if f then
					f.x, f.z = ant.x, ant.z
				end
			end
			for _, foe in s.foes do
				local actor = actors[foe.id]
				if actor then
					actor.x, actor.z = foe.x, foe.z
				end
			end
		end,
		listen = listen,
		draw = draw,
		destroy = function()
			trove:clean()
		end,
	}
end
return View
