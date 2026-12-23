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
local Mutations = require(Shared.Config.Mutations)
local Digging = require(Shared.Logic.Digging)
local Production = require(Shared.Logic.Production)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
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
				Size = UDim2.fromOffset(112, 30),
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

	local function line(icon: string, text: string, tint: Color3?): TextLabel
		local label = Ui.fit(text, 22, {
			FontFace = Theme.body,
			TextColor3 = tint or Theme.text,
			Position = UDim2.fromOffset(42, 4),
			Size = UDim2.new(1, -50, 0, 26),
		})
		Ui.frame(
			{
				LayoutOrder = #info:GetChildren(),
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.5,
				Parent = info,
			},
			{
				Ui.corner(11),
				Ui.stroke(1.5, Ui.shade(color, 0.3), 0.7),
				Icons.at(icon, 32, { Position = UDim2.fromOffset(4, 1) }),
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

	local bar: Ui.Bar? = nil
	local function tick()
		local b = State.me.buildings[uid]
		if not b or not bar then
			return
		end
		if not b.built then
			bar.set(
				Digging.progress(b, def, Clock.now()),
				if b.doneAt then Format.time(b.doneAt - Clock.now()) else "Waiting for a digger"
			)
		elseif def.material then
			local output = State.me.derived.output[uid]
			local stored = Production.stored(b, output, Clock.now())
			local cap = if output then output.cap else math.max(1, stored)
			bar.set(stored / cap, `{Format.short(math.floor(stored))} / {Format.short(cap)}`)
		end
	end

	local function render()
		local b = State.me.buildings[uid]
		if not b then
			return
		end
		Ui.clear(info)
		Ui.clear(actions)
		bar = nil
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
		elseif def.material then
			local output = State.me.derived.output[uid]
			local material = Materials.byId[def.material]
			local mutation = if b.mutation then Mutations.byId[b.mutation] else nil
			if output then
				line("m:" .. material.id, `{Format.short(output.rate * 60)} {material.name} / min`)
			else
				line("worker", "Idle: it needs a free worker", Theme.bad)
			end
			if mutation then
				line("speed", `{mutation.name}: {mutation.mult}x output`, Ui.shade(mutation.color, 0.25))
			end
			local made =
				Ui.bar(material.color, { LayoutOrder = 50, Size = UDim2.new(1, 0, 0, 30), Parent = info }, 20)
			bar = made
			Ui.button(
				"Collect",
				"leaf",
				{ LayoutOrder = 1, TextSize = 28, Size = wide(1), Parent = row(1) },
				function(button)
					Actions.send(button, function()
						Bridge.sound:Fire("collect")
					end, "Collect", uid)
				end
			)
		else
			for _, fact in Facts.building(def) do
				line(fact.icon, fact.text)
			end
			if def.kind == "special" then
				line("flag", def.desc)
			end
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
				Bridge.open:Fire(door.screen, door.detail)
			end)
		end
		local holder = row(4)
		local count = if b.built then 3 else 2
		local function named(text: string, key: string): string
			return if Pointer.kind() == "mouse" then `{text} [{key}]` else text
		end
		Ui.button(
			named("Move", "F"),
			"dew",
			{ LayoutOrder = 1, Size = wide(count), Parent = holder },
			function()
				Bridge.selected:Fire(nil)
				Bridge.move:Fire(uid)
			end
		)
		if b.built then
			Ui.button(
				named("Stash", "C"),
				"bark",
				{ LayoutOrder = 2, Size = wide(count), Parent = holder },
				function(button)
					Actions.send(button, function()
						Bridge.toast:Fire("good", `{def.name} is back in your Stash`)
					end, "PickUp", uid)
				end
			)
		end
		Ui.button(
			named("Sell", "X"),
			"berry",
			{ LayoutOrder = 3, Size = wide(count), Parent = holder },
			function()
				local price = Facts.payback(def, 1)
				Popups.confirm(dialogs, {
					title = "Sell it?",
					icon = "sell",
					text = `Sell this {def.name} for {price}? It's gone for good.`,
					yes = "Sell",
					tone = "berry",
					onYes = function()
						Actions.send(nil, function()
							Bridge.sound:Fire("sell")
						end, "SellBuilding", uid)
					end,
				})
			end
		)
		tick()
	end

	-- Rebuild only when something the card shows has changed; `stored` alone is handled by tick.
	local last = ""
	local function refresh()
		local b = State.me.buildings[uid]
		if b then
			local key =
				`{b.built}{b.mutation}{State.me.assign[uid]}{State.me.derived.output[uid] ~= nil}{State.me.derived.armySlots}`
			if key ~= last then
				last = key
				render()
			end
		end
	end
	trove:add(State.observe("me.buildings." .. uid, refresh))
	trove:add(State.observe("me.assign", refresh))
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
