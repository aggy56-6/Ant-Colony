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
local Marks = require(UI.Marks)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local TextFit = require(UI.TextFit)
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
	Theme.tones.leaf.face,
	Theme.tones.plum.face,
}
local ARMY_TONES = { "berry", "dew", "leaf", "plum" }
local MAP_REACH = 725 -- studs from the middle to the edge of the map
local MAX_PLAN = 10
local SLACK = 0.62 -- how far the view may go, in sizes of the map from its middle
local FINGER, FINGERTIP = 32, 22 -- how far from the middle of a place a tap still means it: at least so many real pixels
local STEP = 17 -- between two dots of a trail
local AGAIN = 1 -- seconds in which a map that opens again is the same one: the phone was turned
local GRASS, TUFT, WORN = Color3.fromRGB(92, 98, 58), Color3.fromRGB(74, 82, 48), Color3.fromRGB(150, 116, 74)
local KIND_ICON: { [string]: string } = {
	Picnic = "picnic",
	StumpFort = "stump",
	FlowerLab = "flower",
	DewWell = "dew",
	PebbleGarrison = "m:pebbles",
	TwigCamp = "twig",
	Home = "home",
}
local KIND_TONE: { [string]: string } = { PebbleGarrison = "stone", TwigCamp = "honey", Home = "berry" }
local NODE_SIZE: { [string]: number } = { Picnic = 56, Home = 46, TwigCamp = 38 } -- drawn; taps reach further, see FINGER
local PLACE, PLACE_PHONE = 42, 57 -- any other place, and the least on a phone
local KIND_TILE = 50 -- a kind of barracks on the card of its army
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
	return Art.muted(if color then Palette.colony[color] or Palette.neutral else Palette.neutral)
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
-- A building in a room lit in the colour of its rarity.
local function portrait(def: Types.BuildingDef, size: number): Frame
	return Ui.frame({ Name = "Portrait", Size = UDim2.fromOffset(size, size) }, {
		Art.den(Cards.tint(def.rarity), size, size, math.floor(size * 0.16)),
		Model3D.building(def.id, Cards.colonyColor(), {
			Position = UDim2.fromScale(0.02, 0),
			Size = UDim2.fromScale(0.96, 0.96),
			ZIndex = 3,
		}),
	})
end
-- A soldier is as rare as the barracks it comes from; what only lives in the wild has no rarity.
local UNIT_RARITY: { [string]: string } = {}
for _, def in Buildings.list do
	if def.unit and not UNIT_RARITY[def.unit] then
		UNIT_RARITY[def.unit] = def.rarity
	end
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

-- The place a lesson is about, if it is one of the map, and whether the player is to choose it there.
local function lessonPlace(detail: string?): (string?, boolean)
	local id = if detail then detail:match("^%??(.+)$") else nil
	local there = id ~= nil and Facts.target(State.world, id) ~= nil
	return if there then id else nil, detail ~= nil and detail:sub(1, 1) == "?"
end
local LESSON_ZOOM = if View.compact then 1.6 else 2.3
local LESSON_GROWS = 1.25 -- the place itself, over its neighbours
local PULL = 1 -- seconds another place may stay selected, or its own out of sight, while a lesson needs it

