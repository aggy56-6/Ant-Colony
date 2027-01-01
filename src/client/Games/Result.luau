--!strict
-- What a run of one of the Ant Games was worth: the score, the stars, and the wheel they turn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Minigames = require(Shared.Config.Minigames)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Loot = require(UI.Loot)
local Motion = require(UI.Motion)
local Popups = require(UI.Popups)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Wheel = require(UI.Wheel)

-- MinigameService.Outcome
export type Outcome = {
	game: string,
	score: number,
	tier: number,
	record: boolean,
	unused: boolean,
	spin: Types.WheelSpin?,
}
local PRAISE = { "Nice try!", "Good job!", "Great!", "Wow!", "AMAZING!" }
local STARS = 5
local Result = {}

local function stars(parent: Instance, tier: number, width: number, y: number)
	local size = math.min(52, math.floor(width / STARS) - 4)
	for i = 1, STARS do
		local star = Ui.label("★", size, {
			Name = "Star" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (i - (STARS + 1) / 2) * (size + 4), 0, y + size / 2),
			Size = UDim2.fromOffset(size + 8, size + 8),
			TextColor3 = if i <= tier then Theme.clay else Theme.label:Lerp(Theme.labelDim, 0.7),
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = parent,
		})
		if i <= tier then
			Motion.arrive(star, Vector2.new(0, -60), i * 0.12)
			task.delay(i * 0.12, function()
				if star.Parent then
					Bridge.sound:Fire("star", 0.9 + i * 0.1)
				end
			end)
		end
	end
end

