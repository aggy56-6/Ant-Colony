--!strict
-- Leads a player through a course, step by step: the tutorial, or one of the walkthroughs. The course says what comes next;
-- this shows it: the card with its sentence or question (UI/Lesson), a light on the one thing to press with the rest
-- darkened, an arrow, a trail in the yard. A step done gets a soft sound, a real win a cheer.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent
local Game = require(Shared.Config.Game)
local Kiosks = require(Shared.Config.Kiosks)
local Territories = require(Shared.Config.Territories)
local Bridge = require(Client.Bridge)
local Shake = require(Client.Effects.Shake)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)
local Guide = require(Client.UI.Guide)
local Lesson = require(Client.UI.Lesson)
local Market = require(Client.UI.Market)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local Beacon = require(Client.World.Beacon)
local Closeup = require(Client.World.Closeup)
local Pointer = require(Client.World.Pointer)
local Stores = require(Client.World.Stores)
local BuildingRenderer = require(Client.Controllers.BuildingRenderer)
local PlacementController = require(Client.Controllers.PlacementController)
local WatchController = require(Client.Controllers.WatchController)

local THINK = 0.1 -- seconds between looks at the state
local HOME_REACH = Game.PLOT_TILES * Game.TILE / 2 + 40 -- studs from the plot's centre that still count as home
local PAD = 14 -- pixels of light around a button
local DARK, DUSK = 0.62, 0.42 -- around a button; around a place in the yard, where one still has to see and walk
local LABEL = 7 -- studs over a building that its label takes, which under a finger stops shrinking at some distance
local FAR = 36
local LOST = 0.7 -- share of the screen from which on a "spot" is no spot any more
local PATIENCE = 25 -- seconds on one step after which the dark lets presses through, whatever went wrong
local RIGHT = 0.9 -- seconds a right answer stays on the screen
local HELP = 14 -- seconds, or
local WRONG = 2 -- wrong answers, after which the arrow shows the right one

local HAND = 0.5 -- seconds before the tutorial puts the building into the hand, or opens the stall one stands at
local AGAIN = 3 -- before it does so once more, or brings home who is not there
local LOST_TAB = 1.2 -- seconds in the right window without the thing to press, after which it is opened at the right page
local BRING = 4 -- seconds the game has to bring a beginner home and put the building into their hand, before it says so
local RUSH = 80 -- pixels a second; what moves faster is on its way to its place
local REST = 0.1 -- seconds it has to lie still
local LATE = 1.5 -- seconds after which that no longer matters
local SOFT = 8 -- seconds on a step of a walkthrough after which the dark lets presses through

export type Course = {
	parts: number, -- dots on the card
	leaving: { string }, -- what the way out says; with a second word it asks once more
	walk: boolean, -- not the tutorial: the whole interface is there, and the player may go their own way
	paused: (() -> boolean)?, -- something else has the whole screen: everything hides, and nothing is lost
	step: () -> Facts.Step?, -- what is on now; nil ends the course
	leave: () -> (),
	learn: (Facts.Step, Ui.Button?) -> (), -- it was read, answered or done
	act: ((Facts.Step, Ui.Button) -> boolean)?, -- the card's button; false = nothing special about it
	cheer: (Facts.Step, Facts.Step?) -> (string?, boolean?), -- what to call out after a step, and whether it is a big one
}

local Escort = {}

local function gui(name: string): Instance?
	local screen = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"):FindFirstChild(name)
	return if screen then screen:FindFirstChild("Root") else nil
end

-- What lies over the game: a dialog, a window, or nothing.
local function covering(): string?
	local windows, overlay = gui("Windows"), gui("Overlay")
	if overlay and overlay:FindFirstChild("Dialog", true) then
		return "dialog"
	end
	for _, child in (if overlay then overlay:GetChildren() else {}) :: { Instance } do
		local over = child :: any
		if child:IsA("TextButton") and over.Modal and over.Visible then
			return "dialog" -- a queen arrives
		end
	end
	if windows and windows:FindFirstChild("Shade") then
		return "window"
	end
	return nil
end

