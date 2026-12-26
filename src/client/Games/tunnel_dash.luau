--!strict
-- Draws Tunnel Dash from behind the ant, through the cut roof: solid earth ahead of her that she bites her way into, the
-- tunnel she leaves, what is buried on the way, and the mole at her heels. Nothing leaves before the camera has passed it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Games.tunnel_dash)
local Logic = require(Shared.Logic.Games.tunnel_dash)
local Fighters = require(Shared.Models.Trial)
local Models = require(Shared.Models.Games.Tunnel)
local Kit = require(Shared.Models.Kit)
local Sky = require(Shared.Models.World.Sky)
local Bridge = require(Client.Bridge)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local Weather = require(Client.World.Weather)
local Host = require(script.Parent.Host)
local Stage = require(script.Parent.Stage)

-- `from` and `to`: what has been dug of each column, in studs of the way; nothing while `to` is not above `from`
type Slice = { piece: Models.Slice, index: number, from: { number }, to: { number }, finds: { Find } }
type Find = { model: Model, kind: string } -- `kind` with the side it was made for
type Shown = {
	model: Model,
	kind: string,
	row: Logic.Row,
	column: number,
	y: number, -- how deep it lies
	x: number,
	left: number?, -- when it was taken, or thrown out of the way
}

local STUD, TICKS = Logic.STUD, Logic.TICKS
local ORIGIN, PARK = Stage.ORIGIN, Stage.PARK
local PIECE, TOP, COLUMN = Models.PIECE, Models.TOP, Config.column
local AHEAD = 86 -- studs that are drawn; rows exist for the last 70
local HIGH, BACK, LOOK = 29, 25, 14 -- the camera: above, behind her, and what it looks at before her
local SIZE = 1.5
local NOSE = 3.7 -- studs from her middle to the earth she has her jaws in
local TAIL = 3 -- and to what she makes room for behind her when she turns into another column
local BITE = 1.1 -- she eats her way in steps, so that the earth breaks instead of sliding
local BODY = 2.2 -- half as wide as the hole she needs
local CHEW = 0.32 -- seconds a bite takes
local MARKED = 2 -- seconds of the run in which "YOU" stands over her
local GRAB = 0.22 -- seconds in which a find flies to her
local BLUE, SEED = Color3.fromRGB(120, 236, 255), Color3.fromRGB(255, 200, 110)
local STONE = Color3.fromRGB(170, 174, 192)
local DARK, WARM = Color3.fromRGB(13, 8, 9), Color3.fromRGB(255, 196, 120)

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
local function middle(column: number): number
	return (column - 2) * COLUMN
end

