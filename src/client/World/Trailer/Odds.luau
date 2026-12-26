--!strict
-- The counter over the egg: "1 in" and numbers that race while she is in the shell. Once she is out they stop digit by
-- digit at her true odds, those the server draws her by. Everything follows from `t`, so it can be filmed at any speed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Court = require(Shared.Logic.Court)
local Format = require(Shared.Util.Format)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

local IN = 0.1 -- it jumps in
local PACE = 15 -- new numbers a second; twice that once the shell is broken
local LOCKS = { 0.4, 0.55, 0.72 } -- seconds after the strike at which a digit stops; the last one is the end
local RAYS, SPARKS = 14, 18
local GLOW = Color3.fromRGB(150, 190, 255)
local PALE = Color3.fromRGB(226, 236, 255)

local Odds = { SETTLE = LOCKS[#LOCKS] }

-- One in how many guests she is, before any luck
function Odds.of(id: string): number
	return math.round(1 / Court.chances(1, 1, {})[id])
end

local function out(k: number): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ 3
end

function Odds.start(screen: Instance, id: string, strike: number): (number) -> ()
	local truth = Odds.of(id)
	local digits = tostring(truth)
	local tall = Workspace:GetAttribute("TrailerTall") == true
	local high = ((Workspace.CurrentCamera :: Camera).ViewportSize).Y
	local size = math.floor(high * (if tall then 0.16 else 0.15))

	local root = Ui.frame({
		Name = "Odds",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- the vertical film is taken with the camera lying on its side: up is to the right there
		Position = if tall then UDim2.new(0.5, high * 16 / 9 * 0.34, 0.5, 0) else UDim2.fromScale(0.5, 0.135),
		Rotation = if tall then 90 else 0,
		Size = UDim2.fromOffset(size * 6, size),
		ZIndex = 4,
		Parent = screen,
	})
	local rays: { Frame } = {}
	for i = 1, RAYS do
		rays[i] = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = if i % 2 == 0 then GLOW else PALE,
			BackgroundTransparency = 1,
			ZIndex = 1,
			Parent = root,
		})
	end
	local sparks: { Frame } = {}
	for i = 1, SPARKS do
		sparks[i] = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = if i % 3 == 0 then Theme.amber else PALE,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = root,
		})
	end
	local words = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		Parent = root,
	})
	local scale = Instance.new("UIScale")
	scale.Parent = words
	local function letters(down: number, z: number): TextLabel
		return Ui.label("", size, {
			Position = UDim2.fromOffset(0, down),
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.None,
			ZIndex = z,
			Parent = words,
		}, size * 0.085)
	end
	local lip = letters(size * 0.07, 3) -- the same letters again, a little lower: their thickness
	local face = letters(0, 4)
	lip.TextColor3 = Theme.ink

	local shown, text, wild = -1, "", Random.new(7)
	return function(t: number)
		local after = t - strike
		local since = after - Odds.SETTLE
		local settled = since >= 0
		root.Visible = t >= IN
		if t < IN then
			return
		end

		-- what it says
		local stopped, last = 0, -1
		for _, at in LOCKS do
			if after >= at then
				stopped += 1
				last = at
			end
		end
		local turn = math.floor(if after < 0 then t * PACE else strike * PACE + after * PACE * 2) * 10
			+ stopped
		if turn ~= shown then
			shown = turn
			if settled then
				text = Format.commas(truth)
			elseif stopped > 0 then
				text = string.sub(digits, 1, stopped)
				while #text < #digits do
					text ..= tostring(wild:NextInteger(0, 9))
				end
			else -- as often tens as thousands
				text = Format.commas(math.floor(10 ^ wild:NextNumber(0.8, 3.99)))
			end
			face.Text, lip.Text = `1 in {text}`, `1 in {text}`
		end

		-- how it moves: harder the nearer she is, a knock for every digit, a leap at the end
		local grow = 1
		if t < IN + 0.25 then
			local k = (t - IN) / 0.25
			grow = 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2
		elseif after < 0 then
			grow = 1 + 0.16 * (t / strike) ^ 3 + 0.05 * (1 - (t * PACE) % 1)
		elseif not settled then
			grow = 1.12
				+ (
					if last >= 0
						then 0.2 * (1 - out((after - last) / 0.14))
						else 0.12 * (1 - out(after / 0.2))
				)
		else
			grow = 1.12 + 0.75 * math.exp(-9 * since) * math.cos(since * 14) + 0.015 * math.sin(since * 5)
		end
		scale.Scale = math.max(0.01, grow)
		local shake = if settled
			then 6 * math.exp(-9 * since)
			else (if after < 0 then 5 * (math.min(t / strike, 1)) ^ 2 else 4)
		shake *= high / 655
		words.Position = UDim2.new(0.5, math.sin(t * 71) * shake, 0.5, math.cos(t * 59) * shake * 0.7)
		words.Rotation = math.sin(t * 43) * shake * 0.35
		face.TextColor3 = if settled
			then Color3.new(1, 1, 1):Lerp(GLOW:Lerp(PALE, 0.45), out(since / 0.5))
			elseif after >= 0 then PALE
			else Theme.light

		-- the light behind the number once it stands
		local open = out(since / 0.4)
		local fade = math.clamp(since / 1.3, 0, 1)
		for i, ray in rays do
			local a = (i / RAYS + since * 0.05) * math.pi * 2
			local from = size * 1.1
			local long = size * (if i % 2 == 0 then 2.6 else 1.8) * open
			local x, y = math.cos(a) * 1.5, math.sin(a) * 0.75
			ray.Visible = settled and fade < 1
			ray.Size = UDim2.fromOffset(long, size * 0.07)
			ray.Rotation = math.deg(math.atan2(y, x))
			ray.Position = UDim2.new(0.5, x * (from + long / 2), 0.5, y * (from + long / 2))
			ray.BackgroundTransparency = 0.25 + 0.75 * fade
		end
		for i, spark in sparks do
			local a = i * 2.4
			local far = size * (1.6 + (i % 5) * 0.55) * out(since / 0.7)
			local p = math.clamp(since / 0.9, 0, 1)
			local s = size * (0.1 + (i % 3) * 0.05) * (1 - p)
			spark.Visible = settled and p < 1
			spark.Size = UDim2.fromOffset(s, s)
			spark.Rotation = i * 31 + since * 260
			spark.Position =
				UDim2.new(0.5, math.cos(a) * far * 1.5, 0.5, math.sin(a) * far * 0.7 + size * 1.4 * p * p)
			spark.BackgroundTransparency = p * 0.5
		end
	end
end

return Odds
