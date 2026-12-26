--!strict
-- The trailer's camera, as data: takes with a cut between them. Times are seconds into the take.
-- Frames: "plot" is the player's plot (the Picnic at z = -620, Stump Fort -465, gate -96, home mound at the middle),
-- "yard" has the Picnic at its middle, "market" the Market Log, whose stalls look along -Z, "arena" the minigame's floor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Territories = require(ReplicatedStorage.Shared.Config.Territories)

export type Key = { t: number, at: Vector3, look: Vector3, fov: number, roll: number? } -- roll in degrees
export type Walk = { looks: { string }, count: number, speed: number, from: CFrame } -- a column walking along -Z
export type Take = {
	scene: string,
	frame: "plot" | "yard" | "market" | "arena" | "meadow",
	start: number?, -- seconds into the film, set below
	keys: { Key },
	settle: boolean?, -- comes to rest on its last key
	walk: Walk?,
	enter: string?, -- a Veil the take comes out of
	leave: string?, -- and one it ends behind
	whip: { enter: number?, leave: number? }?, -- degrees the camera is thrown round, out of the last take and into the next
	tall: number?, -- how much of the lens a tall picture uses
}

local V, Angles = Vector3.new, CFrame.Angles
local Shots = {}
Shots.ARENA = CFrame.new(6000, 0, 6000) -- as in Trial/View

-- An outward line across the grass between two Stump Forts, with the tallest food of the Picnic behind it.
local TRAIL = Angles(0, math.rad(-30), 0)
local function trail(x: number, y: number, distance: number): Vector3
	return TRAIL * V(x, y, -distance)
end
Shots.MEADOW = TRAIL * CFrame.new(0, 0, -190) -- open grass, with the Picnic far behind it at +Z
local WHIP = 0.26 -- seconds
-- A camera of its own: only the length counts.
local function own(scene: string, length: number): Take
	local at, look = V(0, 60, 0), V(0, 0, -40)
	return {
		scene = scene,
		frame = "plot",
		keys = { { t = 0, at = at, look = look, fov = 60 }, { t = length, at = at, look = look, fov = 60 } },
	}
end

