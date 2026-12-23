--!strict
-- "Last Ant Standing": when the mound is open, the runs under way and what they pay. A player's device plays Logic/Trial
-- at once and sends its inputs; the same fight is played again here, never faster than the clock, and only this one
-- counts. When the two differ, the device gets the state from here and goes on with that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Config = require(Shared.Config.Trial)
local Territories = require(Shared.Config.Territories)
local Trial = require(Shared.Logic.Trial)
local Patch = require(Shared.Net.Patch)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local HourlyService = require(script.Parent.HourlyService)
type Colony = ColonyService.Colony

-- What a finished run brought, for the result screen
export type Outcome = {
	score: number,
	wave: number,
	kills: number,
	seconds: number,
	amber: number, -- paid for this run
	worth: number, -- what its score is worth; the rest was paid for an earlier run of this opening
	record: boolean, -- better than ever before
	full: boolean, -- the day's most has been reached
}
type Run = {
	id: string,
	state: Trial.State,
	opening: number,
	played: number, -- inputs so far
	budget: number, -- ticks it may play now
	budgetAt: number,
	heardAt: number,
	movedAt: number,
	free: () -> (), -- gives the avatar back
}

local TrialService = {}
local random = Random.new()
local runs: { [Colony]: Run } = {}
local last: { [Colony]: { id: string, outcome: Outcome } } = {}
local serial = 0
local opening = 0 -- when the mound last opened; tells one opening from the next

---------------------------------------------------------------- the end of a run

local function pay(colony: Colony, run: Run): Outcome
	local s = run.state
	local mine = colony.data.trial
	local day = Clock.now() // 86400
	local same = mine.opening == run.opening
	local paid = if same then mine.paid else 0
	local today = if mine.day == day then mine.today else 0
	local worth = Config.amber(s.score)
	local owed = math.max(0, worth - paid)
	local amber = math.min(owed, math.max(0, Config.PER_DAY - today))
	local record = s.score > mine.score
	colony:set({ "trial" }, {
		score = math.max(mine.score, s.score),
		wave = math.max(mine.wave, s.wave),
		opening = run.opening,
		paid = paid + amber,
		day = day,
		today = today + amber,
	})
	if amber > 0 then
		colony:give("amber", amber)
	end
	Bus.metric:Fire(colony, "trial", 1)
	local best = World.root.trial.best
	if run.opening == opening and s.score > 0 and (not best or s.score > best.score) then
		World.set({ "trial", "best" }, { name = colony.displayName, score = s.score, wave = s.wave })
	end
	return {
		score = s.score,
		wave = s.wave,
		kills = s.kills,
		seconds = s.tick // Config.TICKS,
		amber = amber,
		worth = worth,
		record = record,
		full = amber < owed,
	}
end

local function finish(colony: Colony): Outcome?
	local run = runs[colony]
	if not run then
		return nil
	end
	runs[colony] = nil -- first, so that nothing can pay it twice
	run.free()
	local outcome = pay(colony, run)
	last[colony] = { id = run.id, outcome = outcome }
	return outcome
end

---------------------------------------------------------------- the avatar waits at the mound

