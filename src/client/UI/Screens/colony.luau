--!strict
-- The war room: a map of the yard to send armies from, the armies themselves, and the dig queue.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Queens = require(Shared.Config.Queens)
local Research = require(Shared.Config.Research)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Digging = require(Shared.Logic.Digging)
local Lineup = require(Shared.Logic.Lineup)
local Protection = require(Shared.Logic.Protection)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local March = require(UI.March)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Travel = require(UI.Travel)
local Canvas = require(UI.Tree.Canvas)
local Controls = require(UI.Tree.Controls)
local TrophyHunt = require(UI.TrophyHunt)
local Ui = require(UI.Ui)
local View = require(UI.View)
local WildBadge = require(UI.WildBadge)
local Window = require(UI.Window)

local ARMIES = { "1", "2", "3", "4" }
local ARMY_COLORS = {
	Theme.tones.berry.face,
	Theme.tones.dew.face,
	Theme.tones.honey.face,
	Theme.tones.plum.face,
}
local MAP_REACH = 725 -- studs from the middle to the edge of the map
local MAX_PLAN = 10
local SLACK = 0.62 -- how far the view may go, in sizes of the map from its middle
local FINGER, FINGERTIP = 32, 22 -- how far from the middle of a place a tap still means it: at least so many real pixels
local STEP = 17 -- between two dots of a trail
local AGAIN = 1 -- seconds in which a map that opens again is the same one: the phone was turned
local SPECKS = {
	Color3.fromRGB(255, 252, 236),
	Color3.fromRGB(96, 168, 62),
	Color3.fromRGB(255, 214, 84),
	Color3.fromRGB(120, 190, 76),
	Color3.fromRGB(196, 190, 176),
	Color3.fromRGB(255, 160, 190),
}
local KIND_ICON: { [string]: string } = {
	Picnic = "picnic",
	StumpFort = "stump",
	FlowerLab = "flower",
	DewWell = "dew",
	PebbleGarrison = "m:pebbles",
	TwigCamp = "twig",
	Home = "home",
}
local SHINE = Ui.gradient(Theme.white, Color3.fromRGB(150, 140, 165)) -- shades any colour a disc gets
local NODE_SIZE: { [string]: number } = { Picnic = 56, Home = 46, TwigCamp = 38 } -- drawn; taps reach further, see FINGER
local PLACE, PLACE_PHONE = 42, 57 -- any other place, and the least on a phone
local LAND = 166 -- studs, the disc under a mound

local function me(): Types.PlayerState
	return State.me