local left = { id = "", at = -100 } -- what was selected when the map was last closed, and when
local function map(ctx: Window.Context, focus: string?)
	-- "?pebble_1" only looks at that place: a lesson wants the player to choose it
	focus = focus or Guide.wanted("colony") -- however the window was opened
	if focus and not lessonPlace(focus) then
		focus = nil
	end
	local sight = if focus then focus:match("^%?(.+)$") else nil
	focus = if sight then nil else focus
	local mine = Facts.slotOf(State.world, localId())
	local turn = math.pi - (if mine then ((tonumber(mine) :: number) - 1) * math.pi / 3 else 0) -- own plot at the bottom
	local cos, sin = math.cos(turn), math.sin(turn)
	local sideWidth = if View.compact then 400 else 380
	local mapWidth = ctx.width - sideWidth - 14
	local mapHeight = ctx.height
	local upright = View.upright -- the details lie under the map there
	if upright then
		sideWidth = math.clamp(math.floor(ctx.height * 0.5), 440, 540)
		mapWidth, mapHeight = ctx.width, ctx.height - sideWidth - 12
	end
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
	local whole = math.min(mapWidth, mapHeight) / size * 0.92 -- the zoom that shows all of it
	local overlays: { GuiObject } = {}
	local tapped: (Vector2) -> ()
	local moved: () -> ()
	local canvas = Canvas.new({
		parent = ctx.body,
		name = "Map",
		lesson = "yard",
		width = mapWidth,
		height = mapHeight,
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
	Ui.apply(canvas.view, {
		BackgroundColor3 = GRASS,
		BackgroundTransparency = 0,
		Parent = ctx.body,
	}, {})
	Ui.frame({ -- thick enough to cover the corners, which are cut off square
		Size = UDim2.fromOffset(mapWidth, mapHeight),
		ZIndex = 4,
		Parent = ctx.body,
	}, { Ui.stroke(7, Theme.ink) })
	local yard = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Parent = canvas.ground,
	})
	local scatter = Random.new(7) -- the same tufts every time
	for _ = 1, if Motion.plain then 0 else 40 do
		local angle, reach = scatter:NextNumber(0, math.pi * 2), scatter:NextNumber(0.2, 1.1) * size / 2
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				size / 2 + math.cos(angle) * reach,
				size / 2 + math.sin(angle) * reach
			),
			Size = UDim2.fromOffset(scatter:NextInteger(14, 44), scatter:NextInteger(8, 20)),
			BackgroundColor3 = TUFT,
			Parent = yard,
		}, { Ui.round() })
	end
	for slot = 1, Game.MAX_PLAYERS do
		local at = Territories.plotCFrame(slot).Position
		local spot = place(at)
		-- Steps of worn ground, because nothing may be turned on a canvas: turned things are not cut off at its edge.
		local dots = math.floor(at.Magnitude * perStud / STEP)
		for i = 3, dots - 1 do
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = place(at * (i / dots)),
				Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = WORN,
				ZIndex = 2,
				Parent = yard,
			}, { Ui.round() })
		end
		local plot = State.world.plots[tostring(slot)]
		local color = if plot.owner then ownerColor(plot.owner) else TUFT
		local wide = math.round(LAND * perStud)
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = spot,
			Size = UDim2.fromOffset(wide, wide),
			BackgroundColor3 = color:Lerp(Theme.soil, 0.45),
			ZIndex = 2,
			Parent = yard,
		}, { Ui.round(), Ui.stroke(4, color:Lerp(Theme.ink, 0.45)) })
	end
	Icons.at("market", 56, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = place(Territories.MARKET.Position),
		ZIndex = 3,
		Parent = yard,
	})

	---------------------------------------------------------------- details

	local side = Ui.card({
		AnchorPoint = if upright then Vector2.new(0, 1) else Vector2.new(1, 0),
		Position = if upright then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 0),
		Size = if upright then UDim2.new(1, 0, 0, sideWidth) else UDim2.new(0, sideWidth, 1, 0),
		BackgroundColor3 = Art.earth,
		Parent = ctx.body,
	})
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
		local bright = false -- only the first that could go
		for i, key in ARMIES do
			local slot = me().armies[key]
			local open = slot ~= nil and i <= me().derived.armySlots
			local here = open and slot.target == target.id
			local text = if not open
				then "Locked"
				elseif #plan > 0 then `{slot.name}: go!`
				elseif here then "Recall " .. slot.name
				else "Send " .. slot.name
			local tone = if here and #plan == 0 then "berry" elseif open and not bright then "leaf" else "bark"
			bright = bright or tone == "leaf"
			local button = Ui.button(text, tone, {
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
			Art.face(button, if open then "soldier" else "lock", if open then ARMY_TONES[i] else "stone", 36)
			button.setTint(ARMY_TONES[i])
			button.setEnabled(open)
			Guide.mark("send:" .. key, button.root)
			Guide.mark(`send:{key}:{target.id}`, button.root) -- a lesson is about this army at this place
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
		local color = if kind and owner then ownerColor(owner) else Theme.paperEdge
		local isHome = kind ~= nil and kind.kind == "Home"
		local resident = if isHome then State.world.plots[tostring(target.homeSlot)] else nil
		local travels = (tonumber(me().settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
		-- a phone has no row to spare for the way there: it takes the picture's place, which the map shows anyway
		local tight = travels and View.compact
		local left, right = if tight then 16 else 112, if tight then 164 else 12
		local icon = if kind then KIND_ICON[kind.kind] else "event"
		local hero = Ui.frame({
			Size = UDim2.new(1, 0, 0, 100),
			Parent = content,
		}, {
			Ui.frame({ Name = "Owner", Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = color }) :: any,
			Ui.fit(target.name, 30, {
				Position = UDim2.fromOffset(left, 16),
				Size = UDim2.new(1, -left - right, 0, 36),
				ZIndex = 3,
			}) :: any,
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
					TextColor3 = Theme.textDim,
					ZIndex = 3,
				}
			),
		})
		if not tight then
			Art.den(Theme.bands[4], 88, 80, 12, { Position = UDim2.fromOffset(12, 16), Parent = hero })
			Icons.view(icon, {
				Position = UDim2.fromOffset(18, 16),
				Size = UDim2.fromOffset(76, 76),
				ZIndex = 3,
				Parent = hero,
			})
		end
		local top = 110
		if travels then
			local mineToo = resident ~= nil and resident.owner == localId()
			Ui.button(if mineToo then "Go home" else "Go there", "bark", {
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
			end).setTint("dew")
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
				Position = UDim2.fromOffset(36, 2),
				Size = UDim2.new(1, -40, 0, 28),
			})
			local flag = icon == "flag"
			Ui.frame({ LayoutOrder = order, Size = UDim2.new(1, -4, 0, 32), Parent = info }, {
				(if flag
					then Marks.at("army", 24, { Position = UDim2.fromOffset(4, 4) }, {
						Theme.light,
						Theme.ink,
						tint or Theme.amber,
					})
					else Art.hole(icon, 28, 28, nil, { Position = UDim2.fromOffset(2, 2) })) :: GuiObject,
				label,
			})
			return label
		end
		if kind and owner == localId() then
			-- near the top, so that a phone shows it without scrolling
			local tall = View.touch - 6
			Ui.frame({ LayoutOrder = 0, Size = UDim2.new(1, -4, 0, tall), Parent = info }, {
				Marks.at("army", 28, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 4, 0.5, 0),
				}, { Theme.light, Theme.ink, color }) :: GuiObject,
				Ui.fit(ownerName(owner), 25, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 44, 0.5, 0),
					Size = UDim2.new(1, -204, 0, 30),
				}),
				Ui.button("Give up", "bark", {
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
			local bar = Art.meter(
				Theme.light,
				{ LayoutOrder = -1, Size = UDim2.new(1, -10, 0, 38), Parent = info },
				21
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
					TextColor3 = Theme.amber,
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
				then Theme.good
				elseif odds.level == "even" then Theme.amber
				else Theme.bad
			Ui.frame({ Name = "Odds", LayoutOrder = 0, Size = UDim2.new(1, -4, 0, 60), Parent = info }, {
				Ui.fit(odds.text, 27, {
					Position = UDim2.fromOffset(4, 2),
					Size = UDim2.new(1, -8, 0, 31),
					TextColor3 = tone,
				}),
				Ui.fit(
					`Your power {Format.short(me().derived.power)}, theirs {Format.short(
						math.round(odds.need)
					)}`,
					21,
					{
						Position = UDim2.fromOffset(4, 32),
						Size = UDim2.new(1, -8, 0, 24),
						TextColor3 = Theme.textDim,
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
					local rarity = UNIT_RARITY[guard.unit.id]
					local tint = if rarity then Ui.shade(Cards.tint(rarity), 0.55) else nil
					local words = line("soldier", `{guard.count}x {guard.unit.name}{note}`)
					if rarity and tint then
						words.TextColor3 = tint
						words.Size = UDim2.new(1, -128, 0, 28)
						local row = words.Parent :: Frame
						Cards.band(rarity, {
							Position = UDim2.fromOffset(-2, 2),
							Size = UDim2.fromOffset(5, 28),
							Parent = row,
						})
						Cards.word(rarity, 21, {
							TextColor3 = Ui.shade(Cards.tint(rarity), 0.55),
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.new(1, -4, 0, 3),
							Size = UDim2.fromOffset(84, 26),
							TextXAlignment = Enum.TextXAlignment.Right,
							Parent = row,
						})
					end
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
			Ui.button("Full! Give land up first", "bark", {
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
			Ui.button(if at then `Stop {at} of route` else "Add to route", if at then "honey" else "bark", {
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
		ring: Frame,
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
		local scale = Instance.new("UIScale")
		scale.Parent = button
		button.SelectionGained:Connect(function() -- a controller leads the view along
			local at, x, y, zoom = nodes[id].at, canvas.at()
			local off = (at - Vector2.new(x, y)):Abs() * zoom + Vector2.one * nodeSize
			if off.X > mapWidth / 2 or off.Y > mapHeight / 2 then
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
		})
		local ring = Ui.frame({ -- round the one the panel is about
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 22, 1, 22),
			Visible = false,
			Parent = body,
		}, { Ui.round(), Ui.stroke(5, Theme.light) })
		local disc = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.round(),
			stroke :: any,
			Icons.view(icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.48),
				Size = UDim2.fromScale(0.8, 0.8),
			}),
		})
		disc:SetAttribute("Round", true)
		button:SetAttribute("Round", true)
		Guide.mark("place:" .. id, button, disc)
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
			ring = ring,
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
	-- A small plate pointing at a place: up at what is over it, or down.
	local function sign(name: string, text: string, color: Color3, wide: number, down: boolean): Frame
		local root = Ui.frame({
			Name = name,
			AnchorPoint = Vector2.new(0.5, if down then 1 else 0),
			Size = UDim2.fromOffset(wide, if down then 28 else 42),
			ZIndex = 9,
			Parent = yard,
		}, {
			Ui.frame({ -- its point
				AnchorPoint = Vector2.new(0.5, if down then 1 else 0),
				Position = UDim2.fromScale(0.5, if down then 1 else 0),
				Size = UDim2.fromOffset(14, 14),
				BackgroundColor3 = color,
			}),
			Ui.frame({
				Position = UDim2.fromOffset(0, if down then 0 else 8),
				Size = UDim2.new(1, 0, 1, -8),
				BackgroundColor3 = color,
				ZIndex = 2,
			}, {
				Ui.fit(text, 27, {
					Position = UDim2.fromOffset(6, 2),
					Size = UDim2.new(1, -12, 1, -4),
					TextColor3 = Theme.ink,
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			}),
		})
		keepSize(root)
		return root
	end
	local you = if homeNode then sign("You", "YOU", Theme.light, 74, false) else nil
	local try = sign("Try", "NEXT", Theme.amber, 54, true)
	local lesson: string?, choosing = lessonPlace(Guide.wanted("colony"))
	local advised: string? = nil -- the place that the Attack button would go for
	local seat: () -> ()
	local function advise()
		local character = (Players.LocalPlayer :: Player).Character :: Model?
		local from = if character
			then character:GetPivot().Position
			else (if mine
				then Territories.plotCFrame(tonumber(mine) :: number).Position
				else Vector3.zero)
		local plan = March.plan(me(), State.world, localId(), Clock.now(), from)
		advised = if plan.act == "attack" and plan.place and nodes[plan.place] then plan.place else nil
		try.Visible = advised ~= nil and lesson == nil -- a lesson has a place of its own
		seat()
	end
	local dot = Ui.frame({ -- where the avatar stands
		Name = "Here",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Theme.tones.dew.face,
		Visible = false,
		ZIndex = 8,
		Parent = yard,
	}, { Ui.round(), Ui.stroke(4, Theme.light) })
	keepSize(dot)
	ctx.tick(function()
		local character = (Players.LocalPlayer :: Player).Character :: Model?
		dot.Visible = character ~= nil
		if character then
			dot.Position = place(character:GetPivot().Position)
		end
	end)

	local zoomed = 0
	seat = function()
		local node = if advised then nodes[advised] else nil
		if node and zoomed > 0 then
			-- on the rim of its own place, not on the neighbour's
			try.Position = UDim2.fromOffset(
				size / 2 + node.at.X,
				size / 2 + node.at.Y - node.size / 2 / math.sqrt(zoomed) - 2 / zoomed
			)
		end
	end
	function moved()
		local _, _, zoom = canvas.at()
		if zoom == zoomed then
			return
		end
		zoomed = zoom
		local bigger = 1 / math.sqrt(zoom) -- places grow and shrink half as much as the ground
		for id, node in nodes do
			node.scale.Scale = bigger * (if id == lesson then LESSON_GROWS else 1)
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
		seat()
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
	local function toLesson(at: string, jump: boolean?)
		local node = nodes[at]
		if node then
			(if jump then canvas.place else canvas.glide :: any)(node.at.X, node.at.Y, LESSON_ZOOM)
		end
	end
	if lesson and nodes[lesson] then
		advise()
		toLesson(lesson, true)
	elseif View.compact then -- at the place asked for, or at the player's own mound
		local asked = if sight
			then Facts.target(State.world, sight)
			elseif focus or again then Facts.target(State.world, selected)
			else nil
		local at = if asked
			then asked.position
			elseif mine then Territories.plotCFrame(tonumber(mine) :: number).Position
			else Vector3.zero
		local from = groundAt(at)
		advise()
		local ahead = if advised and not asked then nodes[advised] else nil
		if ahead then -- the player's mound and where to go next, if both fit
			local way = ahead.at - from
			from += way * math.min(0.5, mapHeight * 0.36 / math.max(1, way.Magnitude))
		end
		canvas.place(from.X, from.Y, 1)
	else
		canvas.place(all())
	end
	overlays = {
		Controls.new(ctx.body, canvas, function()
			canvas.glide(all())
		end, true),
	}

	function paintNodes()
		local worth = TrophyHunt.worth()
		advise()
		for id, node in nodes do
			local territory = State.world.territories[id]
			local def = Territories.byId[id]
			local owner = if territory then territory.owner else nil
			if def and def.kind == "Home" and not owner then
				owner = State.world.plots[tostring(def.homeSlot)].owner
			end
			local own = owner == localId()
			local color = if def
				then (if own then Cards.colonyColor() else ownerColor(owner))
				else Theme.tones.berry.face
			node.disc.BackgroundColor3 = if owner or not def then color else Theme.soil
			node.ring.Visible = id == selected
			node.stroke.Color = if raidOn(id)
				then Theme.bad
				elseif territory and territory.capturer then ownerColor(territory.capturer)
				elseif id == advised then Theme.amber
				elseif own then Theme.light
				else Theme.ink
			node.stroke.Thickness = if own or id == advised then 5 else 3.5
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
					}, true)
					else nil
			end
			if node.prize then
				node.prize.Visible = worth[residentOf(id) or ""] ~= nil and id ~= lesson
			end
			local safe = territory ~= nil and territory.protectedUntil ~= nil and id ~= lesson
			local button = node.disc:FindFirstAncestorWhichIsA("TextButton") :: TextButton
			button.ZIndex = if id == lesson then 10 elseif id == selected then 6 else 5 -- nothing lies over what the light is on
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
						Ui.label(key, 20, {
							Size = UDim2.fromScale(1, 1),
							TextXAlignment = Enum.TextXAlignment.Center,
						}),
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

	-- The window may be open already when a lesson comes to its place, and the player may wander off from it.
	local strayed = 0
	ctx.tick(function()
		local now, choose_ = lessonPlace(Guide.wanted("colony"))
		if now ~= lesson or choose_ ~= choosing then
			lesson, choosing, strayed = now, choose_, 0
			zoomed = 0 -- sizes anew
			moved()
			if now then
				if not choose_ then
					selected = now
				end
				toLesson(now)
			end
			details()
			paintNodes()
			return
		end
		local node = if now then nodes[now] else nil
		if not now or not node then
			return
		end
		local x, y, zoom = canvas.at()
		local off = (node.at - Vector2.new(x, y)):Abs() * zoom
		local away = off.X > mapWidth / 2 - 40 or off.Y > mapHeight / 2 - 40 or zoom < LESSON_ZOOM * 0.6
		local wrong = not choose_ and selected ~= now
		if canvas.dragged() or not (away or wrong) then
			strayed = 0
			return
		end
		strayed += 0.25
		if strayed >= PULL then
			strayed = 0
			if wrong then
				selected = now
				details()
				paintNodes()
			end
			toLesson(now)
		end
	end)

	local hasTable = false
	for _, b in me().buildings do
		hasTable = hasTable or (b.id == "war_table" and b.built)
	end
	if hasTable then
		local overhead = Ui.button("Overhead", "bark", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(12, mapHeight - 12),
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
	local _, _, count = Art.section("", nil, { Parent = ctx.body })
	local hint = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 3),
		Size = UDim2.new(1, -330, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = ctx.body,
	}, 3)
	-- Upright the hint has its own line, and the buttons of a place are under its name.
	local upright = View.upright
	local top = if upright then 76 else 40
	if upright then
		hint.AnchorPoint, hint.Position = Vector2.zero, UDim2.fromOffset(4, 38)
		hint.Size, hint.TextXAlignment = UDim2.new(1, -8, 0, 30), Enum.TextXAlignment.Left
	end
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local empty =
		Art.empty(nil, "flag", "You hold no land yet. Send an army from the map!", { Parent = ctx.body })
	local rowHeight = View.touch + 26
	local wide = if View.compact then 118 else 140
	local rows: { [string]: { root: Frame, weakest: TextLabel, status: TextLabel } } = {}
	local function addRow(id: string)
		local target = Facts.target(State.world, id) :: Facts.Target
		local kind = target.kind :: Types.TerritoryKindDef
		local room = rowHeight + 24 + (if upright then 0 else wide * 2 + 18)
		local status = Ui.fit("", 21, {
			TextColor3 = Theme.textDim,
			Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 + 4),
			Size = UDim2.new(1, -room, 0, 25),
		})
		local weakest = Ui.fit("Weakest", 20, {
			Position = UDim2.new(1, if upright then -110 else -room + rowHeight - 86, 0, 12),
			Size = UDim2.fromOffset(96, 24),
			TextColor3 = Theme.amber,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local root = Art.row(
			nil,
			ctx.width - 16,
			rowHeight,
			Art.hole(KIND_ICON[kind.kind], rowHeight, rowHeight, KIND_TONE[kind.kind]),
			{ Name = id, Parent = listing },
			{
				Ui.fit(target.name, 27, {
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 - 30),
					Size = UDim2.new(1, -room - 100, 0, 30),
				}) :: GuiObject,
				status,
				weakest,
			}
		)
		local show = Ui.button("Show", "bark", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -18 - wide, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			Bridge.open:Fire("colony", id)
		end)
		show.setTint("dew")
		local drop = Ui.button("Give up", "bark", {
			Name = "GiveUp",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 24,
			Parent = root,
		}, function()
			giveUp(id)
		end)
		drop.setTint("berry")
		if upright then
			root.Size += UDim2.fromOffset(0, View.touch + 10)
			for i, button in { show, drop } do
				button.root.AnchorPoint = Vector2.new(0, 1)
				button.root.Position = UDim2.new((i - 1) / 2, if i == 1 then 10 else 4, 1, -10)
				button.root.Size = UDim2.new(0.5, -14, 0, View.touch)
			end
		end
		rows[id] = { root = root, weakest = weakest, status = status }
	end
	local function paint()
		local derived = me().derived
		local held = Facts.held(State.world, localId())
		count.Text = `{derived.conquered} of {derived.conquerCap} places held`
		hint.Text = if full()
			then "All full! Give up a weak place to take a better one."
			else "Weakest first. You still have room for more."
		hint.TextColor3 = Theme.light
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
	local gap = 14
	local cardHeight = 118 + View.touch + 10
	-- Upright the armies stand two by two, and everything scrolls together.
	local upright = View.upright
	local page: GuiObject = if upright then Ui.scroll({ Parent = ctx.body }) else ctx.body
	local across = if upright then ctx.width - 16 else ctx.width
	local width = if upright then (across - 10 - gap) / 2 else (ctx.width - 10 - gap * 3) / 4
	local topHeight = if upright then cardHeight * 2 + gap else cardHeight
	local top = Ui.frame({
		Position = UDim2.fromOffset(5, 5),
		Size = if upright then UDim2.fromOffset(across - 10, topHeight) else UDim2.new(1, -10, 0, cardHeight),
		Parent = page,
	}, {
		if upright then Ui.grid(UDim2.fromOffset(width, cardHeight), gap) else Ui.list("x", gap),
	})
	local paints: { () -> () } = {}
	for i, key in ARMIES do
		local open = i <= me().derived.armySlots and me().armies[key] ~= nil
		local color = if open then ARMY_COLORS[i] else Theme.paperEdge
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.fromOffset(width, cardHeight),
			BackgroundColor3 = Art.earth,
			Parent = top,
		})
		Ui.frame({
			Name = "Army",
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = color:Lerp(Theme.ink, 0.25), -- dark enough for its light name
			Parent = card,
		})
		Art.hole("soldier", 46, 46, if open then ARMY_TONES[i] else "stone", { ZIndex = 2, Parent = card })
		if not open then
			Ui.fit(`Army {key}`, 26, {
				Position = UDim2.fromOffset(56, 8),
				Size = UDim2.new(1, -66, 0, 30),
				Parent = card,
			})
			Marks.at("lock", 48, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 62),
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
			Position = UDim2.fromOffset(46, 1),
			Size = UDim2.new(1, -46, 0, 44),
			ZIndex = 2,
			TextColor3 = Theme.light,
			TextSize = 28,
			Parent = card,
		})
		name.TextScaled = true
		Ui.apply(Instance.new("UITextSizeConstraint"), { MaxTextSize = 28, Parent = name })
		local border = name:FindFirstChildOfClass("UIStroke") :: UIStroke
		border:Destroy()
		name.FocusLost:Connect(function()
			local current = me().armies[key].name
			local text = name.Text:sub(1, 20)
			name.Text = current
			if text ~= current and text ~= "" then
				Actions.send(nil, nil, "RenameArmy", key, text)
			end
		end)
		local function words(y: number, color: Color3): TextLabel
			return Ui.fit("", 23, {
				Position = UDim2.fromOffset(14, y),
				Size = UDim2.new(1, -28, 0, 29),
				TextColor3 = color,
				Parent = card,
			})
		end
		local count, status = words(51, Theme.text), words(82, Theme.textDim)
		-- its barracks, the rarest first
		local crew = Ui.frame({
			Name = "Crew",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 57),
			Size = UDim2.fromOffset(0, KIND_TILE),
			Parent = card,
		}, { Ui.list("x", 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
		local crewed = ""
		local function paintCrew()
			local kinds: { Types.BuildingDef }, seen = {}, {} :: { [string]: boolean }
			for uid, b in me().buildings do
				local def = Buildings.byId[b.id]
				if def.unit and b.built and (me().assign[uid] or "1") == key and not seen[def.id] then
					seen[def.id] = true
					table.insert(kinds, def)
				end
			end
			table.sort(kinds, function(a, b)
				return a.order > b.order
			end)
			local shown = math.min(#kinds, math.max(1, math.floor((width - 150) / (KIND_TILE + 8))))
			local now = ""
			for k = 1, shown do
				now ..= kinds[k].id .. " "
			end
			if now == crewed then
				return
			end
			crewed = now
			Ui.clear(crew)
			for k = 1, shown do
				local tile = portrait(kinds[k], KIND_TILE)
				tile.LayoutOrder, tile.Parent = k, crew
			end
			local room = shown * (KIND_TILE + 8)
			crew.Size = UDim2.fromOffset(room, KIND_TILE)
			count.Size, status.Size = UDim2.new(1, -28 - room, 0, 29), UDim2.new(1, -28 - room, 0, 29)
		end
		local act: Ui.Button
		act = Ui.button("", "leaf", {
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
		local watch = Ui.button("Watch", "bark", {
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
		act.setTint(ARMY_TONES[i])
		watch.setTint("dew")
		table.insert(paints, function()
			local army = me().armies[key]
			local away = army.target ~= nil and squad(key) > 0
			watch.root.Visible = away
			act.root.Size = UDim2.new(if away then 0.5 else 1, if away then -14 else -20, 0, View.touch)
			if not name:IsFocused() then
				name.Text = army.name
			end
			paintCrew()
			local n = squad(key)
			count.Text = `{n} {if n == 1 then "soldier" else "soldiers"}`
			local target = if army.target then Facts.target(State.world, army.target) else nil
			status.Text = if target then target.name else "Resting at home"
			act.setText(if army.target then "Call home" else "Send out")
			act.setTone(if army.target then "bark" else "leaf")
		end)
	end

	Art.section("Barracks", nil, { Position = UDim2.fromOffset(0, topHeight + 14), Parent = page })
	local rowHeight = View.touch + 14
	local columns = if ctx.width > 1000 then 2 else 1
	local rowWidth = (ctx.width - 24 - 14 * (columns - 1)) / columns
	local lines = {
		Ui.grid(UDim2.fromOffset(rowWidth, rowHeight), 14) :: any,
		Ui.pad(5),
	}
	local listing: GuiObject = if upright
		then Ui.frame({ Position = UDim2.fromOffset(0, topHeight + 52), Parent = page }, lines)
		else Ui.scroll({
			Position = UDim2.fromOffset(0, cardHeight + 52),
			Size = UDim2.new(1, 0, 1, -cardHeight - 52),
			Parent = ctx.body,
		}, lines)
	local empty = Ui.fit("Build a Sentry Mound or a Soldier Den to raise your first army.", 26, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, topHeight + 90),
		Size = UDim2.new(0.8, 0, 0, 60),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = page,
	}, 3)
	type Row = { root: Frame, paint: () -> () }
	local rows: { [string]: Row } = {}
	local function addRow(uid: string, def: Types.BuildingDef): Row
		local room = rowHeight + 24 + (View.touch + 4) * 4
		local root = Art.row(
			nil,
			rowWidth,
			rowHeight,
			portrait(def, rowHeight - 16),
			{ LayoutOrder = def.order * 10000 + (tonumber(uid) or 0), Parent = listing },
			{
				Ui.fit(def.name, 25, {
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 - 36),
					Size = UDim2.new(1, -room, 0, 28),
				}) :: GuiObject,
				Ui.fit(Facts.headline(def).text, 21, {
					TextColor3 = Theme.textDim,
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 - 9),
					Size = UDim2.new(1, -room, 0, 23),
				}),
				Cards.word(def.rarity, 21, {
					TextColor3 = Ui.shade(Cards.tint(def.rarity), 0.55),
					Position = UDim2.fromOffset(rowHeight + 14, rowHeight / 2 + 13),
					Size = UDim2.new(1, -room, 0, 23),
				}),
			}
		)
		local buttons: { Ui.Button } = {}
		for i, key in ARMIES do
			local button = Ui.button(key, "bark", {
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
					buttons[i].setTint(ARMY_TONES[i], (me().assign[uid] or "1") == key)
				end
			end,
		}
	end
	local function paint()
		local any = false
		local count = 0
		for uid, b in me().buildings do
			local def = Buildings.byId[b.id]
			if def.unit then
				any = true
				count += 1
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
		if upright then
			listing.Size = UDim2.new(1, 0, 0, count * (rowHeight + 14) + 10)
		end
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
			nil,
			"queens",
			if owned
				then "Your queens know strong spells. Give one of them the crown!"
				else "A queen can cast spells on your enemies. Invite one to your colony!",
			{ Parent = ctx.body }
		)
		Ui.button(if owned then "Crown a queen" else "Get a queen", "leaf", {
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
	Art.section(note, nil, { Parent = ctx.body }, width)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 1, -36),
		Parent = ctx.body,
	}, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local buttonWidth = if View.compact then 190 else 210
	local wing = 168
	local room = width - wing - buttonWidth - 48
	local upright = View.upright -- the wait and the button are under everything else
	local foot = if upright then View.touch + 18 else 0
	if upright then
		room = width - wing - 32
	end
	local paints: { () -> () } = {}
	for i, id in crowned do
		local queen, spell = Queens.byId[id], Spells.byQueen[id]
		local words = math.max(56, Ui.room(spell.text, room))
		local height = math.max(wing, 52 + 30 + words + 46)
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.fromOffset(width, height + foot),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		})
		Art.den(Cards.tint(queen.rarity), wing - 14, height - 16, 18, {
			Position = UDim2.fromOffset(8, 8),
			Parent = card,
		})
		Ui.frame({ Size = UDim2.new(0, wing, 1, -foot), ZIndex = 3, Parent = card }, {
			Icons.queen(id, {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.new(1, -8, 1, -8),
				ZIndex = 2,
			}, nil, (wing - 8) / (height - 8)),
		})
		local left = wing + 16
		Ui.fit(spell.name, 34, {
			Position = UDim2.fromOffset(left, 8),
			Size = UDim2.fromOffset(room, 40),
			TextColor3 = Theme.light,
			Parent = card,
		})
		Ui.fit(`{queen.rarity} queen {queen.name}, {queen.title}`, 22, {
			Name = "Rarity",
			Position = UDim2.fromOffset(left, 50),
			Size = UDim2.fromOffset(room, 26),
			TextColor3 = Ui.shade(Cards.tint(queen.rarity), 0.55),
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
			Position = UDim2.new(0, left, 1, -8 - foot),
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
		local bar = Art.meter(Theme.amber, {
			AnchorPoint = if upright then Vector2.new(0, 0.5) else Vector2.new(1, 0.5),
			Position = if upright
				then UDim2.new(0, 12, 1, -View.touch / 2 - 12)
				else UDim2.new(1, -14, 0.5, -View.touch / 2 - 10),
			Size = UDim2.fromOffset(if upright then width / 2 - 24 else buttonWidth, 40),
			Parent = card,
		}, 22)
		local button = Ui.button("Cast!", if i == 1 then "leaf" else "bark", {
			AnchorPoint = Vector2.new(1, if upright then 1 else 0.5),
			Position = if upright then UDim2.new(1, -10, 1, -10) else UDim2.new(1, -14, 0.5, 22),
			Size = if upright
				then UDim2.new(0.5, -6, 0, View.touch + 2)
				else UDim2.fromOffset(buttonWidth, View.touch + 6),
			TextSize = 30,
			Parent = card,
		}, function()
			Bridge.aim:Fire(id)
		end)
		button.setTint("plum")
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
	local _, _, crew = Art.section("", nil, { Parent = ctx.body })
	ctx.observe("me.derived", function(derived: any)
		crew.Text = Facts.diggers(derived)
	end)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
		Parent = ctx.body,
	}, { Ui.list("y", 14), Ui.pad(5, 5, 8, 5) })
	local empty =
		Art.empty(nil, "shovel", "No digs under way. Place something from your stash!", { Parent = ctx.body })
	local upright = View.upright -- how rare it is stands under the name
	local rowHeight = View.touch + (if upright then 50 else 26)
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
				local bar = Art.meter(Theme.light, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, rowHeight + 14, 1, -14),
					Size = UDim2.new(1, -rowHeight - 194, 0, 36),
				}, 21)
				local crewed = Ui.frame({
					Name = "Diggers",
					Position = UDim2.new(1, -254, 0, 8),
					Size = UDim2.fromOffset(74, 28),
				}, {
					Marks.at("shovel", 26) :: any,
					Ui.fit("", 26, { Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -32, 1, 0) }),
				})
				local root = Art.row(
					nil,
					ctx.width - 16,
					rowHeight,
					portrait(def, rowHeight - 16),
					{ Parent = listing },
					{
						Ui.fit(def.name, 27, {
							Position = UDim2.fromOffset(rowHeight + 14, 8),
							Size = UDim2.new(1, -rowHeight - 280, 0, 30),
						}) :: GuiObject,
						Cards.word(def.rarity, 23, {
							TextColor3 = Ui.shade(Cards.tint(def.rarity), 0.55),
							Position = if upright
								then UDim2.fromOffset(rowHeight + 14, 39)
								else UDim2.fromOffset(
									rowHeight + 30 + TextFit.width(def.name, 27) / TextFit.WIDE,
									11
								),
							Size = UDim2.fromOffset(110, 26),
						}),
						crewed,
						bar.root,
					}
				)
				rows[uid] = {
					root = root,
					bar = bar,
					crew = crewed,
					def = def,
					first = Ui.button("Dig first", "bark", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(150, View.touch),
						TextSize = 24,
						Parent = root,
					}, function(button)
						Actions.send(button, nil, "PrioritizeDig", uid)
					end),
				}
				rows[uid].first.setTint("honey")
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
		{ id = "map", label = "The Yard", icon = "picnic" },
		{ id = "land", label = "My Land", icon = "flag" },
		{ id = "armies", label = "Armies", icon = "soldier" },
		{ id = "spells", label = "Spells", icon = "event" },
		{ id = "digs", label = "Digs", icon = "shovel" },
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