local function build(stage: Stage.Stage, first: Logic.State): Stage.Scene<Logic.State>
	local folder = stage.folder
	local rig = Fighters.soldier("soldier", stage.mine, SIZE)
	Stage.paint(rig, stage.mine)
	rig.time.attack = CHEW
	rig.model.Parent = folder
	local mole = Models.mole()
	mole.Parent = folder
	local mark = stage.mark(5)
	local lumps = Models.face()
	for _, lump in lumps do
		lump.Parent = folder
	end
	local dark =
		Kit.block(folder, PARK, Vector3.new(500, 260, 2), { color = DARK, shadow = false, name = "Dark" })
	local lamp = Kit.block(folder, PARK, Vector3.one, { transparency = 1, shadow = false, name = "Glow" })
	Kit.light(lamp, WARM, 38, 1.5)
	stage.trove:add(function()
		Weather.lend(nil)
	end)

	-- the dark closes in from the edges of the screen, on every device
	local shade = Instance.new("ScreenGui")
	shade.Name = "Gloom"
	shade.ResetOnSpawn = false
	shade.DisplayOrder = 24 -- under the game's own
	shade.ScreenInsets = Enum.ScreenInsets.None
	shade.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	stage.trove:add(shade)
	for i = 0, 1 do
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = i * 180
		gradient.Transparency = NumberSequence.new(0.15, 1)
		Ui.frame({
			Name = "Shade",
			Position = UDim2.fromScale(i * 0.7, 0),
			Size = UDim2.fromScale(0.3, 1),
			BackgroundColor3 = DARK,
			Parent = shade,
		}, { gradient })
	end

	local danger = Ui.bar(Theme.level.ok, {
		Name = "Mole",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(420, 34),
		Parent = stage.hud,
	}, 24)

	local slices: { Slice } = {}
	local idle: { Slice } = {}
	local free: { [string]: { Model } } = {}
	local shown: { [number]: Shown } = {}
	local nextRow, lastSlice = 1, -math.huge
	local left = Models.layer(0) -- the layer that goes out of the picture
	local x, depth, lead = 0, 0, first.lead / STUD
	local wasX, wasDepth, wasLead = 0, 0, lead
	local wide, lit = 1, 0
	local bumpAt, level, alarmed = -9, -1, false
	local bites, bitten, threwAt, dugAt, moleAt = 0, -math.huge, -9, -9, -9

	local function borrow(kind: string, make: () -> Model): Model
		local spare = free[kind]
		local model = if spare and #spare > 0 then table.remove(spare) :: Model else make()
		model.Parent = folder
		return model
	end
	local function giveBack(kind: string, model: Model)
		model:PivotTo(PARK)
		free[kind] = free[kind] or {}
		table.insert(free[kind], model)
	end
	-- Nothing behind the camera can be seen, whatever the shape of the screen: its lowest ray still points ahead.
	local function behind(): number
		return depth - BACK * wide - 1
	end

	-- Clods that fly from `spot` back past her, over the open tunnel.
	local function chunks(spot: Vector3, color: Color3, count: number, back: number)
		if stage.plain then
			count = math.ceil(count / 2)
		end
		for i = 1, count do
			local a = (bites * 0.618 + i * 0.382) % 1
			local side = (i % 2 * 2 - 1) * (2 + 7 * a)
			local size = 0.6 + 0.8 * ((a * 7) % 1)
			Movers.scatter(
				{
					shape = "block",
					size = Vector3.new(size * 1.3, size, size),
					color = Kit.shade(color, a * 0.4 - 0.24),
				},
				spot + Vector3.new(side * 0.25, a * 2, 0),
				Vector3.new(side, 7 + 7 * a, back * (0.6 + a)),
				0.55
			)
		end
	end

	local function find(column: number, y: number): Shown?
		for _, one in shown do
			if one.column == column and one.row.y == y or one.kind == "worm" and one.row.y == y then
				return one
			end
		end
		return nil
	end

	-- A rock breaks, and she climbs over what is left of it.
	local function crush(one: Shown)
		giveBack(one.kind, one.model)
		one.kind = "rubble"
		one.model = borrow("rubble", function()
			return Models.thing("rubble")
		end)
		one.model:PivotTo(CFrame.new(at(one.x, 0, one.y)))
	end

	local function listen(what: string, column: number, y: number, detail: string)
		local spot = at(middle(column), 2, y / STUD)
		if what == "seed" or what == "gem" then
			local color = if what == "gem" then BLUE else SEED
			local one = find(column, y)
			if one then
				one.left = stage.time
			end
			stage.say(
				spot + Vector3.new(0, 3, 0),
				`+{if what == "gem" then Config.gem else Config.seed}`,
				color
			)
			Particles.burst(
				"spark",
				spot,
				color,
				if what == "gem" then 14 else 5,
				if what == "gem" then 1.3 else 1
			)
			Bridge.sound:Fire(if what == "gem" then "golden" else "catch")
		elseif what == "hop" then
			Bridge.sound:Fire("jump", 1.1)
		elseif what == "bump" then
			bumpAt = stage.time
			stage.jolt(0.8)
			local one = find(column, y)
			if one and detail == "rock" then
				crush(one)
			elseif one then
				one.left = stage.time
			end
			chunks(spot, if detail == "rock" then STONE else SEED, 9, 9)
			stage.say(spot + Vector3.new(0, 4, 0), "Ouch!", Theme.bad)
			Bridge.sound:Fire("stumble")
		elseif what == "caught" then
			stage.banner("The mole got you!", `You dug {depth // Config.depth} deep`)
			stage.jolt(1)
			Bridge.sound:Fire("mole")
		elseif what == "bottom" then
			stage.banner("TREASURE!", "You reached the very bottom!")
			Bridge.sound:Fire("treasure")
			for n = 0, 4 do
				stage.crumbs(at((n - 2) * 5, 5, depth + 8), if n % 2 == 0 then BLUE else SEED, 6, 0.9, 13)
			end
		end
	end

	---------------------------------------------------------------- the earth

	-- What is left of a column in a slice: a piece before the tunnel and one after it.
	local function carve(slice: Slice, column: number)
		local piece = slice.piece
		local start = slice.index * PIECE
		local from, to = slice.from[column], slice.to[column]
		local dug = to > from
		for i, long in { if dug then from - start else 0, if dug then start + PIECE - to else PIECE } do
			local part = piece.soil[column][i]
			if long < 0.05 then
				part.Position = at(middle(column), -9, start + PIECE / 2)
			else
				part.Size = Vector3.new(COLUMN, TOP, long)
				part.Position =
					at(middle(column), TOP / 2, if i == 1 then start + long / 2 else start + PIECE - long / 2)
			end
		end
		local base = CFrame.new(at(0, 0, start))
		for _, one in piece.loose do
			if one.column == column then
				local open = dug and start + one.z > from + 1 and start + one.z < to - NOSE
				one.part.CFrame = base * (if open then one.cf else CFrame.new(0, -9, one.cf.Z))
			end
		end
		for _, one in piece.clods do
			if one.column == column and dug and one.part.Position.Y > ORIGIN.Y then
				local z = start + one.z
				if z > from - 1 and z < to + 1 then
					one.part.Position -= Vector3.new(0, 14, 0)
				end
			end
		end
	end

	local function lay(n: number)
		local spare = table.remove(idle)
		local slice: Slice = spare
			or {
				piece = Models.slice(#slices + 1, COLUMN),
				index = 0,
				from = {},
				to = {},
				finds = {},
			}
		slice.piece.model.Parent = folder
		slice.index = n
		local piece = slice.piece
		local layer = Models.layer(n * PIECE)
		piece.model:PivotTo(CFrame.new(at(0, 0, n * PIECE)))
		Models.paint(piece, layer)
		for _, one in piece.clods do
			one.part.Position =
				Vector3.new(one.part.Position.X, ORIGIN.Y + TOP - 0.15, ORIGIN.Z - n * PIECE - one.z)
		end
		for column = 1, 3 do
			-- she came in through the middle
			local open = n < 0 and column == 2
			slice.from[column], slice.to[column] =
				if open then n * PIECE else 0, if open then (n + 1) * PIECE else 0
			carve(slice, column)
		end
		for side = -1, 1, 2 do
			local turn = n * 2 + side
			for i, list in { layer.low, layer.high } do
				if i == 2 and (n * 2 + side) % 3 == 0 then
					continue
				end
				local kind = list[(n * 2 + (n // 3) + side + i) % #list + 1]
				local model = borrow(kind .. side, function()
					return Models.find(kind, side)
				end)
				local out = if i == 1 then 15.4 + turn % 3 * 0.7 else 21 + (turn * 5) % 4 * 2
				local far = 3 + (turn * 5) % 7
				model:PivotTo(
					CFrame.new(at(side * out, if i == 1 then Models.BANK else Models.CUT, n * PIECE + far))
						* CFrame.Angles(0, if i == 2 then turn * 0.9 % 1.2 - 0.6 else 0, 0)
				)
				table.insert(slice.finds, { model = model, kind = kind .. side })
			end
		end
		table.insert(slices, slice)
	end

	local function ground(s: Logic.State)
		local gone = behind()
		for i = #slices, 1, -1 do
			local slice = slices[i]
			if (slice.index + 1) * PIECE < gone then
				table.remove(slices, i)
				table.insert(idle, slice)
				for _, one in slice.finds do
					giveBack(one.kind, one.model)
				end
				table.clear(slice.finds)
			end
		end
		lastSlice = math.max(lastSlice, gone // PIECE - 1)
		local layer = Models.layer(gone)
		if layer ~= left then -- what is not found further down is not kept
			for _, list in { left.low, left.high } do
				for _, kind in list do
					local on = Models.layer(depth + AHEAD)
					if not table.find(on.low, kind) and not table.find(on.high, kind) then
						for side = -1, 1, 2 do
							local spare: { Model } = free[kind .. side] or {}
							for _, model in spare do
								model:Destroy()
							end
							free[kind .. side] = nil
						end
					end
				end
			end
			left = layer
		end
		while lastSlice < (depth + AHEAD) // PIECE do
			lastSlice += 1
			lay(lastSlice)
		end

		local soil = Models.layer(depth + NOSE).soil
		local front = math.ceil((depth + NOSE) / BITE) * BITE
		if front ~= bitten then
			bites += 1
			bitten = front
			for column = 1, 3 do
				if math.abs(x - middle(column)) < COLUMN / 2 + BODY then
					for _, slice in slices do
						local start = slice.index * PIECE
						local from, to = math.max(start, depth - TAIL), math.min(start + PIECE, front)
						if to > from then
							if slice.to[column] > slice.from[column] then
								from = math.min(from, slice.from[column])
								to = math.max(to, slice.to[column])
							end
							slice.from[column], slice.to[column] = from, to
							carve(slice, column)
						end
					end
				end
			end
			if s.tick > 0 and stage.time - threwAt > 0.07 then
				threwAt = stage.time
				chunks(at(x, 1.4, front - 0.8), soil, 3, 12)
				if bites % 2 == 0 and not stage.plain then
					Particles.burst("dust", at(x, 1.6, front - 1), Kit.shade(soil, 0.15), 2, 1.8)
				end
			end
			if s.tick > 0 and stage.time - dugAt > 0.24 then
				dugAt = stage.time
				Bridge.sound:Fire("burrow")
			end
		end
		-- the wall before her trembles under her jaws
		local shiver = if Motion.still() then 0 else math.sin(stage.time * 47) * 0.12
		Models.bite(lumps, CFrame.new(at(x + shiver, 0, front)), bites, soil)
	end

	---------------------------------------------------------------- what lies in it

	local function show(id: number, kind: string, row: Logic.Row, column: number)
		local one: Shown = {
			model = borrow(kind, function()
				return Models.thing(kind)
			end),
			kind = kind,
			row = row,
			column = column,
			y = row.y / STUD,
			x = middle(column),
			left = nil,
		}
		shown[id] = one
		one.model:PivotTo(CFrame.new(at(one.x, if kind == "rock" then 0 else TOP + 0.9, one.y)))
	end

	local function things(s: Logic.State, dt: number)
		while nextRow <= #s.rows and s.rows[nextRow].y / STUD < depth + AHEAD do
			local row = s.rows[nextRow]
			for column, cell in row.cells do
				if cell ~= "" then
					show(nextRow * 4 + column, cell, row, column)
				end
			end
			if row.worm > 0 then
				show(nextRow * 4, "worm", row, Logic.worm(row, s.tick))
			end
			nextRow += 1
		end
		local time, gone = stage.time, behind()
		for id, one in shown do
			if one.y + 4 < gone then
				shown[id] = nil
				giveBack(one.kind, one.model)
			elseif one.kind == "rock" then
				-- she has passed it and turns in behind it: her tail brings it down
				if one.row.met and one.y > depth - 5 and math.abs(x - one.x) < COLUMN / 2 + 1 then
					crush(one)
					chunks(at(one.x, 2, one.y), STONE, 5, 9)
				end
			elseif one.kind == "worm" then
				if not one.left then
					one.column = Logic.worm(one.row, s.tick)
				elseif one.column == s.column then -- she has run into it: it is flung to another column
					one.column = if s.column == 1 then 2 else s.column - 1
				end
				local far = middle(one.column) - one.x
				one.x += far * math.min(1, dt * 16)
				local hop = math.min(3, math.abs(far) * 0.6) + math.abs(math.sin(time * 6)) * 0.5
				one.model:PivotTo(CFrame.new(at(one.x, TOP - 0.4 + hop, one.y)))
			elseif one.kind == "seed" or one.kind == "gem" then
				if one.left then
					local k = (time - one.left) / GRAB
					if k >= 1 then
						shown[id] = nil
						giveBack(one.kind, one.model)
						continue
					end
					local spot = at(one.x, TOP + 0.9, one.y):Lerp(at(x, 2.6, depth + 1.6), k)
					one.model:PivotTo(
						CFrame.new(spot + Vector3.new(0, 5 * k * (1 - k), 0)) * CFrame.Angles(0, k * 9, 0)
					)
				elseif one.y < depth + 60 then
					local bob = math.sin(time * 3 + one.y) * 0.25
					one.model:PivotTo(
						CFrame.new(at(one.x, TOP + 0.9 + bob, one.y)) * CFrame.Angles(0, time * 2, 0)
					)
				end
			end
		end
	end

	---------------------------------------------------------------- a frame

	local function chase(s: Logic.State, done: boolean)
		local time = stage.time
		-- the nose of the mole is six studs before its middle
		local wobble = if Motion.still() then 0 else math.sin(time * 14)
		mole:PivotTo(
			CFrame.new(at(x * math.clamp(1 - lead / 30, 0, 1), math.abs(wobble) * 0.6, depth - lead - 7))
				* CFrame.Angles(0, wobble * 0.08, wobble * 0.05)
		)
		-- she cannot look round, so the earth tells: the closer, the more of it comes flying from behind
		if s.tick > 0 and not done and lead < 20 and time - moleAt > 0.1 + lead * 0.022 then
			moleAt = time
			local near = 1 - lead / 20
			local soil = Models.layer(depth).soil
			local spot = at(x * 0.6, 2, math.max(depth - lead, depth - 12))
			chunks(spot, soil, 2 + math.floor(near * 4), -14 - 16 * near)
			if not stage.plain then
				Particles.burst("dust", spot, soil, 3, 2.4)
			end
			stage.jolt(0.1 + 0.25 * near)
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
				Bridge.sound:Fire("rumble")
			end
			alarmed = close
		end
	end

	local function draw(s: Logic.State, alpha: number, dt: number)
		local time = stage.time
		x = wasX + (s.x / STUD - wasX) * alpha
		depth = wasDepth + (s.depth / STUD - wasDepth) * alpha
		lead = wasLead + (s.lead / STUD - wasLead) * alpha
		ground(s)
		things(s, dt)
		local done = Logic.done(s)
		local speed = if s.tick == 0 or done then 0 else s.speed / STUD * TICKS
		local digging = speed > 0.5
		local ran = s.tick / TICKS
		local turn = math.clamp((middle(s.column) - x) * 0.12, -0.7, 0.7)
		local nod = if digging and not Motion.still() then math.sin(time * 2 * math.pi / CHEW) else 0
		rig.at = CFrame.new(at(x, 0.1, depth + nod * 0.22)) * CFrame.Angles(nod * 0.05, -turn, nod * 0.06)
		local hurt = time - bumpAt
		if s.over == "bottom" then
			Fighters.pose(rig, "cheer", time, 0)
		elseif hurt < rig.time.hurt then
			Fighters.pose(rig, "hurt", hurt, 0)
		elseif digging then
			Fighters.pose(rig, "attack", time % CHEW, speed) -- her jaws never rest; the legs run on
		else
			Fighters.pose(rig, "idle", time, 0)
		end
		Fighters.flash(rig, if s.stun > 0 and math.floor(time * 12) % 2 == 0 then Theme.white else nil)
		-- only at first: later it would hide her jaws at work
		mark.at(if ran < MARKED then at(x, 0, depth) else PARK.Position)
		lamp.Position = at(x, 9, depth + 3)
		dark.Position = at(0, 0, depth + AHEAD + 1)
		chase(s, done)
	end

	return {
		keep = function(s)
			wasX, wasDepth, wasLead = s.x / STUD, s.depth / STUD, s.lead / STUD
		end,
		listen = listen,
		draw = draw,
		dim = true,
		camera = function(now)
			wide = now
			if lit ~= wide then
				lit = wide
				local function far(ahead: number): number
					return math.sqrt((HIGH * wide) ^ 2 + (BACK * wide + ahead) ^ 2)
				end
				-- what comes up at the end of the rows comes out of the dark
				Weather.lend(Sky.burrow, DARK, far(38), far(76))
			end
			local focus = at(x * 0.35, 0, depth + LOOK)
			return CFrame.lookAt(at(x * 0.35, HIGH * wide, depth - BACK * wide), focus), at(0, 0, depth + 10)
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
