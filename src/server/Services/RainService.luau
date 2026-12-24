--!strict
-- The Amber Rain (Config/Rain). The server alone decides what falls, where and when, checks every pick-up against the
-- avatar's place, and turns tokens into Amber at the end or when somebody leaves. Tokens are rows in a table here; the
-- clients draw them (World/AmberRain).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Events = require(Shared.Config.Events)
local Game = require(Shared.Config.Game)
local Rain = require(Shared.Config.Rain)
local Territories = require(Shared.Config.Territories)
local Grid = require(Shared.Logic.Grid)
local Logic = require(Shared.Logic.Rain)
local Layout = require(Shared.Models.World.Layout)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local HourlyService = require(script.Parent.HourlyService)
type Colony = ColonyService.Colony

local STEP = 0.5 -- seconds from one packet to the next
local TRIES = 8 -- spots looked at for each token
local EARLY, LATE = 0.25, 0.6 -- seconds a device's clock may be off
local JACKPOT = 3
local FLAT = Vector3.new(1, 0, 1)
local TINY = { size = { 1, 1 } } :: any -- a footprint of one tile, for Grid

type Token = Logic.Token & { by: { [string]: boolean }? } -- who has had it already, for jackpots
type Tally = { name: string, tokens: number, paid: number, allowance: number, at: number }
type Run = {
	starts: number,
	ends: number,
	goal: number,
	total: number,
	next: number, -- number of the next token
	tokens: { [number]: Token },
	taken: { number }, -- since the last packet
	owing: { [Colony]: number }, -- parts of a token still to fall for a player
	jackpots: number, -- moments that are over
	tallies: { [string]: Tally }, -- by user id, also of those who left
	changed: boolean,
}

local RainService = {}
local random = Random.new()
local run: Run? = nil
local ready: { [Colony]: boolean } = {}

-- The avatar's place on the ground, unless it is held at the mound by a game or not there at all.
local function feet(colony: Colony): Vector3?
	local character = colony.player.Character
	local root = character and (character:FindFirstChild("HumanoidRootPart") :: any) :: BasePart?
	if not root or root.Anchored then
		return nil
	end
	return root.Position * FLAT
end

local function plays(colony: Colony): boolean
	return not HourlyService.learning(colony)
end

-- Open ground, or a free tile of somebody's own land.
local function free(at: Vector3): boolean
	if math.max(math.abs(at.X), math.abs(at.Z)) > Rain.fall.yard then
		return false
	elseif not Layout.inPlot(at, 0) then
		return true
	end
	for slot = 1, Game.MAX_PLAYERS do
		local x, z = Grid.tileAt(TINY, 0, Territories.plotCFrame(slot):PointToObjectSpace(at))
		if x >= 0 and z >= 0 and x < Game.PLOT_TILES and z < Game.PLOT_TILES then
			local plot = World.root.plots[tostring(slot)]
			return not Grid.blocked(Buildings.byId, plot.land, plot.buildings, TINY, x, z, 0)
		end
	end
	return false
end

local function spot(body: Vector3, near: number, far: number): Vector3?
	for _ = 1, TRIES do
		-- evenly over the ground, not bunched up around the player
		local r = math.sqrt(random:NextNumber(near * near, far * far))
		local a = random:NextNumber(0, 2 * math.pi)
		local at = body + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if free(at) then
			return at
		end
	end
	return nil
end

local function add(r: Run, list: { Logic.Token }, at: Vector3, kind: number, time: number)
	local token: Token = { id = r.next, x = at.X, z = at.Z, at = time, kind = kind }
	r.next += 1
	r.tokens[token.id] = token
	table.insert(list, token)
end

-- One jackpot for each player, but one is enough for those who stand together: all of them can have it.
local function jackpots(r: Run, list: { Logic.Token }, bodies: { [Colony]: Vector3 }, time: number)
	local served: { Vector3 } = {}
	for _, body: Vector3 in bodies do
		local near = false
		for _, other in served do
			near = near or (other - body).Magnitude < Rain.fall.group
		end
		local at = not near and spot(body, Rain.fall.jackpotNear, Rain.fall.jackpotFar) or nil
		if at then
			table.insert(served, body)
			add(r, list, at, JACKPOT, time + Rain.kinds[JACKPOT].warn)
		end
	end
end

local function fall(r: Run, time: number)
	local wave = Logic.wave(time)
	local list: { Logic.Token } = {}
	local bodies: { [Colony]: Vector3 } = {}
	for colony in ready do
		local body = feet(colony)
		if body and plays(colony) then
			bodies[colony] = body
		end
	end
	local seen = 0
	for _, row in Rain.waves do
		local moments: { number } = row.jackpots or {}
		for _, moment in moments do
			seen += 1
			if time >= moment and seen > r.jackpots then
				r.jackpots = seen
				jackpots(r, list, bodies, time)
			end
		end
	end
	if wave and wave.rate > 0 then
		for colony, body in bodies do
			local owed = (r.owing[colony] or 0) + wave.rate * STEP
			for _ = 1, owed // 1 do
				local kind = if random:NextNumber() * 100 < Rain.kinds[2].weight * wave.big then 2 else 1
				local at = spot(body, Rain.fall.near, Rain.fall.far)
				if at then
					add(r, list, at, kind, time + Rain.kinds[kind].warn + random:NextNumber(0, STEP))
				end
			end
			r.owing[colony] = owed % 1
		end
	end
	if #list > 0 or #r.taken > 0 then
		local drops = if #list > 0 then Logic.encode(list) else nil
		local taken = if #r.taken > 0 then Logic.encodeIds(r.taken) else nil
		r.taken = {}
		for colony in ready do
			Net.fire(colony.player, "Rain", drops, taken)
		end
	end
	for id, token in r.tokens do
		if time > token.at + Rain.kinds[token.kind].life + LATE then
			r.tokens[id] = nil
		end
	end
