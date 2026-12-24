--!strict
-- Offers the walkthroughs in Config/Walkthroughs, one at a time, at a quiet moment when the player needs them: an
-- invitation that starts by itself, then the steps. Remembers what was seen, goes on after a wait or a new visit, and
-- starts any of them for the Help page and the goals (Bridge.walk).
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
local PATIENCE = 300 -- seconds a waiting one may hold up the others
type Walk = Walkthroughs.Walk

local WalkController = {}
local on: Walk? = nil -- the one that has begun
local last = 0 -- its last step that is done for good
local shown: string?, shownAt = nil, 0 -- the waiting step whose card has been read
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
	save(Walkthroughs.NOW, if on then `{on.code}{last}` else "")
end
local function begin(walk: Walk)
	on, last, shown = walk, 0, nil
	keep()
end
local function rest(walk: Walk)
	on, shown = nil, nil
	keep()
	nextAt = os.clock() + Walkthroughs.GAP
	urgentAt = os.clock() + Walkthroughs.URGENT
	offeredAt[walk.id] = os.clock()
end
local function finish(walk: Walk)
	note(Walkthroughs.DONE, walk)
	rest(walk)
end
-- "Later" works once: whoever says it twice knows where Help is.
local function putOff(walk: Walk)
	note(
		if notes[Walkthroughs.PUT_OFF]:find(walk.code, 1, true)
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
		deed = s.deed,
		soft = s.wait ~= nil,
	}
end

local function near(at: Vector3, radius: number): boolean
	local character = (Players.LocalPlayer :: Player).Character
	local off = if character then character:GetPivot().Position - at else Vector3.one * 1e4
	return Vector3.new(off.X, 0, off.Z).Magnitude < radius
end

-- Runs `walk` until it is over, put off, has to wait, or something else takes the screen.
local function run(walk: Walk, inviting: boolean)
	local began = os.clock()
	local over, finished = false, false
	local stepKey, stepAt = "", os.clock()
	local first = look()
	if not first then
		return
	end
	Calm.guided = true
	Escort.run(first.slot, {
		parts = #walk.steps,
		leaving = { if inviting then "Later" else "Stop" },
		walk = true,
		step = function()
			local l = look()
			if over or asked or not l or Calm.away or (not walk.fight and Calm.atWar()) then
				return nil
			elseif inviting then
				local left = math.ceil(Walkthroughs.INVITE - (os.clock() - began))
				if left > 0 then
					return {
						key = "invite",
						part = 0,
						icon = walk.icon,
						text = Walkthroughs.read(walk.why, l),
						action = `Show me! {left}`,
						soft = true,
					}
				end
				inviting = false
				begin(walk)
			end
			local i = Walkthroughs.at(walk, l, last)
			if not i then
				over, finished = true, true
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
			if s.key ~= stepKey then
				stepKey, stepAt = s.key, os.clock()
			elseif s.wait and os.clock() - stepAt > s.wait then
				shown, shownAt = s.key, os.clock()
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
			putOff(walk)
		end,
		learn = function(step: Facts.Step)
			if inviting then
				inviting = false
				begin(walk)
				return
			end
			for i, s in walk.steps do
				if `{walk.id}_{s.key}` == step.key then
					if s.leave then
						over = true
						rest(walk)
					elseif i > last then
						last = i
						keep()
					end
				end
			end
		end,
		cheer = function(old: Facts.Step, new: Facts.Step?)
			if finished and not new then
				return "Well done!", true
			elseif not new or new.part <= old.part or old.key == "invite" or old.action then
				return nil
			end
			return "Nice!"
		end,
	})
	Calm.guided = false
	quietAt = os.clock()
end

---------------------------------------------------------------- when

-- The one to offer now, if there is one.
local function pick(l: Walkthroughs.Look): Walk?
	local now = os.clock()
	for _, walk in Walkthroughs.list do
		if
			now < (if walk.urgent then urgentAt else nextAt)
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

local function think()
	local l = look()
	local now = os.clock()
	if not l or Calm.learning() then
		return
	elseif nextAt == math.huge then
		nextAt, urgentAt = now + Walkthroughs.FIRST, now + Walkthroughs.URGENT
	end
	local wanted = asked
	if wanted then
		asked = nil
		Bridge.open:Fire(nil)
		Bridge.cancel:Fire()
		task.wait(OPENING)
		begin(wanted)
		run(wanted, false)
		return
	end
	local walk = on
	if not Calm.quiet(walk == nil or walk.fight) then
		quietAt = now
		return
	elseif now - quietAt < CALM then
		return
	elseif walk then
		local i = Walkthroughs.at(walk, l, last)
		if not i or walk.steps[i].key ~= shown then
			run(walk, false)
		elseif now - shownAt > PATIENCE then
			rest(walk) -- others have waited long enough; it comes back once it can go on
		end
	elseif State.me.settings.tips ~= false then
		local new = pick(l)
		if new then
			Bridge.sound:Fire("invite")
			run(new, true)
		end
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
	on, last = Walkthroughs.current(State.me)
	while true do
		think()
		task.wait(THINK)
	end
end
return WalkController
