--!strict
-- Draws a fight of Logic/Trial: the arena, everybody in it, warnings, sparks, numbers and the camera. It only reads the
-- state and listens to its events. Positions glide between two ticks, creatures are reused, and at most a few new ones
-- are built in one frame, while they are still under the ground.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Trial)
local Logic = require(Shared.Logic.Trial)
local Kit = require(Shared.Models.Kit)
local Models = require(Shared.Models.Trial)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local Movers = require(Client.Effects.Movers)
local Pace = require(Client.Pace)
local Particles = require(Client.Effects.Particles)
local State = require(Client.State)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)

export type View = {
	keep: (Logic.State) -> (), -- before each tick: where everybody was
	listen: (string, number, number, number, string, number) -> (),
	draw: (Logic.State, number, number) -> (), -- how far into the next tick (0..1), seconds since the last frame
	reset: () -> (), -- for another run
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
type Corpse = { rig: Models.Rig, kind: string, at: CFrame, t: number, state: Models.State }
type Shown = { piece: Models.Marker, kind: string, seen: number, since: number }
type Number = { host: Part, gui: BillboardGui, label: TextLabel, at: Vector3, t: number }

local View = {}
-- Far from the yard, on its own level: the sun shines there and nothing of the yard is near enough to be drawn.
View.ORIGIN = Vector3.new(6000, 0, 6000)
local ORIGIN = View.ORIGIN
local PARK = CFrame.new(ORIGIN + Vector3.new(0, 2000, 0))
local TICKS = Config.TICKS
local READY = { nipper = 12, spitter = 3, brute = 2, burster = 3, matriarch = 1 } :: { [string]: number }
local NEW_A_FRAME = 2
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

local FOV = 52
local LOOK = Vector3.new(0, 57, 30) -- from what the camera looks at to the camera
local FOLLOW = 7 -- how quickly it catches up
local SHAKE_FADE, SHAKE_MOST = 6, 1.1

local function world(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x, y, z)
end

function View.camera(focus: Vector3): CFrame
	return CFrame.lookAt(focus + LOOK, focus)
end

function View.new(colour: Color3): View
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
		local rig = Models.rig(kind :: Models.Kind, colour)
		rig.at = PARK
		Models.pose(rig, "idle", 0, 0)
		rig.model.Parent = folder
		return rig
	end
	local function hire(kind: string): Models.Rig?
		local spare = table.remove(free[kind])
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
		for i, part in rig.body.parts do
			part.Size, part.Color = rig.sizes[i], rig.colors[i]
		end
		rig.fresh, rig.swollen, rig.state = true, 0, ""
		rig.at = PARK
		Models.pose(rig, "idle", 0, 0)
		table.insert(free[rig.kind], rig)
	end
	for kind, count in READY do
		free[kind] = {}
		for _ = 1, count do
			table.insert(free[kind], build(kind))
		end
	end

	-- warnings, shots and crumbs, reused by kind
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
	}
	local function lend(kind: string): Models.Marker
		local spare = if pieces[kind] then table.remove(pieces[kind]) else nil
		local piece = spare or makers[kind]()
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

	-- the champion and what it carries
	local champion = build("champion")
	local heroHeading, biteX, biteZ, biteAt, dashAt, heroLit = math.pi, 0, 0, -9, -9, -9
	local overAt: number? = nil
	local heroX, heroZ = 0, 0
	local shadow = Kit.cylinder(folder, PARK, 0.12, 5.4, {
		color = colour:Lerp(WHITE, 0.25),
		material = Enum.Material.Neon,
		transparency = 0.35,
		shadow = false,
		name = "Mark",
	})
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

	local function listen(what: string, x: number, z: number, id: number, kind: string, amount: number)
		local actor = actors[id]
		if what == "bite" then
			biteX, biteZ, biteAt = x, z, now
			Bridge.soundAt:Fire("bite", world(x, 1, z))
		elseif what == "hit" then
			if actor then
				actor.lit = now + 0.08
			end
			if (kind == "matriarch" or kind == "brute") and amount >= 5 then
				say(
					x + (id + frame) % 3 - 1,
					Config.foes[kind].size * 2 + 1,
					z,
					tostring(math.floor(amount + 0.5)),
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
			jolt(0.25 + amount * 0.02)
			say(x, 6, z, `-{math.max(1, math.floor(amount + 0.5))}`, RED)
			Bridge.sound:Fire("lost", 1.6)
		elseif what == "dash" then
			dashAt = now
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
			say(x, 4, z, `+{amount}`, Theme.good)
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
		elseif now - dashAt < 0.3 then
			state, t = "special", now - dashAt
		elseif biting < attack then
			state, t = "attack", biting
		elseif s.phase == "cheer" or s.phase == "choose" then
			state = "cheer"
		elseif speed > 1 then
			state = "walk"
		end
		Models.flash(champion, if heroLit > now then RED else nil)
		Models.pose(champion, state, t, speed)
		if now - dashAt < 0.24 and frame % 2 == 0 then
			Movers.flash(at + Vector3.new(0, 1.4, 0), 2.6, colour:Lerp(WHITE, 0.4), 0.22, 0)
		end
		shadow.CFrame = CFrame.new(at + Vector3.new(0, 0.16, 0)) * LYING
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
		local clock = (s.tick + alpha) / TICKS
		local middle = drawHero(s, alpha, dt)
		-- on a slow device every second one waits a frame
		local slow = Pace.level > 1 or State.me.settings.lowDetail == true
		for i, foe in s.foes do
			drawFoe(foe, alpha, clock, slow and (i + frame) % 2 == 0)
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

	local function reset()
		for id in actors do
			bury(id)
		end
		for _, c in corpses do
			retire(c.rig)
		end
		table.clear(corpses)
		for id, shown in things do
			things[id] = nil
			giveBack(shown.kind, shown.piece)
		end
		for _, n in numbers do
			n.t, n.gui.Enabled = 9, false
		end
		overAt, biteAt, dashAt, heroLit = nil, -9, -9, -9
		heroX, heroZ, heroHeading = 0, 0, 0
		shake, focus = 0, ORIGIN
		champion.fresh = true
	end

	folder.Parent = Workspace
	return {
		keep = function(s)
			heroX, heroZ = s.hero.x, s.hero.z
			for _, foe in s.foes do
				local actor = actors[foe.id]
				if actor then
					actor.x, actor.z = foe.x, foe.z
				end
			end
		end,
		listen = listen,
		draw = draw,
		reset = reset,
		destroy = function()
			trove:clean()
		end,
	}
end
return View