end

---------------------------------------------------------------- what everybody sees

local function best(r: Run): { Types.RainRow }
	local rows: { Types.RainRow } = {}
	for id, tally in r.tallies do
		if tally.tokens > 0 then
			table.insert(rows, { id = id, name = tally.name, tokens = tally.tokens })
		end
	end
	table.sort(rows, function(a, b)
		return if a.tokens == b.tokens then a.id < b.id else a.tokens > b.tokens
	end)
	return table.move(rows, 1, Rain.top, 1, {})
end

local function publish(r: Run)
	r.changed = false
	World.set({ "rain" }, { goal = r.goal, total = r.total, top = best(r) })
end

---------------------------------------------------------------- Amber

-- Hands over what a colony has earned by now and has not had yet. Safe to call again, also after joining again.
local function pay(r: Run, colony: Colony): (number, number)
	local tally = r.tallies[colony.id]
	if not tally then
		return 0, 0
	end
	local own, bonus = Logic.amber(tally.tokens), Logic.bonus(tally.tokens, r.total, r.goal)
	local due = own + bonus - tally.paid
	if due > 0 then
		tally.paid += due
		colony:give("amber", due)
		Bus.metric:Fire(colony, "drop", due)
	end
	return own, bonus
end

local function finish()
	local r = run
	if not r then
		return
	end
	run = nil
	local top = best(r)
	for colony in ready do
		local tally = r.tallies[colony.id]
		if tally and tally.tokens > 0 then
			local own, bonus = pay(r, colony)
			colony:effect("rainOver", {
				tokens = tally.tokens,
				amber = own,
				bonus = bonus,
				total = r.total,
				goal = r.goal,
				top = top,
			})
		end
	end
	World.set({ "rain" }, nil)
end

local function start()
	finish()
	local event = World.root.event
	local def = Events.byId[event.id :: string]
	local players = 0
	for colony in ready do
		players += if plays(colony) then 1 else 0
	end
	local r: Run = {
		starts = event.endsAt - def.duration,
		ends = event.endsAt,
		goal = Rain.pay.goal * math.max(1, players),
		total = 0,
		next = 1,
		tokens = {},
		taken = {},
		owing = {},
		jackpots = 0,
		tallies = {},
		changed = false,
	}
	run = r
	publish(r)
	local ticks = 0
	while run == r do
		fall(r, Clock.now() - r.starts)
		ticks += 1
		if r.changed and ticks % 2 == 0 then
			publish(r)
		end
		task.wait(STEP)
	end
end

local function take(colony: Colony, packet: buffer): (boolean, any?)
	local r = run
	local body = feet(colony)
	if not r or not body or not plays(colony) then
		return false, nil
	end
	local now = Clock.now()
	local time = now - r.starts
	local tally = r.tallies[colony.id]
	if not tally then
		tally = {
			name = colony.player.DisplayName,
			tokens = 0,
			paid = 0,
			allowance = Rain.perSecond * 2,
			at = now,
		}
		r.tallies[colony.id] = tally
	end
	tally.allowance = math.min(Rain.perSecond * 2, tally.allowance + (now - tally.at) * Rain.perSecond)
	tally.at = now
	local got = 0
	for _, id in Logic.decodeIds(packet) do
		local token = r.tokens[id]
		if
			token
			and tally.allowance >= 1
			and time >= token.at - EARLY
			and time <= token.at + Rain.kinds[token.kind].life + LATE
			and (Vector3.new(token.x, 0, token.z) - body).Magnitude <= Rain.reach
		then
			if token.kind == JACKPOT then
				local by = token.by or {}
				if by[colony.id] then
					continue
				end
				by[colony.id] = true
				token.by = by
			else
				r.tokens[id] = nil
				table.insert(r.taken, id)
			end
			tally.allowance -= 1
			got += Rain.kinds[token.kind].worth
		end
	end
	if got > 0 then
		tally.tokens += got
		r.total += got
		r.changed = true
	end
	return true, tally.tokens
end

function RainService.Start()
	Bus.ready:Connect(function(colony: Colony)
		ready[colony] = true
	end)
	Bus.eventStarted:Connect(function(id: string)
		if Events.byId[id].drops then
			task.spawn(start)
		end
	end)
	Bus.eventEnded:Connect(finish)
	Bus.leaving:Connect(function(colony: Colony)
		if run then
			pay(run, colony) -- the rest, if they come back in time
		end
		if run then
			run.owing[colony] = nil
		end
		ready[colony] = nil
	end)
	ColonyService.handle("TakeRain", take)
end
return RainService
