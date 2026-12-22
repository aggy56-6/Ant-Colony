--!strict
-- The building card used by the shop, stash, night market and rewards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local State = require(Client.State)
local Palette = require(Shared.Config.Palette)
local Rarity = require(Shared.Config.Rarity)
local Types = require(Shared.Types)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Card = {
	root: Frame,
	footer: Frame, -- holds the action buttons, View.touch high
	setBadge: (string?, Color3?) -> (), -- top right, e.g. stock
	setNote: (string?) -> (), -- replaces the picture's caption with a reason it is locked
}

local SHINY = { Epic = true, Legendary = true, Mythic = true, Secret = true } :: { [string]: boolean }
local RAINBOW = { Mythic = true, Secret = true } :: { [string]: boolean }

local Cards = {}

function Cards.colonyColor(): Color3
	return Palette.colony[State.me.identity.color] or Palette.colony[1]
end

-- Grid cell that fills `width` with cards about 240 wide.
function Cards.layout(width: number): Instance
	local gap = 14
	local columns = math.max(2, math.floor((width + gap) / 244))
	local cell = math.floor((width - 16 - gap * (columns - 1)) / columns)
	return Ui.grid(UDim2.fromOffset(cell, if View.compact then 292 else 306), gap)
end

function Cards.building(def: Types.BuildingDef, order: number): Card
	local color = Rarity.color[def.rarity]
	local fact = Facts.headline(def)
	local pictureHeight = if View.compact then 122 else 150
	local badge, badgeText = Ui.pill("", 20, Theme.soil, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, 7),
		Visible = false,
		ZIndex = 4,
	})
	local note = Ui.fit("", 21, {
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -42, 1, 0),
	}, 2.5)
	local noteBar = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 34),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.2,
		Visible = false,
		ZIndex = 4,
	}, { Ui.round(), Icons.at("lock", 28, { Position = UDim2.fromOffset(4, 3) }) :: GuiObject, note })
	local grow = Instance.new("UIScale")
	local model = Model3D.building(def.id, Cards.colonyColor(), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		Size = UDim2.new(1, -10, 1, -8),
		ZIndex = 2,
	}, 1.5)
	grow.Parent = model
	local picture = Ui.frame({
		Size = UDim2.new(1, 0, 0, pictureHeight),
		BackgroundTransparency = 1,
	}, {
		Ui.pill(def.rarity, 16, Ui.shade(color, -0.35), { Position = UDim2.fromOffset(7, 7), ZIndex = 4 }) :: any,
		badge,
		noteBar,
		model,
	})
	local footer = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 9, 1, -9),
		Size = UDim2.new(1, -18, 0, View.touch),
	}, { Ui.list("x", 8) })
	local best = RAINBOW[def.rarity] == true
	local root = Ui.frame({ LayoutOrder = order, BackgroundColor3 = Theme.white }, {
		Ui.corner(18),
		Ui.gradient(Ui.shade(color, 0.32), Ui.shade(color, -0.42)),
		(if best then Ui.glow(4) else Ui.stroke(4)) :: any,
		picture :: GuiObject,
		Ui.fit(def.name, 26, {
			Position = UDim2.fromOffset(12, pictureHeight + 4),
			Size = UDim2.new(1, -24, 0, 30),
		}, 3),
		Icons.at(fact.icon, 28, { Position = UDim2.fromOffset(10, pictureHeight + 36) }),
		Ui.fit(fact.text, 23, {
			FontFace = Theme.body,
			TextColor3 = Theme.white,
			Position = UDim2.fromOffset(44, pictureHeight + 38),
			Size = UDim2.new(1, -54, 0, 26),
		}, 2),
		footer,
	})
	if SHINY[def.rarity] then
		Motion.drift(root, 18, 6, 0.18)
		Motion.twinkle(root, if best then 4 else 2)
	end
	-- Pointing at a card brings its building forward and turns it with the pointer.
	local size = Motion.spring(root, 1, 2.6, 0.4, function(value)
		grow.Scale = value
	end)
	local turn = Motion.spring(root, 0, 1.6, 0.4, Motion.turners[model])
	root.MouseEnter:Connect(function()
		size.to(1.16)
		turn.kick(300)
	end)
	root.MouseMoved:Connect(function(x: number)
		turn.to(((x - root.AbsolutePosition.X) / math.max(1, root.AbsoluteSize.X) - 0.5) * 110)
	end)
	root.MouseLeave:Connect(function()
		size.to(1)
		turn.to(0)
	end)
	return {
		root = root,
		footer = footer,
		setBadge = function(text: string?, tint: Color3?)
			badge.Visible = text ~= nil
			badgeText.Text = text or ""
			badge.BackgroundColor3 = tint or Theme.soil
		end,
		setNote = function(text: string?)
			noteBar.Visible = text ~= nil
			note.Text = text or ""
		end,
	}
end
return Cards
