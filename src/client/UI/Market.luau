--!strict
-- The way to the stalls of the Market Log. A button never opens one from afar: it takes the player there, and they open
-- it themselves. What the button was about is remembered, so the stall then opens at that page.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Kiosks = require(Shared.Config.Kiosks)
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(script.Parent.Parent.Bridge)
local State = require(script.Parent.Parent.State)
local Actions = require(script.Parent.Actions)
local Guide = require(script.Parent.Guide)
local Ui = require(script.Parent.Ui)

local REACH = 125 -- studs from the middle of the clearing that still count as being there
local AT = 15 -- studs from the front of a stall: within reach of its prompt
local PATIENCE = 1.5 -- seconds to wait until the device sees its avatar there; the answer can be faster than the move

local Market = {}
local wish: { id: string, detail: any, untilAt: number }? = nil

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then character:GetPivot().Position else nil
end
local function within(at: Vector3, reach: number): boolean
	local here = feet()
	return here ~= nil and ((here - at) * Vector3.new(1, 0, 1)).Magnitude < reach
end

-- Anywhere in the market: goods can be sold.
function Market.here(): boolean
	return within(Territories.MARKET.Position, REACH)
end

-- In front of this stall.
function Market.at(id: string): boolean
	return within(Kiosks.place(Kiosks.byId[id]), AT)
end

-- The stall a window belongs to, if buttons lead there: the queens and the passes also open from anywhere.
local function stallOf(screen: string): Kiosks.Kiosk?
	for _, kiosk in Kiosks.list do
		if kiosk.screen == screen and kiosk.guide then
			return kiosk
		end
	end
	return nil
end
Market.stallOf = stallOf

local function away(): boolean -- the moth only trades at night
	return not State.world.nightMarket.open
end
local function tellAway()
	local left = State.world.nightMarket.changesAt - Clock.now()
	Bridge.toast:Fire("info", `The Night Market is closed. Back in {Format.time(math.max(1, left))}`)
end

-- Takes the player to a stall. `detail`: the page or thing they will see once they open it.
function Market.go(id: string, detail: any?, button: Ui.Button?)
	wish = if detail ~= nil then { id = id, detail = detail, untilAt = os.clock() + Kiosks.WISH } else nil
	if id == "nightMarket" and away() then
		tellAway()
	end
	Bridge.cancel:Fire() -- a building in hand stays in the Stash
	if Market.at(id) then
		Bridge.open:Fire(nil)
		Bridge.sound:Fire("hover")
		Bridge.stall:Fire(id)
		return
	end
	Bridge.warCamera:Fire(false) -- down from the overhead view first: it holds the avatar where it stands
	Bridge.arrived:Fire()
	Actions.send(button, function()
		Bridge.sound:Fire("travel")
		Bridge.open:Fire(nil)
		local since = os.clock()
		while not Market.at(id) and os.clock() - since < PATIENCE do
			task.wait()
		end
		Bridge.arrived:Fire()
		Bridge.stall:Fire(id)
	end, "Teleport", id)
end

-- For buttons all over the interface: windows that belong to a stall are opened there, all others at once.
function Market.lead(screen: string, detail: any?, button: Ui.Button?)
	local kiosk = stallOf(screen)
	if kiosk then
		Market.go(kiosk.id, detail, button)
	else
		Bridge.open:Fire(screen, detail)
	end
end

-- Somebody stands at the stall and wants to see what it has.
function Market.visit(id: string)
	local kiosk = Kiosks.byId[id]
	if id == "nightMarket" and away() then
		tellAway()
		return
	end
	local asked: any = Guide.wanted(kiosk.screen) -- a lesson has a page in mind
	if asked == nil and wish and wish.id == id and os.clock() < wish.untilAt then
		asked = wish.detail
	end
	wish = nil
	Bridge.did:Fire("stall")
	if id == "passes" then
		Bridge.did:Fire("booth")
	end
	Bridge.open:Fire(kiosk.screen, if asked ~= nil then asked else kiosk.tab)
end
return Market
