--!strict
-- Draws Leaf Catch from the front: the ant with a basket under the tree, everything that falls with its shadow, and how
-- many times the catch counts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Games.leaf_catch)
local Logic = require(Shared.Logic.Games.leaf_catch)
local Models = require(Shared.Models.Games.Catch)
local Fighters = require(Shared.Models.Trial)
local Bridge = require(Client.Bridge)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Host = require(script.Parent.Host)
local Stage = require(script.Parent.Stage)

type Falling = { model: Model, spot: Part, kind: string, x: number, y: number, seen: number }

local STUD, TICKS = Logic.STUD, Logic.TICKS
local ORIGIN, PARK = Stage.ORIGIN, Stage.PARK
local LYING = CFrame.Angles(0, 0, math.pi / 2)
local WATER = Color3.fromRGB(110, 180, 255)
local COLORS = {
	seed = Color3.fromRGB(255, 200, 120),
	leaf = Color3.fromRGB(150, 240, 100),
	gold = Color3.fromRGB(255, 214, 60),
} :: { [string]: Color3 }
local SIZE = 1.9

local HINT = {
	touch = "Slide your finger to run and catch!",
	mouse = "Run with A and D and catch!",
	gamepad = "Run with the stick and catch!",
	good = { "m:seeds", "m:leaves" },
	bad = { "dew" },
	counts = true,
}

local function at(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x, y, z)
end

