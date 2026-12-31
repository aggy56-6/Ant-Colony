--!strict
-- Whether this is a good moment to tell a player something: nothing over the game, no building going on, no film, no
-- minigame, no fight. Tips and walkthroughs ask it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local Market = require(Client.UI.Market)
local Walkthroughs = require(ReplicatedStorage.Shared.Config.Walkthroughs)

local Calm = {
	guided = false, -- a walkthrough or a lesson of the war has the floor
	beaten = false, -- the army just lost at a wild place, and there is a card about it to come
	asking = false, -- that card is up
	offering = false, -- a card about a pass is up, where tips would be
	land = false, -- the card about land to take back is still to come; news of games and gifts can wait for it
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

-- The same, and the first lesson that follows by itself: nothing else asks for attention meanwhile.
-- Also while the save is still on its way: whether this is a beginner is not known then.
function Calm.opening(): boolean
	return not State.ready or Walkthroughs.opening(State.me)
end

-- A window, a question, a prize or the welcome back: anything over the game but the small notices. The news of the
-- challenge, of an event and of a raid count, because they take the place of a tip;
-- with `big` they do not.
function Calm.covered(big: boolean?): boolean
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
	for _, name in (if big then {} else { "Notice", "EventNews", "Raid" }) :: { string } do
		if gui and gui:FindFirstChild(name) then
			return true
		end
	end
	return false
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

-- Carrying goods to the merchant: whoever stands in the market with something to sell is busy with that.
function Calm.trading(): boolean
	return next(State.me.materials) ~= nil and Market.here()
end

-- Whether a card in the middle of the screen may come by itself now: one at a time, and never over a window, over what
-- the player is building or over a lesson.
function Calm.free(): boolean
	return not Calm.away and not Calm.guided and mode == nil and not Calm.covered(true)
end

-- `fight`: fighting is no reason to wait; `big`: nor are the small cards.
function Calm.quiet(fight: boolean?, big: boolean?): boolean
	return not Calm.away
		and mode == nil
		and selected == nil
		and not GuiService.MenuIsOpen
		and not Calm.learning()
		and not Calm.covered(big)
		and not Calm.trading()
		and (fight == true or State.world.boss == nil and not Calm.atWar())
end
return Calm
