--!strict
-- Tells the player who is coming for them, and lets them answer with one tap: a card with "Defend" and "Go there", and a
-- mark over the place that shows from anywhere in the yard. It also brings the news when another player beat their base.
-- State comes from World.raids and derived.revenge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Raids = require(Shared.Config.Raids)
local Territories = require(Shared.Config.Territories)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)
local Icons = require(Client.UI.Icons)
local Motion = require(Client.UI.Motion)
local RaidCard = require(Client.UI.RaidCard)
local Theme = require(Client.UI.Theme)
local Travel = require(Client.UI.Travel)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)

local THINK = 0.25 -- seconds between two looks
local SMALL, REVENGE = 12, 15 -- seconds a card stays; that of a big attack until they are there, and a little longer
local AFTER = 8
local HIGH = 46 -- studs above the ground, over the flag

type Mark = { gui: BillboardGui, anchor: BasePart, text: TextLabel }
type Showing = {
	id: string,
	gui: ScreenGui,
	card: RaidCard.Card,
	scale: number,
	line: () -> string?,
	ends: number,
}

local RaidController = {}
local marks: { [string]: Mark } = {} -- by raid id
local told: { [string]: boolean } = {}
local showing: Showing? = nil
local film, run = false, false

local function me(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end

---------------------------------------------------------------- the mark over the place

local function when(raid: Types.PublicRaid): string
	local left = raid.arrives - Clock.now()
	return if left > 0 then Format.time(math.ceil(left)) elseif raid.loot then "Stealing!" else "Fight!"
end

local function mark(id: string, raid: Types.PublicRaid)
	local at = Territories.byId[raid.place].position
	local anchor = Instance.new("Part")
	anchor.Name = "RaidAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = Vector3.new(at.X, HIGH, at.Z)
	anchor.Parent = Workspace.CurrentCamera -- local, and never streamed
	local gui = Instance.new("BillboardGui")
	gui.Name = "RaidMark"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(92, 92)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	local text = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 0.32),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = gui,
	}, 3)
	local disc = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.05),
		Size = UDim2.fromScale(0.64, 0.64),
		BackgroundColor3 = Theme.tones.berry.face,
		Parent = gui,
	}, {
		Ui.round(),
		Ui.stroke(4, Theme.white),
		Icons.view("swarm", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.9, 0.9),
		}, 0.08),
	})
	Motion.add(disc, function(t)
		disc.Position = UDim2.fromScale(0.5, 0.05 - 0.05 * math.abs(math.sin(t * 5)))
	end)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	marks[id] = { gui = gui, anchor = anchor, text = text }
end

local function keepMarks()
	local raids = State.world.raids
	for id, raid in raids do
		if raid.victim == me() and not marks[id] then
			mark(id, raid)
		end
	end
	for id, m in marks do
		local raid = raids[id]
		if not raid then
			m.gui:Destroy()
			m.anchor:Destroy()
			marks[id] = nil
		else
			m.gui.Enabled = not film and not run
			local text = when(raid)
			if m.text.Text ~= text then
				m.text.Text = text
			end
		end
	end
end

---------------------------------------------------------------- the card

local function put()
	local s = showing
	if s then
		showing = nil
		s.card.leave()
		task.delay(0.5, function()
			s.gui:Destroy()
		end)
	end
end

local function show(id: string, info: RaidCard.Info, line: () -> string?, ends: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Raid"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4 -- over the counters and other news, under every window
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local layer = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ zoom }
	)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local card = RaidCard.show(layer, info, put)
	card.line(line() or "")
	showing = { id = id, gui = gui, card = card, scale = View.scale, line = line, ends = ends }
end

-- The army to send: the biggest that has nothing to do, or else the biggest there is that isn't there already.
local function helper(place: string): string?
	local best: string?, most = nil, 0
	for key, army in State.me.armies do
		local n = Facts.squad(State.me, key)
		if army.target ~= place and n > 0 and (tonumber(key) :: number) <= State.me.derived.armySlots then
			n += if army.target then 0 else 1000
			if n > most then
				best, most = key, n
			end
		end
	end
	return best
end

