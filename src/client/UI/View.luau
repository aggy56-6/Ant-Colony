--!strict
-- Screen metrics. The interface is laid out in virtual pixels: 1600x900 on a desktop, about 1353x625 on a phone.
local UserInputService = game:GetService("UserInputService")

local TOPBAR = 58 -- real pixels used by the Roblox top bar
local View = {
	scale = 1,
	width = 1600,
	height = 900,
	top = 48, -- virtual height of the top bar
	compact = false, -- controls grow so they stay at least 44 real pixels
	touch = 54, -- standard control height
	jump = 0, -- virtual height at the bottom right kept free for the jump button
}

-- Returns true when the layout must be rebuilt.
function View.update(size: Vector2): boolean
	local scale = math.clamp(math.min(size.X / 1600, size.Y / 900), 0.6, 2)
	-- Portrait phones are narrower than the smallest layout, so shrink rather than clip.
	scale = math.min(scale, size.X / 1180)
	local compact = scale < 0.815
	local jump = 0
	if UserInputService.TouchEnabled then
		jump = if math.min(size.X, size.Y) <= 500 then 96 else 146
	end
	jump = math.ceil(jump / scale)
	local changed = scale ~= View.scale
		or compact ~= View.compact
		or jump ~= View.jump
		or size.X / scale ~= View.width
		or size.Y / scale ~= View.height
	View.scale = scale
	View.width = size.X / scale
	View.height = size.Y / scale
	View.top = TOPBAR / scale
	View.compact = compact
	View.touch = if compact then 74 else 54
	View.jump = jump
	return changed
end
return View
