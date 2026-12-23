-- Every emblem on a flag in a different colony colour, plus the neutral pole and a half-lowered flag.
return function(h, env)
	local shared = "ReplicatedStorage/Shared/"
	local Flag = h:find(shared .. "Models/Flag", env)
	local Palette = h:find(shared .. "Config/Palette", env)
	local items = {}
	for i, id in Palette.emblems do
		table.insert(items, { id, Flag.build(Palette.colony[i], id, 14).model })
	end
	table.insert(items, { "neutral", Flag.build(nil, nil, 14).model })
	local half = Flag.build(Palette.colony[1], "crown", 14)
	half.setRaised(0.35)
	table.insert(items, { "35% raised", half.model })
	return items
end
