--!strict
-- Weighted random choice. `roll` is 0..1, passed in so results are testable.
local Pick = {}
function Pick.weighted<T>(items: { T }, weightOf: (T) -> number, roll: number): T?
	local total = 0
	for _, item in items do
		total += math.max(0, weightOf(item))
	end
	if total <= 0 then
		return nil
	end
	local at = roll * total
	local last: T? = nil
	for _, item in items do
		local w = math.max(0, weightOf(item))
		if w > 0 then
			last = item
			at -= w
			if at < 0 then
				return item
			end
		end
	end
	return last
end
return Pick
