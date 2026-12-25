--!strict
-- The stalls of the Market Log a player is taken to by a button, and what their prompts say. Nobody is shown a window
-- they did not ask for: a button brings them to the stall, and there they open it. Everything is in the market's frame,
-- visitors at -Z; places may hold a yard saved long ago, so the words and spots here win over what is in it.
local Territories = require(script.Parent.Territories)

export type Kiosk = {
	id: string, -- for the Teleport request and the wish of a button
	screen: string, -- the window that opens there
	tab: string?, -- its page, when nothing else was asked for
	act: string, -- on the prompt
	keeper: string,
	front: CFrame, -- the middle of its counter, on the ground; it looks at its visitors along -Z
	guide: string?, -- the button that leads there, by the name UI/Guide knows it
}

local C, A = CFrame.new, CFrame.Angles
local Kiosks = {
	REACH = 20, -- studs from the prompt within which it works
	TAP = 40, -- the same for a press on the stall itself
	WISH = 180, -- seconds for which a stall remembers the page a button asked for
	-- the pass booth, a model of its own
	BOOTH = C(69, 0, -35) * A(0, 0.72, 0),
}

Kiosks.list = {
	{
		id = "shop",
		screen = "shop",
		act = "Buy buildings",
		keeper = "Snail's Stall",
		front = C(-46, 0, -9),
		guide = "buy",
	},
	{
		id = "sell",
		screen = "sell",
		act = "Sell goods",
		keeper = "Beetle Merchant",
		front = C(-14, 0, -9),
		guide = "sell",
	},
	{
		id = "nightMarket",
		screen = "nightMarket",
		act = "Magic soldiers",
		keeper = "Moth Trader",
		front = C(102, 0, -30),
		guide = "night",
	},
	{
		id = "queens",
		screen = "queens",
		act = "Meet the queens",
		keeper = "Royal Nursery",
		front = C(52, 0, -9),
	},
	{
		id = "passes",
		screen = "premium",
		tab = "passes",
		act = "See passes",
		keeper = "Mantis Tickets",
		front = Kiosks.BOOTH * C(0, 0, -5),
	},
} :: { Kiosk }

Kiosks.byId = {} :: { [string]: Kiosk }
for _, kiosk in Kiosks.list do
	Kiosks.byId[kiosk.id] = kiosk
end

-- Where the avatar of `slot` is put, facing the stall: three beside each other in two rows, so that six players who
-- come at once do not land in one another.
function Kiosks.stand(kiosk: Kiosk, slot: number): CFrame
	local i = (slot - 1) % 6
	local across = (i % 3 - 1) * 5
	return Territories.MARKET * kiosk.front * C(across, 0, -8 - i // 3 * 4.5) * A(0, math.pi, 0)
end

function Kiosks.place(kiosk: Kiosk): Vector3
	return (Territories.MARKET * kiosk.front).Position
end
return Kiosks