local function awayFromHome(): { string }
	local keys = {}
	for key, army in State.me.armies do
		if army.target and Facts.squad(State.me, key) > 0 then
			table.insert(keys, key)
		end
	end
	return keys
end

local function announce(id: string, raid: Types.PublicRaid)
	local def = Territories.byId[raid.place]
	local home = def.kind == "Home"
	local name = if home then "your base" else def.name
	local acts: { RaidCard.Act } = {}
	local function done()
		Bridge.sound:Fire("horn")
		Bridge.toast:Fire(
			"good",
			if home then "Your soldiers are coming home!" else `Your soldiers march to {name}!`
		)
		put()
	end
	local away: { string } = if home then awayFromHome() else {}
	local key = if home then nil else helper(raid.place)
	if key or #away > 0 then
		table.insert(acts, {
			name = "Defend",
			text = "Defend!",
			tone = "berry",
			press = function(button)
				if key then
					Actions.send(button, done, "SendArmy", key, raid.place)
					return
				end
				for i, one in away do
					Actions.send(
						if i == 1 then button else nil,
						if i == 1 then done else nil,
						"SendArmy",
						one
					)
				end
			end,
		})
	end
	table.insert(acts, {
		name = "Go",
		text = if home then "Go home" else "Go there",
		tone = "dew",
		press = function(button)
			Travel.to(button, raid.place, if home then "Home" else def.name, "swarm")
			put()
		end,
	})
	show(id, {
		icon = "swarm",
		title = `{raid.by} {if raid.by == "Wild ants" then "are" else "is"} coming for {name}!`,
		tone = "berry",
		acts = acts,
	}, function()
		local now = State.world.raids[id]
		if not now then
			return nil
		end
		local text = when(now)
		return if raid.big then `Big attack! {text}` else text
	end, if raid.big then raid.arrives + AFTER else Clock.now() + SMALL)
	Bridge.sound:Fire(if raid.big then "raid" else "notify")
end

local function avenge(id: string, revenge: { id: string, name: string, place: string, ends: number })
	show(id, {
		icon = "flag",
		title = `{revenge.name} beat your base!`,
		tone = "honey",
		acts = {
			{
				name = "Revenge",
				text = "Hit back!",
				tone = "berry",
				press = function()
					put()
					Bridge.open:Fire("colony", revenge.place)
				end,
			},
		},
	}, function()
		return if State.me.derived.revenge then `Win {Raids.spoils.REVENGE_TIMES}x the prize` else nil
	end, Clock.now() + REVENGE)
end

---------------------------------------------------------------- when

local function windowOpen(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	local windows = gui and gui:FindFirstChild("Windows")
	local root = windows and windows:FindFirstChild("Root")
	return if root then #root:GetChildren() > 1 else false -- more than its UIScale
end

local function think()
	keepMarks()
	local s = showing
	if s then
		local line = s.line()
		if not line or film or run or Calm.guided or Clock.now() >= s.ends then
			put()
		elseif View.scale ~= s.scale then -- the phone was turned: the same news again, drawn anew
			told[s.id] = nil
			put()
		else
			s.card.line(line)
		end
		return
	end
	if film or run or windowOpen() or Calm.guided or Calm.learning() then
		return -- a lesson is not broken off for this: the mark over the place is enough
	end
	local first: string?, soonest = nil, math.huge
	for id, raid in State.world.raids do
		if raid.victim == me() and not told[id] and raid.arrives < soonest then
			first, soonest = id, raid.arrives
		end
	end
	local revenge = State.me.derived.revenge
	if first then
		told[first] = true
		local raid = State.world.raids[first]
		if raid.big or State.me.settings.notifications ~= false then
			announce(first, raid)
		end
	elseif revenge and not told[`{revenge.id}{revenge.ends}`] then
		local id = `{revenge.id}{revenge.ends}`
		told[id] = true
		avenge(id, revenge)
	end
	for id in told do
		if tonumber(id) and not State.world.raids[id] then
			told[id] = nil
		end
	end
end

function RaidController.Init()
	Bridge.cinema:Connect(function(on)
		film = on
	end)
	Bridge.play:Connect(function(on)
		run = on
	end)
end

function RaidController.Start()
	while true do
		task.wait(THINK)
		think()
	end
end
return RaidController
