-- The whole yard, dressed as in a running war: no flicker from anywhere the War Table reaches, nothing left floating.
local guard = require("../../tools/fit/guard")

return {
	["the yard with land, flags, rings and shields fits together"] = function()
		guard({ "yard" })
	end,
	["a placement in hand doesn't flicker over plot and land"] = function()
		guard({ "placing" })
	end,
}
