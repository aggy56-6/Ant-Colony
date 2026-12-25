--!strict
-- The Ant Games at the ant mound. Who may play what and when, for every game there; the runs of the small ones, played
-- again here from the inputs (never faster than the clock), and the prize wheel they earn. The fight of Last Ant
-- Standing is TrialService's, which asks here for its place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local Minigames = require(Shared.Config.Minigames)
local Shop = require(Shared.Config.Shop)
local Territories = require(Shared.Config.Territories)
local Economy = require(Shared.Logic.Economy)
local Wheel = require(Shared.Logic.Wheel)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bus = require(Server.Bus)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local HourlyService = require(script.Parent.HourlyService)
local MonetizationService = require(script.Parent.MonetizationService)
type Colony = ColonyService.Colony

-- What every file in Logic/Games returns
type Logic = {
	new: (seed: number, entry: any?) -> any,
	step: (state: any, input: number) -> boolean,
	score: (state: any) -> number,
	done: (state: any) -> boolean,
}
-- What a finished run brought, for the result card
export type Outcome = {
	game: string,
	score: number,
	tier: number, -- 0 = nothing was done: no wheel
	record: boolean,
	unused: boolean, -- left before the first tick: the game is still ready
	spin: Types.WheelSpin?, -- what the wheel shows, and where it stops
}
type Run = {
	id: string,
	game: Minigames.Game,
	logic: Logic,
	state: any,
	played: number, -- inputs so far
	budget: number, -- ticks it may play now
	budgetAt: number,
	heardAt: number,
	movedAt: number,
}
type Visit = { over: () -> (), free: () -> () }

local LATE = 5 * Minigames.TICKS -- a game that never says it is done ends this long after its time

local MinigameService = {}
local random = Random.new()
local visits: { [Colony]: Visit } = {}
local runs: { [Colony]: Run } = {}
local last: { [Colony]: { id: string, outcome: Outcome } } = {}
local serial = 0
local logics: { [string]: Logic } = {}
for _, module in Shared.Logic.Games:GetChildren() do
	logics[module.Name] = (require :: any)(module)
end

local function roll(): number
	return random:NextNumber()
end

---------------------------------------------------------------- a place at the mound, for every game

