--!strict
-- The moment of a prestige: the film (World/PrestigeFilm), or for less motion a golden fade, and then a card that says
-- what the colony is worth from now on and what it got.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Prestige = require(Shared.Logic.Prestige)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local BuildingRenderer = require(Client.Controllers.BuildingRenderer)
local Film = require(Client.World.Film)
local PrestigeFilm = require(Client.World.PrestigeFilm)
local Actions = require(script.Parent.Actions)
local Cards = require(script.Parent.Cards)
local EggView = require(script.Parent.EggView)
local Facts = require(script.Parent.Facts)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local GOLD = Color3.fromRGB(255, 214, 110)
local FADE = { cover = 0.5, stay = 0.4, clear = 0.8 } -- seconds
local PRIZE_AT, PRIZE_OFF = 5.5, 7.6 -- when the film shows the reward, and puts it away

local Ascend = {}

function Ascend.picture(prize: Prestige.Prize, props: Ui.Props?): Frame
	return if prize.kind == "egg"
		then EggView.picture(prize.id, props)
		else Model3D.building(prize.id, Cards.colonyColor(), props, { zoom = 1.15 })
end

-- The reward over the lower half of the film.
local function dress(prizes: { Prestige.Prize }): (Frame, number) -> (number) -> ()
	return function(root, tall)
		local size = if View.compact then 170 else 210
		local shelf = Ui.frame({
			Name = "Prizes",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -tall - 18),
			Size = UDim2.fromOffset(#prizes * (size + 60), size + 44),
			Visible = false,
			Parent = root,
		}, { Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		local scale = Instance.new("UIScale")
		scale.Parent = shelf
		local pop = Motion.spring(shelf, 0.2, 2.6, 0.45, function(value)
			scale.Scale = math.max(0.01, value)
		end)
		for i, prize in prizes do
			local cell = Ui.frame({
				LayoutOrder = i,
				Size = UDim2.fromOffset(size + 46, size + 44),
				Parent = shelf,
			})
			Motion.halo(cell, size * 1.7, GOLD, { Position = UDim2.new(0.5, 0, 0, size / 2), ZIndex = 0 })
			Ascend.picture(prize, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 2,
				Parent = cell,
			})
			Ui.fit(prize.name, 34, {
				Position = UDim2.fromOffset(0, size + 2),
				Size = UDim2.new(1, 0, 0, 42),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
				Parent = cell,
			}, 4)
		end
		local on, off = false, false
		return function(t: number)
			if t >= PRIZE_AT and not on then
				on = true
				shelf.Visible = true
				pop.to(1)
			elseif t >= PRIZE_OFF and not off then
				off = true
				Ui.tween(scale, 0.3, { Scale = 0 })
			end
		end
	end
end

local function film(level: number, prizes: { Prestige.Prize }): boolean
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if not slot or Film.playing() then
		return false
	end
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	local low = State.me.settings.lowDetail == true
	-- Right now, before the news arrives that the yard is empty.
	local ghosts = PrestigeFilm.ghosts(BuildingRenderer.mine() :: any, low)
	Film.play({
		length = PrestigeFilm.LENGTH,
		title = `Prestige {level}!`,
		under = "A new life, and better boosts!",
		titleAt = 4.8,
		titleY = 0.24,
		skip = "Skip",
		lines = { { from = 0.5, to = 3.6, text = "Your colony turns to gold..." } },
		sounds = { { at = 0, name = "rebirth" } },
		plot = plot,
		stage = function(folder)
			return PrestigeFilm.stage(plot, ghosts, level, folder, low)
		end,
		view = function(home, homeFov, t)
			return PrestigeFilm.view(plot, home, homeFov, t)
		end,
		dress = dress(prizes),
	})
	return true
end

-- Gold over the screen and away again; nothing moves.
local function fade(layer: Instance)
	Bridge.sound:Fire("prestige")
	local cover = Ui.frame({
		Name = "Ascend",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = layer,
	})
	local t, whole = 0, FADE.cover + FADE.stay + FADE.clear
	while t < whole and cover.Parent do
		t += RunService.Heartbeat:Wait()
		cover.BackgroundTransparency = if t < FADE.cover
			then 1 - t / FADE.cover
			else math.clamp((t - FADE.cover - FADE.stay) / FADE.clear, 0, 1)
	end
	cover:Destroy()
end

-- `layer` is asked for each time: a film rebuilds the interface when it ends.
function Ascend.play(layer: () -> Instance, level: number)
	local prizes = Prestige.prizes(level)
	Actions.send(nil, function()
		Bridge.arrived:Fire()
	end, "Teleport", "home")
	if Motion.still() then
		fade(layer())
	else
		film(level, prizes)
	end
	local items: { Popups.Reward } = {}
	for _, prize in prizes do
		table.insert(items, {
			icon = "gift",
			picture = Ascend.picture(prize) :: GuiObject?,
			text = prize.name,
		})
	end
	for _, perk in Prestige.perks(level) do
		table.insert(items, { icon = perk.icon, text = perk.value })
	end
	Popups.rewards(
		layer(),
		`Prestige {level}!`,
		"prestige",
		if #prizes == 0
			then "A new mound with better boosts. What you kept is in the Stash!"
			elseif prizes[1].kind == "egg" then "Hatch your egg in Queens! What you kept is in the Stash."
			else "Your new building and what you kept are in the Stash!",
		items
	)
end
return Ascend
