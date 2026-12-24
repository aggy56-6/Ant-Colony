--!strict
-- Sends enemies to players, so that land and mound are worth guarding: war parties of wild colonies, which march from
-- their mound, and wild ants, which climb out of the ground at a place they want back. Every player has a clock of their
-- own; the Picnic and the Stump Forts have one each while a player holds them. All numbers: Config/Raids and `retake` in
-- Config/Territories. What clients show is World.raids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Bots = require(Shared.Config.Bots)
local Raids = require(Shared.Config.Raids)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Economy = require(Shared.Logic.Economy)
local Lineup = require(Shared.Logic.Lineup)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local BotService = require(script.Parent.BotService)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
local MinigameService = require(script.Parent.MinigameService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit
type Raid = {
	id: string,
	place: string,
	victim: Colony,
	sender: BotService.Sender?, -- nil = wild ants
	by: string,
	big: boolean,
	retake: Types.Retake?, -- one of the clocks of a place, not of the player
	party: { Types.Posting }?, -- wild ants that have not come up yet
	units: { Unit },
	kills: number, -- by the victim
	arrives: number,
	won: boolean, -- the flag is down; what is left of them stays for a while
	goesAt: number,
	loot: number,
}
type Watch = { nextAt: number, count: number, losses: number, last: string?, held: number? } -- one for each player
type Hold = { holder: string, attempt: number, nextAt: number, held: number? } -- one for each place that is wanted back

local STEP = 1
local SOON = 15 -- seconds until the next try when nothing fits just now
local LESSON = 300 -- seconds at most that an attack waits for its player to finish a walkthrough
local WALK_HOME = 90 -- seconds after which a party on its way home is out of sight anyway
local NOBODY = "neutral" -- how TerritoryService signs for the wild ants

local RaidService = {}
local rng = Random.new()
local sim = UnitService.sim
local raids: { Raid } = {}
local watches: { [Colony]: Watch } = {}
local holds: { [string]: Hold } = {}
local leaving: { [Unit]: number } = {}
local lastId = 0

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

---------------------------------------------------------------- who can be raided

local function ready(colony: Colony): boolean
	return colony.ready
		and Clock.now() - colony.joinedAt >= Bots.PEACE_AFTER_JOINING
		and not BotService.isCalm(colony)
end

local function against(colony: Colony): number
	local n = 0
	for _, raid in raids do
		n += if raid.victim == colony and not raid.won then 1 else 0
	end
	return n
end

local function raided(place: string): boolean
	for _, raid in raids do
		if raid.place == place then
			return true
		end
	end
	return false
end

-- One war party at a time from each wild colony.
local function idleSenders(): { BotService.Sender }
	local out = {}
	for _, sender in BotService.senders() do
		local busy = false
		for _, raid in raids do
			busy = busy or (raid.sender ~= nil and raid.sender.colony == sender.colony)
		end
		if not busy then
			table.insert(out, sender)
		end
	end
	return out
end

local function crowded(): boolean
	local n = 0
	for _, raid in raids do
		n += #raid.units
	end
	return n >= Raids.MAX_UNITS
end

---------------------------------------------------------------- beginning

local function publish(raid: Raid)
	World.set({ "raids", raid.id }, {
		place = raid.place,
		victim = raid.victim.id,
		by = raid.by,
		slot = if raid.sender then raid.sender.colony.slot else nil,
		big = raid.big,
		arrives = raid.arrives,
	})
end

local function begin(
	victim: Colony,
	place: string,
	by: string,
	big: boolean,
	sender: BotService.Sender?
): Raid
	lastId += 1
	local raid: Raid = {
		id = tostring(lastId),
		place = place,
		victim = victim,
		sender = sender,
		by = by,
		big = big,
		units = {},
		kills = 0,
		arrives = 0,
		won = false,
		goesAt = math.huge,
		loot = 0,
	}
	table.insert(raids, raid)
	return raid
end

local function isHome(place: string): boolean
	return Territories.byId[place].kind == "Home"
end

local function partyFor(
	victim: Colony,
	size: Raids.Size,
	big: boolean,
	losses: number,
	level: number
): { Types.Posting }
	local strength, air = TerritoryService.peak(victim.id)
	local extras = {}
	if big and level >= Raids.level.SIEGE then
		table.insert(extras, "bombardier")
	end
	if big and level >= Raids.level.AIR and BotService.reachesAir(victim) then
		table.insert(extras, "flying_ant")
	end
	local span = math.log(Raids.HARD_AT / Raids.EASY_AT)
	local grown = math.clamp(math.log(math.max(1, strength) / Raids.EASY_AT) / span, 0, 1)
	local most = math.round(size.count[1] + (size.count[2] - size.count[1]) * grown)
	return Lineup.party(
		Raids.parties[rng:NextInteger(1, #Raids.parties)],
		most,
		strength * Raids.share(size, strength, losses, level),
		air,
		extras
	)
end

-- A war party sets out from the mound of the colony that sends it.
local function march(raid: Raid, party: { Types.Posting })
	local sender = raid.sender :: BotService.Sender
	local from, goal = sim.zones["home_" .. sender.colony.slot], sim.zones[raid.place]
	local way = math.sqrt((from.x - goal.x) ^ 2 + (from.z - goal.z) ^ 2)
	local captain = raid.big and sender.level >= Raids.level.CAPTAIN
	for _, row in party do
		for _ = 1, row.count do
			local seat = #raid.units + 1
			local boost = (row.boost or 1) * if captain and seat == 1 then Raids.CAPTAIN_BOOST else 1
			local hp, damage = Lineup.scales(boost)
			local a, r = seat * 2.4, 4 * math.sqrt(seat)
			raid.units[seat] = UnitService.spawnRaider({
				colony = sender.colony,
				unit = row.unit,
				seat = seat,
				x = from.x + math.cos(a) * r,
				z = from.z + math.sin(a) * r,
				goal = goal,
				hpScale = hp,
				damageScale = damage,
				speed = Raids.SPEED,
				elite = captain and seat == 1,
			})
		end
	end
	raid.arrives = Clock.now() + math.max(0, way - goal.radius) / Raids.SPEED
	raid.goesAt = raid.arrives + Raids.STAY
end

-- Wild ants are announced first and come up later.
local function lurk(raid: Raid, party: { Types.Posting }, warning: number)
	raid.party = party
	raid.arrives = Clock.now() + warning
	raid.goesAt = raid.arrives + Raids.STAY
end

-- Sends the next one against a player. False when nothing fits right now.
local function strike(colony: Colony, watch: Watch, big: boolean): boolean
	local strength = TerritoryService.peak(colony.id)
	if strength <= 0 or crowded() then
		return false
	end
	local lands: { string } = {}
	for _, def in Territories.list do
		if
			World.root.territories[def.id].owner == colony.id
			and def.kind ~= "Home"
			and not Territories.kinds[def.kind].matches -- the Picnic has a clock of its own
			and not raided(def.id)
			and not TerritoryService.fought(def.id)
		then
			table.insert(lands, def.id)
		end
	end
	if #lands > 1 then -- not the same place twice in a row
		local at = table.find(lands, watch.last or "")
		if at then
			table.remove(lands, at)
		end
	end
	local senders = idleSenders()
	local home = "home_" .. colony.slot
	local homeFree = #senders > 0
		and not raided(home)
		and not World.root.territories[home].owner
		and not TerritoryService.fought(home)
	local place: string
	if homeFree and (#lands == 0 or rng:NextNumber() < Raids.MOUND) then
		place = home
	elseif #lands > 0 then
		place = lands[rng:NextInteger(1, #lands)]
	else
		return false
	end
	local sender: BotService.Sender? = nil
	local best = math.huge
	for _, row in senders do
		local plot = Territories.plotCFrame(tonumber(row.colony.slot) :: number).Position
		local score = (plot - Territories.byId[place].position).Magnitude + rng:NextNumber(0, 700)
		if score < best then
			sender, best = row, score
		end
	end
	local size = if big then Raids.big else Raids.small
	local party = partyFor(colony, size, big, watch.losses, if sender then sender.level else 1)
	local raid = begin(colony, place, if sender then sender.name else "Wild ants", big, sender)
	if sender then
		march(raid, party)
	else
		lurk(raid, party, size.warning)
	end
	if place == home then
		TerritoryService.alarm(colony.id, true)
	end
	publish(raid)
	watch.last = place
	return true
end

---------------------------------------------------------------- ending

-- Takes it off the books; whoever is still alive goes home.
local function close(raid: Raid)
	local at = table.find(raids, raid)
	if not at then
		return
	end
	table.remove(raids, at)
	World.set({ "raids", raid.id }, nil)
	if isHome(raid.place) then
		TerritoryService.alarm(raid.victim.id, false)
	end
	for _, u in raid.units do
		if u.alive and raid.sender then
			sim:order(u, nil)
			leaving[u] = Clock.now() + WALK_HOME
		elseif u.alive then
			sim:remove(u)
		end
	end
end

local function lost(raid: Raid)
	local watch = watches[raid.victim]
	if watch then
		watch.losses += 1
		watch.nextAt = Clock.now() + Raids.pause(watch.losses)
	end
	if raid.sender then
		BotService.learn(raid.sender.colony.id, Raids.level.win)
	end
end

local function beaten(raid: Raid)
	close(raid)
	if raid.won then
		return
	end
	local colony = raid.victim
	local watch, now = watches[colony], Clock.now()
	if raid.kills > 0 then
		local size = if raid.big then Raids.big else Raids.small
		local prize: Raids.Prize = if raid.retake then raid.retake.prize else size.prize
		local richer = Raids.richer(if raid.sender then raid.sender.level else 1)
		local sugar = math.floor(Economy.packSugar(colony.data, prize.floor, prize.minutes / 60) * richer)
		colony:give("sugar", sugar)
		colony:toast("reward", `You beat {raid.by}! +{Format.short(sugar)} Sugar`)
		Bus.metric:Fire(colony, "defend", 1, raid.place)
		if raid.sender then
			BotService.learn(raid.sender.colony.id, Raids.level.raid)
		end
	end
	if watch then
		watch.losses = 0
		watch.nextAt = math.max(watch.nextAt, now + Raids.REST)
	end
	local hold = holds[raid.place]
	if raid.retake and hold then
		hold.attempt += 1
	end
end

local function plunder(raid: Raid)
	local colony = raid.victim
	local worth = Economy.waitingWorth(colony.data, Clock.now())
	local most = Economy.packSugar(colony.data, 0, Raids.LOOT_MINUTES / 60)
	local share = if worth > 0 then math.min(Raids.LOOT_SHARE, most / worth) else 0
	if next(BuildingService.rob(colony, share)) then
		colony:toast("war", `{raid.by} carried off some of your goods!`)
	end
	lost(raid)
	close(raid)
end

-- A raid on a mound: who stands in its ring?
local function besiege(raid: Raid)
	local zone, victim = sim.zones[raid.place], raid.victim.id
	local raiders, defenders = 0, 0
	for _, u in sim.units do
		if u.alive and (u.x - zone.x) ^ 2 + (u.z - zone.z) ^ 2 <= zone.radius ^ 2 then
			if u.raider then
				raiders += 1
			elseif u.player and sim:friendly(victim, u.owner) then
				defenders += 1
			end
		end
	end
	if raiders == 0 or defenders > 0 then
		return
	end
	raid.loot += STEP / Raids.LOOT_TIME
	if raid.loot >= 1 then
		plunder(raid)
	else
		World.set({ "raids", raid.id, "loot" }, raid.loot)
	end
end

local function follow(raid: Raid, now: number)
	local land = World.root.territories[raid.place]
	if
		not raid.won
		and (BotService.isCalm(raid.victim) or (not isHome(raid.place) and land.owner ~= raid.victim.id))
	then
		close(raid)
		return
	end
	local party = raid.party
	if party then
		if now >= raid.arrives then
			raid.party = nil
			raid.units = TerritoryService.assault(raid.place, party)
		end
		return
	end
	for i = #raid.units, 1, -1 do
		if not raid.units[i].alive then
			table.remove(raid.units, i)
		end
	end
	if #raid.units == 0 then
		beaten(raid)
	elseif now >= raid.goesAt then
		local sender = if raid.sender then raid.sender.colony.id else NOBODY
		if raid.won or land.capturer ~= sender or land.contested then -- nearly there, they finish it
			close(raid)
		end
	elseif isHome(raid.place) then
		besiege(raid)
	end
end

---------------------------------------------------------------- the clocks

local function watch(colony: Colony, now: number)
	if not ready(colony) then
		watches[colony] = nil
		return
	end
	local row = watches[colony]
	if not row then
		row = { nextAt = now + between(Raids.FIRST), count = 0, losses = 0 }
		watches[colony] = row
	end
	if now < row.nextAt then
		return
	end
	if Walkthroughs.busy(colony.data.settings) and now - (row.held or now) < LESSON then
		row.held = row.held or now -- since when; only an attack sets it back, so nobody can hide in lessons
		row.nextAt = now + SOON
		return
	end
	local strength = TerritoryService.peak(colony.id)
	-- nobody loses anything while they are down in the mound
	if against(colony) >= (if strength >= Raids.TWO_AT then 2 else 1) or MinigameService.playing(colony) then
		row.nextAt = now + SOON
	elseif strike(colony, row, (row.count + 1) % Raids.PUSH_EVERY == 0) then
		row.count += 1
		row.held = nil
		row.nextAt = now + between(Raids.GAP)
	else
		row.nextAt = now + SOON
	end
end

local function want(def: Types.TerritoryDef, retake: Types.Retake, now: number)
	local owner = World.root.territories[def.id].owner
	local holder = if owner then ColonyService.byId(owner) else nil
	if not holder or not ready(holder) then
		holds[def.id] = nil
		return
	end
	local held: Hold? = holds[def.id]
	local hold: Hold
	if held and held.holder == holder.id then
		hold = held
	else
		hold = { holder = holder.id, attempt = 1, nextAt = now + between(retake.every) }
		holds[def.id] = hold
	end
	if now < hold.nextAt then
		return
	elseif
		raided(def.id)
		or crowded()
		or TerritoryService.fought(def.id)
		or MinigameService.playing(holder)
	then
		hold.nextAt = now + SOON
		return
	elseif Walkthroughs.busy(holder.data.settings) and now - (hold.held or now) < LESSON then
		hold.held = hold.held or now
		hold.nextAt = now + SOON
		return
	end
	hold.held = nil
	hold.nextAt = now + between(retake.every)
	local raid = begin(holder, def.id, "Wild ants", Territories.kinds[def.kind].matches ~= nil, nil)
	raid.retake = retake
	lurk(raid, TerritoryService.retakers(def.id, holder.id, hold.attempt), Raids.big.warning)
	publish(raid)
end

local function step()
	local now = Clock.now()
	for _, raid in table.clone(raids) do
		follow(raid, now)
	end
	for _, colony in ColonyService.all() do
		watch(colony, now)
	end
	for _, def in Territories.list do
		local retake = Territories.kinds[def.kind].retake
		if retake then
			want(def, retake, now)
		end
	end
	for u, by in leaving do
		if not u.alive then
			leaving[u] = nil
		elseif now >= by or (u.x - u.homeX) ^ 2 + (u.z - u.homeZ) ^ 2 < 400 then
			leaving[u] = nil
			sim:remove(u)
		end
	end
end

-- For the Studio commands: the next raid on this player, now. False when nothing fits.
function RaidService.now(colony: Colony, big: boolean): boolean
	local row: Watch = watches[colony] or { nextAt = 0, count = 0, losses = 0 }
	watches[colony] = row
	row.nextAt = Clock.now() + between(Raids.GAP)
	return strike(colony, row, big)
end

function RaidService.Init()
	Bus.territoryChanged:Connect(function(id: string, owner: string?, old: string?)
		for _, raid in table.clone(raids) do
			if raid.place ~= id or raid.won or old ~= raid.victim.id then
				continue
			end
			local by = World.root.territories[id].capturer
			if raid.sender and not owner and by == raid.sender.colony.id then
				raid.won = true
				raid.goesAt = Clock.now()
					+ Territories.kinds[Territories.byId[id].kind].captureTime
					+ Raids.KEEP
				World.set({ "raids", raid.id }, nil)
				lost(raid)
			else
				if by == NOBODY then
					lost(raid)
				end
				close(raid)
			end
		end
	end)
	UnitService.onDied(function(u, killer)
		if u.raider and killer then
			for _, raid in raids do
				if raid.victim.id == killer and table.find(raid.units, u) then
					raid.kills += 1
				end
			end
		end
	end)
	Bus.vacating:Connect(function(colony: Colony)
		for _, raid in table.clone(raids) do
			if raid.victim == colony or (raid.sender and raid.sender.colony == colony) then
				close(raid)
			end
		end
		watches[colony] = nil
	end)
end

function RaidService.Start()
	while true do
		task.wait(STEP)
		task.spawn(step) -- one failure must not end it for the rest of the server's life
	end
end
return RaidService