local function build(stage: Stage.Stage, _: Logic.State): Stage.Scene<Logic.State>
	local folder = stage.folder
	local land = Models.land(Config.half, Config.top)
	land:PivotTo(CFrame.new(ORIGIN))
	land.Parent = folder

	local rig = Fighters.soldier("soldier", stage.mine, SIZE)
	Stage.paint(rig, stage.mine)
	rig.model.Parent = folder
	local basket = Models.basket(Config.reach)
	basket.Parent = folder

	local clock = Ui.bar(Theme.level.ok, {
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(460, 34),
		Parent = stage.hud,
	}, 24)
	local times = Ui.title("", 70, "gold", {
		Name = "Times",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(300, 72),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = stage.hud,
	}, 5)
	local zoom = Instance.new("UIScale")
	zoom.Parent = times
	local pop = Motion.spring(times, 1, 3, 0.4, function(value)
		zoom.Scale = math.clamp(value, 0.5, 1.7)
	end)

	local free: { [string]: { Falling } } = {}
	local falling: { [number]: Falling } = {}
	local frame = 0
	local stepped = 0 -- where she was at her last footstep
	local herX, wasX = 0, 0
	local catchAt, wetAt, warned = -9, -9, false
	local heading = 0
	local second, factor, told = -1, 1, 1

	local function lend(kind: string): Falling
		local spare = if free[kind] then table.remove(free[kind]) else nil
		if spare then
			return spare
		end
		local model, spot = Models.thing(kind), Models.shadow(kind == "rain")
		model.Parent, spot.Parent = folder, folder
		return { model = model, spot = spot, kind = kind, x = 0, y = Config.top, seen = 0 }
	end

	local function listen(what: string, x: number, y: number, kind: string, amount: number)
		local spot = at(x / STUD, y / STUD, 0)
		if what == "catch" then
			catchAt = stage.time
			stage.say(spot + Vector3.new(0, 2, 0), `+{amount}`, COLORS[kind])
			Particles.burst(
				"spark",
				spot + Vector3.new(0, 0.6, 1),
				COLORS[kind],
				if kind == "gold" then 14 else 6,
				1.1
			)
			-- higher and higher the longer she drops nothing
			Bridge.sound:Fire(
				if kind == "gold" then "golden" else "catch",
				0.9 + 0.08 * math.min(8, amount / 10)
			)
		elseif what == "wet" then
			wetAt = stage.time
			stage.say(spot + Vector3.new(0, 2.4, 0), "Splash!", WATER)
			stage.crumbs(spot, WATER, 9, 0.6, 10)
			stage.jolt(0.5)
			Bridge.sound:Fire("splash")
			if not warned then
				warned = true
				stage.banner("Rain!", "Stay out of the blue drops")
			end
		elseif what == "miss" then
			if kind == "rain" then
				Particles.burst("splash", spot + Vector3.new(0, 0.3, 0), WATER, 6, 1)
			else
				stage.crumbs(spot + Vector3.new(0, 0.4, 0), COLORS[kind], 2, 0.5, 6)
			end
		elseif what == "times" then
			if amount > told then
				told = amount
				stage.banner(`x{amount}!`, "Everything counts more now")
			end
			pop.kick(6)
			Bridge.sound:Fire("combo")
		elseif what == "shower" then
			stage.banner("GOLDEN RAIN!", "Catch it all!")
			Bridge.sound:Fire("shower")
		end
	end

	local function draw(s: Logic.State, alpha: number, dt: number)
		frame += 1
		local time = stage.time
		herX = wasX + (s.x / STUD - wasX) * alpha
		local speed = math.abs(s.vx) / STUD * TICKS
		-- she looks at the player while she waits and turns where she runs
		local wanted = if speed < 1 then 0 else (if s.vx > 0 then 1 else -1) * 1.15
		heading += (wanted - heading) * math.min(1, dt * 14)
		if math.abs(herX - stepped) > 2.6 then
			stepped = herX
			Bridge.sound:Fire("footstep")
		end
		local wet = time - wetAt
		rig.at = CFrame.new(at(herX, 0, 0)) * CFrame.Angles(0, math.pi + heading, 0)
		if s.stun > 0 then
			rig.at *= CFrame.Angles(0, math.sin(time * 40) * 0.22, 0) -- shakes herself dry
		end
		if wet < rig.time.hurt then
			Fighters.pose(rig, "hurt", wet, 0)
		elseif Logic.done(s) then
			Fighters.pose(rig, "cheer", time, 0)
		else
			Fighters.pose(rig, if speed > 1 then "walk" else "idle", time, speed)
		end
		Fighters.flash(rig, if wet < 0.12 then Theme.white else nil)
		local dip = math.max(0, 1 - (time - catchAt) / 0.18)
		basket:PivotTo(
			CFrame.new(at(herX, Config.basket - 0.9 * dip, 0))
				* CFrame.Angles(0, 0, math.clamp(-s.vx / STUD * 0.12, -0.12, 0.12))
		)

		for _, thing in s.things do
			local x, y = Logic.where(thing) / STUD, thing.y / STUD
			if not falling[thing.id] then
				local new = lend(thing.kind)
				new.x, new.y = x, y
				falling[thing.id] = new
			end
			local f = falling[thing.id]
			f.seen = frame
			local nx, ny = f.x + (x - f.x) * alpha, f.y + (y - f.y) * alpha
			local turn = time * 2.4 + thing.id
			local spin = if thing.kind == "rain"
				then CFrame.identity
				elseif thing.kind == "leaf" then CFrame.Angles(
					0.5,
					0,
					math.clamp((x - f.x) * 1.6, -0.7, 0.7)
				)
				else CFrame.Angles(turn * 0.6, turn, 0)
			f.model:PivotTo(CFrame.new(at(nx, ny, 0)) * spin)
			-- the shadow grows until it lands
			local size = 1 + 2.6 * math.clamp(1 - ny / Config.top, 0, 1)
			f.spot.Size = Vector3.new(0.1, size, size)
			f.spot.CFrame = CFrame.new(at(nx, 0.14, 0)) * LYING
		end
		for id, f in falling do
			if f.seen ~= frame then
				falling[id] = nil
				f.model:PivotTo(PARK)
				f.spot.CFrame = PARK
				free[f.kind] = free[f.kind] or {}
				table.insert(free[f.kind], f)
			end
		end

		local left = math.ceil(Config.seconds - s.tick / TICKS)
		if left ~= second then
			second = left
			clock.set(left / Config.seconds, `{left}`)
			clock.setColor(
				if left > 15 then Theme.level.ok elseif left > 7 then Theme.level.near else Theme.level.full
			)
			if left <= 5 and left > 0 then
				Bridge.sound:Fire("tick", 1.3)
			end
		end
		local now = Logic.times(s)
		if now ~= factor then
			factor = now
			times.Text = if now > 1 then `x{now}` else ""
		end
	end

	local function camera(wide: number): (CFrame, Vector3)
		local drift = if Motion.still() then 0 else herX * 0.12
		local focus = at(drift, 14, 0)
		return CFrame.lookAt(at(drift, 19, 43 * wide), focus), at(drift, 6, 0)
	end
	return {
		keep = function(s)
			wasX = s.x / STUD
			for _, thing in s.things do
				local f = falling[thing.id]
				if f then
					f.x, f.y = Logic.where(thing) / STUD, thing.y / STUD
				end
			end
		end,
		listen = listen,
		draw = draw,
		camera = camera,
		widest = 3.6, -- both ends of the ground, on the narrowest phone too
		fov = function()
			return 46
		end,
		aim = function(point)
			local spot = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(at(herX, 2, 0))
			local beside = (Workspace.CurrentCamera :: Camera):WorldToViewportPoint(at(herX + 1, 2, 0))
			return (point.X - spot.X) / math.max(1, beside.X - spot.X)
		end,
	}
end

local Game = {}
function Game.start(run: Host.Run, host: Host.Host): Host.Playing
	return Stage.run(run, host, Logic :: any, "aim", HINT, build)
end
return Game
