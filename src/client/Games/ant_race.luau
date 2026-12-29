--!strict
-- Draws the Ant Race from the side: the player's ant runs in the front lane under a big arrow, the others behind it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Games.ant_race)
local Logic = require(Shared.Logic.Games.ant_race)
local Models = require(Shared.Models.Games.Race)
local Fighters = require(Shared.Models.Trial)
local Bridge = require(Client.Bridge)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Host = require(script.Parent.Host)
local Stage = require(script.Parent.Stage)

type Actor = {
	rig: Fighters.Rig,
	z: number,
	x: number, -- before the tick that is being drawn
	y: number,
	hurtAt: number,
	color: Color3,
	dot: Frame,
	sign: BillboardGui?,
}
type Pooled = { model: Model, index: number }

local STUD, TICKS = Logic.STUD, Logic.TICKS
local ORIGIN, PARK = Stage.ORIGIN, Stage.PARK
local LANDS = 6 -- pieces of garden in use at once
local BEHIND, AHEAD = 40, 96 -- studs around her in which things are drawn
local SIZE, OTHERS = 1.5, 1.35
local DUST, SPLASH = Color3.fromRGB(240, 214, 164), Color3.fromRGB(150, 214, 255)
local PLACES = { "1st", "2nd", "3rd", "4th", "5th" }
local CHEERS = { "YOU WIN!", "2nd place!", "3rd place!", "4th place", "5th place" }
local PRAISE = {
	"Your ant is the fastest!",
	"So close! Just one was faster.",
	"Well run!",
	"Good try! Jump over the stones.",
	"Good try! Jump over the stones.",
}
-- said the first time one comes: what to do about it is not the usual hop
local NEWS = {
	puddle = { "Water!", "Hold to fly over it" },
	spider = { "Spider!", "Don't jump! Run under it" },
} :: { [string]: { string } }
local WARN = 58 -- studs before it
local FACING = CFrame.Angles(0, -math.pi / 2, 0) -- towards +X
local BAR = 560

local HINT = {
	touch = "Tap to jump! Hold to fly further",
	mouse = "Press SPACE to jump! Hold to fly further",
	gamepad = "Press A to jump! Hold to fly further",
	good = { "sugar" },
	bad = { "m:pebbles", "dew" },
	counts = false,
}

local STRIDE = 3.4 -- studs from one footstep to the next

local function at(x: number, y: number, z: number): Vector3
	return ORIGIN + Vector3.new(x, y, z)
end

-- Models of one kind that follow what is near her along the track.
local function pool(folder: Folder, make: () -> Model): { show: (number, CFrame) -> (), sweep: () -> () }
	local free: { Model } = {}
	local shown: { [number]: Model } = {}
	local seen: { [number]: boolean } = {}
	return {
		show = function(index, cf)
			seen[index] = true
			if not shown[index] then
				local model = table.remove(free) or make()
				model.Parent = folder
				model:PivotTo(cf)
				shown[index] = model
			end
		end,
		sweep = function()
			for index, model in shown do
				if not seen[index] then
					shown[index] = nil
					model:PivotTo(PARK)
					table.insert(free, model)
				end
			end
			table.clear(seen)
		end,
	}
end