-- Holds the avatar where it stands, so that nothing can push it about. Its death or a reset ends the run.
local function hold(colony: Colony, character: Model, over: () -> ()): (() -> ())?
	local root = (character:FindFirstChild("HumanoidRootPart") :: any) :: BasePart?
	local humanoid = (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	root.Anchored = true
	local died = humanoid.Died:Connect(over)
	local going = colony.player.CharacterRemoving:Connect(over)
	return function()
		died:Disconnect()
		going:Disconnect()
		root.Anchored = false
	end
end

-- Takes a player into a game; `over` ends it from outside. Returns why not, if it can't be.
function MinigameService.enter(colony: Colony, id: string, over: () -> ()): string?
	if HourlyService.learning(colony) then
		return "Finish your first lessons, then come back and play!"
	end
	local before = visits[colony]
	if before then
		before.over() -- whatever the device forgot about
	end
	if not Minigames.unlocked(colony.data :: any) then
		return `Reach {Minigames.POWER} Power to play! Build more barracks`
	elseif Minigames.locked(Minigames.byId[id], colony.data.queens.owned) then
		return "You need a queen to play this"
	end
	local wait = Minigames.readyAt(colony.data.minigames.ready, id) - Clock.now()
	if wait > 0 then
		return `Ready again in {Format.time(wait)}`
	end
	local character = colony.player.Character
	if
		not character
		or (character:GetPivot().Position - Territories.MOUND.Position).Magnitude > Minigames.DOOR
	then
		return "Come to the ant mound beside the Night Market"
	end
	local free = hold(colony, character, over)
	if not free then
		return "Get back on your feet first"
	end
	visits[colony] = { over = over, free = free }
	return nil
end

-- From now on the run counts, wherever the player goes.
function MinigameService.count(colony: Colony, id: string)
	colony:set({ "minigames", "ready", id }, Clock.now() + Minigames.byId[id].cooldown)
end

function MinigameService.leave(colony: Colony)
	local visit = visits[colony]
	if visit then
		visits[colony] = nil
		visit.free()
	end
end

-- For developers and tests: every game can be played now.
function MinigameService.rest(colony: Colony)
	if not Minigames.unlocked(colony.data :: any) then
		colony:set({ "stats", "power" }, Minigames.POWER)
	end
	colony:set({ "minigames", "ready" }, {})
end

---------------------------------------------------------------- the wheel

local function day(): number
	return Clock.now() // 86400
end
local function wonToday(colony: Colony): number
	local mine = colony.data.minigames
	return if mine.day == day() then mine.today else 0
end

-- Hands over what was drawn. The colony may have changed since: a building it has no more room for is sold for it, and
-- so are goods that do not fit.
local function pay(colony: Colony): { Types.WheelSlice }?
	local spin = colony.data.minigames.spin
	if not spin then
		return nil
	end
	colony:set({ "minigames", "spin" }, nil) -- first, so that nothing can pay it twice
	local slice = spin.slices[spin.index]
	local given: { Types.WheelSlice } = {}
	local function sugar(amount: number)
		if amount > 0 then
			colony:give("sugar", amount)
			table.insert(given, { kind = "sugar", chance = slice.chance, amount = amount })
		end
	end
	local id = slice.id or ""
	if slice.kind == "sugar" then
		sugar(slice.amount)
	elseif slice.kind == "amber" then
		colony:set({ "minigames", "today" }, wonToday(colony) + slice.amount)
		colony:set({ "minigames", "day" }, day())
		colony:give("amber", slice.amount)
		table.insert(given, slice)
	elseif slice.kind == "boost" then
		MonetizationService.addBoost(colony, id, slice.amount)
		table.insert(given, slice)
	elseif slice.kind == "goods" and Materials.byId[id] then
		local moved = math.floor(BuildingService.addMaterial(colony, id, slice.amount, true))
		if moved > 0 then
			table.insert(given, { kind = "goods", chance = slice.chance, amount = moved, id = id })
		end
		sugar(Economy.saleValue(id, slice.amount - moved, 1, colony.data.derived.incomeMult))
	elseif slice.kind == "building" and Buildings.byId[id] then -- it may have left the game since it was won
		local def = Buildings.get(id)
		if Economy.room(colony.data, def) >= 1 then
			BuildingService.addItem(colony, id, 1, true)
			table.insert(given, slice)
		else
			sugar(math.floor(def.cost * Game.SELL_BACK))
		end
	end
	Bus.metric:Fire(colony, "wheel", 1, slice.kind)
	return given
end

-- What was given, in words.
local function describe(given: { Types.WheelSlice }): string
	local words: { string } = {}
	for _, slice in given do
		local id = slice.id or ""
		if slice.kind == "sugar" then
			table.insert(words, `{Format.short(slice.amount)} Sugar`)
		elseif slice.kind == "amber" then
			table.insert(words, `{slice.amount} Amber`)
		elseif slice.kind == "goods" then
			table.insert(words, `{Format.short(slice.amount)} {Materials.byId[id].name}`)
		elseif slice.kind == "building" then
			table.insert(words, Buildings.get(id).name)
		else
			for _, boost in Shop.boosts do
				if boost.key == id then
					table.insert(words, boost.name)
				end
			end
		end
	end
	return table.concat(words, " and ")
end

-- A spin nobody pressed the button for: the connection was lost, or the player went on to the next game.
local function payForgotten(colony: Colony)
	local given = pay(colony)
	if given and #given > 0 then
		colony:toast("reward", `Your prize from the Ant Games: {describe(given)}!`)
	end
end
MinigameService.settlePrize = payForgotten

---------------------------------------------------------------- the end of a run

local function settle(colony: Colony, run: Run): Outcome
	local id = run.game.id
	local mine = colony.data.minigames
	local score = run.logic.score(run.state)
	local best = mine.best[id] or 0
	local outcome: Outcome = {
		game = id,
		score = score,
		tier = 0,
		record = score > best,
		unused = run.played == 0,
	}
	if outcome.unused then
		return outcome
	end
	if outcome.record then
		colony:set({ "minigames", "best", id }, score)
	end
	outcome.tier = Minigames.tier(run.game, score)
	if outcome.tier > 0 then
		payForgotten(colony)
		local left = Minigames.AMBER_PER_DAY - wonToday(colony)
		local slices = Wheel.slices(colony.data, outcome.tier, left, roll)
		outcome.spin = { game = id, tier = outcome.tier, slices = slices, index = Wheel.draw(slices, roll) }
		colony:set({ "minigames", "spin" }, outcome.spin)
	end
	Bus.metric:Fire(colony, "game", 1, id)
	return outcome
end

local function finish(colony: Colony): Outcome?
	local run = runs[colony]
	if not run then
		return nil
	end
	runs[colony] = nil -- first, so that nothing can settle it twice
	MinigameService.leave(colony)
	local outcome = settle(colony, run)
	last[colony] = { id = run.id, outcome = outcome }
	return outcome
end

---------------------------------------------------------------- playing

local function start(colony: Colony, id: string): (boolean, any?)
	local row, logic = Minigames.byId[id], logics[id]
	if not row or not logic then
		return false, "There is no such game"
	end
	local problem = MinigameService.enter(colony, id, function()
		finish(colony)
	end)
	if problem then
		return false, problem
	end
	payForgotten(colony)
	serial += 1
	local seed = random:NextInteger(1, 2 ^ 30)
	local now = os.clock()
	runs[colony] = {
		id = "g" .. serial,
		game = row,
		logic = logic,
		state = logic.new(seed),
		played = 0,
		budget = Minigames.AHEAD,
		budgetAt = now,
		heardAt = now,
		movedAt = now,
	}
	return true, { id = "g" .. serial, seed = seed }
end

-- Inputs from number `from` on. Answers with how many have counted; the others may be sent again.
local function moves(colony: Colony, id: string, from: number, bytes: buffer): (boolean, any?)
	local run = runs[colony]
	if not run or run.id ~= id then
		local before = last[colony]
		if before and before.id == id then
			return true, { played = 0, outcome = before.outcome }
		end
		return false, "That run is over"
	end
	local now = os.clock()
	run.budget = math.min(Minigames.BACKLOG, run.budget + (now - run.budgetAt) * Minigames.TICKS)
	run.budgetAt, run.heardAt = now, now
	local over = false
	if from <= run.played and buffer.len(bytes) > 0 then
		run.movedAt = now
		for i = run.played - from, buffer.len(bytes) - 1 do
			if run.budget < 1 then
				break
			elseif not run.logic.step(run.state, buffer.readu8(bytes, i)) then
				over = true -- no device of ours sends this
				break
			end
			if run.played == 0 then
				MinigameService.count(colony, run.game.id)
			end
			run.played += 1
			run.budget -= 1
			if run.logic.done(run.state) or run.played >= run.game.seconds * Minigames.TICKS + LATE then
				over = true
				break
			end
		end
	end
	if over then
		return true, { played = run.played, outcome = finish(colony) }
	end
	return true, { played = run.played }
end

-- True while the player is inside any of the games, Last Ant Standing included.
function MinigameService.playing(colony: Colony): boolean
	return visits[colony] ~= nil
end

-- The run a colony is in, if any.
function MinigameService.peek(colony: Colony): Run?
	return runs[colony]
end

function MinigameService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for colony, run in table.clone(runs) do
				if now - run.heardAt > Minigames.SILENCE or now - run.movedAt > Minigames.PAUSE then
					finish(colony)
				end
			end
		end
	end)
	Bus.ready:Connect(payForgotten)
	Bus.leaving:Connect(function(colony: Colony)
		local visit = visits[colony]
		if visit then
			visit.over()
		end
		last[colony] = nil
	end)
	ColonyService.handle("GameStart", start)
	ColonyService.handle("GameMoves", moves)
	ColonyService.handle("GameStop", function(colony, id)
		local run, before = runs[colony], last[colony]
		if run and run.id == id then
			return true, finish(colony)
		elseif before and before.id == id then
			return true, before.outcome
		end
		return false, "That run is over"
	end)
	ColonyService.handle("SpinWheel", function(colony)
		local given = pay(colony)
		if not given then
			return false, "Play a game to earn a spin"
		end
		return true, given
	end)
end
return MinigameService
