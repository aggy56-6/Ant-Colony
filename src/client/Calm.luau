--!strict
-- Whether this is a good moment to tell a player something: nothing over the game, no building going on, no film, no
-- minigame, no fight. Tips and walkthroughs ask it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Client = script.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)

local Calm = {
	guided = false, -- a walkthrough has the floor
	offering = false, -- a card about a pass is up, where tips would be
	away = false, -- a film or a minigame is on
}
local mode: string?, selected: string? = nil, nil
Bridge.play:Connect(function(on)
	Calm.away = on
end)
Bridge.cinema:Connect(function(on)
	Calm.away = on
end)
Bridge.mode:Connect(function(value)
	mode = value
end)
Bridge.selected:Connect(function(uid)
	selected = uid
end)

function Calm.learning(): boolean
	return (tonumber(State.me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE
end

-- A window, a question, a prize or the welcome back: anything over the game but the small notices. The news of the
-- challenge counts, because it takes the place of a tip.
function Calm.covered(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	for _, name in { "Windows", "Overlay" } do
		local screen = gui and gui:FindFirstChild(name)
		local root = screen and screen:FindFirstChild("Root")
		if root then
			for _, child in root:GetChildren() do
				if child:IsA("GuiObject") and child.Name ~= "Toasts" then
					return true
				end
			end
		end
	end
	return if gui and gui:FindFirstChild("Notice") then true else false
end

-- Whether the player is taking a place, or losing one.
function Calm.atWar(): boolean
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	for _, raid in State.world.raids do
		if raid.victim == id then
			return true
		end
	end
	for _, t in State.world.territories do
		if t.capturer and (t.capturer == id or t.owner == id) then
			return true
		end
	end
	return false
end

-- `fight`: fighting is no reason to wait.
function Calm.quiet(fight: boolean?): boolean
	return not Calm.away
		and mode == nil
		and selected == nil
		and not GuiService.MenuIsOpen
		and not Calm.learning()
		and not Calm.covered()
		and (fight == true or State.world.boss == nil and not Calm.atWar())
end
return Calm
