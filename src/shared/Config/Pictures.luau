--!strict
-- Images of the interface's 3D icons for phones, where Roblox draws live models in too few pixels. `sheets` are the
-- Roblox asset ids of assets/pictures/sheet_1.png and so on; 0 = not uploaded yet, then the models are drawn live.
-- Made by tools/pictures; steps: docs/PICTURES.md.
local order: { string } = require(script.Parent.PictureNames)

local Pictures = {
	sheets = {
		126437084083189,
		107245501996119,
		118784197881691,
		111529007557142,
		95880353539279,
		85335851758294,
		113477837649360,
		-- The queens and five Night Market barracks. The copy on Roblox (72155066742106, called sheet_9) lost its
		-- transparency: black boxes. Drawn live until the sheet is uploaded again; put the new id here.
		0,
		86774177879431, -- called one barracks on Roblox
		87337526615618,
		90383401584713, -- called two icons on Roblox
		0, -- prestige and egg icons, prestige buildings; not uploaded yet
	} :: { number },
	CELL = 204, -- pixels
	PER_ROW = 5, -- and as many rows
	MARGIN = 0.93, -- the part of a cell the model fills; the rest is for its outline
}
local places: { [string]: number } = {}
for i, name in order do
	places[name] = i
end

export type Cell = { sheet: number, x: number, y: number }
-- "icon:shop:ff0000" and "building:granary:00ff00" are kept in one colour.
function Pictures.find(key: string): Cell?
	local place = places[key] or places[(key:gsub(":%x%x%x%x%x%x$", ""))]
	if not place then
		return nil
	end
	local each = Pictures.PER_ROW * Pictures.PER_ROW
	local sheet, spot = (place - 1) // each + 1, (place - 1) % each
	if (Pictures.sheets[sheet] or 0) <= 0 then
		return nil
	end
	return {
		sheet = sheet,
		x = spot % Pictures.PER_ROW * Pictures.CELL,
		y = spot // Pictures.PER_ROW * Pictures.CELL,
	}
end
return Pictures
