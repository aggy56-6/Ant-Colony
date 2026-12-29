--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Recipes = require(Shared.Config.Recipes)
local Research = require(Shared.Config.Research)
local Types = require(Shared.Types)
local Economy = require(Shared.Logic.Economy)
local Permanent = require(Shared.Logic.Permanent)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local MAX_BENCHES = 2

local function hasBurrow(): boolean
	for _, b in State.me.buildings do
		if b.id == "tinker_burrow" and b.built then
			return true
		end
	end
	return false
end
local function tierOpen(tier: number): boolean
	return tier == 1 or State.me.claims["craftTier" .. tier] == true
end
local function affordable(recipe: Types.RecipeDef): boolean
	for id, need in recipe.materials do
		if Economy.owned(State.me, id) < need then
			return false
		end
	end
	for id, need in recipe.buildings do
		if (State.me.inventory[id] or 0) < need then
			return false
		end
	end
	return State.me.sugar >= recipe.sugar
end

local function build(ctx: Window.Context)
	local upright = View.upright -- there the benches lie under each other
	local benchHeight = View.touch + 8
	local benchRoom = if upright then benchHeight * MAX_BENCHES + 8 else benchHeight
	local benches = Ui.frame(
		{ Size = UDim2.new(1, 0, 0, benchRoom), Parent = ctx.body },
		{ if upright then Ui.list("y", 8) else Ui.list("x", 16) }
	)
	type Bench = { title: TextLabel, bar: Ui.Bar, claim: Ui.Button }
	local slots: { Bench } = {}
	for i = 1, MAX_BENCHES do
		local key = tostring(i)
		local left = benchHeight + 32
		local title = Ui.fit("", 24, {
			Position = UDim2.fromOffset(left, 4),
			Size = UDim2.new(1, -left - 164, 0, 29),
			TextColor3 = Theme.light,
		})
		local bar = Art.meter(Theme.amber, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -8),
			Size = UDim2.new(1, -left - 164, 0, 34),
		}, 20)
		local count = bar.root:FindFirstChildWhichIsA("TextLabel") :: TextLabel
		count.TextColor3 = Theme.light
		local open = i <= State.me.derived.craftSlots
		local card = Ui.frame({
			LayoutOrder = i,
			Size = if upright then UDim2.new(1, 0, 0, benchHeight) else UDim2.new(0.5, -8, 1, 0),
			Parent = benches,
		}, {
			Ui.slab(if open then Theme.tones.honey.lip else Theme.tones.stone.face, 6) :: any,
			Art.den(
				if open then Theme.clay else Theme.soilLight,
				benchHeight + 12,
				benchHeight - 8,
				16,
				{ Position = UDim2.fromOffset(4, 4) }
			) :: any,
			Icons.view(if open then "craft" else "lock", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(benchHeight / 2 + 10, benchHeight / 2),
				Size = UDim2.fromOffset(benchHeight - 12, benchHeight - 12),
				ZIndex = 3,
			}),
			title,
			bar.root,
		})
		slots[i] = {
			title = title,
			bar = bar,
			claim = Ui.button("Collect", "leaf", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(140, View.touch - 6),
				TextSize = 25,
				Parent = card,
			}, function(button)
				Actions.send(button, function(gives: string)
					Bridge.sound:Fire("reward")
					Bridge.toast:Fire("reward", `{Buildings.get(gives).name} is in your Stash`)
				end, "ClaimCraft", key)
			end),
		}
	end
	ctx.tick(function()
		for i, bench in slots do
			local job = State.me.crafting[tostring(i)]
			local recipe = if job then Recipes.byId[job.recipe] else nil
			if job and recipe then
				local left = job.doneAt - Clock.now()
				bench.title.Text = recipe.name
				bench.bar.set(1 - left / recipe.time, if left > 0 then Format.time(left) else "Finished!")
				bench.claim.setEnabled(left <= 0)
			else
				bench.title.Text = if i <= State.me.derived.craftSlots
					then `Workbench {i} is free`
					else `Learn {Research.byId.tinker_2.name}`
				bench.bar.set(0)
				bench.claim.setEnabled(false)
			end
			bench.title.Position =
				UDim2.fromOffset(benchHeight + 32, if job then 4 else (benchHeight - 29) / 2)
			bench.bar.root.Visible = job ~= nil
			bench.claim.root.Visible = job ~= nil
		end
	end)

	local GAP = Cards.gap
	local columns = if ctx.width < 800 then 2 else 3
	local width = ctx.width - 18
	local cell = math.floor((width - GAP * (columns - 1)) / columns)
	local room = ctx.height - benchRoom - 14
	local height = if upright then 440 elseif View.compact then math.max(400, room - 16) else 340
	local LINE = if View.compact then 33 else 29
	local most = 0
	for _, recipe in Recipes.list do
		local n = 0
		for _, part in { recipe.materials :: any, recipe.buildings } do
			for _ in part do
				n += 1
			end
		end
		most = math.max(most, n)
	end
	local DOES = if View.compact then 27 else 23 -- what it is good for
	local list = Ui.scroll({
		Position = UDim2.fromOffset(0, benchRoom + 14),
		Size = UDim2.new(1, 0, 1, -benchRoom - 14),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, height), GAP), Ui.pad(0, 0, 8, 0) })

	local paints: { () -> () } = {}
	for i, recipe in Recipes.list do
		local def = Buildings.get(recipe.gives)
		local card = Cards.new({
			picture = Model3D.building(def.id, Cards.colonyColor(), nil, {
				zoom = 1.16,
				outline = if Motion.plain or View.compact then nil else 0.035,
			}),
			color = Cards.tint(def.rarity),
			word = def.rarity,
			name = recipe.name,
			line = "", -- what it takes stands there
			lines = DOES + most * LINE + 4,
			width = cell,
			height = height,
			order = i,
		})
		card.setCorner(Format.time(recipe.time))
		card.setFloor(if def.material then Cards.floor(def) else Kinds.of(def).name)
		card.root.Parent = list
		local needs = Ui.frame({
			Name = "Needs",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -View.touch - 7),
			Size = UDim2.new(1, 0, 0, DOES + most * LINE + 4),
			ZIndex = 3,
			Parent = card.root,
		}, {
			Ui.list("y", 0),
			Ui.fit(def.desc, if View.compact then 23 else 18, {
				Name = "Does",
				LayoutOrder = -1,
				Size = UDim2.new(1, -4, 0, DOES),
				TextColor3 = Theme.tones.honey.light,
			}),
		})
		local function need(
			id: string,
			amount: number,
			held: (string) -> number,
			picture: GuiObject,
			name: string
		)
			local label = Ui.fit("", if View.compact then 23 else 19, {
				Position = UDim2.fromOffset(36, 0),
				Size = UDim2.new(1, -40, 1, -3),
			})
			label.ZIndex, picture.ZIndex = 3, 3
			local fill = Ui.frame({ ZIndex = 2 }) -- how much of it is there
			fill.BackgroundTransparency = 0
			Ui.frame(
				{ Size = UDim2.new(1, 0, 0, LINE), Parent = needs },
				{
					Ui.frame({ Size = UDim2.new(1, 0, 1, -3), BackgroundColor3 = Theme.soil }, { fill }),
					picture,
					label,
				} :: { any }
			)
			table.insert(paints, function()
				local have = held(id)
				label.Text = `{Format.short(have)} / {Format.short(amount)} {name}`
				local enough = have >= amount
				label.TextColor3 = Theme.light
				fill.Size = UDim2.fromScale(math.clamp(have / amount, 0, 1), 1)
				fill.BackgroundColor3 = if enough then Theme.tones.leaf.lip else Theme.tones.honey.lip
			end)
		end
		for id, amount in recipe.materials do
			need(id, amount, function(key)
				return Economy.owned(State.me, key)
			end, Icons.at("m:" .. id, 26, { Position = UDim2.fromOffset(3, 1) }), Materials.byId[id].name)
		end
		for id, amount in recipe.buildings do
			need(
				id,
				amount,
				function(key)
					return State.me.inventory[key] or 0
				end,
				Ui.frame({
					Position = UDim2.fromOffset(0, 0),
					Size = UDim2.fromOffset(30, LINE - 3),
					BackgroundColor3 = Cards.tint(Buildings.get(id).rarity),
				}, { Model3D.building(id, Cards.colonyColor()) }),
				Buildings.get(id).name
			)
		end
		local make = Ui.button("", "leaf", {
			Size = UDim2.fromScale(1, 1),
			TextSize = 26,
			Parent = card.footer,
		}, function(button)
			if tierOpen(recipe.tier) then
				local function make()
					Actions.send(button, function()
						Bridge.sound:Fire("place")
					end, "Craft", recipe.id)
				end
				for id, amount in recipe.buildings do
					if Permanent.loses(State.me, id, amount) then
						Bridge.ask:Fire({
							title = "Use it up?",
							style = "shop",
							icon = "craft",
							text = `This uses up a permanent {Buildings.get(id).name}. It won't come back!`,
							yes = "Make it",
							tone = "berry",
							onYes = make,
						})
						return
					end
				end
				make()
			else
				Actions.send(button, function()
					Bridge.sound:Fire("reward")
				end, "UnlockCraftTier", recipe.tier)
			end
		end)
		table.insert(paints, function()
			if not hasBurrow() then
				make.setEnabled(false)
				make.setText(
					if State.me.research.done.tinkering
						then "Build a Tinker Burrow to craft"
						else `Learn {Research.byId.tinkering.name}`
				)
			elseif not tierOpen(recipe.tier) then
				local cost = Recipes.tierCost[recipe.tier]
				make.setTone("honey")
				make.setText(`Unlock tier {recipe.tier}: {Format.short(cost)}`)
				make.setEnabled(State.me.sugar >= cost and tierOpen(recipe.tier - 1))
			else
				make.setTone("leaf")
				local short: string? = nil -- a material the colony has no room for enough of
				for id, need in recipe.materials do
					if
						Economy.limit(State.me.derived.carry, id) < need
						and Economy.owned(State.me, id) < need
					then
						short = Materials.byId[id].name
					end
				end
				make.setText(if short then `Needs room for more {short}` else "Make it")
				make.setEnabled(affordable(recipe))
			end
		end)
	end
	local function paint()
		for _, fn in paints do
			fn()
		end
	end
	local dirty = true
	for _, path in
		{
			"me.materials",
			"me.inventory",
			"me.claims",
			"me.buildings",
			"me.research",
			"me.sugar",
			"me.derived.carry",
		}
	do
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

return { title = "Craft", style = "shop", icon = "craft", width = 1140, build = build } :: Window.Screen
