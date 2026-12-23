--!strict
-- Argument validators for client requests. Reject anything odd: NaN, infinities, long strings, extra keys.
export type Check = (any) -> boolean
local Guard = {}

function Guard.bool(v: any): boolean
	return type(v) == "boolean"
end
function Guard.int(min: number, max: number): Check
	return function(v)
		return type(v) == "number" and v == v and v >= min and v <= max and v % 1 == 0
	end
end
function Guard.num(min: number, max: number): Check
	return function(v)
		return type(v) == "number" and v == v and v >= min and v <= max
	end
end
function Guard.str(maxLen: number): Check
	return function(v)
		return type(v) == "string" and #v > 0 and #v <= maxLen and utf8.len(v) ~= nil
	end
end
function Guard.optional(check: Check): Check
	return function(v)
		return v == nil or check(v)
	end
end
function Guard.oneOf(values: { any }): Check
	return function(v)
		return table.find(values, v) ~= nil
	end
end
function Guard.array(check: Check, maxLen: number): Check
	return function(v)
		if type(v) ~= "table" then
			return false
		end
		local n = 0
		for k, item in v do
			n += 1
			if n > maxLen or type(k) ~= "number" or not check(item) then
				return false
			end
		end
		return n == #v
	end
end
function Guard.bytes(maxLen: number): Check
	return function(v)
		return type(v) == "buffer" and buffer.len(v) <= maxLen
	end
end
-- Values a player setting may hold.
function Guard.setting(v: any): boolean
	return type(v) == "boolean"
		or (type(v) == "number" and v == v and math.abs(v) <= 1000)
		or (type(v) == "string" and #v <= 40)
end
return Guard
