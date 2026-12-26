--!strict
-- The market is a bowl: every stall stands on an arc and faces one spot, where all its buttons set players down.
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
local MIDDLE = C(0, 0, -66) -- of the bowl

-- On the arc: `turn` degrees from straight ahead and `far` studs from the middle, facing it.
local function arc(turn: number, far: number): CFrame
	return MIDDLE * A(0, math.rad(turn), 0) * C(0, 0, far)
end
local SPOTS = {
	shop = arc(-43, 65),
	sell = arc(-13, 64),
	board = arc(13, 73),
	booth = arc(40, 64),
	queens = arc(68, 70),
	moth = arc(-72, 80),
	leaders = arc(-85, 118),
	well = arc(-115, 80), -- beside the lane that comes in at the left,
}
local Kiosks = {
	MIDDLE = MIDDLE,
	SPOTS = SPOTS,
	REACH = 20, -- studs from the prompt within which it works
	CALL = 140, -- the same for the stall a button has just led to: it can be opened from the middle
	TAP = 90, -- the same for a press on the stall itself
	GLANCE = 0.22, -- how far the camera turns to that stall, so that the whole bowl stays in view
	WISH = 180, -- seconds for which a stall remembers the page a button asked for
}

Kiosks.list = {
	{
		id = "shop",
		screen = "shop",
		act = "Buy buildings",
		keeper = "Snail's Stall",
		front = SPOTS.shop * C(0, 0, -5),
		guide = "buy",
	},
	{
		id = "sell",
		screen = "sell",
		act = "Sell goods",
		keeper = "Beetle Merchant",
		front = SPOTS.sell * C(0, 0, -5),
		guide = "sell",
	},
	{
		id = "nightMarket",
		screen = "nightMarket",
		act = "Magic soldiers",
		keeper = "Moth Trader",
		front = SPOTS.moth * C(0, 0, -16),
		guide = "night",
	},
	{
		id = "queens",
		screen = "queens",
		act = "Meet the queens",
		keeper = "Royal Nursery",
		front = SPOTS.queens * C(0, 0, -9),
	},
	{
		id = "passes",
		screen = "premium",
		tab = "passes",
		act = "See passes",
		keeper = "Mantis Tickets",
		front = SPOTS.booth * C(0, 0, -5),
	},
} :: { Kiosk }

Kiosks.byId = {} :: { [string]: Kiosk }
for _, kiosk in Kiosks.list do
	Kiosks.byId[kiosk.id] = kiosk
end

-- Where the avatar of `slot` is put: in the middle, facing the stall. Three beside each other in two rows, so that six
-- players who come at once do not land in one another.
function Kiosks.stand(kiosk: Kiosk, slot: number): CFrame
	local i = (slot - 1) % 6
	local at = Territories.MARKET * MIDDLE * C((i % 3 - 1) * 5, 0, 2.5 - i // 3 * 5)
	return CFrame.lookAt(at.Position, Kiosks.place(kiosk))
end

-- Where the camera looks then: a little to that stall, with the others still in view.
function Kiosks.view(kiosk: Kiosk): Vector3
	local to = (MIDDLE:Inverse() * kiosk.front).Position
	return (Territories.MARKET * A(0, math.atan2(to.X, to.Z) * Kiosks.GLANCE, 0)).LookVector * -1
end

function Kiosks.place(kiosk: Kiosk): Vector3
	return (Territories.MARKET * kiosk.front).Position
end
return Kiosks