end
local function localId(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end
local function ownerColor(owner: string?): Color3
	local slot = if owner then Facts.slotOf(State.world, owner) else nil
	local color = if slot then State.world.plots[slot].color else nil
	return if color then Palette.colony[color] or Palette.neutral else Palette.neutral
end
local function ownerName(owner: string?): string
	if not owner then
		return "Unclaimed"
	elseif owner == localId() then
		return "Yours"
	end
	local slot = Facts.slotOf(State.world, owner)
	return if slot then State.world.plots[slot].name or "A colony" else "A colony"
end
-- Who lives at this place, whoever holds it.
local function residentOf(id: string): string?
	local def = Territories.byId[id]
	return if def and def.kind == "Home" then State.world.plots[tostring(def.homeSlot)].owner else nil
end
local function researchFor(unlock: string): string
	for _, def in Research.list do
		if table.find(def.unlocks, unlock) then
			return def.id
		end
	end
	return ""
end
-- The enemies on their way to this place, if it is the player who has to stop them.
local function raidOn(id: string): Types.PublicRaid?
	for _, raid in State.world.raids do
		if raid.place == id and raid.victim == localId() then
			return raid
		end
	end
	return nil
end
local AUTO_CONQUER = researchFor("feature:auto_conquer")

local function squad(key: string): number
	return Facts.squad(me(), key)
end

local function bonusText(kind: Types.TerritoryKindDef): string
	local words = {}
	for _, fact in Facts.bonuses(kind) do
		table.insert(words, fact.text)
	end
	return table.concat(words, ", ")
end

-- Asks before letting go of a territory; says what goes with it.
local function giveUp(id: string)
	local target = Facts.target(State.world, id)
	if not target or not target.kind then
		return
	end
	local kind = target.kind
	local text = if kind.kind == "Home"
		then "You no longer get a share of its sales."
		else `You lose {(bonusText(kind):gsub("%+", ""):gsub(", ", " and "))}.`
	for _, key in ARMIES do
		local army = me().armies[key]
		if army and army.target == id then
			text ..= ` {army.name} marches home.`
		end
	end
	Bridge.ask:Fire({
		title = "Give it up?",
		icon = "flag",
		text = `{text} You can't retake {target.name} for {math.ceil(Game.GIVE_UP_PAUSE / 60)} minutes.`,
		yes = "Give up",
		tone = "berry",
		onYes = function()
			Actions.send(nil, function()
				Bridge.toast:Fire("good", `You gave up {target.name}`)
			end, "GiveUpTerritory", id)
		end,
	})
end

local function full(): boolean
	return me().derived.conquered >= me().derived.conquerCap
end

---------------------------------------------------------------- map

local left = { id = "", at = -100 } -- what was selected when the map was last closed, and when
local function map(ctx: Window.Context, focus: string?)
	-- "?pebble_1" only looks at that place: a lesson wants the player to choose it
	local sight = if focus then focus:match("^%?(.+)$") else nil
	focus = if sight then nil else focus
	local mine = Facts.slotOf(State.world, localId())
	local turn = math.pi - (if mine then ((tonumber(mine) :: number) - 1) * math.pi / 3 else 0) -- own plot at the bottom
	local cos, sin = math.cos(turn), math.sin(turn)
	local sideWidth = if View.compact then 400 else 380
	local mapWidth = ctx.width - sideWidth - 14
	-- all of it on a big screen; on phones and tablets it starts bigger, or the places would be too small to tap
	local size = if View.compact then math.max(mapWidth, math.min(ctx.height * 2.4, 1250)) else ctx.height
	local perStud = size / 2 / MAP_REACH

	local function groundAt(position: Vector3): Vector2 -- from the middle of the map
		local x = position.X * cos - position.Z * sin
		local y = position.X * sin + position.Z * cos
		return Vector2.new(x, y) * perStud
	end
	local function place(position: Vector3): UDim2
		local at = groundAt(position)
		return UDim2.fromOffset(size / 2 + at.X, size / 2 + at.Y)
	end

	-- It lies on a canvas like the skill tree's: (0, 0) is the Picnic, and at zoom 1 everything is as big as built here.
	local whole = math.min(mapWidth, ctx.height) / size * 0.92 -- the zoom that shows all of it
	local overlays: { GuiObject } = {}
	local tapped: (Vector2) -> ()
	local moved: () -> ()
	local canvas = Canvas.new({
		parent = ctx.body,
		name = "Map",
		lesson = "yard",
		width = mapWidth,
		height = ctx.height,
		trove = ctx.trove,
		bounds = { left = -size * SLACK, right = size * SLACK, top = -size * SLACK, bottom = size * SLACK },
		least = whole,
		most = if View.compact then 2 else 3,
		covered = function(at)
			for _, f in overlays do
				if Ui.over(f, at) then
					return true
				end
			end
			return false
		end,
		tapped = function(at)
			tapped(at)
		end,
		moved = function()
			moved()
		end,
	})
	Ui.apply(canvas.view, { BackgroundColor3 = Theme.white, BackgroundTransparency = 0, Parent = ctx.body }, {
		Ui.corner(16),
		Ui.gradient(Color3.fromRGB(150, 204, 92), Color3.fromRGB(104, 168, 66)),
	})
	Ui.frame({ -- thick enough to cover the corners, which are cut off square
		Size = UDim2.fromOffset(mapWidth, ctx.height),
		ZIndex = 4,
		Parent = ctx.body,
	}, { Ui.corner(14), Ui.stroke(7, Color3.fromRGB(38, 62, 30)) })
	local yard = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Parent = canvas.ground,
	})
	-- mown rings and dirt trails
	for i, reach in { 690, 480, 330, 190 } do
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(reach * 2 * perStud, reach * 2 * perStud),
			BackgroundColor3 = if i % 2 == 1
				then Color3.fromRGB(162, 214, 104)
				else Color3.fromRGB(140, 196, 86),
			BackgroundTransparency = 0.45,
			Parent = yard,
		}, { Ui.round() })
	end
	-- Daisies, clover and stones between the trails; the same ones every time
	local scatter = Random.new(7)
	for i = 1, if Motion.plain then 0 else 46 do
		local angle, reach = scatter:NextNumber(0, math.pi * 2), scatter:NextNumber(0.3, 0.98) * size / 2
		local wide = scatter:NextInteger(6, 13)
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				size / 2 + math.cos(angle) * reach,
				size / 2 + math.sin(angle) * reach
			),
			Size = UDim2.fromOffset(wide, wide),
			BackgroundColor3 = SPECKS[i % #SPECKS + 1],
			Parent = yard,
		}, { Ui.round(), Ui.stroke(2, Color3.fromRGB(84, 140, 56)) })
	end
	for slot = 1, Game.MAX_PLAYERS do
		local at = Territories.plotCFrame(slot).Position
		local spot = place(at)
		-- Dots and discs, because nothing may be turned on a canvas: turned things are not cut off at its edge.
		local dots = math.floor(at.Magnitude * perStud / STEP)
		for i = 3, dots - 1 do
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = place(at * (i / dots)),
				Size = UDim2.fromOffset(11, 11),
				BackgroundColor3 = Color3.fromRGB(222, 184, 126),
				ZIndex = 2,
				Parent = yard,
			}, { Ui.round(), Ui.stroke(2.5, Color3.fromRGB(156, 116, 70)) })
		end
		local plot = State.world.plots[tostring(slot)]
		local color = if plot.owner then ownerColor(plot.owner) else Palette.neutral
		local wide = math.round(LAND * perStud)
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = spot,
			Size = UDim2.fromOffset(wide, wide),
			BackgroundColor3 = color:Lerp(Theme.soilLight, 0.45),
			BackgroundTransparency = if plot.owner then 0.1 else 0.5,
			ZIndex = 2,
			Parent = yard,
		}, { Ui.round(), Ui.stroke(4, Ui.shade(color, -0.45)), Art.rim(wide // 2, 4, 0.45) :: any })
	end
	Icons.at("market", 56, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = place(Territories.MARKET.Position),
		ZIndex = 3,
		Parent = yard,
	})

	---------------------------------------------------------------- details

	local side = Ui.card({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, sideWidth, 1, 0),
		BackgroundColor3 = Theme.paper:Lerp(Theme.tones.berry.lip, 0.3),
		Parent = ctx.body,
	})
	Art.dress(side, Theme.tones.berry.face, sideWidth, ctx.height, { sign = "•", rim = 0.65 })
	local content = Ui.frame({ Size = UDim2.fromScale(1, 1), Parent = side })
	local again = if not focus and os.clock() - left.at < AGAIN then left.id else nil
	if again and not Facts.target(State.world, again) then
		again = nil -- an outpost that is gone
	end
	local selected = focus or again or (if mine then "twig_" .. mine else "picnic")
	ctx.trove:add(function()
		left.id, left.at = selected, os.clock()
	end)
	local plan: { string } = {}
	local sideTrove = ctx.trove:add(Trove.new())
	local paintNodes: () -> ()

	local function armyButtons(parent: Frame, target: Facts.Target)
		local tall = View.touch
		local holder = Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -14),
			Size = UDim2.new(1, -28, 0, tall * 2 + 10),
			Parent = parent,
		}, { Ui.grid(UDim2.new(0.5, -5, 0, tall), 10) })
		for i, key in ARMIES do
			local slot = me().armies[key]
			local open = slot ~= nil and i <= me().derived.armySlots
			local here = open and slot.target == target.id
			local text = if not open
				then "Locked"
				elseif #plan > 0 then `{slot.name}: go!`
				elseif here then "Recall " .. slot.name
				else "Send " .. slot.name
			local button = Ui.button(text, if here and #plan == 0 then "berry" else "leaf", {
				LayoutOrder = i,
				TextSize = 24,
				Parent = holder,
			}, function(self)
				if #plan > 0 then
					March.on(plan, function(defy)
						Actions.send(self, function()
							plan = {}
							Bridge.sound:Fire("horn")
							paintNodes()
						end, "QueueConquest", key, plan, defy)
					end)
				elseif here then
					Actions.send(self, nil, "SendArmy", key)
				else
					if squad(key) == 0 then
						Bridge.toast:Fire("info", "That army has no soldiers yet. Build a barracks!")
					end
					March.on({ target.id }, function(defy)
						Actions.send(self, function()
							Bridge.sound:Fire("horn")
						end, "SendArmy", key, target.id, defy)
					end)
				end
			end)
			button.setEnabled(open)
			Guide.mark("send:" .. key, button.root)
		end
	end

	local function details()
		sideTrove:clean()
		Ui.clear(content)
		local target = Facts.target(State.world, selected)
		if not target then
			return
		end
		local territory = State.world.territories[target.id]
		local kind = target.kind
		local owner = if territory then territory.owner else nil
		local color = if kind then ownerColor(owner) else Theme.tones.berry.face
		local isHome = kind ~= nil and kind.kind == "Home"
		local resident = if isHome then State.world.plots[tostring(target.homeSlot)] else nil
		local travels = (tonumber(me().settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
		-- a phone has no row to spare for the way there: it takes the picture's place, which the map shows anyway
		local tight = travels and View.compact
		local left, right = if tight then 14 else 104, if tight then 164 else 12
		local icon = if kind then KIND_ICON[kind.kind] else "event"
		local hero = Ui.frame({
			Size = UDim2.new(1, 0, 0, 100),
			BackgroundColor3 = Theme.white,
			Parent = content,
		}, {
			Ui.corner(16),
			Ui.stroke(3.5),
			Ui.gradient(Ui.shade(color, 0.2), Ui.shade(color, -0.15)),
			Ui.fit(target.name, 30, {
				Position = UDim2.fromOffset(left, 16),
				Size = UDim2.new(1, -left - right, 0, 36),
				ZIndex = 3,
			}, 3.5) :: any,
			Ui.fit(
				if resident
					then (if resident.owner and resident.wild
						then WildBadge.words(resident.level or 1)
						else resident.ownerName or "Empty plot")
					else (if kind then `Sends you {kind.workers} workers` else "Event outpost"),
				21,
				{
					Position = UDim2.fromOffset(left, 54),
					Size = UDim2.new(1, -left - right, 0, 25),
					ZIndex = 3,
				},
				2.5
			),
		})
		if not tight then
			Icons.view(icon, {
				Position = UDim2.fromOffset(4, 2),
				Size = UDim2.fromOffset(96, 96),
				ZIndex = 3,
				Parent = hero,
			}, 0.06)
		end
		Art.dress(hero, color, sideWidth, 100, { light = Vector2.new(52 / sideWidth, 0.5), rim = 0.35 })
		local top = 110
		if travels then
			local mineToo = resident ~= nil and resident.owner == localId()
			Ui.button(if mineToo then "Go home" else "Go there", "dew", {
				Name = "GoThere",
				AnchorPoint = if tight then Vector2.new(1, 0.5) else Vector2.zero,
				Position = if tight then UDim2.new(1, -12, 0, 50) else UDim2.fromOffset(14, top),
				Size = if tight
					then UDim2.fromOffset(144, View.touch)
					else UDim2.new(1, -28, 0, View.touch - 6),
				TextSize = 26,
				ZIndex = 4,
				Parent = content,
			}, function(self)
				Travel.to(self, target.id, target.name, icon)
			end)
			top += if tight then 0 else View.touch
		end
		local info = Ui.scroll({
			Position = UDim2.fromOffset(12, top),
			Size = UDim2.new(1, -20, 1, -top - View.touch * 2 - 34),
			Parent = content,
		}, { Ui.list("y", 5), Ui.pad(2, 4, 2, 2) })
		local order = 0
		local function line(icon: string, text: string, tint: Color3?): TextLabel
			order += 1
			local label = Ui.fit(text, 22, {
				FontFace = Theme.body,
				Position = UDim2.fromOffset(42, 4),
				Size = UDim2.new(1, -50, 0, 26),
			})
			Ui.frame({
				LayoutOrder = order,
				Size = UDim2.new(1, -4, 0, 34),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.5,
				Parent = info,
			}, {
				Ui.corner(10),
				Icons.view(
					icon,
					{ Position = UDim2.fromOffset(4, 1), Size = UDim2.fromOffset(32, 32) },
					nil,
					tint
				) :: any,
				label,
			})
			return label
		end
		if kind and owner == localId() then
			-- near the top, so that a phone shows it without scrolling
			local tall = View.touch - 6
			Ui.frame({ LayoutOrder = 0, Size = UDim2.new(1, -4, 0, tall), Parent = info }, {
				Icons.view("flag", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 4, 0.5, 0),
					Size = UDim2.fromOffset(34, 34),
				}, nil, color) :: GuiObject,
				Ui.fit(ownerName(owner), 25, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 44, 0.5, 0),
					Size = UDim2.new(1, -204, 0, 30),
				}, 2.5),
				Ui.button("Give up", "berry", {
					Name = "GiveUp",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(150, tall),
					TextSize = 22,
				}, function()
					giveUp(target.id)
				end).root,
			})
		elseif kind and not (isHome and not owner) then
			line("flag", ownerName(owner), color)
		end
		if territory then
			local bar = Ui.bar(
				Theme.tones.leaf.face,
				{ LayoutOrder = -1, Size = UDim2.new(1, -6, 0, 28), Parent = info },
				19
			)
			sideTrove:add(State.observe("world.territories." .. target.id, function(t: any)
				bar.root.Visible = t.capturer ~= nil
				if t.capturer then
					bar.setColor(ownerColor(t.capturer))
					bar.set(
						t.progress,
						if t.contested then "Contested!" else `Capturing {Facts.pct(t.progress)}`
					)
				end
			end))
			local function note(at: number): TextLabel
				return Ui.fit("", 21, {
					LayoutOrder = at,
					Size = UDim2.new(1, 0, 0, 26),
					TextColor3 = Theme.tones.dew.light,
					Parent = info,
				})
			end
			local protection, pause = note(89), note(-1)
			local function protect()
				local safe = territory.protectedUntil
				protection.Visible = safe ~= nil
				protection.Text = if safe then Protection.sign(safe, Clock.now()) else ""
				local remaining = (me().derived.leftLand[target.id] or 0) - Clock.now()
				pause.Visible = remaining > 0
				pause.Text = `You gave this up. Back in {Format.time(remaining)}`
			end
			protect()
			sideTrove:add(task.spawn(function()
				while true do
					task.wait(0.5)
					protect()
				end
			end))
		end
		local guards = if territory then territory.guards else nil
		if kind and #kind.defenders > 0 and not owner then
			local odds = Facts.odds(me(), kind, guards)
			local tone = if odds.level == "good"
				then Theme.tones.leaf.face
				elseif odds.level == "even" then Theme.tones.honey.face
				else Theme.tones.berry.face
			Ui.frame({
				Name = "Odds",
				LayoutOrder = 0,
				Size = UDim2.new(1, -4, 0, 58),
				BackgroundColor3 = Ui.shade(tone, -0.35),
				Parent = info,
			}, {
				Ui.corner(10),
				Icons.view("soldier", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 6, 0.5, 0),
					Size = UDim2.fromOffset(44, 44),
				}) :: any,
				Ui.fit(
					odds.text,
					24,
					{ Position = UDim2.fromOffset(56, 4), Size = UDim2.new(1, -64, 0, 28) },
					2.5
				),
				Ui.fit(
					`Your power {Format.short(me().derived.power)}, theirs {Format.short(
						math.round(odds.need)
					)}`,
					19,
					{
						FontFace = Theme.body,
						Position = UDim2.fromOffset(56, 31),
						Size = UDim2.new(1, -64, 0, 22),
					}
				),
			})
		end
		if kind then
			for _, fact in Facts.bonuses(kind) do
				line(fact.icon, fact.text)
			end
			if #kind.defenders > 0 and not owner then
				if kind.matches then
					line("picnic", "As strong as the best colony here")
				end
				local waves, least, most = #kind.reinforcements, math.huge, 0
				for _, wave in kind.reinforcements do
					local n = Lineup.count(wave.units)
					least, most = math.min(least, n), math.max(most, n)
				end
				local size = if least == most then `{most}` else `{least} to {most}`
				local ahead = line(
					"swarm",
					`{Lineup.count(guards or kind.defenders)} guards, then {waves} {if waves == 1
						then "wave"
						else "waves"} of {size}`
				)
				local row = ahead.Parent :: Frame
				row.LayoutOrder = 0 -- right under the odds: to be seen before anybody is sent
				for _, guard in Facts.guards(guards or kind.defenders) do
					local note = if guard.elite
						then ", elite"
						elseif guard.unit.splash then ", hits groups"
						else ""
					line("soldier", `{guard.count}x {guard.unit.name}{note}`)
				end
				line("swarm", "A stronger army meets stronger waves")
			end
		end
		local raid = raidOn(target.id)
		if raid then
			local label = line("swarm", "", Theme.bad)
			label.LayoutOrder = 0
			local function count()
				local left = raid.arrives - Clock.now()
				label.Text = `{raid.by}: {if left > 0
					then "here in " .. Format.time(math.ceil(left))
					else "attacking now!"}`
			end
			count()
			sideTrove:add(task.spawn(function()
				while true do
					task.wait(0.5)
					count()
				end
			end))
		end
		if target.defenders > 0 then
			local count = line("shield", `{target.defenders} defending now`)
			if territory then
				-- soldiers come and go every moment; only the number changes, not the panel under the player's finger
				sideTrove:add(State.observe(`world.territories.{target.id}.defenders`, function(n: any)
					count.Text = `{n or 0} defending now`
				end))
			end
		end
		if resident and resident.owner and resident.owner ~= localId() then
			local own = Facts.slotOf(State.world, localId())
			local tag = if own then State.world.plots[own].tag else nil
			local allies = State.world.allies[localId()]
			local friend = (allies ~= nil and allies[resident.owner] == true)
				or (tag ~= nil and tag == resident.tag)
			for _, fact in Facts.spoils(me(), State.world, resident, friend) do
				line(fact.icon, fact.text)
			end
		end
		local retake = if kind then kind.retake else nil
		if retake and owner == localId() then
			line("swarm", "Wild ants will come to win it back!")
			line("sugar", `Beat them: about {Format.short(Facts.prize(me(), retake.prize))} Sugar`)
		end
		local prize = if resident and resident.owner then TrophyHunt.worth()[resident.owner] else nil
		if resident and prize then
			local count = line("trophy", "")
			sideTrove:add(State.observe("me.supercolony", function()
				count.Text =
					`1 trophy per soldier, {TrophyHunt.worth()[resident.owner :: string] or 0} left today`
			end))
		end
		local reward, defended = TrophyHunt.land(target.id)
		if reward > 0 then
			local many = if reward == 1 then "trophy" else "trophies"
			line(
				"trophy",
				if defended then `Up to {reward} {many} if defended` else `Capture: {reward} {many}`
			)
		end
		if isHome and not (resident and resident.owner) then
			line("home", "Nobody lives here yet")
			return
		elseif resident and resident.owner == localId() and owner == nil then
			line("home", "This is your mound. Soldiers rest here")
			for key, army in me().armies do
				if army.target then
					line("swarm", `{army.name} is away`)
				end
			end
			return
		end
		if territory and owner ~= localId() and full() then
			Ui.button("Full! Give land up first", "honey", {
				Name = "MakeRoom",
				LayoutOrder = -2,
				Size = UDim2.new(1, -6, 0, View.touch - 6),
				TextSize = 22,
				Parent = info,
			}, function()
				ctx.select("land")
			end)
		end
		if me().research.done[AUTO_CONQUER] then
			local at = table.find(plan, target.id)
			Ui.button(if at then `Stop {at} of route` else "Add to route", if at then "plum" else "bark", {
				LayoutOrder = 95,
				Size = UDim2.new(1, -6, 0, View.touch - 6),
				TextSize = 22,
				Parent = info,
			}, function()
				if at then
					table.remove(plan, at)
				elseif #plan < MAX_PLAN then
					table.insert(plan, target.id)
				end
				details()
				paintNodes()
			end)
		end
		armyButtons(content, target)
	end

	---------------------------------------------------------------- nodes

	type Node = {
		id: string,
		disc: Frame,
		stroke: UIStroke,
		marks: Frame,
		step: TextLabel,
		prize: Frame?,
		safe: Frame?,
		badge: Frame?, -- the level of the wild colony that lives there
		level: number?,
		at: Vector2, -- on the ground
		size: number,
		scale: UIScale,
	}
	local nodes: { [string]: Node } = {}
	local function choose(id: string)
		selected = id
		details()
		paintNodes()
		Bridge.did:Fire("place", id)
	end
	local function addNode(id: string, position: Vector3, icon: string, nodeSize: number)
		local button, body = Ui.pressable({
			Name = id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = place(position),
			Size = UDim2.fromOffset(nodeSize, nodeSize),
			ZIndex = 5,
			Parent = yard,
		}, function()
			if not canvas.dragged() then
				choose(id)
			end
		end)
		Guide.mark("place:" .. id, button)
		local scale = Instance.new("UIScale")
		scale.Parent = button
		button.SelectionGained:Connect(function() -- a controller leads the view along
			local at, x, y, zoom = nodes[id].at, canvas.at()
			local off = (at - Vector2.new(x, y)):Abs() * zoom + Vector2.one * nodeSize
			if off.X > mapWidth / 2 or off.Y > ctx.height / 2 then
				canvas.glide(at.X, at.Y)
			end
		end)
		local stroke = Ui.stroke(4) :: UIStroke
		local marks = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.fromOffset(100, 24),
			ZIndex = 4,
			Parent = body,
		}, { Ui.list("x", 2, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		local step = Ui.label("", 30, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 6,
			Parent = body,
		}, 4)
		local disc = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.round(),
			stroke,
			SHINE:Clone(),
			Icons.view(icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.48),
				Size = UDim2.fromScale(0.86, 0.86),
			}),
		})
		local def = Territories.byId[id]
		-- shown while its colony is worth trophies
		local prize = if def and def.kind == "Home"
			then Icons.at("trophy", 34, {
				Name = "Prize",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.92, 0.1),
				Visible = false,
				ZIndex = 7,
				Parent = body,
			})
			else nil
		nodes[id] = {
			id = id,
			disc = disc,
			stroke = stroke,
			marks = marks,
			step = step,
			prize = prize,
			at = groundAt(position),
			size = nodeSize,
			scale = scale,
		}
	end
	for _, def in Territories.list do
		if def.kind ~= "Home" or State.world.plots[tostring(def.homeSlot)].owner then
			addNode(
				def.id,
				def.position,
				KIND_ICON[def.kind],
				if View.compact
					then math.max(PLACE_PHONE, NODE_SIZE[def.kind] or 0)
					else NODE_SIZE[def.kind] or PLACE
			)
		end
	end
	local outposts: { [string]: Types.EventOutpost } = State.world.event.outposts or {}
	for id, outpost in outposts do
		addNode(
			id,
			Vector3.new(outpost.x, 0, outpost.z),
			"event",
			if View.compact then PLACE_PHONE else PLACE
		)
	end

	---------------------------------------------------------------- you

	-- Both are as big on the screen at every zoom.
	local steady: { UIScale } = {}
	local function keepSize(gui: GuiObject)
		local scale = Instance.new("UIScale")
		scale.Parent = gui
		table.insert(steady, scale)
	end
	local homeNode = if mine then nodes["home_" .. mine] else nil
	local you: Frame? = nil
	if homeNode then
		local tone = Theme.tones.honey
		local sign = Ui.frame({
			Name = "You",
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(74, 42),
			ZIndex = 9,
			Parent = yard,
		}, {
			Ui.frame({ -- its point, round because nothing here may be turned
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(16, 16),
				BackgroundColor3 = tone.light,
			}, { Ui.round(), Ui.stroke(3.5) }),
			Ui.frame({
				Position = UDim2.fromOffset(0, 8),
				Size = UDim2.new(1, 0, 1, -8),
				BackgroundColor3 = Theme.white,
				ZIndex = 2,
			}, {
				Ui.round(),
				Ui.stroke(3.5),
				Ui.gradient(tone.light, tone.face),
				Ui.fit("YOU", 26, {
					Position = UDim2.fromOffset(6, 2),
					Size = UDim2.new(1, -12, 1, -4),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 3),
			}),
		})
		keepSize(sign)
		you = sign
	end
	local dot = Ui.frame({ -- where the avatar stands
		Name = "Here",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Theme.tones.dew.face,
		Visible = false,
		ZIndex = 8,
		Parent = yard,
	}, { Ui.round(), Ui.stroke(4, Theme.white) })
	keepSize(dot)
	ctx.tick(function()
		local character = (Players.LocalPlayer :: Player).Character :: Model?
		dot.Visible = character ~= nil
		if character then
			dot.Position = place(character:GetPivot().Position)
		end
	end)

	local zoomed = 0
	function moved()
		local _, _, zoom = canvas.at()
		if zoom == zoomed then
			return
		end
		zoomed = zoom
		local bigger = 1 / math.sqrt(zoom) -- places grow and shrink half as much as the ground
		for _, node in nodes do
			node.scale.Scale = bigger
		end
		for _, scale in steady do
			scale.Scale = 1 / zoom
		end
		if you and homeNode then
			you.Position = UDim2.fromOffset(
				size / 2 + homeNode.at.X,
				size / 2 + homeNode.at.Y + homeNode.size / 2 * bigger - 4 / zoom
			)
		end
	end
	function tapped(at)
		local _, _, zoom = canvas.at()
		local reach = math.max(FINGER, FINGERTIP / (View.scale * View.windowZoom))
		local best: string?, nearest = nil, reach / zoom
		for id, node in nodes do
			local gap = (node.at - at).Magnitude
			if gap < node.size / 2 * node.scale.Scale then
				return -- on the button itself, which hears of it too
			elseif gap < nearest then
				best, nearest = id, gap
			end
		end
		if best and best ~= selected then
			Bridge.sound:Fire("click")
			choose(best)
		end
	end
	local function all(): (number, number, number)
		return 0, 14 / whole, whole -- a little lower, for the sign under the player's own base
	end
	if View.compact then -- at the place asked for, or at the player's own mound
		local asked = if sight
			then Facts.target(State.world, sight)
			elseif focus or again then Facts.target(State.world, selected)
			else nil
		local at = if asked
			then asked.position
			elseif mine then Territories.plotCFrame(tonumber(mine) :: number).Position
			else Vector3.zero
		local from = groundAt(at)
		canvas.place(from.X, from.Y, 1)
	else
		canvas.place(all())
	end
	overlays = {
		Controls.new(ctx.body, Theme.tones.leaf, Color3.fromRGB(38, 62, 30), canvas, function()
			canvas.glide(all())
		end, true),
	}

	function paintNodes()
		local worth = TrophyHunt.worth()
		for id, node in nodes do
			local territory = State.world.territories[id]
			local def = Territories.byId[id]
			local owner = if territory then territory.owner else nil
			if def and def.kind == "Home" and not owner then
				owner = State.world.plots[tostring(def.homeSlot)].owner
			end
			local color = if def then ownerColor(owner) else Theme.tones.berry.face
			node.disc.BackgroundColor3 = if owner or not def then color else Theme.paperDim
			node.stroke.Color = if id == selected
				then Theme.white
				elseif raidOn(id) then Theme.bad
				elseif territory and territory.capturer then ownerColor(territory.capturer)
				else Theme.ink
			node.stroke.Thickness = if id == selected then 6 else 3.5
			local level = if def and def.kind == "Home"
				then WildBadge.level(State.world.plots[tostring(def.homeSlot)])
				else nil
			if level ~= node.level then
				node.level = level
				if node.badge then
					node.badge:Destroy()
				end
				node.badge = if level
					then WildBadge.build(level, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.94, 0.12),
						Size = UDim2.fromScale(0.8, 0.8),
						ZIndex = 7,
						Parent = node.disc.Parent,
					})
					else nil
			end
			if node.prize then
				node.prize.Visible = worth[residentOf(id) or ""] ~= nil
			end
			local safe = territory ~= nil and territory.protectedUntil ~= nil
			if safe and not node.safe then
				node.safe = Icons.at("shield", 30, {
					Name = "Safe",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.08, 0.1),
					ZIndex = 7,
					Parent = node.disc.Parent,
				})
			elseif node.safe and not safe then
				node.safe:Destroy()
				node.safe = nil
			end
			local at = table.find(plan, id)
			node.step.Text = if at then tostring(at) else ""
			Ui.clear(node.marks)
			for i, key in ARMIES do
				local army = me().armies[key]
				if army and army.target == id then
					Ui.frame({
						Size = UDim2.fromOffset(24, 24),
						BackgroundColor3 = ARMY_COLORS[i],
						LayoutOrder = i,
						Parent = node.marks,
					}, {
						Ui.round(),
						Ui.stroke(2.5),
						Ui.label(key, 18, {
							Size = UDim2.fromScale(1, 1),
							TextXAlignment = Enum.TextXAlignment.Center,
						}, 2),
					})
				end
			end
		end
	end
	-- Territories change many times a second in a war, so the map is repainted on the tick and only if it would differ.
	local function nodesKey(): string
		local parts = {}
		for id in nodes do
			local t = State.world.territories[id]
			if t then
				table.insert(
					parts,
					`{id}{WildBadge.level(State.world.plots[id:match("^home_(%d+)$") or ""])}{t.owner}/{t.capturer}/{t.protectedUntil ~= nil}/{raidOn(
						id
					) ~= nil}`
				)
			end
		end
		for id in TrophyHunt.worth() do
			table.insert(parts, "+" .. id)
		end
		table.sort(parts)
		return table.concat(parts)
	end
	local function detailsKey(): string
		local t = State.world.territories[selected]
		local prize = TrophyHunt.worth()[residentOf(selected) or ""] ~= nil
		return if t
			then `{t.owner}/{(t.defenders or 0) > 0}/{full()}/{raidOn(selected) ~= nil}/{me().derived.leftLand[selected] ~= nil}/{prize}/{TrophyHunt.land(
				selected
			)}`
			else ""
	end
	local dirty, painted, detailed = true, "", ""
	for _, path in
		{
			"world.territories",
			"world.plots",
			"world.allies",
			"world.raids",
			"me.supercolony",
			"me.derived.parted",
			"me.derived.conquered",
			"me.derived.conquerCap",
			"me.derived.leftLand",
		}
	do
		ctx.observe(path, function()
			dirty = true
		end)
	end
	ctx.observe("me.armies", function()
		paintNodes()
		details()
		painted, detailed = nodesKey(), detailsKey()
	end)
	ctx.tick(function()
		if not dirty then
			return
		end
		dirty = false
		local now = nodesKey()
		if now ~= painted then
			painted = now
			paintNodes()
		end
		now = detailsKey()
		if now ~= detailed then
			detailed = now
			details()
		end
	end)

	local hasTable = false
	for _, b in me().buildings do
		hasTable = hasTable or (b.id == "war_table" and b.built)
	end
	if hasTable then
		local overhead = Ui.button("Overhead", "dew", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.fromOffset(136, View.touch),
			TextSize = 23,
			ZIndex = 5,
			Parent = ctx.body,
		}, function()
			ctx.close()
			Bridge.warCamera:Fire(true)
		end)
		table.insert(overlays, overhead.root)
	end
