--!strict
-- The prize wheel: eight slices with what is on them and how likely each is. The server has drawn already; the wheel
-- only turns to that slice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Shop = require(Shared.Config.Shop)
local Kit = require(Shared.Models.Kit)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Cards = require(script.Parent.Cards)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

export type Wheel = {
	root: Frame,
	spin: (index: number, done: () -> ()) -> (),
}
local SLICES = 8
local STEP = 360 / SLICES
local TURNS, SECONDS = 5, 5.2
local LAMPS = 16
local TONES = { "leaf", "plum", "honey", "berry", "dew", "honey", "leaf", "berry" }

local Wheel = {}

-- What a slice shows: a picture, and how much of it.
function Wheel.describe(slice: Types.WheelSlice): (() -> GuiObject, string, Color3)
	local id = slice.id or ""
	if slice.kind == "building" then
		local def = Buildings.get(id)
		return function()
			return Model3D.building(id, Cards.colonyColor(), nil, { zoom = 1.12, outline = 0.05 })
		end,
			def.name,
			Cards.tint(def.rarity)
	elseif slice.kind == "goods" then
		return function()
			return Icons.view("m:" .. id, nil, 0.08)
		end,
			`{Format.short(slice.amount)} {Materials.byId[id].name}`,
			Theme.tones.bark.face
	elseif slice.kind == "boost" then
		for _, boost in Shop.boosts do
			if boost.key == id then
				return function()
					return Icons.view(boost.icon, nil, 0.08)
				end,
					`{boost.name}, {slice.amount // 60} min`,
					Theme.tones.dew.face
			end
		end
	end
	local amber = slice.kind == "amber"
	return function()
		return Icons.view(if amber then "amber" else "sugar", nil, 0.08)
	end,
		if amber then `{slice.amount} Amber` else `{Format.short(slice.amount)} Sugar`,
		if amber then Theme.tones.honey.face else Theme.tones.leaf.face
end

-- The same in the few letters a slice has room for. The picture says the rest.
local function brief(slice: Types.WheelSlice): string
	local id = slice.id or ""
	if slice.kind == "building" then
		return Buildings.get(id).name
	elseif slice.kind == "boost" then
		return `x2 {slice.amount // 60} min`
	end
	return "+" .. Format.short(slice.amount)
end