function Escort.run(slot: string, course: Course)
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	local opened: string? = nil -- the window that is open
	local astray = 0 -- seconds in it without the thing to press
	local screen = Instance.new("ScreenGui")
	screen.Name = "Guide"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 15 -- over the windows, under dialogs and toasts
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	screen.ClipToDeviceSafeArea = false -- the dark covers the edges beside a notch too
	local scale = Instance.new("UIScale")
	local layer = Ui.frame({ Name = "Root", Parent = screen }, { scale })
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local arrow = Guide.pointer(layer)
	local beacon = Beacon(Workspace)
	local closeup = Closeup()
	local running = false

	local mode: string? = nil
	local over: string? = nil -- a dialog or a window
	local step: Facts.Step? = nil
	local lesson: Lesson.Lesson? = nil
	local since, wrong, answered = 0, 0, false

	local light = Guide.light(layer, function()
		if lesson then
			lesson.shake()
		end
		Bridge.sound:Fire("hover")
	end)

	-- Marks something read, answered or pressed, once the step is still the one it was meant for.
	local function learn(s: Facts.Step, button: Ui.Button?)
		if step and step.key == s.key then
			course.learn(s, button)
		end
	end
	local doings: Lesson.Doings = {
		skip = course.leave,
		answer = function(_kind: string, right: boolean)
			local s = step
			if not s then
				return
			elseif right then
				answered = true
				task.delay(RIGHT, learn, s)
			else
				wrong += 1
			end
		end,
		act = function(button: Ui.Button)
			local s = step
			if not s then
				return
			end
			closeup.drop() -- the button may be about to take the camera
			if not (course.act and course.act(s, button)) then
				learn(s, button)
			end
		end,
	}
	local connections = {
		Bridge.mode:Connect(function(value: string?)
			mode = value
		end),
		Bridge.sprinting:Connect(function(on)
			running = on
		end),
		Bridge.did:Connect(function(name: string, detail: any?)
			if step and (step.deed == name or step.deed == `{name}:{detail}`) then
				learn(step)
			end
		end),
		Bridge.open:Connect(function(name: string?)
			opened, astray = name, 0
		end),
		-- A tap on a pile should only gather it, not open a card full of numbers.
		Bridge.selected:Connect(function(uid: string?)
			if uid and step and step.part <= 3 and not course.walk then
				task.defer(function()
					Bridge.selected:Fire(nil)
				end)
			end
		end),
	}

	local function atHome(): boolean
		local character = (Players.LocalPlayer :: Player).Character
		return if character
			then (character:GetPivot().Position - plot.Position).Magnitude < HOME_REACH
			else false
	end

	local function change(old: Facts.Step?, new: Facts.Step?)
		since, wrong, answered = 0, 0, false
		if not old then
			return
		elseif old.key:find("march$") and mode == "watch" and not (new and new.key == "hatch") then
			Bridge.cancel:Fire() -- taken: back down to the avatar. New soldiers after a defeat are news for the view itself
		end
		if old.open and not (new and new.open == old.open) then
			Bridge.open:Fire(nil) -- done in that window
		end
		if new and (new.place or new.building) and not atHome() then
			-- walking back teaches nothing the second time
			Actions.send(nil, function()
				Bridge.sound:Fire("travel")
			end, "Teleport", "home")
		end
		local word, big = course.cheer(old, new)
		if word then
			Guide.cheer(
				layer,
				word,
				big,
				if new and new.building
					then 0.14
					elseif new and new.answer then 0.52
					elseif new and new.hold then 0.26
					else nil
			)
			Shake.add(if big then 0.5 else 0.25)
			Bridge.sound:Fire(if big then "purchase" else "step")
		elseif old.key ~= "invite" then
			Bridge.sound:Fire("step")
		end
	end

	-- The stall that has the window of a step, if that window is still to be opened.
	local function stall(s: Facts.Step): Kiosks.Kiosk?
		return if s.open and opened ~= s.open then Market.stallOf(s.open) else nil
	end
	-- The thing to press in the window of a step.
	local function inWindow(s: Facts.Step): string?
		return s.press or (if s.buy then "buy:" .. s.buy elseif s.key == "sell" then "sellAll" else nil)
	end

	-- The tutorial spares a beginner every press that teaches nothing: the building of a step is in their hand by itself,
	-- and a stall they were brought to opens.
	local idle, visited, sent = 0, -math.huge, -math.huge
	local function help(s: Facts.Step)
		idle = if over or mode then 0 else idle + THINK
		if idle < HAND then
			return
		elseif s.place and atHome() then
			PlacementController.hand(s.place)
		elseif s.place and os.clock() - sent > AGAIN then
			sent = os.clock()
			Actions.send(nil, nil, "Teleport", "home")
		elseif s.open and os.clock() - visited > AGAIN then
			local kiosk = stall(s)
			if kiosk and Market.at(kiosk.id) then
				visited = os.clock()
				Market.visit(kiosk.id)
			end
		end
	end

	-- The game itself is about to bring them home, or to hand them the building: nothing to say or to press until then.
	local function bringing(s: Facts.Step): boolean
		return not course.walk
			and since < BRING
			and mode == nil
			and over ~= "dialog"
			and (s.place ~= nil or s.building ~= nil and not atHome())
	end

	-- The button to press now, and the place in the yard to look at or walk to.
	local function targets(s: Facts.Step): (string?, Beacon.Target?)
		local function home(): (string?, Beacon.Target?)
			if Guide.find("home") then
				return "home", nil
			end
			return nil, { at = plot.Position, height = 14, radius = 12 } -- the button is not there yet
		end
		if bringing(s) then
			return nil, nil
		elseif mode == "spell" then
			return "spell:cast", nil
		elseif mode == "watch" then
			return nil, nil -- no light: the interface is away, and the bar says it all
		elseif s.answer then
			return if not answered and (wrong >= WRONG or since > HELP) then "answer:" .. s.answer else nil,
				nil
		elseif s.place then
			if mode == "place" then
				return if course.walk and Pointer.kind() == "mouse" then nil else "confirm", nil
			elseif not atHome() then
				return home()
			end
			return "item:" .. s.place, nil
		elseif s.building then
			local v = if atHome() then BuildingRenderer.view(s.building) else nil
			if not v then
				return home()
			end
			return nil,
				{
					at = v.cframe.Position,
					height = v.height + (if v.def.material then LABEL - 1.5 else 1),
					radius = v.half + 1.5,
				}
		elseif s.lead then
			return if Pointer.kind() == "touch" and not running then "run" else nil,
				{ at = s.lead, height = 16, radius = s.radius or 26 }
		elseif s.open then
			local thing, kiosk = inWindow(s), stall(s)
			if thing and Guide.find(thing) then
				return thing, nil
			elseif kiosk then -- its button brings them to the stall, and there the stall is what to press
				if not Market.at(kiosk.id) then
					return kiosk.guide, nil
				end
				return nil, { at = Kiosks.place(kiosk), height = 17, radius = 9 }
			elseif opened ~= s.open then
				return s.point, nil
			end
			return if s.action then "action" else nil, nil
		elseif s.action then
			return if s.hold or s.soft then nil else s.show or "action", nil
		elseif s.point then
			return s.point, nil
		end
		return nil, nil
	end

	-- Where a building and its label are on the screen. Nil when they are out of view, or so close that they fill it.
	local function sight(uid: string): Guide.Box?
		local v = BuildingRenderer.view(uid)
		local camera = Workspace.CurrentCamera :: Camera
		if not v then
			return nil
		end
		local at = v.cframe.Position
		local far = (at - camera.CFrame.Position).Magnitude
		local label = (if v.def.material then LABEL else 2)
			* (if Pointer.kind() == "touch" then math.max(1, far / FAR) else 1)
		local side = camera.CFrame.RightVector * math.max(v.half + 1, label * 0.72)
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local near = if look.Magnitude > 0.01 then look.Unit * -v.half else Vector3.zero
		local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
		for _, up in { 0, v.height + label } do
			for _, across in { side * -1, side } do
				-- the near edge of its floor, the middle of its top
				local spot = at + across + (if up == 0 then near else Vector3.new(0, up, 0))
				local p, seen = camera:WorldToScreenPoint(spot)
				if p.Z <= 0 then
					return nil
				elseif not seen and up == 0 then
					return nil
				end
				left, right = math.min(left, p.X), math.max(right, p.X)
				top, bottom = math.min(top, p.Y), math.max(bottom, p.Y)
			end
		end
		local origin, k = layer.AbsolutePosition, View.scale
		local box = {
			x = (left - origin.X) / k - PAD,
			y = (top - origin.Y) / k - PAD,
			w = (right - left) / k + PAD * 2,
			h = (bottom - top) / k + PAD * 2,
		}
		return if box.w < View.width * LOST and box.h < View.height * LOST then box else nil
	end

	local bright: string? = nil -- the button in the light
	local shown: Beacon.Target? = nil
	local laid = "" -- the measures the card was made for
	local waited = THINK

	-- A light and an arrow on something that is still sliding in point at nothing. So they wait until it has come to rest in
	-- view, once for every thing.
	local target: GuiObject?, last: Guide.Box? = nil, nil
	local found, rested, calm = 0, 0, true
	local function settle(dt: number)
		local button = if bright then Guide.find(bright) else nil
		if button ~= target then
			target, last, found, rested, calm = button, nil, 0, 0, button == nil
		end
		if calm or not button then
			return
		end
		found += dt
		local box = Guide.box(layer, button)
		local before = last
		last = box
		if not box then
			calm = true -- in a list, which brings it into view
		elseif before then
			local gone = math.abs(box.x - before.x) + math.abs(box.y - before.y)
			local inView = box.x > -8
				and box.y > -8
				and box.x + box.w < View.width + 8
				and box.y + box.h < View.height + 8
			rested = if inView and gone <= RUSH * dt then rested + dt else 0
			calm = rested >= REST
		end
		calm = calm or found > LATE
	end

	-- Another window than the one the step is about: the player is busy with something else.
	local function astrayNow(s: Facts.Step): boolean
		return course.walk and over == "window" and opened ~= s.open
	end
	-- What to leave bright, how dark the rest is, and whether the dark takes presses.
	local function lighting(s: Facts.Step): (Guide.Box?, number, boolean)
		local strict = since < (if course.walk then SOFT else PATIENCE)
		if not calm or bringing(s) then
			return nil, 0, false
		elseif over == "dialog" or mode or s.soft or s.lead or astrayNow(s) then
			return nil, 0, false -- a question has its own shade, and building needs the whole view
		elseif s.answer or s.hold then
			return if s.building then sight(s.building) else nil, if s.building then DUSK else DARK, strict
		end
		local button = if bright then Guide.find(bright) else nil
		if button then
			local box = Guide.box(layer, button)
			if not box then
				Guide.reveal(button)
				return nil, 0, false
			end
			local own = bright == "action"
			local pad = if box.h < 48 then 6 elseif box.round then 9 else PAD
			return if own and lesson
				then lesson.plate()
				else {
					x = box.x - pad,
					y = box.y - pad,
					w = box.w + pad * 2,
					h = box.h + pad * 2,
					round = box.round,
				},
				if own then DUSK else DARK,
				strict and not own
		end
		local box = if s.building and shown then sight(s.building) else nil
		return box, if box then DUSK else 0, false
	end

	while true do
		local dt = RunService.RenderStepped:Wait()
		local t = os.clock()
		waited += dt
		since += dt
		if waited >= THINK then
			waited = 0
			local now = course.step()
			if (now and now.key) ~= (step and step.key) then
				change(step, now)
			end
			step = now
			Guide.wish = if now and now.open then { open = now.open, detail = now.detail or now.tab } else nil
			Guide.item = if now then now.place else nil
			Guide.about = if now then now.point else nil
			if not now then
				break
			end
			local measures = `{View.scale} {View.width} {View.height} {View.compact}`
			if laid ~= measures then -- first of all, and whenever a phone is turned
				laid = measures
				scale.Scale = View.scale
				layer.Size = UDim2.fromScale(1 / View.scale, 1 / View.scale)
				if lesson then
					lesson.destroy()
				end
				lesson = Lesson.mount(layer, doings, course.leaving, course.parts, course.walk)
			end
			over = if course.paused and course.paused() then "dialog" else covering()
			if not course.walk then
				help(now)
			end
			local button, place = targets(now)
			local thing = inWindow(now)
			if over == "window" and now.open == opened and thing then -- on another page of it, perhaps
				astray = if Guide.find(thing) then 0 else astray + THINK
				if astray >= LOST_TAB then
					Bridge.open:Fire(now.open, now.detail or now.tab)
				end
			end
			if
				over == "dialog"
				or over == "window"
					and button
					and button ~= "action"
					and not (now.open and Guide.find(button))
			then
				button, place = nil, nil -- something else has the floor
			end
			bright, shown = button, place
			local v = if now.building
					and not over
					and not mode
					and atHome()
				then BuildingRenderer.view(now.building)
				else nil
			local hand = if mode == "place" and not over then PlacementController.spot() else nil
			closeup.aim(if hand
				then { -- between the card at the top and the button, which leave a phone little room
					key = "hand:" .. now.key,
					at = hand,
					tall = 9,
					slope = 0.75, -- over the posts of the gate
					centre = 0.64,
					share = 0.2,
					again = true, -- whoever walks sees where they go, and then the building again
				}
				elseif v then {
					key = now.key,
					at = v.cframe.Position,
					tall = v.height + (if v.def.material then LABEL else 5),
					slope = if v.def.material then 0.45 else 0.8, -- without a label others may stand before it
					-- between the question and its answers, or over the card
					centre = if now.answer then 0.53 else 0.37,
					share = if now.answer then 0.26 else 0.38,
				}
				else nil)
			-- the label of a neighbour would lie on the building in the hand; only the chamber's step is about one
			Stores.only = if v
				then v.uid
				elseif hand and now.kind ~= "chamber" and not course.walk then ""
				else nil
			if over or mode and not hand then
				closeup.drop()
			end
			arrow.aim(button)
			beacon.aim(if over then nil else place)
			local card = lesson :: Lesson.Lesson
			if over == "dialog" or astrayNow(now) or bringing(now) then
				card.hide()
			else
				local words = now
				if mode == "watch" and now.action then -- its button has been pressed: only the words are left
					words = table.clone(now)
					words.key, words.action = now.key .. ":watch", nil
					words.inside = if WatchController.fighting() and now.fight then now.fight else now.inside
				end
				card.show(
					words,
					Pointer.kind(),
					if over == "window"
							or mode == "land"
							or mode == "spell"
							or mode == "watch"
						then "inside"
						elseif mode == "place" then "placing"
						elseif (now.place or now.building) and not atHome() then "away"
						elseif place and stall(now) then "stall"
						elseif now.point and Guide.tucked(now.point) then "more"
						else nil
				)
				-- without the interface the edge of the screen is free
				local bare = mode == "watch"
					or mode == "spell"
					or mode == "place" and not course.walk
					or (mode == "place" or mode == "move") and Pointer.kind() == "touch"
				local spot: Lesson.Spot = if over
					then "window"
					elseif bare then "edge"
					elseif mode then "top"
					else "low"
				-- the close-up already leaves room for the card where it is
				local close = v ~= nil
					and (Workspace.CurrentCamera :: Camera).CameraType == Enum.CameraType.Scriptable
				local own = if over and button and button ~= "action" then Guide.find(button) else nil
				local clear = if own
					then Guide.box(layer, own) -- also while the light is still waiting
					elseif mode or close or button == "action" then nil
					else light.hole()
				card.place(spot, clear)
			end
			if Pointer.kind() == "gamepad" and not GuiService.SelectedObject and not mode then
				local pick = if now.answer
					then "answer:forager"
					elseif now.hold or now.show then "action"
					else button
				local target = if pick then Guide.find(pick) else nil
				if target then
					GuiService.SelectedObject = target
				end
			end
		end
		settle(dt)
		if step then
			light.aim(lighting(step))
		end
		closeup.step(dt)
		light.step(dt)
		-- the card's own button may have the arrow on the card, unless the way out hangs there
		local clear = bright ~= "action" or course.walk and not View.upright
		local keep = if lesson and lesson.root.Visible and clear then lesson.box() else nil
		if keep and mode == "place" and not course.walk then
			keep.h = View.height - 130 - keep.y -- what is about to be built is in between
		end
		arrow.step(t, keep, not calm)
		beacon.step(t)
	end
	if mode == "place" and not course.walk then
		Bridge.cancel:Fire() -- skipped with a building in the hand
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	closeup.drop()
	Guide.wish, Guide.item, Guide.about = nil, nil, nil
	Stores.only = nil
	beacon.destroy()
	arrow.aim(nil)
	if lesson then
		lesson.destroy()
	end
	light.aim(nil, 0, false)
	task.spawn(function()
		local leaving = os.clock()
		while os.clock() - leaving < 3 do -- the last cheer, and the light comes back
			light.step(RunService.RenderStepped:Wait())
		end
		screen:Destroy()
	end)
end

return Escort