local CRUMB: Walk = {
	looks = { "worker_crumb" },
	count = 1,
	speed = 4.5,
	from = TRAIL * CFrame.new(0, 0, -178),
}
local takes: { Take } = {
	{
		scene = "crumb",
		frame = "yard",
		walk = CRUMB,
		keys = {
			{ t = 0, at = trail(1.6, 1.3, 185), look = trail(0, 3, 172), fov = 58 },
			{ t = 1.2, at = trail(2.2, 1.9, 190.5), look = trail(0, 3.8, 176), fov = 60 },
			{ t = 2.1, at = trail(2.4, 3.2, 195.5), look = trail(0, 2.8, 187.5), fov = 60 },
			{ t = 2.5, at = trail(0, 2.7, 191.6), look = trail(0, 2.6, 188), fov = 60 }, -- into the crumb it carries
		},
		leave = "crumb",
	},
	{
		scene = "build",
		frame = "plot",
		enter = "crumb",
		leave = "dirt",
		settle = true,
		keys = {
			{ t = 0, at = V(0, 5.5, -76), look = V(-10, 1, -52), fov = 72 },
			{ t = 0.9, at = V(0, 5.5, -73), look = V(-9, 1, -48), fov = 72 },
			{ t = 1.8, at = V(1, 5.5, -70), look = V(10, 1, -46), fov = 72 },
			{ t = 2.4, at = V(2, 9, -72), look = V(6, 1, -36), fov = 70 },
			{ t = 3.5, at = V(58, 62, -92), look = V(0, 0, 4), fov = 66 },
		},
	},
	{
		scene = "grow",
		frame = "plot",
		enter = "dirt",
		whip = { leave = 80 },
		keys = {
			{ t = 0, at = V(-26, 4, -84), look = V(-36, 6, -50), fov = 62, roll = 0 },
			{ t = 1, at = V(-38, 3.6, -48), look = V(-36, 6, -14), fov = 66, roll = 8 },
			{ t = 2, at = V(-38, 4, -8), look = V(-16, 7, 26), fov = 68, roll = -12 },
			{ t = 3, at = V(-12, 5, 34), look = V(24, 7, 40), fov = 66, roll = -10 },
			{ t = 4, at = V(28, 7, 38), look = V(50, 7, 14), fov = 62, roll = 6 },
		},
	},
	{ -- the queen comes with a thunderstorm
		scene = "storm",
		frame = "meadow",
		keys = {
			{ t = 0, at = V(-7, 2.4, -20), look = V(0, 5, 0), fov = 60 },
			{ t = 1.05, at = V(-3, 2.2, -16), look = V(0, 5.4, 0), fov = 54 },
			{ t = 1.35, at = V(-1, 2.3, -18.5), look = V(0, 6.5, 0), fov = 62 },
			{ t = 2.3, at = V(4, 2, -17), look = V(0, 7.5, 0), fov = 60 },
			{ t = 3.4, at = V(7.5, 1.8, -18), look = V(0, 8, 0), fov = 58 },
		},
	},
	{
		scene = "march",
		frame = "plot",
		walk = {
			looks = { "soldier", "soldier", "beetle", "beetle", "bullet", "bullet" },
			count = 24,
			speed = 13,
			from = CFrame.new(0, 0, -84),
		},
		keys = {
			{ t = 0, at = V(1, 11, -44), look = V(0, 4, -96), fov = 66 },
			{ t = 1.3, at = V(0, 8, -64), look = V(0, 6, -130), fov = 74 },
		},
	},
	{ -- the view from above that an army is watched and spells are cast from
		scene = "watch",
		frame = "plot",
		keys = {
			{ t = 0, at = V(2, 68, -447), look = V(6, 0, -467), fov = 62 },
			{ t = 1.4, at = V(5, 60, -449), look = V(10, 0, -467), fov = 62 },
			{ t = 2.8, at = V(9, 54, -451), look = V(13, 0, -467), fov = 62 },
		},
	},
	{
		scene = "clash",
		frame = "plot",
		whip = { enter = 80 },
		keys = {
			{ t = 0, at = V(-26, 5, -452), look = V(-14, 5, -470), fov = 76, roll = 5 },
			{ t = 0.4, at = V(-23, 5, -447), look = V(0, 5, -467), fov = 72, roll = 0 },
			{ t = 1.3, at = V(-11, 4.6, -443), look = V(1, 5, -467), fov = 66 },
			{ t = 2.7, at = V(13, 5, -443), look = V(-1, 6, -467), fov = 62 },
		},
	},
	{
		scene = "flag",
		frame = "plot",
		leave = "cloth",
		settle = true,
		keys = {
			{ t = 0, at = V(24, 5, -448), look = V(0, 20, -465), fov = 70 },
			{ t = 1.5, at = V(20, 9, -442), look = V(0, 34, -465), fov = 64 },
		},
	},
	{
		scene = "market",
		frame = "market",
		enter = "cloth",
		settle = true,
		keys = {
			-- the moth at the left end of the bowl, then past all the stalls to the mound of the Ant Games at the right
			{ t = 0, at = V(-28, 7, -58), look = V(-76, 14, -41), fov = 60 },
			{ t = 1.1, at = V(-36, 8, -56), look = V(-76, 13, -41), fov = 58 },
			{ t = 2, at = V(-14, 20, -84), look = V(-14, 9, 0), fov = 66 },
			{ t = 2.9, at = V(56, 30, -88), look = V(92, 8, -30), fov = 66 },
			{ t = 3.55, at = V(116, 31, -66), look = V(131.5, 4, -50.8), fov = 64 },
			{ t = 3.95, at = V(130.6, 22, -51.4), look = V(131.7, 0, -50.6), fov = 64 },
			{ t = 4.2, at = V(131.6, 10, -50.8), look = V(131.7, 0, -50.6), fov = 64 }, -- down its shaft
		},
	},
	{ -- "Last Ant Standing": the new queen and her swarm
		scene = "trial",
		frame = "arena",
		tall = 1,
		keys = {
			{ t = 0, at = V(-20, 9, 27), look = V(0, 4, 0), fov = 60 },
			{ t = 1.2, at = V(-4, 15, 33), look = V(0, 3, -3), fov = 62 },
			{ t = 3, at = V(20, 27, 33), look = V(0, 1, -4), fov = 62 },
		},
	},
	{
		scene = "boss",
		frame = "yard",
		leave = "dust",
		keys = {
			{ t = 0, at = V(9, 1.7, 36), look = V(0, 13, 0), fov = 70 },
			{ t = 1.6, at = V(7, 1.9, 27), look = V(0, 19, 0), fov = 78 },
			{ t = 2.4, at = V(16, 3, 29), look = V(0, 15, 0), fov = 76 },
			{ t = 3.8, at = V(35, 9, 19), look = V(0, 12, 0), fov = 68 },
			{ t = 5, at = V(39, 15, -3), look = V(0, 10, 0), fov = 60 },
		},
	},
	{
		scene = "empire",
		enter = "dust",
		tall = 1,
		frame = "yard",
		settle = true,
		keys = {
			{ t = 0, at = V(0, 26, 70), look = V(0, 8, 0), fov = 60 },
			{ t = 1, at = V(0, 280, 330), look = V(0, 0, 40), fov = 66 },
			{ t = 2.5, at = V(0, 700, 890), look = V(0, 0, 190), fov = 62 },
			{ t = 3, at = V(0, 700, 890), look = V(0, 0, 190), fov = 62 }, -- half a second still, for the loop
		},
	},
}
Shots.takes = takes
local length = 0
for _, take in takes do
	take.start = length
	length += take.keys[#take.keys].t
end
Shots.LENGTH = length
-- Other openings to choose from, and takes for thumbnails.
local openings: { Take } = {
	{ -- its face fills the picture, then the camera races back and the Picnic rises behind it
		scene = "crumb_reveal",
		frame = "yard",
		settle = true,
		walk = CRUMB,
		keys = {
			{ t = 0, at = trail(0.9, 2.4, 183.4), look = trail(0, 2.4, 178), fov = 50 },
			{ t = 0.9, at = trail(1.2, 2.3, 188), look = trail(0, 3, 181), fov = 54 },
			{ t = 2.5, at = trail(4, 6, 206), look = trail(-1, 13, 180), fov = 66 },
		},
	},
	{ -- the camera lies in the grass and the ant walks up until it towers over it
		scene = "crumb_giant",
		frame = "yard",
		walk = CRUMB,
		keys = {
			{ t = 0, at = trail(1, 1.2, 192), look = trail(0, 4, 178), fov = 62 },
			{ t = 1.2, at = trail(0.9, 1.2, 192.6), look = trail(0, 4.6, 183), fov = 66 },
			{ t = 2.5, at = trail(0.8, 1.3, 193.2), look = trail(0, 5.2, 188), fov = 74 },
		},
	},
}
Shots.openings = openings
-- Only filmed by themselves: they need the plain frame before a take to get ready.
local more: { Take } = {
	own("tree_colony", 4),
	own("tree_swarm", 4),
	own("race", 1.6),
	own("catch", 1.6),
	own("dash", 1.6),
	own("arena", 2.6),
	own("collect", 2.6),
	own("send", 2),
	own("attack", 2.2),
	own("prestige", 4.2),
}
Shots.more = more

-- Cubic through the keys whose speed follows their times, so uneven keys do not make the camera lurch.
local function along(keys: { Key }, i: number, u: number, settle: boolean, read: (Key) -> any): any
	local function slope(k: number): any
		local a, b = keys[math.max(1, k - 1)], keys[math.min(#keys, k + 1)]
		local rate = (read(b) - read(a)) * (1 / (b.t - a.t))
		return if settle and k >= #keys then rate * 0 else rate
	end
	local a, b = keys[i], keys[i + 1]
	local span = b.t - a.t
	local u2, u3 = u * u, u * u * u
	return read(a) * (2 * u3 - 3 * u2 + 1)
		+ slope(i) * (span * (u3 - 2 * u2 + u))
		+ read(b) * (3 * u2 - 2 * u3)
		+ slope(i + 1) * (span * (u3 - u2))
end

function Shots.at(t: number): Take
	for _, take in takes do
		if t < take.start :: number + take.keys[#take.keys].t then
			return take
		end
	end
	return takes[#takes]
end

function Shots.first(scene: string): Take?
	for _, list in { takes, openings, more } do
		for _, take in list do
			if take.scene == scene then
				return take
			end
		end
	end
	return nil
end

function Shots.frame(take: Take, slot: number): CFrame
	return if take.frame == "plot"
		then Territories.plotCFrame(slot)
		elseif take.frame == "market" then Territories.MARKET
		elseif take.frame == "arena" then Shots.ARENA
		elseif take.frame == "meadow" then Shots.MEADOW
		else CFrame.new()
end

-- Where the camera is `t` seconds into the take, in world space, and its field of view.
function Shots.view(take: Take, slot: number, t: number): (CFrame, number)
	local keys = take.keys
	local last = #keys
	t = math.clamp(t, keys[1].t, keys[last].t)
	local i = 1
	while i < last - 1 and t >= keys[i + 1].t do
		i += 1
	end
	-- two equal keys at the end hold still: nothing may swing past them
	if keys[i].at == keys[i + 1].at and keys[i].look == keys[i + 1].look then
		return Shots.frame(take, slot) * CFrame.lookAt(keys[i].at, keys[i].look), keys[i].fov
	end
	if last > 2 and keys[last].at == keys[last - 1].at then
		keys = table.move(keys, 1, last - 1, 1, {})
	end
	local u = (t - keys[i].t) / (keys[i + 1].t - keys[i].t)
	local settle = take.settle == true
	local function read(get: (Key) -> any): any
		return along(keys, i, u, settle, get)
	end
	local at = read(function(k)
		return k.at
	end)
	local look = read(function(k)
		return k.look
	end)
	local fov = read(function(k)
		return k.fov
	end)
	local roll = read(function(k)
		return k.roll or 0
	end)
	local thrown, whip = 0, take.whip
	if whip then
		local come, go = math.clamp(1 - t / WHIP, 0, 1), math.clamp(1 - (keys[last].t - t) / WHIP, 0, 1)
		thrown = (whip.leave or 0) * go * go - (whip.enter or 0) * come * come
	end
	return Shots.frame(take, slot) * CFrame.lookAt(at, look) * Angles(0, math.rad(thrown), 0) * Angles(
		0,
		0,
		math.rad(roll)
	),
		fov
end

return Shots
