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
local Court = require(Shared.Logic.Court)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local EggView = require(script.Parent.EggView)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local QueenView = require(script.Parent.QueenView)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Tap = require(script.Parent.Tap)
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
local EGGS = { silver = "Epic", golden = "Legendary", diamond = "Titan" } :: { [string]: string }
-- Rays over the whole screen, turning slowly: the one place in the game that has them.
local function beams(parent: Instance, inks: string)
	local _, tint = Art.inks(inks)
	if not Motion.plain then
		Scenery.rays(
			tint:Lerp(Theme.ink, 0.35),
			View.width / View.height,
			Vector2.new(0.5, 0.5),
			0.02,
			{ Name = "Beams", ZIndex = 0, Parent = parent }
		)
	end
end
-- Rocks the egg, cracks it knock by knock and calls `done` once it is open.
local function hatch(shade: GuiObject, kind: string, done: () -> ())
	local nest = Ui.frame({
		Name = "Egg",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 420),
		Parent = shade,
	})
	beams(shade, EGGS[kind])
	local egg = EggView.new(kind, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = nest })
	Art.name(Eggs.byId[kind].name, 40, 640, Theme.light, Theme.clay, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0),
		Parent = nest,
	})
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
	beams(show, "Legendary")
	local rng = Random.new()
	local width = math.min(View.width - 60, CELL * 6)
	local strip = Ui.frame({ Size = UDim2.fromOffset(CELL * STRIP, CELL + 50) })
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, CELL + 50),
		BackgroundColor3 = Theme.ink,
		ClipsDescendants = true,
		Parent = show,
	}, { Ui.stroke(6, Theme.ink), strip })
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(8, CELL + 90),
		BackgroundColor3 = Theme.light,
		ZIndex = 3,
		Parent = show,
	}, { Ui.stroke(3) })
	for i = 1, STRIP do
		local shown = if i == LAND then queen else Queens.list[rng:NextInteger(1, #Queens.list)]
		Art.stub(Icons.queen(shown.id, {}), shown.name, shown.rarity, CELL - 12, CELL + 30, {
			Position = UDim2.fromOffset((i - 1) * CELL + 6, 8),
			Parent = strip,
		}, false)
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

	local shade = trove:add(Instance.new("TextButton"))
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Modal = true
	shade.BackgroundColor3 = Theme.ink
	shade.BackgroundTransparency = 0.12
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
		beams(shade, queen.rarity)
		local WIDE, TALL, EDGE = 800, 440, 20
		local pic, picTall, floor = 360, TALL - 40, 84
		local left, down = EDGE + pic + 22, 0
		if View.upright then -- the words go under the picture
			WIDE, pic = 600, 560
			left, down = EDGE + 4, picTall + 6
			TALL = down + 340 + View.touch + EDGE
		end
		local room = WIDE - left - EDGE - 8
		local label = Art.label(queen.rarity, {
			Name = "Result",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(WIDE, TALL),
			ZIndex = 2,
			Parent = shade,
		})
		local card = label.root
		card.Active = true -- a tap on it is not one beside it
		pop.Parent = card
		Art.print(queen.rarity, pic, picTall, floor, {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = card,
		})
		-- she makes her entrance over the picture, head and wings free to reach past its edge
		local visitor = QueenView.new(queen.id, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(EDGE + pic / 2, EDGE + picTall - 34),
			Size = UDim2.fromOffset(pic + 20, picTall - 30),
			ZIndex = 3,
			Parent = card,
		}, (pic + 20) / (picTall - 30), "enter")
		Art.name(queen.rarity, 30, room, Theme.labelRed, label.tint, {
			Position = UDim2.fromOffset(left, down + EDGE + 6),
			Parent = card,
		})
		Art.rule(label.ink, {
			Position = UDim2.fromOffset(left, down + 68),
			Size = UDim2.fromOffset(room, 2),
			Parent = card,
		})
		Art.name(queen.name, 46, room, label.ink, label.tint, {
			Position = UDim2.fromOffset(left, down + 86),
			Parent = card,
		})
		local function line(text: string, size: number, y: number, h: number, color: Color3)
			Ui.fit(text, size, {
				Position = UDim2.fromOffset(left, down + y),
				Size = UDim2.fromOffset(room, h),
				TextColor3 = color,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 3,
				Parent = card,
			})
		end
		line(queen.title, 28, 146, 34, label.ink)
		Art.rule(label.ink, {
			Position = UDim2.fromOffset(left, down + 190),
			Size = UDim2.fromOffset(room, 2),
			Parent = card,
		})
		if asked or roll.full then
			line(
				if asked
					then `{queen.name} is here already. Keep her or take Amber?`
					else `She has every level: +{roll.amber} Amber`,
				25,
				202,
				56,
				Theme.labelRed
			)
			line(if asked then `Kept: level {roll.level}, {words}` else words, 22, 262, 74, Theme.ink)
		else
			line(words, 26, 204, 126, Theme.ink)
		end
		local row = Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -EDGE - 2),
			Size = UDim2.fromOffset(room, View.touch),
			ZIndex = 4,
			Parent = card,
		}, { Ui.list("x", 10) })
		if asked then
			local function answer(button: Ui.Button, keep: boolean)
				Actions.send(button, function()
					Bridge.sound:Fire("reward")
					close()
				end, "AnswerQueen", keep)
			end
			local size = UDim2.new(0.5, -5, 1, 0)
			local keep = Ui.button(
				"Keep her",
				queen.rarity,
				{ LayoutOrder = 1, Size = size, TextSize = 25, Parent = row },
				function(button)
					answer(button, true)
				end
			)
			Ui.button(
				`Refund {roll.amber}`,
				"paper",
				{ LayoutOrder = 2, Size = size, TextSize = 25, Parent = row },
				function(button)
					answer(button, false)
				end,
				Icons.at("amber", 30)
			)
			Popups.selectOnGamepad(keep)
		else
			Popups.selectOnGamepad(Ui.button("Lovely!", queen.rarity, {
				Name = "Glint",
				Size = UDim2.fromScale(1, 1),
				TextSize = 29,
				Parent = row,
			}, close))
		end
		local poke = Instance.new("TextButton") -- she answers a tap with her own little habit
		poke.Name = "Poke"
		poke.Text = ""
		poke.BackgroundTransparency = 1
		poke.Selectable = false
		poke.Position, poke.Size, poke.ZIndex =
			UDim2.fromOffset(EDGE, EDGE), UDim2.fromOffset(pic, picTall), 4
		poke.Activated:Connect(function()
			visitor.act("own")
		end)
		poke.Parent = card
		pop.Scale = 0.5
		Ui.tween(pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local done, shown = false, 0
	local function finish()
		if not done and not closed then
			done, shown = true, os.clock()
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
	shade.Activated:Connect(
		function() -- tap to skip, then beside the card to close it; not while it asks something
			if not Tap.fresh() then
				return
			elseif not done then
				finish()
			elseif not (roll.duplicate and not roll.full) and os.clock() - shown > Popups.SLIP then
				close()
			end
		end
	)
	return close
end
return Reveal
