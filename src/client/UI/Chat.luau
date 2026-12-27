--!strict
-- Keeps Roblox's chat and our interface off each other. Roblox puts the chat at the top left, over everything of ours. So
-- it starts closed, is no wider than the space beside the top buttons, and hides while a window is open. While it is open
-- the HUD keeps out of its corner (Chat.bottom): the wallet beside Roblox's buttons, the menus under it.
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local HudParts = require(script.Parent.HudParts)
local View = require(script.Parent.View)

-- What Roblox gives it by default, in real pixels, until it can be measured
local SHARE, WIDEST = 0.4, 475
local TALL_SHARE, TALLEST = 0.25, 275
local LEFT, BAR = 8, 62 -- from the edge, and under the top bar
local TABS, TYPING = 40, 62 -- the row "Here, Global, Friends" over the messages, and the line one types into with its rim
local PLACES = 344 -- where they begin there, from the left
local LEAST = 0.45 -- of its usual width; narrower nobody could read it

local Chat = {}
local open = false
local covered = false

local function find(class: string): any
	return TextChatService:FindFirstChildOfClass(class :: any)
end

-- Closed to begin with; its own button in the top bar opens it.
function Chat.close()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCore("ChatActive", false)
		end)
		if ok then
			return
		end
		task.wait(0.5) -- Roblox registers it a moment after the game starts
	end
end

-- How wide it may be: up to the top buttons on a computer, up to the goal under them on a phone, where the buttons
-- are no lower than Roblox's own bar.
local function room(): number
	if HudParts.measure().drop > 0 then
		return PLACES * View.scale - LEFT * 2 -- the smallest phones have the three places under the bar, beside the chat
	end
	local half = if View.compact then 188 else 374
	return (View.width / 2 - half) * View.scale - LEFT * 2
end
local function usual(): number
	return math.min(View.width * View.scale * SHARE, WIDEST)
end

-- Call a few times a second. `windowed` = one of our windows is open.
function Chat.look(windowed: boolean)
	local fine, active = pcall(function()
		return StarterGui:GetCore("ChatActive")
	end)
	open = fine and active == true
	local window, input = find("ChatWindowConfiguration"), find("ChatInputBarConfiguration")
	if window then
		local width = math.clamp(math.floor(room() / usual() * 100) / 100, LEAST, 1)
		if window.WidthScale ~= width then
			window.WidthScale = width
		end
	end
	local hide = windowed and not (input and input.IsFocused) -- not in the middle of a message
	if hide ~= covered then
		covered = hide
		for _, part in { window, input } do
			part.Enabled = not hide
		end
	end
end

-- The virtual height down to which the open chat reaches, or nil while it is closed.
function Chat.bottom(): number?
	if not open or covered then
		return nil
	end
	local window = find("ChatWindowConfiguration")
	local size = if window then window.AbsoluteSize else nil
	local tall = if size and size.Y > 0
		then size.Y
		else math.min(View.height * View.scale * TALL_SHARE, TALLEST)
	return (BAR + TABS + tall + TYPING) / View.scale
end
return Chat
