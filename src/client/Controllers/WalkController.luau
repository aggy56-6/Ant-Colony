--!strict
-- Offers the walkthroughs in Config/Walkthroughs, one at a time, at a quiet moment when the player needs them: an
-- invitation that starts by itself, then the steps. Once on, nothing breaks a lesson off: under a film or an Ant Game it
-- is hidden, fights and news leave it alone. When it has to wait for long, it sleeps, and asks before it goes on; so it
-- does after a new visit. Starts any of them for the Help page and the goals (Bridge.walk).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Settings = require(Shared.Config.Settings)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local Escort = require(Client.Escort)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)

local THINK = 0.5 -- seconds between two looks
local CALM = 2 -- nothing else may have been going on for so long
local OPENING = 1.5 -- seconds a window gets to close after "Show me!" on the Help page
local WAKE = 15 -- seconds of peace after one lesson before a sleeping one asks to go on
type Walk = Walkthroughs.Walk

local WalkController = {}
local on: Walk? = nil -- the one that has begun
local last = 0 -- its last step that is done for good
local asleep: Walk?, sleptAt = nil, 0 -- the one that waits for something, and
local sleptLast = 0 -- how far it was
local nextAt, urgentAt, quietAt = math.huge, 0, 0
local offeredAt: { [string]: number } = {}
local asked: Walk? = nil -- chosen on the Help page

local function look(): Walkthroughs.Look?
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	local slot = Facts.slotOf(State.world, id)
	return if slot
		then {
			me = State.me,
			world = State.world,
			slot = slot,
			id = id,
			met = Facts.met(State.me),
			now = Clock.now(),
		}
		else nil
end

-- What is told to the server is noted here at once, so that nothing is offered again while it travels.
local notes: { [string]: string } = {}
local function save(setting: string, value: string)
	notes[setting] = value
	Actions.setting(setting, value)
end
local function note(setting: string, walk: Walk)
	if not notes[setting]:find(walk.code, 1, true) then
		save(setting, notes[setting] .. walk.code)
	end
end
local function keep()
	save(
		Walkthroughs.NOW,
		if on then Walkthroughs.note(on, last) else Walkthroughs.note(asleep, sleptLast, true)
	)
end
local function begin(walk: Walk, from: number?)
	on, last = walk, from or 0
	if asleep == walk then
		asleep = nil
	end
	keep()
	if last == 0 then
		Bridge.track:Fire("walk", `{walk.id} started 0`)
	end
end
-- It is over for now, and the next one has to wait its turn.
local function rest(walk: Walk)
	on = nil
	if asleep == walk then
		asleep = nil
	end
	keep()
	nextAt = os.clock() + Walkthroughs.GAP
	urgentAt = os.clock() + Walkthroughs.URGENT
	offeredAt[walk.id] = os.clock()
end
-- Nothing to do in it now: others may have their turn, and it asks to go on when it can.
local function sleep(walk: Walk)
	on, asleep, sleptLast, sleptAt = nil, walk, last, os.clock()
	nextAt = math.max(nextAt, os.clock() + Walkthroughs.GAP)
	keep()
end
local function finish(walk: Walk)
	Bridge.track:Fire("walk", `{walk.id} finished {#walk.steps}`)
	note(Walkthroughs.DONE, walk)
	rest(walk)
end
-- "Later" works once: whoever says it twice knows where Help is. "Stop" (`forGood`) works at once: from then on what the
-- lesson was about opens its window, see Walkthroughs.known.
local function putOff(walk: Walk, forGood: boolean?)
	Bridge.track:Fire("walk", `{walk.id} put_off {if on == walk then last else 0}`)
	note(
		if forGood or notes[Walkthroughs.PUT_OFF]:find(walk.code, 1, true)
			then Walkthroughs.DONE
			else Walkthroughs.PUT_OFF,
		walk
	)
	rest(walk)
end

---------------------------------------------------------------- showing it

