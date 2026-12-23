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
		110171397411796,
	} :: { number },
	-- How many pictures those uploads hold. Later ones are drawn live, or they would show an empty cell. Raise it to the
	-- number of names in PictureNames when the last sheet has been uploaded again.
	uploaded = 186,
	CELL = 204, -- pixels
	PER_ROW = 5, -- and as many rows
	MARGIN = 0.93, -- the part of a cell the model fills; the rest is for its outline
}
local places: { [string]: number } = {}
for i, name in order do
	places[name] = i
end

export type Cell = { sheet: number, x: number, y: number }
-- "icon:shop:ff0000" and "building:granary:00ff00" are kept in one colour, queens in each of theirs.
function Pictures.find(key: string): Cell?
	local kind, id = key:match("^(%a+):([^:]+:?[^:]*)")
	local place = places[key]
		or if kind ~= "queen" and id then places[key:gsub(":%x%x%x%x%x%x$", "")] else nil
	if not place or place > Pictures.uploaded then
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
