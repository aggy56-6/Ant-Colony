--!strict
-- What a Mutation Pool can do. `mult` multiplies a forager's output, `soldiers` the damage and health of everything a
-- barracks hatches; `weight` is the relative chance.
export type MutationDef = {
	id: string,
	name: string,
	mult: number,
	soldiers: number,
	weight: number,
	color: Color3,
}

local Mutations = {
	list = {
		{
			id = "dewkissed",
			name = "Dewkissed",
			mult = 1.5,
			soldiers = 1.1,
			weight = 70,
			color = Color3.fromRGB(150, 225, 255),
		},
		{
			id = "gilded",
			name = "Gilded",
			mult = 2,
			soldiers = 1.2,
			weight = 25,
			color = Color3.fromRGB(255, 205, 70),
		},
		{
			id = "luminous",
			name = "Luminous",
			mult = 3,
			soldiers = 1.35,
			weight = 5,
			color = Color3.fromRGB(150, 255, 130),
		},
	} :: { MutationDef },
	byId = {} :: { [string]: MutationDef },
}
for _, m in Mutations.list do
	Mutations.byId[m.id] = m
end
return Mutations