-- `leave` is called when the player has seen enough, with a building to put down at once if they want to.
function Result.show(layer: Instance, outcome: Outcome, leave: (string?) -> ()): () -> ()
	local game, spin = Minigames.byId[outcome.game], outcome.spin
	local size = math.min(392, View.height - View.touch - 62 - 34 - 76)
	local wide = 330 -- of the words beside the wheel
	-- Upright the words stand under the wheel, with room for what it brings.
	local upright = View.upright
	local PRIZE = 380
	if upright then
		size = math.min(392, View.height - View.touch - 62 - 34 - 76 - PRIZE)
		wide = 500
	end
	local function below(tall: number): UDim2 -- where words that tall stand
		return UDim2.fromOffset(0, size + 14 + (PRIZE - tall) / 2)
	end
	local body, footer, close, ink = Popups.dialog(
		layer,
		if outcome.record and outcome.score > 0
			then "New record!"
			else (PRAISE[outcome.tier] or "Out already?"),
		"trial",
		if spin then size + 6 + (if upright then PRIZE + 8 else 0) else 200,
		nil,
		{
			width = if spin and not upright then size + wide + 96 else 560,
			-- the light of the wheel falls over the whole sheet
			at = if not spin
				then nil
				elseif upright then Vector2.new(0.5, 0.27)
				else Vector2.new((size / 2 + 18) / (size + wide + 72), 0.42),
			spin = 0.012,
			firm = true,
			back = function()
				leave() -- a spin that is left is kept, and paid later
			end,
		}
	)
	local side = Ui.frame({
		Name = "Side",
		Position = if spin then UDim2.fromOffset(size + 30, (size - 240) / 2) else UDim2.new(),
		Size = if spin then UDim2.new(1, -size - 30, 1, 0) else UDim2.fromScale(1, 1),
		Parent = body,
	})
	if spin and upright then
		side.Position, side.Size = below(240), UDim2.new(1, 0, 0, PRIZE)
	end
	local function line(text: string, letters: number, y: number, tall: number, name: string): TextLabel
		return Ui.label(text, letters, {
			Name = name,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, tall),
			TextColor3 = ink,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = side,
		})
	end
	line(game.name, 26, 4, 32, "Game")
	local score = Ui.fit(Format.commas(outcome.score), 64, {
		TextColor3 = ink,
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 66),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = side,
	})
	Motion.roll(score, 0, outcome.score, 0.9, function(value)
		score.Text = Format.commas(math.floor(value + 0.5))
	end)
	stars(side, outcome.tier, wide, 106)

	local buttonSize = UDim2.fromOffset(230, View.touch)
	local function button(text: string, tone: string, order: number, run: (Ui.Button) -> ()): Ui.Button
		return Ui.button(text, tone, {
			Name = if tone == "Legendary" then "Glint" else "Button",
			LayoutOrder = order,
			Size = buttonSize,
			Parent = footer,
		}, run)
	end
	if not spin then
		line("Collect some points to earn a spin!", 24, 164, 32, "Hint")
		Popups.selectOnGamepad(button("Okay", "Legendary", 1, function()
			leave()
		end))
		return close
	end

	local hint = line(
		if outcome.tier < STARS
			then "More stars, better prizes.\nYou earned a spin!"
			else "All the stars!\nThis is the best wheel there is!",
		24,
		176,
		64,
		"Hint"
	)
	local wheel = Wheel.new(spin.slices, size, { Position = UDim2.fromOffset(6, 6), Parent = body })
	if upright then
		wheel.root.AnchorPoint, wheel.root.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6)
	end
	local slice = spin.slices[spin.index]

	-- What came out: usually the slice itself, or Sugar for something there was no room for.
	local function reveal(given: { Types.WheelSlice })
		hint:Destroy()
		side.Position = if upright then below(PRIZE) else UDim2.fromOffset(size + 30, 0) -- the prize needs the room
		Ui.clear(footer)
		Ui.apply(
			Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) :: any,
			{ Parent = footer }
		)
		line("You won:", 26, 164, 30, "Won")
		local tall = if upright then PRIZE - 200 else size - 200
		local shown: any = if #given > 0 then given else { slice }
		local each = math.min(230, math.floor((wide - 10 * (#shown - 1)) / #shown))
		local placed: string? = nil
		for i, one in shown do
			local picture, text, color = Wheel.describe(one)
			local cell: Loot.Cell = if one.kind == "building"
				then Loot.building(Buildings.get(one.id or ""))
				else { picture = picture, text = text, color = color }
			local tile = Loot.tile(cell, each, tall, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, (i - (#shown + 1) / 2) * (each + 10), 0, 198),
				Parent = side,
			}, 0.03)
			Motion.arrive(tile, Vector2.new(0, 60))
			Motion.burst(tile, Theme.spark)
			if one.kind == "building" then
				placed = one.id
			end
		end
		Bridge.sound:Fire(if slice.kind == "building" and slice.chance <= 10 then "jackpot" else "prize")
		if placed then
			button("Keep in Stash", "paper", 1, function()
				leave()
			end)
			Popups.selectOnGamepad(button("Place it!", "Legendary", 2, function()
				leave(placed)
			end))
		else
			Popups.selectOnGamepad(button("Yay!", "Legendary", 1, function()
				leave()
			end))
		end
	end

	local go: Ui.Button
	go = button("SPIN!", "Legendary", 1, function()
		go.setEnabled(false)
		local given: { Types.WheelSlice }? = nil
		local refused = false
		task.spawn(function()
			local ok, answer = Net.request("SpinWheel")
			if ok then
				given = answer :: any
			else
				refused = true
			end
		end)
		wheel.spin(spin.index, function()
			task.spawn(function()
				local from = os.clock()
				while not given and not refused and os.clock() - from < 8 do
					task.wait(0.05)
				end
				if not body.Parent then
					return
				elseif not given then -- it is kept, and paid when the next game begins or at the next visit
					Bridge.toast:Fire("info", "Slow connection. Your prize will still come!")
				end
				local answer: any = given
				reveal(answer or { slice })
			end)
		end)
	end)
	go.root.Name = "SpinWheel"
	Popups.selectOnGamepad(go)
	return close
end

return Result
