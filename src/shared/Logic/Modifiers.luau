--!strict
-- The one place stats stack. value = (base + sum of adds) * (1 + sum of pcts) * product of mults.
-- "stat:tag" modifiers only apply when that tag is asked for, on top of the plain stat.
local Types = require(script.Parent.Parent.Types)
local Game = require(script.Parent.Parent.Config.Game)

export type Resolved = { [string]: { add: number, pct: number, mult: number } }
export type Sources = { [string]: { Types.Modifier } } -- source key ("research", "queens", "event"...) -> its modifiers

local Modifiers = {}

function Modifiers.resolve(sources: Sources): Resolved
	local out: Resolved = {}
	for _, list in sources do
		for _, m in list do
			local e = out[m.stat]
			if not e then
				e = { add = 0, pct = 0, mult = 1 }
				out[m.stat] = e
			end
			if m.op == "add" then
				e.add += m.value
			elseif m.op == "pct" then
				e.pct += m.value
			else
				e.mult *= m.value
			end
		end
	end
	return out
end

function Modifiers.get(resolved: Resolved, stat: string, tag: string?, base: number?): number
	local value = base or Game.BASE[stat]
	assert(value, "stat has no base: " .. stat)
	local add, pct, mult = 0, 0, 1
	local e = resolved[stat]
	if e then
		add, pct, mult = e.add, e.pct, e.mult
	end
	if tag then
		local t = resolved[stat .. ":" .. tag]
		if t then
			add += t.add
			pct += t.pct
			mult *= t.mult
		end
	end
	return (value + add) * math.max(0, 1 + pct) * mult
end
return Modifiers