-- The step as the card wants it.
local function draw(walk: Walk, i: number, l: Walkthroughs.Look): Facts.Step
	local s = walk.steps[i]
	return {
		key = `{walk.id}_{s.key}`,
		part = i,
		text = Walkthroughs.read(s.text, l),
		inside = if s.inside then Walkthroughs.read(s.inside, l) else nil,
		icon = s.icon,
		action = s.action,
		open = s.open,
		tab = s.tab,
		detail = if s.detail then s.detail(l) else nil,
		point = s.point,
		press = if s.press then s.press(l) else nil,
		buy = if s.buy then s.buy(l) else nil,
		place = if s.place then s.place(l) else nil,
		building = if s.building then s.building(l) else nil,
		lead = if s.lead then s.lead(l) else nil,
		radius = s.radius,
		deed = if s.deed then Walkthroughs.read(s.deed, l) else nil,
		soft = s.wait ~= nil,
		goal = walk.goal,
	}
end

local function near(at: Vector3, radius: number): boolean
	local character = (Players.LocalPlayer :: Player).Character
	local off = if character then character:GetPivot().Position - at else Vector3.one * 1e4
	return Vector3.new(off.X, 0, off.Z).Magnitude < radius
end

type Opening = "invite" | "resume" | "go" -- does it ask first, and what
-- Runs `walk` until it is over, put off or asleep.
local function run(walk: Walk, opening: Opening)
	local began = os.clock()
	local over = false
	local stepKey, stepAt = "", os.clock()
	local awayAt: number? = nil
	local first = look()
	if not first then
		return
	end
	Calm.guided = true
	Escort.run(first.slot, {
		parts = #walk.steps,
		leaving = { if opening == "go" then "Stop" else "Later" },
		walk = true,
		paused = function()
			return Calm.away
		end,
		step = function()
			local l = look()
			local now = os.clock()
			if over or asked or not l then
				return nil
			elseif Calm.beaten and walk.id == "outpost" then
				over = true
				rest(walk) -- WarController asks what to do now; it can be offered again
				return nil
			elseif Calm.away then
				awayAt = awayAt or now
				if opening ~= "go" then
					return nil -- it has not begun: it can come another time
				end
			elseif awayAt then
				local gone = now - awayAt
				awayAt = nil
				stepAt += gone
				if gone > Walkthroughs.AWAY then
					sleep(walk)
					over = true
					return nil
				end
			end
			if opening ~= "go" then
				local left = math.ceil(Walkthroughs.INVITE - (now - began))
				if Calm.covered(true) then
					offeredAt[walk.id] = nil -- a window is open now: the invitation comes again after it
					over = true
					nextAt = math.max(nextAt, now + Walkthroughs.INVITE)
					return nil
				elseif left > 0 then
					return {
						key = "invite",
						part = 0,
						icon = walk.icon,
						text = if opening == "invite"
							then Walkthroughs.read(walk.why, l)
							else "You can go on now. Shall we?",
						action = if opening == "invite" then `Show me! {left}` else "Go on!",
						soft = true,
						goal = walk.goal,
					}
				elseif opening == "resume" then
					over = true
					putOff(walk) -- no answer is an answer
					return nil
				end
				opening = "go"
				begin(walk)
			end
			local i = Walkthroughs.at(walk, l, last)
			if not i then
				over = true
				finish(walk)
				return nil
			end
			-- what was done for good before this step stays done, whatever happens to it later
			for n = i - 1, last + 1, -1 do
				if walk.steps[n].once then
					last = n
					keep()
					break
				end
			end
			local s = walk.steps[i]
			local waiting = if s.wait then s.wait(l) else 0
			if s.key ~= stepKey then
				stepKey, stepAt = s.key, now
			elseif s.wait and waiting > Walkthroughs.SHORT and now - stepAt > Walkthroughs.CARD then
				over = true
				sleep(walk)
				return nil
			elseif not Calm.away and not s.leave and now - stepAt > Walkthroughs.STALL then
				over = true
				putOff(walk) -- whatever it is, it does not work out today
				return nil
			end
			local step = draw(walk, i, l)
			if s.lead and not s.done and step.lead and near(step.lead, s.radius or 26) then
				last = i
				keep()
			end
			return step
		end,
		leave = function()
			over = true
			putOff(walk, on == walk)
		end,
		learn = function(step: Facts.Step)
			if step.key == "invite" then
				if opening ~= "go" then
					begin(walk, if opening == "resume" then sleptLast else 0)
					opening = "go"
				end
				return
			end
			for i, s in walk.steps do
				if `{walk.id}_{s.key}` == step.key then
					if s.watch then
						Bridge.watch:Fire(nil)
					elseif s.leave then
						over = true
						sleep(walk)
					elseif i > last then
						if not (s.send and s.done) then
							last = i
							keep()
						end
						if s.send then
							Actions.send(nil, function()
								if s.done then
									Bridge.sound:Fire("granary") -- the only thing a lesson gives
								else
									Bridge.sound:Fire("travel")
								end
							end, table.unpack(s.send))
						end
					end
				end
			end
		end,
		cheer = function()
			return nil
		end,
	})
	if on == walk and not asked then
		sleep(walk)
	end
	Calm.guided = false
	quietAt = os.clock()
