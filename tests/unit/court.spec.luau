-- The rules of the Queen's Court: chances, Royal Favour, levels, refunds and prices.
local Harness = require("../harness")
local h = Harness.new()
local Court = h:shared("Logic/Court")
local Queens = h:shared("Config/Queens")
local Rarity = h:shared("Config/Rarity")
local Pick = h:shared("Logic/Pick")
local COST = h:shared("Config/Game").QUEEN_ROLL_COST

local function rank(rarity)
	return table.find(Rarity.order, rarity)
end
local EVERYONE = {}
for _, q in Queens.list do
	EVERYONE[q.id] = 1
end
local LONGEST = Queens.favour[#Queens.favour].every

return {
	["chances add up for every invite, with luck and Royal Favour"] = function(t)
		for _, owned in { {}, { umbra = 1, clove = 2 }, EVERYONE } do
			for _, luck in { 1, 1.75 } do
				for rolls = 0, LONGEST do
					local sum, sure = 0, Court.sure(rolls)
					for id, chance in Court.chances(rolls, luck, owned) do
						sum += chance
						t.ok(
							chance == 0 or not sure or rank(Queens.byId[id].rarity) >= rank(sure),
							`{id} came at {rolls}`
						)
					end
					t.near(sum, 1, 1e-9)
				end
			end
		end
		t.near(Court.chances(0, 1, {}).primordia, Queens.chance.Titan / 100, 1e-9)
		t.ok(Court.chances(0, 2, {}).primordia > Court.chances(0, 1, {}).primordia)
	end,
	["the shown chances are what is drawn"] = function(t)
		for _, rolls in { 0, 29 } do
			local chances, seen, n = Court.chances(rolls, 1.25, { thorn = 1 }), {}, 20000
			for i = 1, n do
				local queen = Pick.weighted(Queens.list, function(q)
					return chances[q.id]
				end, (i - 0.5) / n)
				seen[queen.id] = (seen[queen.id] or 0) + 1
			end
			for id, chance in chances do
				t.near((seen[id] or 0) / n, chance, 1e-4 + 1e-9, id)
			end
		end
	end,
	["Royal Favour counts down to each rarity and prefers somebody new"] = function(t)
		for i, step in Queens.favour do
			local before = Queens.favour[i - 1]
			t.ok(not before or step.every % before.every == 0 and rank(step.rarity) > rank(before.rarity))
			t.eq(Court.sure(step.every - 1), step.rarity)
			t.eq(Court.left(0, step.every), step.every)
			t.eq(Court.left(step.every - 1, step.every), 1)
			t.eq(Court.left(step.every, step.every), step.every)
		end
		t.eq(Court.sure(0), nil)
		t.eq(Court.sure(10), nil)
		local chances = Court.chances(9, 1, { umbra = 1 })
		t.eq(chances.umbra, 0)
		t.ok(chances.sage > 0)
		t.ok(Court.chances(8, 1, { umbra = 1 }).umbra > 0, "only then")
		local all = Court.chances(9, 1, EVERYONE)
		t.eq(all.umbra, all.sage)
	end,
	["the first queen of all comes to 1 to 2 of a hundred guests at prestige 10, and more often with every prestige"] = function(
		t
	)
		local rule, last = h:shared("Config/Prestige").QUEEN_LUCK, 0
		for level = 0, 10 do
			for _, skills in { 1, 1.75 } do
				local chance = Court.chances(0, math.min(rule.most, rule.each ^ level) * skills, {}).primordia
				if level == 10 then
					t.ok(chance >= 0.01 and chance <= 0.02, chance)
				elseif level == 0 then
					t.ok(chance < 0.0005, chance)
				end
				if skills == 1 then
					t.ok(chance > last * 1.3, `prestige {level}`)
					last = chance
				end
			end
		end
	end,
	["inviting, refunding and selling never pay for themselves"] = function(t)
		for rarity, share in Queens.refund do
			t.ok(share >= 0.5, rarity)
			t.ok(Queens.sell[rarity] > 0 and Queens.sell[rarity] < COST * share, rarity)
		end
		t.eq(Court.refund(Queens.byId.breeze, 125), 62)
		for _, q in Queens.list do
			t.eq(Court.refund(q, 0), 0, "the free one brings nothing back")
		end
		for _, luck in { 1, 1.75, 3, h:shared("Config/Prestige").QUEEN_LUCK.most * 1.75 } do
			local back = 0
			for rolls = 0, LONGEST - 1 do
				for id, chance in Court.chances(rolls, luck, EVERYONE) do
					back += chance * Court.refund(Queens.byId[id], COST)
				end
			end
			local share = back / LONGEST / COST
			t.ok(share < (if luck > 3 then 0.9 else 0.72), `luck {luck}: {share} comes back`)
		end
	end,
	["a level is a step up, and the words say what she gives"] = function(t)
		t.eq(Court.words(Queens.byId.nettle, 1), "+10% soldier damage and health")
		t.eq(
			Court.words(Queens.byId.marigold, 1),
			"+18% Sugar from sales, +10% workers in chambers, +1 daily quest"
		)
		t.eq(Court.words(Queens.byId.primordia, 1), "+100% forager speed, +80% soldier damage and health")
		t.eq(Court.words(Queens.byId.ember, 2), "+42% artillery damage and health")
		t.eq(Court.words(Queens.byId.mirage, 1), "+5 places to hold, +5 diggers, +50% Sugar from sales")
		t.eq(Court.words(Queens.byId.sorrel, 5), "+5 diggers, +27% dig speed")
		t.eq(Court.modifiers(Queens.byId.sage, 5)[1].value, 1, "slots stay as they are")
		for _, q in Queens.list do
			for level = 1, Queens.LEVELS do
				local words = Court.words(q, level)
				t.ok(#words <= 64, words)
				t.ok(level == 1 or words ~= Court.words(q, level - 1), `{q.id} gains nothing at {level}`)
				for _, m in Court.modifiers(q, level) do
					local number = if m.op == "pct" then `+{math.round(m.value * 100)}%` else `+{m.value} `
					t.ok(words:find(number, 1, true), `{words} lacks {number}`)
				end
			end
		end
	end,
	["within one kind of boost a rarer queen gives more"] = function(t)
		local best = {}
		for _, q in Queens.list do
			for _, m in q.modifiers do
				local key = m.stat .. m.op
				local before = best[key]
				if before and rank(q.rarity) > before.rank and not m.stat:find("slots") then
					t.ok(m.value > before.value, `{q.id}: {m.stat}`)
				end
				if not before or m.value > before.value then
					best[key] = { rank = rank(q.rarity), value = m.value }
				end
			end
		end
	end,
}
