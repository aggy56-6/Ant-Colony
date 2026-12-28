--!strict
-- One touch presses one thing, once. On a touch screen a tap can arrive a second time, as a mouse click or as another
-- press; whatever opens, switches on or folds out at the first would then close again at the second. Every button asks
-- `Tap.fresh` before it does anything. Mouse, keys and gamepad are never held up.
local UserInputService = game:GetService("UserInputService")

local ECHO = 0.6 -- seconds after a press in which another one needs a touch of its own
local BOUNCE = 0.08 -- nobody lifts a finger and puts it down again this fast
local RECENT = 1 -- seconds after a touch in which a press may still come from it

local Tap = {}
local touches, down = 0, 0 -- so far; fingers on the glass now
local touchedAt, pressedAt, spent = -math.huge, -math.huge, -1

local function isTouch(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch
end
UserInputService.InputBegan:Connect(function(input: InputObject)
	if isTouch(input) then
		touches += 1
		down += 1
		touchedAt = os.clock()
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if isTouch(input) then
		down = math.max(0, down - 1)
		touchedAt = os.clock()
	end
end)

-- True for the first press of a touch, false for its echo.
function Tap.fresh(): boolean
	local now = os.clock()
	if down > 0 or now - touchedAt < RECENT then
		local since = now - pressedAt
		if since < BOUNCE or touches == spent and since < ECHO then
			return false
		end
	end
	pressedAt, spent = now, touches
	return true
end

-- A mouse click that is only the echo of a finger.
function Tap.echo(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		and (down > 0 or os.clock() - touchedAt < RECENT)
end
return Tap
