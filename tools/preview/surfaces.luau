-- The six surfaces of a part as six letters, in the order studs.js wants them; nil when all are smooth.
return function(part)
	if part.ClassName ~= "Part" or part.Shape.Name ~= "Block" or part.Material.Name ~= "Plastic" then
		return nil
	end
	local letters = { Studs = "s", Inlet = "i" }
	local text = ""
	for _, side in { "Right", "Left", "Top", "Bottom", "Back", "Front" } do
		text ..= letters[part[side .. "Surface"].Name] or "-"
	end
	return if text == "------" then nil else text
end
