--!strict
-- The queen roll: a spinning strip of candidates that slows onto the queen the server picked, or an egg that hatches. One who is here already
-- asks "keep or refund?"; the question also waits in the Queens screen, so nothing is lost by leaving.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Eggs = require(Shared.Config.Eggs)
local Queens = require(Shared.Config.Queens)
local Rarity = require(Shared.Config.Rarity)
local Court = require(Shared.Logic.Court)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local EggView = require(script.Parent.EggView)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local QueenView = require(script.Parent.QueenView)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local Reveal = {}

local CELL = 190
local STRIP = 26 -- cells rolled past
local LAND = 23 -- the cell that wins
local SECONDS = 3.4

-- An egg on its way open: at `at` seconds it jumps and is cracked this far
local KNOCKS = { { at = 0.6, open = 0.22 }, { at = 1.25, open = 0.45 }, { at = 1.8, open = 0.62 } }
local BURST, HATCH = 2.3, 3.1 -- when it bursts, and when she is shown

-- see QueenService
export type Roll =
	{ id: string, duplicate: boolean, level: number, amber: number, full: boolean, egg: string? }
-- Rocks the egg, cracks it knock by knock and calls `done` once it is open.
local function hatch(shade: GuiObject, kind: string, done: () -> ())
	local color = Eggs.byId[kind].color
	local nest = Ui.frame({
		Name = "Egg",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 420),
		Parent = shade,
	})
	Motion.halo(nest, 900, Ui.shade(color, 0.3))
	local egg = EggView.new(kind, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = nest })
	Ui.title(Eggs.byId[kind].name, 44, "gold", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(620, 54),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = nest,
	}, 5)
	local pop = Instance.new("UIScale")
	pop.Scale = 0.3
	pop.Parent = nest
	Ui.tween(pop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	local age, knock, open, burst = 0, 0, 0, false
	Motion.run(nest, function(dt)
		age += dt
		local coming = KNOCKS[knock + 1]
		if coming and age >= coming.at then
			knock += 1
			Bridge.sound:Fire("eggcrack")
		elseif not burst and age >= BURST then
			burst = true
			Bridge.sound:Fire("egghatch")
		end
		local want = if burst
			then (age - BURST) / (HATCH - BURST)
			elseif knock > 0 then KNOCKS[knock].open
			else 0
		open = math.max(open, if burst then 0.62 + 0.38 * want else math.min(want, open + dt * 2.5))
		egg.crack(math.min(1, open))
		local since = age - (if knock > 0 then KNOCKS[knock].at else -9)
		egg.root.Rotation = math.sin(since * 38) * 9 * math.max(0, 1 - since * 2.6)
		return age >= HATCH
	end, done)
end

-- The spinning strip. Returns the seconds until it has stopped at her.
local function roulette(show: Frame, queen: Types.QueenDef): number
	local rng = Random.new()
	local width = math.min(View.width - 60, CELL * 6)
	local strip = Ui.frame({ Size = UDim2.fromOffset(CELL * STRIP, CELL + 40) })
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, CELL + 40),
		BackgroundColor3 = Theme.soilDark,
		ClipsDescendants = true,
		Parent = show,
	}, { Ui.corner(20), Ui.stroke(5, Theme.tones.honey.face), strip })
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(8, CELL + 76),
		BackgroundColor3 = Theme.tones.honey.light,
		ZIndex = 3,
		Parent = show,
	}, { Ui.round(), Ui.stroke(3) })
	for i = 1, STRIP do
		local shown = if i == LAND then queen else Queens.list[rng:NextInteger(1, #Queens.list)]
		local tint = Cards.tint(shown.rarity)
		Ui.frame({
			Position = UDim2.fromOffset((i - 1) * CELL + 8, 12),
			Size = UDim2.fromOffset(CELL - 16, CELL + 16),
			BackgroundColor3 = Theme.white,
			Parent = strip,
		}, {
			Ui.corner(16),
			Ui.stroke(3.5),
			Ui.gradient(Ui.shade(tint, 0.35), Ui.shade(tint, -0.35)),
			Art.rim(16, 3, 0.35) :: any,
			Icons.queen(shown.id, {
				Position = UDim2.fromScale(0.06, 0.06),
				Size = UDim2.fromScale(0.88, 0.7),
			}),
			Ui.fit(shown.name, 24, {
				Position = UDim2.new(0, 8, 1, -36),
				Size = UDim2.new(1, -16, 0, 28),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
			}, 3),
		})
	end
	local stop = -(LAND - 0.5) * CELL + width / 2 + rng:NextNumber(-0.3, 0.3) * CELL
	strip.Position = UDim2.fromOffset(width / 2, 0)
	local spin = Ui.tween(strip, SECONDS, { Position = UDim2.fromOffset(stop, 0) }, Enum.EasingStyle.Quint)
	if spin then
		-- A click for every queen that passes the pointer
		local passed = 0
		strip:GetPropertyChangedSignal("Position"):Connect(function()
			local cell = math.floor((width / 2 - strip.Position.X.Offset) / CELL)
			if cell ~= passed then
				passed = cell
				Bridge.sound:Fire("tick")
			end
		end)
	end
	return if spin then SECONDS + 0.5 else 0
end

local current: Instance? = nil
-- Whether a reveal is on: the Queens screen behind it must not give away who comes.
function Reveal.busy(): boolean
	return if current and current.Parent then true else false
end

-- Plays over everything and returns a function that ends it at once.
function Reveal.play(layer: Instance, roll: Roll): () -> ()
	local trove = Trove.new()
	local queen = Queens.byId[roll.id]
	local color = Cards.tint(queen.rarity)

	local shade = trove:add(Instance.new("TextButton"))
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Modal = true
	shade.BackgroundColor3 = Color3.fromRGB(30, 14, 44)
	shade.BackgroundTransparency = 0.2
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 40
	shade.SelectionImageObject = Ui.frame() -- no rim around the whole screen
	shade.Parent = layer
	current = shade
	local selected = GuiService.SelectedObject
	if selected then
		GuiService.SelectedObject = shade -- or A would press "Invite" again behind it
	end

	-- everything before the answer
	local show = Ui.frame({ Name = "Show", Size = UDim2.fromScale(1, 1), Parent = shade })
	local closed = false
	local function close()
		if not closed then
			closed = true
			trove:clean()
			if selected and selected.Parent then
				GuiService.SelectedObject = selected
			end
		end
	end
	local function result()
		show:Destroy()
		Bridge.sound:Fire("queen")
		local pop = Instance.new("UIScale")
		local asked = roll.duplicate and not roll.full
		local words = Court.words(queen, roll.level)
		local grand = (table.find(Rarity.order, queen.rarity) or 1) >= 4
		Motion.halo(shade, if grand then 1250 else 950, Ui.shade(color, 0.35))
		-- she makes her entrance over the card, head and wings free to reach past its edge
		local visitor = QueenView.new(queen.id, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 30),
			Size = UDim2.fromOffset(460, 300),
			ZIndex = 2,
		}, 460 / 300, "enter")
		local card = Ui.frame({
			Name = "Result",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(470, 520),
			BackgroundColor3 = Theme.white,
			Parent = shade,
		}, {
			Ui.corner(28),
			(if grand then Ui.glow(7) else Ui.stroke(5)) :: any,
			Ui.gradient(Ui.shade(color, 0.4), Ui.shade(color, -0.2)),
			pop,
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 58),
				Size = UDim2.fromOffset(250, 250),
				BackgroundColor3 = Theme.white,
				BackgroundTransparency = 0.72,
			}, { Ui.round() }),
			visitor.root,
			Ui.fit(`{queen.name}, {queen.title}`, 34, {
				Position = UDim2.fromOffset(20, 316),
				Size = UDim2.new(1, -40, 0, 38),
				TextXAlignment = Enum.TextXAlignment.Center,
			}, 3.5),
			Ui.fit(
				if roll.full
					then `She has every level: +{roll.amber} Amber`
					elseif roll.duplicate then "She is here already. Keep her or take Amber?"
					else words,
				24,
				{
					Position = UDim2.fromOffset(20, 356),
					Size = UDim2.new(1, -40, 0, 30),
					TextXAlignment = Enum.TextXAlignment.Center,
				},
				3
			),
			Ui.fit(
				if asked then `Kept: level {roll.level}, {words}` elseif roll.full then words else "",
				20,
				{
					Position = UDim2.fromOffset(20, 385),
					Size = UDim2.new(1, -40, 0, 44),
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Center,
				},
				3
			),
		})
		Ui.title(string.upper(queen.rarity), 42, if grand then "rainbow" else "silver", {
			Position = UDim2.fromOffset(20, 10),
			Size = UDim2.new(1, -40, 0, 46),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = card,
		}, 4.5)
		Art.dress(card, color, 470, 520, { corner = 28, light = Vector2.new(0.5, 0.36), rim = 0.3 })
		Motion.drift(card, 28, 5, 0.25)
		local row = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -18),
			Size = UDim2.new(1, -40, 0, View.touch),
			ZIndex = 4,
			Parent = card,
		}, { Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		if asked then
			local function answer(button: Ui.Button, keep: boolean)
				Actions.send(button, function()
					Bridge.sound:Fire("reward")
					close()
				end, "AnswerQueen", keep)
			end
			local size = UDim2.fromOffset(206, View.touch)
			local keep = Ui.button(
				"Keep her",
				"leaf",
				{ LayoutOrder = 1, Size = size, TextSize = 27, Parent = row },
				function(button)
					answer(button, true)
				end
			)
			Ui.button(
				`Refund {roll.amber}`,
				"honey",
				{ LayoutOrder = 2, Size = size, TextSize = 27, Parent = row },
				function(button)
					answer(button, false)
				end,
				Icons.at("amber", 34)
			)
			Popups.selectOnGamepad(keep)
		else
			Popups.selectOnGamepad(Ui.button("Lovely!", "leaf", {
				Name = "Glint",
				Size = UDim2.fromOffset(260, View.touch),
				TextSize = 29,
				Parent = row,
			}, close))
		end
		local poke = Instance.new("TextButton") -- she answers a tap with her own little habit
		poke.Name = "Poke"
		poke.Text = ""
		poke.BackgroundTransparency = 1
		poke.Selectable = false
		poke.Position, poke.Size, poke.ZIndex = UDim2.fromOffset(20, 60), UDim2.new(1, -40, 0, 250), 3
		poke.Activated:Connect(function()
			visitor.act("own")
		end)
		poke.Parent = card
		pop.Scale = 0.5
		Ui.tween(pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local done = false
	local function finish()
		if not done and not closed then
			done = true
			result()
		end
	end
	if roll.egg and not Motion.still() then
		hatch(show, roll.egg, finish)
		trove:add(task.delay(HATCH + 1, finish)) -- the interface may stand still behind a film
	elseif roll.egg then
		finish()
	else
		trove:add(task.delay(roulette(show, queen), finish))
	end
	shade.Activated:Connect(finish) -- tap to skip
	return close
end
return Reveal