-- Holds the avatar where it stands, so that nothing can push it about. Its death or a reset ends the run.
local function hold(colony: Colony, character: Model): (() -> ())?
	local root = (character:FindFirstChild("HumanoidRootPart") :: any) :: BasePart?
	local humanoid = (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	root.Anchored = true
	local function over()
		finish(colony)
	end
	local died = humanoid.Died:Connect(over)
	local going = colony.player.CharacterRemoving:Connect(over)
	return function()
		died:Disconnect()
		going:Disconnect()
		root.Anchored = false
	end
end

---------------------------------------------------------------- playing

-- Plays what has arrived, as far as the clock allows. False when an input made no sense.
local function play(run: Run, bytes: buffer, from: number): boolean
	local s = run.state
	for i = from, buffer.len(bytes) - 1 do
		local input = buffer.readu8(bytes, i)
		local tick = input <= Trial.PICK
		if tick and run.budget < 1 then
			return true
		elseif not Trial.step(s, input) then
			return false
		end
		run.played += 1
		if tick then
			run.budget -= 1
		end
		if s.phase == "over" then
			return true
		end
	end
	return true
end

local function start(colony: Colony): (boolean, any?)
	if HourlyService.learning(colony) then
		return false, "Finish your first lessons, then come back and fight!"
	elseif not World.root.trial.open then
		return false, "The mound is closed. It opens again soon!"
	end
	finish(colony) -- whatever the device forgot about
	local character = colony.player.Character
	if
		not character
		or (character:GetPivot().Position - Territories.MOUND.Position).Magnitude > Config.DOOR
	then
		return false, "Come to the ant mound beside the Night Market"
	end
	local free = hold(colony, character)
	if not free then
		return false, "Get back on your feet first"
	end
	serial += 1
	local seed = random:NextInteger(1, 2 ^ 30)
	local now = os.clock()
	local run: Run = {
		id = tostring(serial),
		state = Trial.new(seed),
		opening = opening,
		played = 0,
		budget = Config.AHEAD,
		budgetAt = now,
		heardAt = now,
		movedAt = now,
		free = free,
	}
	runs[colony] = run
	return true, { id = run.id, seed = seed }
end

-- Inputs from number `from` on, and the mark of the device's fight after them. Answers with how many have counted.
local function moves(colony: Colony, id: string, from: number, bytes: buffer, mark: number): (boolean, any?)
	local run = runs[colony]
	if not run or run.id ~= id then
		local before = last[colony]
		if before and before.id == id then
			return true, { played = 0, outcome = before.outcome }
		end
		return false, "That run is over"
	end
	local now = os.clock()
	run.budget = math.min(Config.BACKLOG, run.budget + (now - run.budgetAt) * Config.TICKS)
	run.budgetAt, run.heardAt = now, now
	local count = buffer.len(bytes)
	-- After a lost answer the device sends some of it again.
	local fine = from <= run.played and play(run, bytes, run.played - from)
	if count > 0 then
		run.movedAt = now
	end
	if run.state.phase == "over" then
		return true, { played = run.played, outcome = finish(colony) }
	end
	local caughtUp = run.played >= from + count
	if not fine or (caughtUp and Trial.mark(run.state) ~= mark) then
		return true, { played = run.played, state = Patch.clone(run.state) }
	end
	return true, { played = run.played }
end

---------------------------------------------------------------- opening hours

-- Opens or closes the mound. Whoever is inside when it closes may finish.
function TrialService.set(open: boolean)
	if open then
		opening = Clock.now()
	end
	World.set({ "trial" }, {
		open = open,
		changesAt = Clock.now() + (if open then Config.OPEN else Config.CLOSED),
	})
end

-- The fight a colony is in, if any.
function TrialService.peek(colony: Colony): Trial.State?
	local run = runs[colony]
	return if run then run.state else nil
end

function TrialService.Start()
	World.set({ "trial" }, { open = false, changesAt = Clock.now() + Config.FIRST })
	task.spawn(function()
		while true do
			task.wait(1)
			if Clock.now() >= World.root.trial.changesAt then
				TrialService.set(not World.root.trial.open)
			end
			local now = os.clock()
			for colony, run in table.clone(runs) do
				if now - run.heardAt > Config.SILENCE or now - run.movedAt > Config.PAUSE then
					finish(colony)
				end
			end
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		finish(colony)
		last[colony] = nil
	end)
	ColonyService.handle("TrialStart", start)
	ColonyService.handle("TrialMoves", moves)
	ColonyService.handle("TrialStop", function(colony, id)
		local run, before = runs[colony], last[colony]
		if run and run.id == id then
			return true, finish(colony)
		elseif before and before.id == id then
			return true, before.outcome
		end
		return false, "That run is over"
	end)
end
return TrialService
