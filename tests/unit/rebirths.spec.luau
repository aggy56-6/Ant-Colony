-- What only prestige gives: its place in the catalogue, in the Index and in the models of its eggs.
local Harness = require("../harness")
local h = Harness.new()
local Buildings = h:shared("Config/Buildings")
local Index = h:shared("Config/Index")
local Materials = h:shared("Config/Materials")
local Prestige = h:shared("Logic/Prestige")
local Rebirths = h:shared("Config/Rebirths")
local Units = h:shared("Config/Units")
local Eggs = h:shared("Models/Eggs")
local g = h:env("server").genv

local function each(def)
	return def.rate * Materials.byId[def.material].price / def.jobs
end

return {
	["prestige alone gives them, and every copy stays"] = function(t)
		local levels = {}
		for _, def in Rebirths do
			t.ok(not levels[def.prestige], "one a level")
			levels[def.prestige] = def.id
			t.ok(not def.shop and not def.amber and def.cost == 0, def.id .. " is for sale")
			t.ok(Prestige.always(def), def.id .. " would be lost")
			t.ok(def.kind == "decor" or def.aura, def.id .. " is no use late in a life")
			t.ok(not def.unit or Units.powers[def.unit], def.id)
		end
		t.eq(levels, {
			[2] = "ember_garden",
			[3] = "ashwing_roost",
			[5] = "sunheart_forge",
			[6] = "phoenix_nest",
			[8] = "starfall_well",
			[9] = "umbra_gate",
			[10] = "eternal_crown",
		})
	end,
	["a worker there earns what one earns at a good forager of its rarity"] = function(t)
		local function between(id, low, high)
			local worth = each(Buildings.get(id))
			t.ok(worth > each(Buildings.get(low)) and worth < each(Buildings.get(high)), `{id}: {worth}`)
		end
		between("ember_garden", "scent_lab", "crystal_grotto")
		between("sunheart_forge", "jelly_vat", "spore_archive")
		between("starfall_well", "glowworm_den", "moonwell")
	end,
	["the Index keeps them on a page of their own"] = function(t)
		local last = Index.pages[#Index.pages]
		t.eq(last.id, "Rebirth")
		t.eq(#last.items, #Rebirths)
		local seen = {}
		for i, page in Index.pages do
			for _, def in page.items do
				t.eq(def.prestige ~= nil, i == #Index.pages, def.id)
				seen[def.id] = i < #Index.pages or nil
			end
		end
		local without = Index.bonus(seen)
		for _, def in last.items do
			seen[def.id] = true
		end
		t.near(Index.bonus(seen) - without, last.bonus, 1e-9)
	end,
	["eggs rock, open, and survive being moved and cloned"] = function(t)
		for _, kind in { "silver", "golden", "diamond" } do
			local egg = Eggs.build(kind):Clone()
			local parts = egg:GetChildren()
			t.ok(#parts <= 45, `{kind}: {#parts} parts`)
			local at = g.CFrame.new(50, 7, -20) * g.CFrame.Angles(0, 1, 0)
			egg:PivotTo(at)
			local function where(time, crack)
				Eggs.pose(egg, time, crack)
				local list, top = {}, 0
				for i, part in parts do
					list[i] = part.Position
					top = math.max(top, part.Position.Y - 7)
					t.ok((part.Position - at.Position).Magnitude < 8, `{kind}: {part.Name} flew off`)
				end
				return list, top
			end
			local function moved(a, b)
				local most = 0
				for i in a do
					most = math.max(most, (a[i] - b[i]).Magnitude)
				end
				return most
			end
			local rest, top = where(0, 0)
			t.ok(top > 3 and top < 4.6, `{kind} is {top} high`)
			t.ok(moved(rest, (where(0.5, 0))) > 0.03, kind .. " never stirs")
			t.ok(moved(rest, (where(0, 1))) > 1, kind .. " stays shut")
			-- no jump on the way
			local last = where(10, 0)
			for step = 1, 200 do
				local now = where(10 + step / 100, step / 200)
				t.ok(moved(last, now) < 0.45, `{kind} jumps {moved(last, now)} at {step / 200}`)
				last = now
			end
		end
	end,
}
