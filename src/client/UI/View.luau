--!strict
-- Screen metrics. The interface is laid out in virtual pixels: 1600x900 on a desktop, about 1353x625 on a phone, and
-- 640 wide on a phone held upright.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local TOPBAR = 58 -- real pixels used by the Roblox top bar
local BUTTONS = 164 -- real pixels its menu and chat buttons take at the left, while Roblox has not said yet
local LEGIBLE = 9 -- real pixels; a phone's are fine enough to read letters this high
local FINGER = 44 -- real pixels a thumb needs
local THUMBS = 128 -- real pixels the thumbstick reaches up from the lower edge, a little more than the jump button
local UPRIGHT = 640 -- virtual width of a phone held upright
local WIDEST = 620 -- real pixels; what is wider and upright is a tablet and has room for the usual layout
local SLIM = 1.3 -- at least this much taller than wide
local View = {
	scale = 1,
	width = 1600,
	height = 900,
	top = 48, -- virtual height of the top bar
	bar = 164, -- virtual width of Roblox's own buttons in it, from the left: nothing of ours may lie there
	compact = false, -- controls grow so they stay at least 44 real pixels
	upright = false, -- a phone held upright, so also compact: narrow and tall, windows fill all of it
	touch = 54, -- standard control height
	-- The largest window: the middle of the screen, with the menus and counters around it left in sight.
	windowWidth = 1060,
	windowHeight = 655,
	windowY = 450, -- its centre
	least = 1, -- the smallest letters that can still be read here; Ui never asks for less
	windowZoom = 1, -- on phones everything inside is drawn smaller, so it holds as much as on a desktop
	dock = -126, -- where a card over the hotbar ends, from the bottom: clear of the names on the buildings there
	thumbs = THUMBS,
	jump = 0, -- virtual height at the bottom right kept free for the jump button
	jumpSize = 0, -- that button in real pixels; Roblox draws it this big and one and a half times this from the edge
}

-- Returns true when the layout must be rebuilt.
function View.update(size: Vector2): boolean
	local scale = math.clamp(math.min(size.X / 1600, size.Y / 900), 0.6, 2)
	-- Portrait phones are narrower than the smallest layout, so shrink rather than clip.
	scale = math.min(scale, size.X / 1180)
	local upright = size.X <= WIDEST and size.Y >= size.X * SLIM
	if upright then
		scale = size.X / UPRIGHT
	end
	local compact = upright or scale < 0.815
	local jump = 0
	if UserInputService.TouchEnabled then
		View.jumpSize = if math.min(size.X, size.Y) <= 500 then 70 else 120
		jump = if View.jumpSize == 70 then 96 else 216
	else
		View.jumpSize = 0
	end
	jump = math.ceil(jump / scale)
	-- At the very start Roblox says 0, although its buttons come a moment later.
	local taken = GuiService.TopbarInset.Min.X
	local bar = math.ceil((if taken > 0 then taken else BUTTONS) / scale)
	local changed = scale ~= View.scale
		or compact ~= View.compact
		or upright ~= View.upright
		or jump ~= View.jump
		or size.X / scale ~= View.width
		or size.Y / scale ~= View.height
		or bar ~= View.bar
	View.scale = scale
	View.width = size.X / scale
	View.height = size.Y / scale
	View.top = TOPBAR / scale
	View.bar = bar
	View.compact = compact
	View.upright = upright
	View.touch = if compact then 74 else 54
	View.jump = jump
	View.dock = -126
	if upright then
		View.touch = math.max(View.touch, math.ceil(FINGER / scale))
		if jump > 0 then -- the hotbar stands over the thumbs there, see HudParts.measure
			View.dock = -math.ceil(THUMBS / scale) - View.touch - 24
		end
		View.windowWidth = View.width
		View.windowHeight = View.height
		View.windowY = View.height / 2
		View.windowZoom = 1
		View.least = math.ceil(LEGIBLE / scale)
	elseif compact then
		-- all of a phone but its rim: a window is a place of its own there
		View.windowWidth = math.min(1220, View.width - 24)
		View.windowHeight = math.min(View.height - 20, 760)
		View.windowY = View.height / 2
		-- the smallest phones have height to spare, so what is inside stays as big there as on the others
		View.windowZoom = 0.92 * math.max(1, 0.6 / scale)
		if size.X < size.Y then -- but upright there is no width for that
			View.windowZoom = 0.8
		end
		View.least = math.ceil(LEGIBLE / (scale * View.windowZoom))
	else
		View.windowWidth = math.min(1100, View.width - 60)
		View.windowHeight = math.min(690, View.height - 200)
		View.windowY = View.height / 2 - 14
		View.windowZoom = 1
		View.least = 1
	end
	return changed
end
return View