end

---------------------------------------------------------------- your land

-- Everything the player holds, the least useful first, to let go of when there is something better to take.
local function land(ctx: Window.Context)
	local _, _, count = Art.section("", Theme.tones.plum.face, { Parent = ctx.body })
	local hint = Ui.fit("", 22, {
		FontFace = Theme.body,
		Position = UDim2.fromOffset(8, 40),
		Size = UDim2.new(1, -16, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	})
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 1, -74),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	local empty = Art.empty(
		"plum",
		"tunnel",
		"flag",
		"You hold no land yet. Send an army from the map!",
		{ Parent = ctx.body }
	)
	local rowHeight = View.touch + 26
	local wide = if View.compact then 118 else 140
	local rows: { [string]: { root: Frame, weakest: TextLabel, status: TextLabel } } = {}
	local function addRow(id: string)
		local target = Facts.target(State.world, id) :: Facts.Target
		local kind = target.kind :: Types.TerritoryKindDef
		local room = rowHeight + 24 + wide * 2 + 18
		local status = Ui.fit("", 21, {
			FontFace = Theme.body,
			TextColor3 = Theme.textDim,
			Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 + 4),
			Size = UDim2.new(1, -room, 0, 25),
		})
		local weakest = Ui.fit("Weakest", 20, {
			Position = UDim2.new(1, -room + rowHeight - 86, 0, 12),
			Size = UDim2.fromOffset(96, 24),
			TextColor3 = Theme.tones.honey.light,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, 2)
		local root = Art.row(
			Theme.tones.plum.face,
			ctx.width - 16,
			rowHeight,
			Icons.view(KIND_ICON[kind.kind], { Size = UDim2.fromOffset(rowHeight - 8, rowHeight - 8) }),
			{ Name = id, Parent = listing },
			{
				Ui.fit(target.name, 27, {
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 - 30),
					Size = UDim2.new(1, -room - 100, 0, 30),
				}, 2.5) :: GuiObject,
				status,
				weakest,
			}
		)
		Ui.button("Show", "dew", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -18 - wide, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			Bridge.open:Fire("colony", id)
		end)
		Ui.button("Give up", "berry", {
			Name = "GiveUp",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			giveUp(id)
		end)
		rows[id] = { root = root, weakest = weakest, status = status }
	end
	local function paint()
		local derived = me().derived
		local held = Facts.held(State.world, localId())
		count.Text = `{derived.conquered} of {derived.conquerCap} places held`
		hint.Text = if full()
			then "All full! Give up a weak place to take a better one."
			else "Weakest first. You still have room for more."
		hint.TextColor3 = if full() then Theme.tones.honey.light else Theme.textDim
		empty.Visible = #held == 0
		hint.Visible = #held > 0
		local at: { [string]: number } = {}
		for i, id in held do
			at[id] = i
			if not rows[id] then
				addRow(id)
			end
			local row = rows[id]
			local state = State.world.territories[id]
			local words = bonusText(Territories.kinds[Territories.byId[id].kind])
			row.root.LayoutOrder = i
			row.weakest.Visible = i == 1 and #held > 1
			row.status.Text = if state.capturer then "Under attack!  " .. words else words
			row.status.TextColor3 = if state.capturer then Theme.bad else Theme.textDim
		end
		for id, row in rows do
			if not at[id] then
				row.root:Destroy()
				rows[id] = nil
			end
		end
	end
	local dirty = true
	for _, path in { "world.territories", "me.derived.conquered", "me.derived.conquerCap" } do
		ctx.observe(path, function()
			dirty = true
		end)
	end
	ctx.tick(function()
		if dirty then
			dirty = false
			paint()
		end
	end)
end

---------------------------------------------------------------- armies

local function armies(ctx: Window.Context)
	local gap = 12
	local cardHeight = 118 + View.touch + 10
	local top = Ui.frame({ Size = UDim2.new(1, 0, 0, cardHeight), Parent = ctx.body }, { Ui.list("x", gap) })
	local width = (ctx.width - gap * 3) / 4
	local paints: { () -> () } = {}
	for i, key in ARMIES do
		local open = i <= me().derived.armySlots and me().armies[key] ~= nil
		local color = if open then ARMY_COLORS[i] else Theme.tones.stone.face
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.fromOffset(width, cardHeight),
			BackgroundColor3 = Theme.paper:Lerp(Ui.shade(color, -0.4), 0.55),
			Parent = top,
		})
		Art.dress(
			card,
			color,
			width,
			cardHeight,
			{ sign = "•", light = if open then Vector2.new(0.16, 0.55) else nil, rim = 0.6 }
		)
		Ui.frame({
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = Theme.white,
			Parent = card,
		}, {
			Ui.corner(16),
			Ui.stroke(3),
			Ui.gloss(Ui.shade(color, 0.35), color),
			Art.rim(16, 3, 0.4) :: any,
		})
		if not open then
			Ui.fit(`Army {key}`, 26, {
				Position = UDim2.fromOffset(14, 8),
				Size = UDim2.new(1, -28, 0, 30),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = card,
			}, 3)
			Icons.at("lock", 64, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 58),
				Parent = card,
			})
			Ui.fit(`Learn {Research.byId["army_" .. key].name}`, 21, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 10, 1, -16),
				Size = UDim2.new(1, -20, 0, 26),
				TextColor3 = Theme.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = card,
			})
			continue
		end
		local name = Ui.input("Army name", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, 0, 0, 46),
			TextColor3 = Theme.white,
			TextSize = 26,
			Parent = card,
		})
		name.TextScaled = true
		Ui.apply(Instance.new("UITextSizeConstraint"), { MaxTextSize = 26, Parent = name })
		local border = name:FindFirstChildOfClass("UIStroke") :: UIStroke
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		border.Color = Theme.ink
		name.FocusLost:Connect(function()
			local current = me().armies[key].name
			local text = name.Text:sub(1, 20)
			name.Text = current
			if text ~= current and text ~= "" then
				Actions.send(nil, nil, "RenameArmy", key, text)
			end
		end)
		local function plate(y: number, icon: string, words: TextLabel)
			Ui.frame({
				Position = UDim2.fromOffset(8, y),
				Size = UDim2.new(1, -16, 0, 31),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.35,
				Parent = card,
			}, { Ui.corner(10), Icons.at(icon, 29, { Position = UDim2.fromOffset(3, 1) }) :: any, words })
		end
		local count = Ui.fit("", 23, {
			Position = UDim2.fromOffset(36, 3),
			Size = UDim2.new(1, -42, 0, 26),
		}, 2)
		plate(51, "soldier", count)
		local status = Ui.fit("", 21, {
			FontFace = Theme.body,
			Position = UDim2.fromOffset(36, 4),
			Size = UDim2.new(1, -42, 0, 24),
		})
		plate(85, "flag", status)
		local act = Ui.button("", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -10),
			Size = UDim2.new(1, -20, 0, View.touch),
			TextSize = 25,
			Parent = card,
		}, function(button)
			if me().armies[key].target then
				Actions.send(button, nil, "SendArmy", key)
			else
				ctx.select("map")
			end
		end)
		local watch = Ui.button("Watch", "dew", {
			Name = "Watch",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -10, 1, -10),
			Size = UDim2.new(0.5, -14, 0, View.touch),
			TextSize = 25,
			Visible = false,
			Parent = card,
		}, function()
			Bridge.open:Fire(nil)
			Bridge.watch:Fire(key)
		end)
		table.insert(paints, function()
			local army = me().armies[key]
			local away = army.target ~= nil and squad(key) > 0
			watch.root.Visible = away
			act.root.Size = UDim2.new(if away then 0.5 else 1, if away then -14 else -20, 0, View.touch)
			if not name:IsFocused() then
				name.Text = army.name
			end
			local n = squad(key)
			count.Text = `{n} {if n == 1 then "soldier" else "soldiers"}`
			local target = if army.target then Facts.target(State.world, army.target) else nil
			status.Text = if target then target.name else "Resting at home"
			act.setText(if army.target then "Call home" else "Send out")
			act.setTone(if army.target then "berry" else "leaf")
		end)
	end

	Art.section(
		"Barracks",
		Theme.tones.dew.face,
		{ Position = UDim2.fromOffset(0, cardHeight + 8), Parent = ctx.body }
	)
	local rowHeight = View.touch + 14
	local columns = if ctx.width > 1000 then 2 else 1
	local rowWidth = (ctx.width - 26 - 10 * (columns - 1)) / columns
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, cardHeight + 48),
		Size = UDim2.new(1, 0, 1, -cardHeight - 48),
		Parent = ctx.body,
	}, {
		Ui.grid(UDim2.fromOffset(rowWidth, rowHeight), 10),
		Ui.pad(4),
	})
	local empty = Ui.body("Build a Sentry Mound or a Soldier Den to raise your first army.", 24, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, cardHeight + 90),
		Size = UDim2.new(0.8, 0, 0, 60),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	})
	type Row = { root: Frame, paint: () -> () }
	local rows: { [string]: Row } = {}
	local function addRow(uid: string, def: Types.BuildingDef): Row
		local room = rowHeight + 24 + (View.touch + 4) * 4
		local root = Art.row(
			Cards.tint(def.rarity),
			rowWidth,
			rowHeight,
			Model3D.building(def.id, Cards.colonyColor(), {
				Size = UDim2.fromOffset(rowHeight - 4, rowHeight - 4),
			}),
			{ LayoutOrder = def.order * 10000 + (tonumber(uid) or 0), Parent = listing },
			{
				Ui.fit(def.name, 25, {
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 - 28),
					Size = UDim2.new(1, -room, 0, 28),
				}, 2.5) :: GuiObject,
				Ui.fit(Facts.headline(def).text, 21, {
					FontFace = Theme.body,
					TextColor3 = Theme.textDim,
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 + 2),
					Size = UDim2.new(1, -room, 0, 24),
				}),
			}
		)
		local buttons: { Ui.Button } = {}
		for i, key in ARMIES do
			local button = Ui.button(key, "stone", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8 - (4 - i) * (View.touch + 4), 0.5, 0),
				Size = UDim2.fromOffset(View.touch, View.touch),
				TextSize = 27,
				Parent = root,
			}, function(self)
				Actions.send(self, nil, "AssignBarracks", uid, key)
			end)
			button.setEnabled(i <= me().derived.armySlots)
			buttons[i] = button
		end
		return {
			root = root,
			paint = function()
				for i, key in ARMIES do
					buttons[i].setTone(if (me().assign[uid] or "1") == key then "honey" else "bark")
				end
			end,
		}
	end
	local function paint()
		local any = false
		for uid, b in me().buildings do
			local def = Buildings.byId[b.id]
			if def.unit then
				any = true
				rows[uid] = rows[uid] or addRow(uid, def)
				rows[uid].paint()
			end
		end
		for uid, row in rows do
			if not me().buildings[uid] then
				row.root:Destroy()
				rows[uid] = nil
			end
		end
		empty.Visible = not any
		for _, fn in paints do
			fn()
		end
	end
	ctx.observe("me.buildings", paint)
	ctx.observe("me.assign", paint)
	ctx.observe("me.armies", paint)
