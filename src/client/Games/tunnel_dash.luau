--!strict
-- Draws Tunnel Dash from behind the ant: the soil she digs through, what lies in it, and the mole at her heels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Games.tunnel_dash)
local Logic = require(Shared.Logic.Games.tunnel_dash)
local Fighters = require(Shared.Models.Trial)
local Models = require(Shared.Models.Games.Tunnel)
local Bridge = require(Client.Bridge)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Host = require(script.Parent.Host)
local Stage = require(script.Parent.Stage)

type Slice = { piece: Models.Slice, index: number, dug: { boolean } }
type Shown = { model: Model, kind: string, seen: number }

local STUD, TICKS = Logic.STUD, Logic.TICKS
local ORIGIN, PARK = Stage.ORIGIN, Stage.PARK
local PIECE = Models.PIECE
local SLICES = 16
local BEHIND, AHEAD = 36, 84 -- studs
local SIZE = 1.5
local SOIL = Color3.fromRGB(190, 132, 88)
local BLUE, SEED = Color3.fromRGB(120, 236, 255), Color3.fromRGB(255, 200, 110)
local GONE = Vector3.new(0, -9, 0) -- where soil goes that has been dug away

local HINT = {
	touch = "Tap left or right! Run from the mole",
	mouse = "Press A or D! Run from the mole",
	gamepad = "Push left or right! Run from the mole",
	good = { "m:seeds", "m:quartz" },
	bad = { "m:pebbles" },
	counts = true,
}

local function at(x: number, y: number, depth: number): Vector3
	return ORIGIN + Vector3.new(x, y, -depth)
end

