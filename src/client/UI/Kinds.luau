--!strict
-- What sort of building something is, said the same way everywhere: hotbar, shop, stash, index, loot and building card.
-- Foragers, chambers and barracks come from the tutorial (Facts.kinds); here are the others beside them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Kind = {
	id: string,
	name: string, -- one word for a tag
	many: string, -- the same over a shelf of them
	does: string, -- what it is good for, in a few plain words
	tone: string,
	icon: string,
}

local all: { [string]: Kind } = {
	storage = {
		id = "storage",
		name = "Storage",
		many = "Storage",
		does = "Holds more goods",
		tone = "dew",
		icon = "stash",
	},
	tower = {
		id = "tower",
		name = "Tower",
		many = "Towers",
		does = "Hits enemies near your base",
		tone = "bark",
		icon = "shield",
	},
	helper = {
		id = "helper",
		name = "Helper",
		many = "Helpers",
		does = "Makes your colony better",
		tone = "dew",
		icon = "speed",
	},
	special = {
		id = "special",
		name = "Special",
		many = "Special",
		does = "Opens something new to do",
		tone = "plum",
		icon = "craft",
	},
	decor = {
		id = "decor",
		name = "Decor",
		many = "Decor",
		does = "Makes your base pretty",
		tone = "stone",
		icon = "heart",
	},
}
-- `makes` speaks of many ("Foragers make goods"); a tag is about one.
local ONE: { [string]: string } =
	{ forager = "Makes goods to sell", chamber = "A home for workers", barracks = "Hatches soldiers" }
for _, kind in Facts.kinds do
	all[kind.id] = {
		id = kind.id,
		name = kind.one,
		many = kind.name,
		does = ONE[kind.id],
		tone = kind.tone,
		icon = kind.icon,
	}
end

-- Tags of the buildings with a window or a job of their own. Every other special one only makes things better.
local BY_TAG: { [string]: string } = {
	storage = "storage",
	turret = "tower",
	craft = "special",
	queens = "special",
	command = "special",
	autobuy = "special",
	trade = "special",
	supercolony = "special",
}

local Kinds = {}

-- All of them, in the order in which a player needs them.
Kinds.list = {} :: { Kind }
for _, id in { "forager", "chamber", "barracks", "storage", "tower", "helper", "special", "decor" } do
	table.insert(Kinds.list, all[id])
end

function Kinds.of(def: Types.BuildingDef): Kind
	if def.material then
		return all.forager -- also what the Tinker Burrow makes of one, though its `kind` is "special"
	end
	return all[if def.kind == "special" then BY_TAG[def.tag or ""] or "helper" else def.kind]
end

-- The tag itself: a small coloured band with the kind's name. `room` = how wide it may be; the picture stays away
-- where there is no place for both, or when it is `bare`.
function Kinds.tag(def: Types.BuildingDef, room: number, props: Ui.Props?, bare: boolean?): Frame
	local kind = Kinds.of(def)
	local tone = Theme.tones[kind.tone]
	local size = math.max(15, View.least)
	local tall = size + 5
	local words = TextFit.width(kind.name, size) / TextFit.WIDE + 14
	local pictured = not bare and words + tall - 4 <= room
	local band = Ui.frame({
		Name = "Kind",
		Size = UDim2.fromOffset(math.min(room, words + (if pictured then tall - 4 else 0)), tall),
		BackgroundColor3 = tone.face:Lerp(tone.lip, 0.35),
	}, {
		Ui.corner(8),
		Ui.stroke(2),
		Ui.fit(kind.name, size, {
			Position = UDim2.fromOffset(if pictured then tall + 1 else 4, 1),
			Size = UDim2.new(1, if pictured then -tall - 5 else -8, 1, -2),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		}, 2),
	})
	if pictured then
		Icons.flat(kind.icon, {
			Position = UDim2.fromOffset(1, 0),
			Size = UDim2.fromOffset(tall, tall),
			ZIndex = 2,
			Parent = band,
		})
	end
	return Ui.apply(band, props)
end
return Kinds
