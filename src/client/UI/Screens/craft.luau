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
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Model3D = require(UI.Model3D)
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
		if (State.me.materials[id] or 0) < need then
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
	local benchHeight = View.touch + (if View.compact then 14 else 26)
	local benches = Ui.frame(
		{ Size = UDim2.new(1, 0, 0, benchHeight), Parent = ctx.body },
		{ Ui.list("x", 12) }
	)
	type Bench = { title: TextLabel, bar: Ui.Bar, claim: Ui.Button }
	local slots: { Bench } = {}
	for i = 1, MAX_BENCHES do
		local key = tostring(i)
		local title = Ui.fit("", 23, { Position = UDim2.fromOffset(66, 9), Size = UDim2.new(1, -230, 0, 26) })
		local bar = Ui.bar(Theme.tones.dew.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 66, 1, -11),
			Size = UDim2.new(1, -230, 0, 25),
		}, 18)
		local card = Ui.card({
			LayoutOrder = i,
			Size = UDim2.new(0.5, -6, 1, 0),
			Parent = benches,
		}, {
			Icons.at("craft", 50, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0) }) :: GuiObject,
			title,
			bar.root,
		})
		slots[i] = {
			title = title,
			bar = bar,
			claim = Ui.button("Collect", "honey", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -11, 0.5, 0),
				Size = UDim2.fromOffset(140, View.touch),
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
			bench.bar.root.Visible = job ~= nil
			bench.claim.root.Visible = job ~= nil
		end
	end)

	local short = if View.compact then 28 else 0 -- phones leave out the description, so a whole card fits
	local columns = math.max(2, math.floor(ctx.width / 330))
	local cell = math.floor((ctx.width - 26 - 12 * (columns - 1)) / columns)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, benchHeight + 12),
		Size = UDim2.new(1, 0, 1, -benchHeight - 12),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, 322 - short + View.touch - 54), 12), Ui.pad(4, 4, 10, 4) })

	local paints: { () -> () } = {}
	for i, recipe in Recipes.list do
		local def = Buildings.get(recipe.gives)
		local root = Ui.card({ LayoutOrder = i, Parent = grid }, {
			Model3D.building(def.id, Cards.colonyColor(), {
				Position = UDim2.fromOffset(8, 6),
				Size = UDim2.fromOffset(112, 112),
			}) :: GuiObject,
			Ui.fit(recipe.name, 25, {
				Position = UDim2.fromOffset(126, 12),
				Size = UDim2.new(1, -138, 0, 52),
				TextWrapped = true,
			}),
			Icons.at("clock", 26, { Position = UDim2.fromOffset(126, 74) }),
			Ui.fit(Format.time(recipe.time), 21, {
				Position = UDim2.fromOffset(158, 75),
				Size = UDim2.new(1, -170, 0, 24),
				TextColor3 = Theme.textDim,
			}),
			Ui.fit(def.desc, 20, {
				FontFace = Theme.body,
				TextColor3 = Theme.textDim,
				Position = UDim2.fromOffset(14, 120),
				Size = UDim2.new(1, -28, 0, 24),
				Visible = short == 0,
			}),
		})
		local needs = Ui.frame({
			Position = UDim2.fromOffset(12, 146 - short),
			Size = UDim2.new(1, -24, 0, 96),
			Parent = root,
		}, { Ui.list("y", 4) })
		local function need(
			id: string,
			amount: number,
			held: (string) -> number,
			picture: GuiObject,
			name: string
		)
			local label =
				Ui.fit("", 21, { Position = UDim2.fromOffset(40, 3), Size = UDim2.new(1, -44, 0, 24) })
			Ui.frame({ Size = UDim2.new(1, 0, 0, 30), Parent = needs }, { picture, label })
			table.insert(paints, function()
				local have = held(id)
				label.Text = if amount > 1
					then `{Format.short(have)} / {Format.short(amount)} {name}`
					else `{name} {if have >= amount then "(ready)" else "(in Stash)"}`
				label.TextColor3 = if have >= amount then Theme.good else Theme.bad
			end)
		end
		for id, amount in recipe.materials do
			need(id, amount, function(key)
				return State.me.materials[key] or 0
			end, Icons.at("m:" .. id, 30), Materials.byId[id].name)
		end
		for id, amount in recipe.buildings do
			need(
				id,
				amount,
				function(key)
					return State.me.inventory[key] or 0
				end,
				Model3D.building(id, Cards.colonyColor(), { Size = UDim2.fromOffset(32, 32) }),
				Buildings.get(id).name
			)
		end
		local make = Ui.button("", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -10),
			Size = UDim2.new(1, -20, 0, View.touch),
			TextSize = 25,
			Parent = root,
		}, function(button)
			if tierOpen(recipe.tier) then
				Actions.send(button, function()
					Bridge.sound:Fire("place")
				end, "Craft", recipe.id)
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
						then "Build a Tinker Burrow"
						else `Learn {Research.byId.tinkering.name}`
				)
			elseif not tierOpen(recipe.tier) then
				local cost = Recipes.tierCost[recipe.tier]
				make.setTone("honey")
				make.setText(`Unlock tier {recipe.tier}: {Format.short(cost)}`)
				make.setEnabled(State.me.sugar >= cost and tierOpen(recipe.tier - 1))
			else
				make.setTone("leaf")
				make.setText("Make it")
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
	for _, path in { "me.materials", "me.inventory", "me.claims", "me.buildings", "me.research", "me.sugar" } do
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

return { title = "Tinker Burrow", icon = "craft", width = 1140, build = build } :: Window.Screen