local function build(stage: Stage.Stage, first: Logic.State): Stage.Scene<Logic.State>
	local folder = stage.folder
	local slices: { Slice } = {}
	for i = 1, SLICES do
		local piece = Models.slice(i, Config.column)
		piece.model.Parent = folder
		slices[i] = { piece = piece, index = -99, dug = { false, false, false } }
	end
	local rig = Fighters.soldier("soldier", stage.mine, SIZE)
	Stage.paint(rig, stage.mine)
	rig.model.Parent = folder
	local mole = Models.mole()
	mole.Parent = folder
	local mark = stage.mark(5)

	local danger = Ui.bar(Theme.level.ok, {
		Name = "Mole",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(420, 34),
		Parent = stage.hud,
	}, 24)

	local free: { [string]: { Model } } = {}
	local shown: { [number]: Shown } = {}
	local frame, x, depth, lead = 0, 0, 0, first.lead / STUD
	local wasX, wasDepth, wasLead = 0, 0, lead
	local bumpAt, level, alarmed = -9, -1, false

	local function listen(what: string, column: number, y: number, detail: string)
		local spot = at((column - 2) * Config.column, 2, y / STUD)
		if what == "seed" then
			stage.say(spot + Vector3.new(0, 3, 0), `+{Config.seed}`, SEED)
			Particles.burst("spark", spot, SEED, 5, 1)
			Bridge.sound:Fire("coin")
		elseif what == "gem" then
			stage.say(spot + Vector3.new(0, 3, 0), `+{Config.gem}`, BLUE)
			Particles.burst("spark", spot, BLUE, 14, 1.3)
			Bridge.sound:Fire("collect")
		elseif what == "hop" then
			Bridge.sound:Fire("travel", 1.8)
		elseif what == "bump" then
			bumpAt = stage.time
			stage.jolt(0.8)
			stage.crumbs(spot, if detail == "rock" then Color3.fromRGB(160, 164, 182) else SEED, 9, 0.9, 11)
			stage.say(spot + Vector3.new(0, 4, 0), "Ouch!", Theme.bad)
			Bridge.sound:Fire("slam", 1.3)
		elseif what == "caught" then
			stage.banner("The mole got you!", `You dug {depth // Config.depth} deep`)
			stage.jolt(1)
			Bridge.sound:Fire("roar", 1.4)
		elseif what == "bottom" then
			stage.banner("TREASURE!", "You reached the very bottom!")
			Bridge.sound:Fire("capture")
			for n = 0, 4 do
				stage.crumbs(at((n - 2) * 5, 5, depth + 8), if n % 2 == 0 then BLUE else SEED, 6, 0.9, 13)
			end
		end
	end

	-- Slice number n lies between n * PIECE and the next; the same model comes back every SLICES pieces.
	local function ground(s: Logic.State)
		local from = math.floor((depth - BEHIND) / PIECE)
		for n = from, from + SLICES - 1 do
			local slice = slices[n % SLICES + 1]
			if slice.index ~= n then
				slice.index = n
				for i, dug in slice.dug do
					if dug then
						slice.piece.soil[i].Position -= GONE
						slice.dug[i] = false
					end
				end
				slice.piece.model:PivotTo(CFrame.new(at(0, 0, n * PIECE)))
				-- the first few are open already: that is where she came in
				if n < 0 then
					slice.dug[2] = true
					slice.piece.soil[2].Position += GONE
				end
			end
		end
		local column = math.clamp(math.floor(x / Config.column + 0.5) + 2, 1, 3)
		local slice = slices[(depth + 1.5) // PIECE % SLICES + 1]
		if not slice.dug[column] and s.tick > 0 then
			slice.dug[column] = true
			slice.piece.soil[column].Position += GONE
			stage.crumbs(at(x, 1.5, depth + 3), SOIL, 4, 0.8, 9)
			Bridge.sound:Fire("dig")
		end
	end

	local function put(id: number, kind: string, cf: CFrame)
		if not shown[id] then
			local model = if free[kind] and #free[kind] > 0
				then table.remove(free[kind]) :: Model
				else Models.thing(kind)
			model.Parent = folder
			shown[id] = { model = model, kind = kind, seen = 0 }
		end
		local one = shown[id]
		one.seen = frame
		one.model:PivotTo(cf)
	end

	local function things(s: Logic.State)
		local spin = stage.time * 3
		for n = math.max(1, s.next - 4), #s.rows do
			local row = s.rows[n]
			local y = row.y / STUD
			if y > depth + AHEAD then
				break
			elseif y < depth - 4 then
				continue -- behind her it would only stand in the picture
			end
			for column, cell in row.cells do
				if cell ~= "" then
					local spot = at((column - 2) * Config.column, if cell == "rock" then 0.8 else 3.6, y)
					put(
						n * 4 + column,
						cell,
						CFrame.new(spot)
							* if cell == "rock" then CFrame.identity else CFrame.Angles(0, spin, 0)
					)
				end
			end
			if row.worm > 0 and not row.met then
				local column = Logic.worm(row, s.tick)
				local hop = math.abs(math.sin(stage.time * 6)) * 0.7
				put(n * 4, "worm", CFrame.new(at((column - 2) * Config.column, 1.2 + hop, y)))
			end
		end
		for id, one in shown do
			if one.seen ~= frame then
				shown[id] = nil
				one.model:PivotTo(PARK)
				free[one.kind] = free[one.kind] or {}
				table.insert(free[one.kind], one.model)
			end
		end
	end

	local function draw(s: Logic.State, alpha: number, dt: number)
		frame += 1
		local time = stage.time
		x = wasX + (s.x / STUD - wasX) * alpha
		depth = wasDepth + (s.depth / STUD - wasDepth) * alpha
		lead = wasLead + (s.lead / STUD - wasLead) * alpha
		ground(s)
		things(s)
		local done = Logic.done(s)
		local speed = if s.tick == 0 or done then 0 else s.speed / STUD * TICKS
		local turn = math.clamp(((s.column - 2) * Config.column - x) * 0.12, -0.7, 0.7)
		rig.at = CFrame.new(at(x, 0.1, depth)) * CFrame.Angles(0, -turn, 0)
		local hurt = time - bumpAt
		if s.over == "bottom" then
			Fighters.pose(rig, "cheer", time, 0)
		elseif hurt < rig.time.hurt then
			Fighters.pose(rig, "hurt", hurt, 0)
		else
			Fighters.pose(rig, if speed > 0.5 then "walk" else "idle", time, speed)
		end
		Fighters.flash(rig, if s.stun > 0 and math.floor(time * 12) % 2 == 0 then Theme.white else nil)
		mark.at(at(x, 0, depth))

		-- the nose of the mole is six studs before its middle
		local wobble = if Motion.still() then 0 else math.sin(time * 14)
		mole:PivotTo(
			CFrame.new(at(x * math.clamp(1 - lead / 30, 0, 1), math.abs(wobble) * 0.6, depth - lead - 7))
				* CFrame.Angles(0, wobble * 0.08, wobble * 0.05)
		)
		if frame % 6 == 0 and dt > 0 and lead < 18 and not stage.plain then
			Particles.burst("dust", at(0, 1.5, depth - lead), SOIL, 3, 2.4)
		end

		local share = math.ceil(s.lead / STUD / Config.mole.most * 20) / 20
		if share ~= level then
			level = share
			local close = share < 0.4
			danger.set(share, if close then "Mole! Watch out!" else "The mole is far away")
			danger.setColor(
				if close then Theme.level.full elseif share < 0.7 then Theme.level.near else Theme.level.ok
			)
			if close and not alarmed and not done then
				Bridge.sound:Fire("alarm", 1.2)
			end
			alarmed = close
		end
	end

	return {
		keep = function(s)
			wasX, wasDepth, wasLead = s.x / STUD, s.depth / STUD, s.lead / STUD
		end,
		listen = listen,
		draw = draw,
		camera = function(wide)
			local focus = at(x * 0.35, 0, depth + 17)
			return CFrame.lookAt(at(x * 0.35, 27 * wide, depth - 23 * wide), focus), at(0, 0, depth + 10)
		end,
		fov = function()
			return 54
		end,
	}
end

local Game = {}
function Game.start(run: Host.Run, host: Host.Host): Host.Playing
	return Stage.run(run, host, Logic :: any, "lanes", HINT, build)
end
return Game
