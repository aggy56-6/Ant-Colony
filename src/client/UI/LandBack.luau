--!strict
-- The card for a returning player whose land went free: what they held, what became of each place, and one button that takes
-- back all of it that nobody owns. LandService decides; the list follows the yard while the card is open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local TerritoryLabel = require(Client.World.TerritoryLabel)
local Actions = require(script.Parent.Actions)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

type Place = { id: string, was: string?, state: string, by: string? }
local LandBack = {}
local ROW, GAP = 56, 8
local HEAD = 62 -- two lines

local WHY: { [string]: string } = {
	room = "You hold enough land already",
	fight = "Others are fighting for it",
	boss = "A boss sits there now",
	new = "Kept for a new player",
	home = "Its own colony has it back",
	lost = "It was under attack when you left",
}

function LandBack.about(place: Place): string
	if place.state == "taken" then
		return `{place.by} has it now`
	elseif place.state ~= "free" then
		return WHY[place.state]
	end
	local gives = TerritoryLabel.gives(Territories.kinds[Territories.byId[place.id].kind])
	return if place.was then `Like {Territories.byId[place.was].name}: {gives}` else gives
end

local function row(place: Place, wide: number, order: number): Frame
	local free = place.state == "free"
	return Ui.frame({
		Name = place.id,
		Size = UDim2.fromOffset(wide, ROW),
		LayoutOrder = order,
	}, {
		Ui.slab(if free then Theme.label else Theme.labelDim, 6) :: any,
		Icons.at(
			if free then "flag" else "lock",
			40,
			{ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 2 }
		),
		Ui.fit(Territories.byId[place.id].name, 24, {
			Name = "Place",
			Position = UDim2.fromOffset(56, 3),
			Size = UDim2.new(1, -64, 0, 27),
			TextColor3 = Theme.ink,
			ZIndex = 2,
		}),
		Ui.fit(LandBack.about(place), 20, {
			Name = "About",
			Position = UDim2.fromOffset(56, 29),
			Size = UDim2.new(1, -64, 0, 24),
			TextColor3 = Theme.ink,
			ZIndex = 2,
		}),
	})
end

-- `closed`: true when it was answered or there is nothing left to answer; and whether it went with its whole layer.
function LandBack.open(layer: Instance, closed: (boolean, boolean?) -> ())
	local first = State.me.derived.landBack
	if not first then
		closed(true)
		return
	end
	local width = if View.upright then 600 else 740
	local columns = if View.upright then 1 else 2
	local cell = (width - 48 - 10 - GAP * (columns - 1)) // columns
	local lines = math.ceil(#first.places / columns)
	local shown = math.min(lines, if View.upright then 7 elseif View.compact then 2 else 4)
	-- half a row shows that there is more
	local tall = shown * (ROW + GAP) + (if lines > shown then ROW // 2 else 0) + 6
	local over, meant, answered = false, false, false
	local watching: (() -> ())? = nil
	local shut: () -> ()
	local body, footer, close, ink = Popups.dialog(
		layer,
		if first.free > 0 then "Take your land back!" else "Your land",
		"flag",
		HEAD + tall,
		nil,
		{
			width = width,
			back = function()
				shut()
			end,
		}
	)
	function shut()
		meant = true
		close()
	end
	body.Destroying:Connect(function() -- closed, or its whole layer went: a turned phone
		if not over then
			over = true
			if watching then
				watching()
			end
			closed(answered, not meant)
		end
	end)
	local words = Ui.body("", 23, {
		Name = "Words",
		Size = UDim2.new(1, 0, 0, HEAD - 6),
		TextColor3 = ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = body,
	})
	local list = Ui.scroll({
		Position = UDim2.fromOffset(0, HEAD),
		Size = UDim2.new(1, 0, 0, tall),
		Parent = body,
	}, { Ui.grid(UDim2.fromOffset(cell, ROW), GAP) })

	local function draw(offer: Types.LandOffer)
		words.Text = if offer.free > 0
			then "Land goes free when you leave. Nobody owns this now, so it can be yours again, without a fight!"
			else "Land goes free when you leave, and it is not free any more. Your soldiers can win it back!"
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i, place in offer.places do
			row(place, cell, if place.state == "free" then i else 100 + i).Parent = list
		end
		for _, child in footer:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local function button(
			order: number,
			text: string,
			tone: string,
			long: number,
			yes: boolean
		): Ui.Button
			return Ui.button(text, tone, {
				Name = if tone == "print" then "Glint" else "Button",
				LayoutOrder = order,
				Size = UDim2.fromOffset(long, View.touch),
				Parent = footer,
			}, function(self)
				Actions.send(self, function(count)
					answered = true
					shut()
					if yes then
						Bridge.sound:Fire("capture")
						Bridge.toast:Fire(
							"good",
							if count == 1
								then "Your flag flies again!"
								else `Your flag flies over {count} places again!`
						)
					end
				end, "TakeLandBack", yes)
			end)
		end
		local main: Ui.Button
		if offer.free > 0 then
			button(1, "No thanks", "paper", 200, false)
			main = button(
				2,
				if offer.free == 1 then "Take it back!" else `Take back {offer.free}!`,
				"print",
				280,
				true
			)
		else
			main = button(1, "OK", "print", 240, false)
		end
		Popups.selectOnGamepad(main)
	end
	draw(first)
	Motion.cascade(list)
	local drawn: Types.LandOffer = first
	watching = State.observe("me.derived.landBack", function(offer: Types.LandOffer?)
		if over or offer == drawn then
			return
		elseif offer then
			drawn = offer
			draw(offer)
		else -- answered, or the time is up
			answered = true
			shut()
		end
	end)
	Bridge.sound:Fire("notify")
end
return LandBack