end

---------------------------------------------------------------- spells

-- One card for each crowned queen, with what she casts and the way to aim it.
local function spells(ctx: Window.Context)
	local crowned = table.clone(me().queens.equipped)
	local again = false
	ctx.observe("me.queens.equipped", function()
		if again then
			task.defer(ctx.select, "spells")
		end
		again = true
	end)
	if #crowned == 0 then
		local owned = next(me().queens.owned) ~= nil
		local empty = Art.empty(
			"plum",
			"court",
			"queens",
			if owned
				then "Your queens know strong spells. Give one of them the crown!"
				else "A queen can cast spells on your enemies. Invite one to your colony!",
			{ Parent = ctx.body }
		)
		Ui.button(if owned then "Crown a queen" else "Get a queen", "honey", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 14),
			Size = UDim2.fromOffset(280, View.touch),
			TextSize = 26,
			Parent = empty,
		}, function()
			Bridge.open:Fire("queens", if owned then "queens" else "court")
		end)
		empty.Position = UDim2.new(0.5, 0, 0.5, -View.touch / 2)
		return
	end
	local width = ctx.width - 16
	local note = "Aim a spell anywhere in the yard. All your queens share one wait."
	Ui.body(note, 22, {
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 0, 30),
		TextColor3 = Theme.textDim,
		Parent = ctx.body,
	})
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 1, -36),
		Parent = ctx.body,
	}, { Ui.list("y", 12), Ui.pad(4, 6, 8, 4) })
	local buttonWidth = if View.compact then 190 else 210
	local portrait = 168
	local room = width - portrait - buttonWidth - 48
	local paints: { () -> () } = {}
	for i, id in crowned do
		local queen, spell = Queens.byId[id], Spells.byQueen[id]
		local words = math.max(56, Ui.room(spell.text, room))
		local height = math.max(portrait, 52 + 30 + words + 46)
		local color = spell.color
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = Theme.paper:Lerp(Ui.shade(color, -0.4), 0.5),
			Parent = listing,
		})
		Art.dress(card, color, width, height, { sign = "•", rim = 0.6 })
		Ui.frame({
			Size = UDim2.new(0, portrait, 1, 0),
			BackgroundColor3 = Theme.white,
			Parent = card,
		}, {
			Ui.corner(16),
			Ui.stroke(3.5),
			Ui.gloss(Ui.shade(color, 0.15), Ui.shade(color, -0.4)),
			Art.rim(16, 3, 0.4, Ui.shade(color, 0.5)) :: any,
			Icons.queen(id, {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.new(1, -8, 1, -8),
				ZIndex = 2,
			}, nil, (portrait - 8) / (height - 8)),
		})
		local left = portrait + 16
		Ui.fit(spell.name, 34, {
			Position = UDim2.fromOffset(left, 8),
			Size = UDim2.fromOffset(room, 40),
			TextColor3 = Ui.shade(color, 0.45),
			Parent = card,
		}, 3.5)
		Ui.fit(`{queen.name}, {queen.title}`, 21, {
			FontFace = Theme.body,
			Position = UDim2.fromOffset(left, 50),
			Size = UDim2.fromOffset(room, 26),
			TextColor3 = Theme.textDim,
			Parent = card,
		})
		Ui.body(spell.text, 24, {
			Position = UDim2.fromOffset(left, 80),
			Size = UDim2.fromOffset(room, words),
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = card,
		})
		local facts = Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -8),
			Size = UDim2.fromOffset(room, 34),
			Parent = card,
		}, { Ui.list("x", 8) })
		Art.chip(
			"clock",
			`Every {Format.time(Spells.rest(id))}`,
			{ LayoutOrder = 1, Size = UDim2.fromOffset(142, 32), Parent = facts }
		)
		if not View.compact then
			Art.chip(
				"soldier",
				"Grows with your army",
				{ LayoutOrder = 2, Size = UDim2.fromOffset(235, 32), Parent = facts }
			)
		end
		local bar = Ui.bar(color, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, -View.touch / 2 - 12),
			Size = UDim2.fromOffset(buttonWidth, 30),
			Parent = card,
		}, 20)
		local button = Ui.button("Cast!", "leaf", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 22),
			Size = UDim2.fromOffset(buttonWidth, View.touch + 6),
			TextSize = 30,
			Parent = card,
		}, function()
			Bridge.aim:Fire(id)
		end)
		if i == 1 then
			Guide.mark("castspell", button.root)
		end
		table.insert(paints, function()
			local rest, wait = Spells.rest(id), me().spells.readyAt - Clock.now()
			bar.set(
				1 - math.clamp(wait / rest, 0, 1),
				if wait > 0 then `Ready in {Format.time(math.ceil(wait))}` else "Ready!"
			)
			button.setEnabled(wait <= 0)
		end)
	end
	local function paint()
		for _, fn in paints do
			fn()
		end
	end
	ctx.observe("me.spells", paint)
	ctx.tick(paint)