end

---------------------------------------------------------------- when

-- The one to offer now, if there is one.
local function pick(l: Walkthroughs.Look): Walk?
	local now = os.clock()
	for _, walk in Walkthroughs.list do
		if
			walk == asleep
			or now < (if walk.first and next(offeredAt) == nil
				then 0
				elseif walk.urgent then urgentAt
				else nextAt)
			or notes[Walkthroughs.DONE]:find(walk.code, 1, true)
		then
			continue
		elseif
			offeredAt[walk.id]
			and now - offeredAt[walk.id] < Walkthroughs.LATER
			and Walkthroughs.putOff(l.me, walk)
		then
			continue
		elseif Calm.quiet(walk.fight) and walk.ready(l) then
			return walk
		end
	end
	return nil
end

-- Whether the sleeping one has something to do again.
local function awake(walk: Walk, l: Walkthroughs.Look): boolean
	local i = Walkthroughs.at(walk, l, sleptLast)
	local s = if i then walk.steps[i] else nil
	return s == nil or not s.leave and (s.wait == nil or s.wait(l) <= 0)
end

local function think()
	local l = look()
	local now = os.clock()
	if not l or Calm.learning() then
		return
	elseif Calm.guided then
		quietAt = now + WAKE -- a lesson of the war: no other one right after it
		return
	elseif nextAt == math.huge then
		nextAt, urgentAt = now + Walkthroughs.FIRST, now + Walkthroughs.URGENT
	end
	local wanted = asked
	if wanted then
		asked = nil
		Bridge.open:Fire(nil)
		Bridge.cancel:Fire()
		Calm.guided = true
		task.wait(OPENING)
		begin(wanted)
		run(wanted, "go")
		return
	elseif not Calm.quiet(true) then
		quietAt = now
		return
	elseif now - quietAt < CALM then
		return
	end
	local walk = asleep
	local new = if State.me.settings.tips ~= false then pick(l) else nil
	if
		walk
		and not (new and new.urgent)
		and now - sleptAt > WAKE
		and Calm.quiet(walk.fight)
		and awake(walk, l)
	then
		if Walkthroughs.at(walk, l, sleptLast) then
			Bridge.sound:Fire("invite")
			run(walk, "resume")
		else
			finish(walk) -- the player has done the rest alone
		end
	elseif new and new.first and not Walkthroughs.putOff(State.me, new) then
		offeredAt[new.id] = now
		begin(new)
		run(new, "go")
	elseif new then
		Bridge.sound:Fire("invite")
		Bridge.track:Fire("walk", `{new.id} offered 0`)
		run(new, "invite")
	end
end

function WalkController.Init()
	Bridge.walk:Connect(function(id: string)
		if not Calm.learning() then
			asked = Walkthroughs.byId[id]
		end
	end)
end

function WalkController.Start()
	for _, setting in { Walkthroughs.NOW, Walkthroughs.DONE, Walkthroughs.PUT_OFF } do
		local saved = State.me.settings[setting]
		notes[setting] = if type(saved) == "string" then saved else Settings[setting].default :: string
	end
	asleep, sleptLast = Walkthroughs.current(State.me)
	sleptAt = os.clock() + Walkthroughs.FIRST -- a moment to arrive
	while true do
		think()
		task.wait(THINK)
	end
end
return WalkController
