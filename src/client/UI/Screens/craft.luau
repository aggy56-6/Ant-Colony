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
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Scenery = require(UI.Scenery)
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
	local benchHeight = View.touch + (if View.compact then 14 else 26)
	local benches = Ui.frame(
		{ Size = UDim2.new(1, 0, 0, benchHeight), Parent = ctx.body },
		{ Ui.list("x", 12) }
	)
	type Bench = { title: TextLabel, bar: Ui.Bar, claim: Ui.Button }
	local slots: { Bench } = {}
	for i = 1, MAX_BENCHES do
		local key = tostring(i)
		local left = benchHeight + 14
		local title = Ui.fit("", 24, {
			Position = UDim2.fromOffset(left, 8),
			Size = UDim2.new(1, -left - 164, 0, 27),
		}, 2.5)
		local bar = Ui.bar(Theme.tones.dew.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -10),
			Size = UDim2.new(1, -left - 164, 0, 27),
		}, 19)
		local open = i <= State.me.derived.craftSlots
		local tool = Icons.view(
			if open then "craft" else "lock",
			{ Size = UDim2.fromOffset(benchHeight - 16, benchHeight - 16) },
			0.06
		)
		local card = Art.row(
			if open then Theme.tones.honey.face else Theme.tones.stone.face,
			(ctx.width - 12) / 2,
			benchHeight,
			tool,
			{ LayoutOrder = i, Parent = benches },
			{ title :: GuiObject, bar.root }
		)
		if State.me.crafting[key] then
			Motion.rattle(tool, 1.4)
		end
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
			bench.title.Position =
				UDim2.fromOffset(benchHeight + 14, if job then 8 else (benchHeight - 27) / 2)
			bench.bar.root.Visible = job ~= nil
			bench.claim.root.Visible = job ~= nil
		end
	end)

	local short = if View.compact then 34 else 0 -- phones leave out the description, so a whole card fits
	local columns = math.max(2, math.floor(ctx.width / 330))
	local cell = math.floor((ctx.width - 26 - 12 * (columns - 1)) / columns)
	local cellHeight = 276 - short + View.touch
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, benchHeight + 12),
		Size = UDim2.new(1, 0, 1, -benchHeight - 12),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, cellHeight), 12), Ui.pad(4, 4, 10, 4) })

	local paints: { () -> () } = {}
	for i, recipe in Recipes.list do
		local def = Buildings.get(recipe.gives)
		local color = Cards.tint(def.rarity)
		local root = Ui.card({
			LayoutOrder = i,
			BackgroundColor3 = Theme.white,
			Parent = grid,
		}, {
			Ui.gradient(Ui.shade(color, -0.2), Ui.shade(color, -0.68)) :: Instance,
			Model3D.building(def.id, Cards.colonyColor(), {
				Position = UDim2.fromOffset(6, 2),
				Size = UDim2.fromOffset(128, 126),
				ZIndex = 3,
			}, { zoom = 1.12, outline = if Motion.plain then nil else 0.045 }) :: GuiObject,
			Ui.fit(recipe.name, 27, {
				Position = UDim2.fromOffset(140, 10),
				Size = UDim2.new(1, -150, 0, 56),
				TextWrapped = true,
				ZIndex = 3,
			}, 3),
			Art.chip("clock", Format.time(recipe.time), {
				Position = UDim2.fromOffset(140, 74),
				Size = UDim2.new(1, -152, 0, 31),
				ZIndex = 3,
			}),
			Ui.fit(def.desc, 21, {
				FontFace = Theme.body,
				Position = UDim2.fromOffset(14, 122),
				Size = UDim2.new(1, -28, 0, 25),
				Visible = short == 0,
				ZIndex = 3,
			}, 2),
		})
		Art.dress(root, Ui.shade(color, -0.2), cell, cellHeight, { rim = 0.4 })
		if not Motion.plain then
			Scenery.rays(Ui.shade(color, 0.1), cell / 116, 15, Vector2.new(70 / cell, 0.55), nil, {
				Position = UDim2.fromOffset(3, 3),
				Size = UDim2.new(1, -6, 0, 116),
				Parent = root,
			})
		end
		local needs = Ui.frame({
			Position = UDim2.fromOffset(10, 150 - short),
			Size = UDim2.new(1, -20, 0, 106),
			ZIndex = 3,
			Parent = root,
		}, { Ui.list("y", 4) })
		local function need(
			id: string,
			amount: number,
			held: (string) -> number,
			picture: GuiObject,
			name: string
		)
			local label = Ui.fit("", 21, {
				Position = UDim2.fromOffset(40, 3),
				Size = UDim2.new(1, -78, 0, 26),
				ZIndex = 2,
			}, 2)
			local mark = Ui.stroke(2, Theme.good) :: UIStroke
			local tick = Icons.at("yes", 26, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -5, 0.5, 0),
			})
			Ui.frame({
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.35,
				Parent = needs,
			}, { Ui.corner(11), mark, picture, label, tick } :: { any })
			table.insert(paints, function()
				local have = held(id)
				label.Text = `{Format.short(have)} / {Format.short(amount)} {name}`
				local enough = have >= amount
				label.TextColor3 = if enough then Theme.good else Theme.white
				mark.Color = if enough then Theme.good else Theme.tones.berry.light
				mark.Transparency = if enough then 0.2 else 0.5
				tick.Visible = enough
			end)
		end
		for id, amount in recipe.materials do
			need(id, amount, function(key)
				return Economy.owned(State.me, key)
			end, Icons.at("m:" .. id, 30, { Position = UDim2.fromOffset(4, 1) }), Materials.byId[id].name)
		end
		for id, amount in recipe.buildings do
			need(
				id,
				amount,
				function(key)
					return State.me.inventory[key] or 0
				end,
				Model3D.building(id, Cards.colonyColor(), {
					Position = UDim2.fromOffset(4, 0),
					Size = UDim2.fromOffset(32, 32),
				}),
				Buildings.get(id).name
			)
		end
		local make = Ui.button("", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, -10),
			Size = UDim2.new(1, -20, 0, View.touch),
			TextSize = 25,
			ZIndex = 4,
			Parent = root,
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

return { title = "Craft", icon = "craft", width = 1140, build = build } :: Window.Screen