-- The disc, seen from the front, where X runs to the left. A sector is two right-angled wedges with their points in the middle.
local function disc(colors: { Color3 }): Model
	local m = Kit.model("Wheel")
	local parts = 2 -- sectors for each slice, so that the edge looks round
	local half = math.pi / SLICES / parts
	local long, wide = math.cos(half) * 10, math.sin(half) * 10
	for i = 0, SLICES * parts - 1 do
		local a = (i + 0.5) * half * 2 - math.pi / SLICES
		local out = Vector3.new(-math.sin(a), math.cos(a), 0)
		local along = Vector3.new(-math.cos(a), -math.sin(a), 0)
		for side = -1, 1, 2 do
			local up, back = out * -1, along * -side
			Kit.wedge(
				m,
				CFrame.fromMatrix(out * (long / 2) + along * (side * wide / 2), up:Cross(back), up, back),
				Vector3.new(0.4, long, wide),
				{ color = colors[i // parts + 1], shadow = false }
			)
		end
	end
	return m
end

function Wheel.new(slices: { Types.WheelSlice }, size: number, props: Ui.Props?): Wheel
	local root = Ui.apply(Ui.frame({ Name = "Wheel", Size = UDim2.fromOffset(size, size) }), props)
	local colors: { Color3 } = {}
	for i, slice in slices do
		colors[i] = if slice.kind == "building"
			then Ui.shade(select(3, Wheel.describe(slice)), -0.1)
			else Theme.tones[TONES[i]].face
	end
	local face = Ui.frame({
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = root,
	})
	-- the lens that shows a disc of radius 10 from edge to edge
	local far = 10.4 / math.tan(math.rad(Model3D.fov / 2))
	Model3D.view(disc(colors), { eye = CFrame.lookAt(Vector3.new(0, 0, -far), Vector3.zero) }, {
		Size = UDim2.fromScale(1, 1),
		Parent = face,
	})
	for i, slice in slices do
		local picture = Wheel.describe(slice)
		local words = slice.kind == "building"
		local spoke = Ui.frame({
			Name = "Slice" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.3, 1),
			Rotation = (i - 1) * STEP,
			ZIndex = 3,
			Parent = face,
		})
		local art = picture()
		local side = math.floor(size * 0.15)
		Ui.apply(art, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.035),
			Size = UDim2.fromOffset(side, side),
			ZIndex = 2,
			Parent = spoke,
		})
		Ui.fit(brief(slice), if words then 20 else 27, {
			Name = "What",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.18, 0),
			Size = UDim2.new(if words then 0.8 else 0.84, 0, 0, 42),
			TextWrapped = words,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = spoke,
		}, 2.5)
		Ui.fit(`{slice.chance}%`, 19, {
			Name = "Chance",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.18, 41),
			Size = UDim2.new(0.5, 0, 0, 22),
			TextColor3 = Theme.spark,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = spoke,
		}, 2.2)
	end

	-- What does not turn: the rim with its lamps, the hub, the pointer.
	Ui.frame({
		Name = "Back",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.97, 0.97),
		BackgroundColor3 = Theme.ink,
		ZIndex = 1,
		Parent = root,
	}, { Ui.round() })
	Ui.frame({
		Name = "Rim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.95, 0.95),
		ZIndex = 4,
		Parent = root,
	}, { Ui.round(), Ui.stroke(15, Theme.tones.honey.face) })
	local lamps: { Frame } = {}
	for i = 0, LAMPS - 1 do
		local a = math.pi * 2 * i / LAMPS
		table.insert(
			lamps,
			Ui.frame({
				Name = "Lamp",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + math.sin(a) * 0.49, 0.5 - math.cos(a) * 0.49),
				Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = Theme.white,
				ZIndex = 5,
				Parent = root,
			}, { Ui.round() })
		)
	end
	local hub = Ui.frame({
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.2, 0.2),
		BackgroundColor3 = Theme.white,
		ZIndex = 5,
		Parent = root,
	}, {
		Ui.round(),
		Ui.stroke(5),
		Ui.gloss(Theme.tones.honey.light, Theme.tones.honey.face),
		Icons.view(
			"trophy",
			{ Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.8) },
			0.08
		),
	})
	local pointer = Ui.frame({
		Name = "Pointer",
		AnchorPoint = Vector2.new(0.5, 0.35),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(34, 34),
		Rotation = 45,
		BackgroundColor3 = Theme.tones.berry.face,
		ZIndex = 6,
		Parent = root,
	}, { Ui.corner(6), Ui.stroke(4) })

	local chase = 0
	local function light()
		for i, lamp in lamps do
			lamp.BackgroundColor3 = if (i + chase) % 2 == 0 then Theme.white else Theme.tones.berry.face
		end
	end
	light()

	local spinning = false
	local function spin(index: number, done: () -> ())
		if spinning then
			return
		end
		spinning = true
		-- not always dead centre: a wheel stops where it likes
		local goal = 360 * TURNS - (index - 1) * STEP + (math.random() - 0.5) * STEP * 0.6
		local function stopped()
			face.Rotation = goal % 360
			pointer.Rotation = 45
			hub.Rotation = 0
			Bridge.sound:Fire("wheelstop")
			done()
		end
		if Motion.still() then
			stopped()
			return
		end
		Bridge.sound:Fire("wheelspin")
		local age, passed, kick = 0, 0, 0
		Motion.run(root, function(dt)
			age = math.min(SECONDS, age + dt)
			local at = goal * (1 - (1 - age / SECONDS) ^ 3.4)
			face.Rotation = at
			local crossed = math.floor((at + STEP / 2) / STEP)
			if crossed ~= passed then
				passed, kick = crossed, 1
				chase += 1
				light()
				Bridge.sound:Fire("wheel", 1.0 + 0.5 * age / SECONDS)
			end
			kick = math.max(0, kick - dt * 7)
			pointer.Rotation = 45 - 24 * kick
			return age >= SECONDS
		end, stopped)
	end
	return { root = root, spin = spin }
end
return Wheel
