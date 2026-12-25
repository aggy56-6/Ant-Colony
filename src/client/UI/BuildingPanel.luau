--!strict
-- Card for the building the player tapped: what it does right now and everything they can do with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Pointer = require(Client.World.Pointer)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Game = require(Shared.Config.Game)
local Mutations = require(Shared.Config.Mutations)
local Digging = require(Shared.Logic.Digging)
local Permanent = require(Shared.Logic.Permanent)
local Production = require(Shared.Logic.Production)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Market = require(script.Parent.Market)
local Model3D = require(script.Parent.Model3D)
local MutationTable = require(script.Parent.MutationTable)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Store = require(script.Parent.Store)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

-- Buildings that are a door to a screen.
local DOORS: { [string]: { text: string, screen: string, detail: string? } } = {
	craft = { text = "Open workbench", screen = "craft" },
	queens = { text = "Open court", screen = "queens" },
	autobuy = { text = "Pick items", screen = "shop" },
	trade = { text = "Send materials", screen = "allies", detail = "send" },
	command = { text = "War room", screen = "colony" },
}

local HERO = 100 -- height of the picture at the top

local BuildingPanel = {}

-- Returns a function that closes it.
function BuildingPanel.open(layer: Instance, dialogs: Instance, uid: string): () -> ()
	local trove = Trove.new()
	local building = State.me.buildings[uid]
	local def = Buildings.get(building.id)
	local color = Cards.tint(def.rarity)
	local width = if View.compact then 420 else 390
	local touch = View.touch
	local PILES = if View.compact then 3 else 5 -- goods a granary lists by name

	local pop = Instance.new("UIScale")
	local info = Ui.frame(
		{ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y },
		{
			Ui.list("y", 6),
		}
	)
	local actions = Ui.frame(
		{ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y },
		{
			Ui.list("y", 8),
		}
	)
	local closing = Ui.button("X", "berry", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.fromOffset(if View.compact then 74 else 48, if View.compact then 74 else 48),
		TextSize = 28,
		ZIndex = 5,
	}, function()
		Bridge.selected:Fire(nil)
	end)
	local hero = Ui.frame(
		{
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, HERO),
			BackgroundColor3 = Theme.white,
		},
		{
			Ui.corner(14),
			Ui.stroke(3.5),
			Ui.gradient(Ui.shade(color, 0.25), Ui.shade(color, -0.25)),
			Art.stand(
				Ui.shade(color, -0.2),
				{ Position = UDim2.fromOffset(6, HERO - 32), Size = UDim2.fromOffset(106, 26) }
			),
			Model3D.building(def.id, Cards.colonyColor(), {
				Position = UDim2.fromOffset(2, -6),
				Size = UDim2.fromOffset(114, 108),
				ZIndex = 3,
			}, { zoom = 1.1, outline = 0.045 }),
			Ui.fit(def.name, 29, {
				Position = UDim2.fromOffset(120, 12),
				Size = UDim2.new(1, -124 - (if View.compact then 78 else 52), 0, 34),
				ZIndex = 3,
			}, 3),
			Ui.frame({
				Position = UDim2.fromOffset(120, 54),
				Size = UDim2.fromOffset(if View.compact then 98 else 112, 30),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.35,
				ZIndex = 3,
			}, {
				Ui.round(),
				Ui.fit(def.rarity, 21, {
					Position = UDim2.fromOffset(8, 2),
					Size = UDim2.new(1, -16, 1, -4),
					TextColor3 = Ui.shade(color, 0.5),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2),
			}),
			Kinds.tag(
				def,
				if View.compact then 98 else 126,
				{ -- a phone's close button reaches down beside it
					Position = UDim2.fromOffset(if View.compact then 223 else 238, 56),
					ZIndex = 3,
				}
			),
			closing.root,
		} :: { any }
	)
	Art.dress(hero, color, width - 20, HERO, {
		corner = 14,
		light = Vector2.new(59 / (width - 20), 0.55),
		rim = 0.4,
	})
	local card = trove:add(Ui.card({
		Name = "Building",
		Active = true,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, if View.compact then 24 else 0),
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.white,
		ZIndex = 10,
	}, {
		Ui.stroke(4.5),
		Ui.gradient(Theme.paper:Lerp(Ui.shade(color, -0.5), 0.6), Theme.cream),
		Ui.pad(10),
		Ui.list("y", 10),
		pop,
		hero,
		info,
		actions,
	}))
	local base = card:FindFirstChildOfClass("UIStroke") :: UIStroke
	base:Destroy() -- the ink stroke replaces the card's paper edge

	local mark = Ui.fit("Permanent", 18, {
		Name = "Permanent",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 5, 1, -4),
		Size = UDim2.fromOffset(110, 25),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.tones.plum.lip,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = hero,
	}, 2)
	Ui.round().Parent = mark
	Ui.pad(2, 6).Parent = mark

	local function line(icon: string, text: string, tint: Color3?, height: number?): TextLabel
		local tall = math.max(height or 34, Ui.room(text, width - 70, "body") + 8)
		local label = Ui.fit(text, 22, {
			FontFace = Theme.body,
			TextColor3 = tint or Theme.text,
			Position = UDim2.fromOffset(42, 4),
			Size = UDim2.new(1, -50, 0, tall - 8),
		})
		Ui.frame(
			{
				LayoutOrder = #info:GetChildren(),
				Size = UDim2.new(1, 0, 0, tall),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.5,
				Parent = info,
			},
			{
				Ui.corner(11),
				Ui.stroke(1.5, Ui.shade(color, 0.3), 0.7),
				Icons.at(icon, 32, { Position = UDim2.fromOffset(4, tall / 2 - 16) }),
				label,
			} :: { any }
		)
		return label
	end
	local function row(order: number): Frame
		return Ui.frame(
			{ LayoutOrder = order, Size = UDim2.new(1, 0, 0, touch), Parent = actions },
			{ Ui.list("x", 8) }
		)
	end
	local function wide(count: number): UDim2
		return UDim2.new(1 / count, -8 * (count - 1) / count, 1, 0)
	end

	local function named(text: string, key: string): string
		return if Pointer.kind() == "mouse" then `{text} [{key}]` else text
	end
	local function collect(holder: Frame, count: number): Ui.Button
		return Ui.button(
			"Collect",
			"leaf",
			{ LayoutOrder = 1, TextSize = 28, Size = wide(count), Parent = holder },
			function(button)
				Actions.send(button, function()
					Bridge.sound:Fire("collect")
				end, "Collect", uid)
			end
		)
	end

	local function waiting(): { [string]: number }
		return Production.waiting(State.me.buildings, State.me.derived.output, Clock.now())
	end
	local bar: Ui.Bar? = nil
	local room: ((Facts.Fill) -> ())? = nil -- rewrites the line about the colony's room for these goods
	local function tick()
		local b = State.me.buildings[uid]
		if not b or not bar then
			return
		end
		if not b.built then
			bar.set(
				Digging.progress(b, def, Clock.now()),
				Facts.digLeft(b, Clock.now()) or "Waiting for a digger"
			)
		elseif def.material then
			local output = State.me.derived.output[uid]
			local stored = Production.stored(b, output, Clock.now())
			local cap = math.max(1, if output then output.cap else stored)
			bar.set(math.min(1, stored / cap), `{Format.short(math.floor(stored))} / {Format.short(cap)}`)
			if room then
				room(Facts.colonyHas(State.me, def.material, waiting()))
			end
		elseif def.tag == "storage" then
			local _, total = Facts.granary(b)
			bar.set(
				math.min(1, total / State.me.derived.storageCap),
				if total < 1 then "Nothing gathered yet" else `{Format.short(total)} goods`
			)
		end
	end

	local function render()
		local b = State.me.buildings[uid]
		if not b then
			return
		end
		Ui.clear(info)
		Ui.clear(actions)
		bar, room = nil, nil
		mark.Visible = Permanent.is(b)
		local mutation = if b.mutation then Mutations.byId[b.mutation] else nil
		local chance = Facts.mayMutate(State.me, uid)
		if not b.built then
			local made = Ui.bar(
				Theme.tones.honey.face,
				{ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), Parent = info },
				20
			)
			bar = made
			local skip = Store.live("finish_dig")
			local holder = row(1)
			Ui.button(
				"Dig first",
				"leaf",
				{ LayoutOrder = 1, Size = wide(if skip then 2 else 1), Parent = holder },
				function(button)
					Actions.send(button, nil, "PrioritizeDig", uid)
				end
			)
			if skip then
				Store.button(
					skip,
					{ LayoutOrder = 2, Size = wide(2), TextSize = 23, Parent = holder },
					"Finish",
					"honey"
				)
			end
			local focused = State.me.digFocus == uid
			local crew = if b.doneAt then Digging.crews(State.me)[uid] or 0 else 0
			if crew > 0 then
				local working =
					line("shovel", Facts.digSpeed(crew, focused), if crew > 1 then Theme.good else nil)
				working.Name = "Working"
				Ui.fit(`x{crew}`, 24, {
					Name = "Diggers",
					Position = UDim2.fromOffset(38, 0),
					Size = UDim2.new(0, 50, 1, 0),
					Parent = working.Parent,
				}, 2.5)
				working.Position += UDim2.fromOffset(50, 0)
				working.Size -= UDim2.fromOffset(50, 0)
			end
			Ui.button(
				named(if focused then "Spread diggers out" else "All diggers here", "T"),
				if focused then "honey" else "dew",
				{ LayoutOrder = 1, TextSize = 26, Size = wide(1), Parent = row(2) },
				function(button)
					Actions.send(button, nil, "FocusDig", uid)
				end
			)
		elseif def.material then
			local output = State.me.derived.output[uid]
			local material = Materials.byId[def.material]
			local crew, jobs = Facts.crew(State.me, uid)
			local short = crew < jobs
			line(
				"m:" .. material.id,
				`{Format.short(if output then output.rate * 60 else 0)} {material.name} / min`
			)
			line(
				"worker",
				`{crew}/{jobs} workers`,
				if crew == 0 then Theme.bad elseif short then Theme.tones.honey.light else nil
			)
			if crew == 0 then
				line("no", `Makes nothing! Needs {jobs} workers. Build a chamber!`, Theme.bad)
			elseif short then
				line(
					"speed",
					`Making {Facts.pct(crew / jobs)} speed. Needs {jobs - crew} more workers. Build a chamber!`,
					Theme.tones.honey.light
				)
			end
			local about = line("stash", "")
			room = function(held)
				local full = held.level == "full"
				about.Text = if full
					then `Full: sell your {material.name} to go on!`
					else `Your colony has {held.text} {material.name}`
				about.TextColor3 = if full then Theme.bad else Theme.text
			end
			if mutation then
				line("speed", Facts.mutated(def, mutation), Ui.shade(mutation.color, 0.25))
			end
			local made =
				Ui.bar(material.color, { LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 30), Parent = info }, 20)
			bar = made
			local holder = row(1)
			collect(holder, if short then 2 else 1)
			if short then
				Ui.button(
					"Get Chambers",
					"honey",
					{ LayoutOrder = 2, TextSize = 25, Size = wide(2), Parent = holder },
					function()
						Bridge.selected:Fire(nil)
						Market.go("shop", "chambers")
					end
				)
			end
		elseif def.tag == "storage" then
			local list, total = Facts.granary(b)
			if #list == 0 then
				line("speed", `Reaches {if def.aura then def.aura.radius else 0} tiles`)
				line("stash", "Gathers goods from foragers in reach")
				line("stash", `Room for {Format.short(State.me.derived.storageCap)} more of their goods`)
			end
			for i, pile in list do
				if i == PILES and #list > PILES then
					line("stash", `and {#list - i + 1} more kinds`)
					break
				end
				line(
					"m:" .. pile.id,
					`{Format.short(math.floor(pile.amount))} {Materials.byId[pile.id].name}`
				)
			end
			local more = Facts.raises(State.me, "storage.cap")
			if more then
				line("research", `Learn {more.name}: {more.desc}`, Theme.tones.honey.light)
			end
			bar = Ui.bar(
				Theme.tones.honey.face,
				{ LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 30), Parent = info },
				20
			)
			collect(row(1), 1).setEnabled(total >= 1)
		elseif def.tag == "mutate" then
			line("craft", Facts.POOL_WHAT, nil, 56)
			MutationTable.new({ LayoutOrder = #info:GetChildren(), Parent = info })
			local left, done = Facts.poolReach(State.me, uid)
			if left > 0 then
				line("clock", Facts.poolPace(def))
			end
			line(
				if left > 0 then "yes" else "no",
				if left > 0
					then `In reach: {left} to mutate, {done} done`
					elseif done > 0 then `All {done} in reach are done. Move it to new ones!`
					else "Nothing in reach! Move it beside foragers or barracks.",
				if left > 0 then nil else Theme.tones.honey.light
			)
		else
			local power = Facts.power(def)
			if mutation then
				line("speed", Facts.mutated(def, mutation), Ui.shade(mutation.color, 0.25))
			end
			for _, fact in Facts.building(def, mutation) do
				-- it is dug already, and the power needs the room; so does what a pool nearby may do
				if not power or (fact.icon ~= "shovel" and not (chance and fact.icon == "clock")) then
					line(fact.icon, fact.text)
				end
			end
			if power then
				line("night", power, Theme.tones.honey.light, 62)
			elseif def.tag == "amber" then
				line("amber", def.desc)
				local clock = line("clock", "")
				local function count()
					local seep = State.me.buildings[uid] or b
					local left = seep.lastTick + Game.AMBER_SEEP.seconds - Clock.now()
					clock.Text =
						`+{Game.AMBER_SEEP.amber} Amber in {Format.time(math.max(1, math.ceil(left)))}`
				end
				count()
				task.spawn(function()
					while task.wait(1) and clock.Parent do
						count()
					end
				end)
			elseif def.kind == "special" then
				line("flag", def.desc)
			end
		end
		if chance then
			line("craft", chance, Theme.tones.plum.light)
		end
		if b.built and def.unit then
			local slots = State.me.derived.armySlots
			local assigned = State.me.assign[uid] or "1"
			local holder = row(2)
			for i = 1, 4 do
				local key = tostring(i)
				local tone = if key == assigned then "honey" else "bark"
				local button = Ui.button(`Army {key}`, tone, {
					LayoutOrder = i,
					Size = wide(4),
					TextSize = 20,
					Parent = holder,
				}, function(self)
					Actions.send(self, nil, "AssignBarracks", uid, key)
				end)
				button.setEnabled(i <= slots)
			end
		end
		local door = if def.tag then DOORS[def.tag] else nil
		if b.built and door then
			Ui.button(door.text, "plum", { LayoutOrder = 1, Size = wide(1), Parent = row(3) }, function()
				Bridge.selected:Fire(nil)
				Market.lead(door.screen, door.detail)
			end)
		end
		local holder = row(4)
		Ui.button(named("Move", "F"), "dew", { LayoutOrder = 1, Size = wide(3), Parent = holder }, function()
			Bridge.selected:Fire(nil)
			Bridge.move:Fire(uid)
		end)
		local button: Ui.Button
		local function stash()
			local text = Facts.stashed(def, State.me.buildings[uid])
			Actions.send(button, function()
				Bridge.toast:Fire("good", text)
			end, "PickUp", uid)
		end
		button = Ui.button(
			named("Stash", "C"),
			"bark",
			{ LayoutOrder = 2, Size = wide(3), Parent = holder },
			function()
				local now = State.me.buildings[uid]
				if now and Digging.precious(now, def, Clock.now()) then
					Popups.confirm(dialogs, {
						title = "Stash it?",
						icon = "stash",
						text = "It isn't finished yet. Digging starts over the next time you place it.",
						yes = "Stash",
						tone = "honey",
						onYes = stash,
					})
				else
					stash()
				end
			end
		)
		if not def.keep then
			Ui.button(
				named(`Sell for {Facts.payback(def, 1, true)}`, "X"),
				"berry",
				{ Name = "SellBuilding", LayoutOrder = 3, Size = wide(3), Parent = holder },
				function()
					local price = Facts.payback(def, 1)
					Popups.confirm(dialogs, {
						title = "Sell it?",
						icon = "sell",
						text = Facts.sellWarning(State.me, def, 1, price),
						yes = `Sell for {Facts.payback(def, 1, true)}`,
						tone = "berry",
						onYes = function()
							Actions.send(nil, function()
								Bridge.sound:Fire("sell")
							end, "SellBuilding", uid)
						end,
					})
				end
			)
		end
		tick()
	end

	-- Rebuild only when something the card shows has changed; `stored` alone is handled by tick.
	local last = ""
	local function refresh()
		local b = State.me.buildings[uid]
		if b then
			local output = State.me.derived.output[uid]
			local crew, jobs = Facts.crew(State.me, uid)
			local key =
				`{b.built}{b.mutation}{b.stays}{State.me.assign[uid]}{output and output.rate}|{crew}/{jobs}|{State.me.derived.armySlots}{State.me.digFocus == uid}{Digging.crews(
					State.me
				)[uid]}{b.doneAt ~= nil}`
			for _, pile in Facts.granary(b) do
				key ..= `{pile.id}{math.floor(pile.amount)}`
			end
			if key ~= last then
				last = key
				render()
			end
		end
	end
	trove:add(State.observe("me.buildings." .. uid, refresh))
	trove:add(State.observe("me.assign", refresh))
	trove:add(State.observe("me.digFocus", refresh))
	trove:add(State.observe("me.digQueue", refresh))
	trove:add(State.observe("me.derived", refresh))
	trove:add(task.spawn(function()
		while true do
			task.wait(0.25)
			tick()
		end
	end))
	card.Parent = layer
	Motion.arrive(card, Vector2.new(width + 40, 0))
	local grow = Motion.spring(card, 0.8, 2.8, 0.5, function(value)
		pop.Scale = value
	end)
	grow.set(0.8)
	grow.to(1)
	return function()
		trove:clean()
	end
end
return BuildingPanel
