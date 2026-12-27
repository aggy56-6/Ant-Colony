--!strict
-- Queen eggs: a queen of at least a certain rarity waits inside. They are earned by prestige, a first one by an hour of
-- play (Config/PlayGifts), and never sold, so they are no paid random item. The rules are in Logic/Court.eggChances and QueenService.
export type Egg = { name: string, least: string, color: Color3 }
local Eggs = {
	order = { "silver", "golden", "diamond" },
	byId = {
		silver = { name = "Silver Queen Egg", least = "Rare", color = Color3.fromRGB(196, 212, 232) },
		golden = { name = "Golden Queen Egg", least = "Epic", color = Color3.fromRGB(255, 196, 62) },
		diamond = { name = "Diamond Queen Egg", least = "Legendary", color = Color3.fromRGB(120, 226, 255) },
	} :: { [string]: Egg },
}
return Eggs
