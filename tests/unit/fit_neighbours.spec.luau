-- Every building at every rotation, packed side by side on owned land.
local guard = require("../../tools/fit/guard")

return {
	["packed plots don't flicker where buildings meet land and one another"] = function()
		guard({ "neighbours" })
	end,
}