end

---------------------------------------------------------------- dig queue

local function digs(ctx: Window.Context)
	local _, _, crew = Art.section("", Theme.tones.honey.face, { Parent = ctx.body })
	ctx.observe("me.derived", function(derived: any)
		crew.Text = Facts.diggers(derived)
	end)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	local empty = Art.empty(
		"honey",
		"tunnel",
		"shovel",
		"No digs under way. Place something from your stash!",
		{ Parent = ctx.body }
	)
	local rowHeight = View.touch + 26
	type Row = { root: Frame, first: Ui.Button, bar: Ui.Bar, crew: Frame, def: Types.BuildingDef }
	local rows: { [string]: Row } = {}
	local function paintBars()
		local crews = Digging.crews(me())
		for uid, row in rows do
			local site = me().buildings[uid]
			local n = if site and site.doneAt then crews[uid] or 0 else 0
			row.crew.Visible = n > 0
			(row.crew:FindFirstChildOfClass("TextLabel") :: TextLabel).Text = `x{n}`
			local b = me().buildings[uid]
			if b then
				row.bar.set(
					Digging.progress(b, row.def, Clock.now()),
					Facts.digLeft(b, Clock.now()) or "Waiting for a digger"
				)
			end
		end
	end
	local function paint()
		local at: { [string]: number } = {}
		for i, uid in me().digQueue do
			at[uid] = i
			local b = me().buildings[uid]
			if b and not rows[uid] then
				local def = Buildings.get(b.id)
				local bar = Ui.bar(Theme.tones.honey.face, {
					Position = UDim2.new(0, rowHeight + 14, 1, -40),
					Size = UDim2.new(1, -rowHeight - 194, 0, 28),
				}, 19)
				local crewed = Ui.frame({
					Name = "Diggers",
					Position = UDim2.new(1, -262, 0, 6),
					Size = UDim2.fromOffset(82, 34),
				}, {
					Icons.at("shovel", 34) :: any,
					Ui.fit(
						"",
						26,
						{ Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -36, 1, 0) },
						2.5
					),
				})
				local root = Art.row(
					Cards.tint(def.rarity),
					ctx.width - 16,
					rowHeight,
					Model3D.building(def.id, Cards.colonyColor(), {
						Size = UDim2.fromOffset(rowHeight - 4, rowHeight - 4),
					}),
					{ Parent = listing },
					{
						Ui.fit(def.name, 27, {
							Position = UDim2.fromOffset(rowHeight + 14, 8),
							Size = UDim2.new(1, -rowHeight - 280, 0, 30),
						}, 2.5) :: GuiObject,
						crewed,
						bar.root,
					}
				)
				rows[uid] = {
					root = root,
					bar = bar,
					crew = crewed,
					def = def,
					first = Ui.button("Dig first", "leaf", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(150, View.touch),
						TextSize = 24,
						Parent = root,
					}, function(button)
						Actions.send(button, nil, "PrioritizeDig", uid)
					end),
				}
			end
		end
		for uid, row in rows do
			if not at[uid] then
				row.root:Destroy()
				rows[uid] = nil
			else
				row.root.LayoutOrder = at[uid]
				row.first.setEnabled(at[uid] > 1)
			end
		end
		empty.Visible = next(rows) == nil
		paintBars()
	end
	ctx.observe("me.digQueue", paint)
	ctx.tick(paintBars)
end

return {
	title = "Army",
	icon = "swarm",
	width = 1280,
	height = 780,
	tabs = {
		{ id = "map", label = "The Yard", icon = "picnic", tone = "leaf" },
		{ id = "land", label = "My Land", icon = "flag", tone = "plum" },
		{ id = "armies", label = "Armies", icon = "soldier", tone = "berry" },
		{ id = "spells", label = "Spells", icon = "event", tone = "dew" },
		{ id = "digs", label = "Digs", icon = "shovel", tone = "honey" },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "armies" then
			armies(ctx)
		elseif ctx.tab == "land" then
			land(ctx)
		elseif ctx.tab == "spells" then
			spells(ctx)
		elseif ctx.tab == "digs" then
			digs(ctx)
		else
			map(ctx, ctx.detail)
		end
	end,
} :: Window.Screen