local function build(stage: Stage.Stage, first: Logic.State): Stage.Scene<Logic.State>
	local folder = stage.folder
	-- the garden
	local lands: { { model: Model, fans: { Model }, index: number } } = {}
	for i = 1, LANDS do
		local model, fans = Models.land((i - 1) % Models.KINDS + 1)
		model.Parent = folder
		lands[i] = { model = model, fans = fans, index = -99 }
	end
	for finish, x in { [false] = 0, [true] = Config.length } :: { [boolean]: number } do
		local gate = Models.gate(finish)
		gate:PivotTo(CFrame.new(at(x + (if finish then 1 else -8), 0, 0)))
		gate.Parent = folder
	end
	local pools: { [string]: { show: (number, CFrame) -> (), sweep: () -> () } } = {}
	for kind, rule in Logic.THINGS do
		pools[kind] = pool(folder, function()
			return Models.thing(kind, rule.long / STUD)
		end)
	end
	local lumps: { Model } = {}
	for i = 1, 6 do
		lumps[i] = Models.sugar()
		lumps[i].Parent = folder
	end

	-- the way to go, with a dot for everybody
	local bar = Ui.frame({
		Name = "Way",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 34),
		Size = UDim2.fromOffset(BAR, 16),
		BackgroundColor3 = Theme.soilDark,
		Parent = stage.hud,
	}, { Ui.stroke(3) })
	local place = Ui.title("", 74, "gold", {
		Name = "Place",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(240, 78),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = stage.hud,
	}, 5)
	local hop = Instance.new("UIScale")
	hop.Parent = place
	local pop = Motion.spring(place, 1, 3, 0.4, function(value)
		hop.Scale = math.clamp(value, 0.5, 1.7)
	end)

	local actors: { Actor } = {}
	local colors = Stage.others(stage.mine)
	for i, runner in first.runners do
		local mine = i == 1
		local color = if mine then stage.mine else colors[i - 1]
		local rig = Fighters.soldier("soldier", color, if mine then SIZE else OTHERS)
		Stage.paint(rig, color)
		rig.model.Parent = folder
		local size = if mine then 34 else 22
		local dot = Ui.frame({
			Name = "Dot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			ZIndex = if mine then 5 else 3,
			Parent = bar,
		}, { Ui.stroke(if mine then 5 else 3, if mine then Theme.spark else nil) })
		actors[i] = {
			rig = rig,
			z = Models.LANES[i],
			x = 0,
			y = 0,
			hurtAt = -9,
			color = color,
			dot = dot,
		} :: Actor
		if not mine then
			local gui = Instance.new("BillboardGui")
			gui.LightInfluence = 0
			gui.Size = UDim2.fromScale(6, 1.6)
			gui.StudsOffset = Vector3.new(0, 4.6, 0)
			gui.Adornee = rig.parts[1]
			Ui.fit(runner.name, 40, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = color:Lerp(Theme.white, 0.45),
				Parent = gui,
			}, 2.5)
			gui.Enabled = false
			gui.Parent = rig.model
			actors[i].sign = gui
		end
	end
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Theme.white
	outline.Adornee = actors[1].rig.model
	outline.Parent = actors[1].rig.model
	local mark = stage.mark(5.4)
	local told: { [string]: boolean } = {}

	local shownPlace, cheering, frame = 0, false, 0
	local middle, rush, sugarFrom = 0, 0, 1

	local function where(i: number, x: number, y: number): Vector3
		return at(x, y, actors[i].z)
	end

	local function listen(what: string, i: number, detail: string)
		local a = actors[i]
		local spot = where(i, a.x, a.y)
		local mine = i == 1
		if what == "land" then
			Particles.burst("dust", spot + Vector3.new(0, 0.4, 0), DUST, if mine then 6 else 3, 1.6)
		elseif what == "jump" and mine then
			Bridge.sound:Fire("jump")
		elseif what == "hit" then
			a.hurtAt = stage.time
			Particles.burst("spark", spot + Vector3.new(2, 2, 0), Theme.spark, if mine then 14 else 5, 1.4)
			if mine then
				stage.jolt(0.6)
				stage.crumbs(spot + Vector3.new(2, 1.5, 0), DUST, 7, 0.6, 9)
				stage.say(
					spot + Vector3.new(1, 5, 0),
					if detail == "spider" then "Stay down!" else "Ouch!",
					Theme.bad
				)
				Bridge.sound:Fire("stumble")
			end
		elseif what == "splash" then
			Particles.burst("splash", spot + Vector3.new(1, 0.6, 0), SPLASH, if mine then 16 else 6, 1.5)
			if mine then
				stage.say(spot + Vector3.new(1, 5, 0), "Splash!", SPLASH)
				Bridge.sound:Fire("splash")
			end
		elseif what == "sugar" then
			stage.say(spot + Vector3.new(2, 4.5, 0), "Zoom!", Theme.spark)
			stage.crumbs(spot + Vector3.new(1, 1.6, 0), Theme.white, 6, 0.5, 8)
			Bridge.sound:Fire("zoom")
		elseif what == "finish" then
			for n = 0, 5 do
				stage.crumbs(
					where(i, Config.length + 2, 6 + n % 2 * 3),
					colors[n % #colors + 1],
					if mine then 6 else 1,
					0.7,
					12
				)
			end
			if mine then
				local won = tonumber(detail) or 5
				stage.banner(CHEERS[won], PRAISE[won])
				Bridge.sound:Fire(if won <= 3 then "cheer" else "reward")
			end
		end
	end

	local function scenery(x: number)
		local from = math.floor((x - BEHIND) / Models.PIECE)
		for n = from, from + LANDS - 1 do
			-- pieces keep their kind, so number n is always drawn by the same one
			local land = lands[n % LANDS + 1]
			if land.index ~= n then
				land.index = n
				land.model:PivotTo(CFrame.new(at(n * Models.PIECE, 0, 0)))
			end
		end
	end

	local stepped = 0 -- where she was at her last footstep
	local function draw(s: Logic.State, alpha: number, dt: number)
		frame += 1
		local time = stage.time
		for i, r in s.runners do
			local a = actors[i]
			local x, y = a.x + (r.x / STUD - a.x) * alpha, a.y + (r.y / STUD - a.y) * alpha
			local speed = if s.tick == 0 then 0 else (r.vx + if r.boost > 0 then 260 else 0) / STUD * TICKS
			local pitch = if r.air > 0 then math.clamp(r.vy / STUD * 0.5, -0.45, 0.45) else 0
			a.rig.at = CFrame.new(where(i, x, y)) * FACING * CFrame.Angles(pitch, 0, 0)
			local hurt = time - a.hurtAt
			if hurt < a.rig.time.hurt then
				Fighters.pose(a.rig, "hurt", hurt, speed)
			elseif r.finish > 0 and s.ending < 40 and s.ending >= 0 and r.vx < 400 then
				Fighters.pose(a.rig, "cheer", time, 0)
			else
				Fighters.pose(a.rig, if speed > 0 then "walk" else "idle", time, speed)
			end
			Fighters.flash(a.rig, if r.stun > 0 and math.floor(time * 12) % 2 == 0 then Theme.white else nil)
			if a.sign and a.sign.Enabled ~= (s.tick > 45) then -- at the start they would cover each other
				a.sign.Enabled = s.tick > 45
			end
			a.dot.Position = UDim2.fromScale(math.clamp(x / Config.length, 0, 1), 0.5)
			if i == 1 then
				middle = x
				if r.air > 0 then
					stepped = x -- the landing is heard as well
				elseif math.abs(x - stepped) > STRIDE then
					stepped = x
					Bridge.sound:Fire("footstep")
				end
				mark.at(where(1, x, y))
				local fast = r.boost > 0 and r.stun == 0
				rush += ((if fast then 1 else 0) - rush) * math.min(1, dt * 7)
				if fast and frame % 2 == 0 and dt > 0 then
					Movers.flash(where(1, x - 2, y + 1.6), 2.4, Theme.spark, 0.25, 0)
				end
			end
		end
		scenery(middle)
		for index, thing in s.things do
			local x = thing.x / STUD
			if x > middle - BEHIND and x < middle + AHEAD then
				pools[thing.kind].show(index, CFrame.new(at(x, 0, 0)))
				local news = NEWS[thing.kind]
				if news and x < middle + WARN and not told[thing.kind] then
					told[thing.kind] = true
					stage.banner(news[1], news[2])
				end
			end
		end
		for _, one in pools do
			one.sweep()
		end
		while s.sugars[sugarFrom] and s.sugars[sugarFrom].x / STUD < middle - BEHIND do
			sugarFrom += 1
		end
		for n, lump in lumps do
			local sugar = s.sugars[sugarFrom + n - 1]
			local there = sugar and not sugar.eaten and sugar.x / STUD < middle + AHEAD
			lump:PivotTo(
				if there
					then CFrame.new(at(sugar.x / STUD, sugar.y / STUD + 1.7, actors[1].z)) * CFrame.Angles(
						0.4,
						time * 3 + n,
						0
					)
					else PARK
			)
		end
		if not stage.plain and not Motion.still() then
			for n, land in lands do
				for i, fan in land.fans do
					if (i + frame) % 3 == 0 then
						local seat = land.model:GetPivot() * CFrame.new(12 + (i - 1) * 6.2, 0, 0)
						local low = if i % 2 == 1 then 3.3 else 6.2
						local hopping = math.abs(math.sin(time * (5 + i % 3) + i + n)) * 1.1
						fan:PivotTo(
							seat
								* CFrame.new(0, low + hopping, if i % 2 == 1 then -20 else -25)
								* CFrame.Angles(0, math.pi, 0)
						)
					end
				end
			end
		end
		local now = Logic.place(s)
		if now ~= shownPlace then
			if now < shownPlace and not cheering then
				Bridge.sound:Fire("coin", 1.2)
			end
			shownPlace, place.Text = now, PLACES[now]
			pop.kick(4)
		end
		cheering = s.runners[1].finish > 0
		place.Visible = s.tick > 0 and not cheering -- the countdown and the result stand in the same spot
	end

	return {
		keep = function(s)
			for i, r in s.runners do
				actors[i].x, actors[i].y = r.x / STUD, r.y / STUD
			end
		end,
		listen = listen,
		draw = draw,
		camera = function(wide)
			local focus = at(middle + 11, 3.4, 1)
			return CFrame.lookAt(focus + Vector3.new(-9, 13, 33) * wide, focus), focus
		end,
		widest = 3, -- the next stone has to be seen in time
		fov = function()
			return 46 + (if Motion.still() then 0 else 7 * rush)
		end,
	}
end

local Game = {}
function Game.start(run: Host.Run, host: Host.Host): Host.Playing
	return Stage.run(run, host, Logic :: any, "tap", HINT, build)
end
return Game
