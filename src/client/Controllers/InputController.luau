--!strict
-- Keyboard and gamepad shortcuts. BINDINGS is the only mapping; the interface reads it for its key hints.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Client = script.Parent.Parent
local Net = require(ReplicatedStorage.Shared.Net)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local Guide = require(Client.UI.Guide)
local Market = require(Client.UI.Market)
local Stores = require(Client.World.Stores)
local PlacementController = require(script.Parent.PlacementController)

export type Binding = { action: string, key: Enum.KeyCode, hint: string, pad: Enum.KeyCode? }

local InputController = {
	BINDINGS = {
		{ action = "slot1", key = Enum.KeyCode.One, hint = "1", pad = Enum.KeyCode.ButtonY },
		{ action = "slot2", key = Enum.KeyCode.Two, hint = "2", pad = Enum.KeyCode.DPadRight },
		{ action = "slot3", key = Enum.KeyCode.Three, hint = "3", pad = Enum.KeyCode.DPadLeft },
		{ action = "slot4", key = Enum.KeyCode.Four, hint = "4" },
		{ action = "slot5", key = Enum.KeyCode.Five, hint = "5" },
		{ action = "slot6", key = Enum.KeyCode.Six, hint = "6" },
		{ action = "slot7", key = Enum.KeyCode.Seven, hint = "7" },
		{ action = "slot8", key = Enum.KeyCode.Eight, hint = "8" },
		{ action = "slot9", key = Enum.KeyCode.Nine, hint = "9" },
		{ action = "shop", key = Enum.KeyCode.B, hint = "B", pad = Enum.KeyCode.DPadUp },
		{ action = "map", key = Enum.KeyCode.M, hint = "M", pad = Enum.KeyCode.DPadDown },
		{ action = "research", key = Enum.KeyCode.N, hint = "N", pad = Enum.KeyCode.ButtonL2 },
		{ action = "collect", key = Enum.KeyCode.E, hint = "E", pad = Enum.KeyCode.ButtonX },
		-- on the building that is open, or under the mouse
		{ action = "move", key = Enum.KeyCode.F, hint = "F" },
		{ action = "stash", key = Enum.KeyCode.C, hint = "C" },
		{ action = "sell", key = Enum.KeyCode.X, hint = "X" },
		{ action = "focus", key = Enum.KeyCode.T, hint = "T" }, -- all diggers on the open building
		{ action = "home", key = Enum.KeyCode.H, hint = "H", pad = Enum.KeyCode.ButtonL1 },
	} :: { Binding },
}

-- Building shown in a hotbar slot (from 2, 3 or 4 to 9): the same order the HUD draws.
function InputController.itemIn(slot: number): string?
	if not State.ready then
		return nil
	end
	local tools = Facts.tools(State.me)
	return Facts.hotbar(State.me, 8 - tools, Guide.item)[slot - 1 - tools]
end

-- Puts every digger on the unfinished building whose card is open, or spreads them out again.
local opened: string? = nil
local function focus()
	local uid = opened
	local b = if uid then State.me.buildings[uid] else nil
	if not b or b.built or Stores.covered() then
		return
	end
	local ok, reason = Net.request("FocusDig", uid)
	if not ok then
		Bridge.toast:Fire("bad", tostring(reason))
	end
end

local function goHome()
	local ok, reason = Net.request("Teleport", "home")
	if not ok then
		Bridge.toast:Fire("bad", tostring(reason))
	end
end

-- Runs an action by name; the hotbar and side buttons call this too, so keys and clicks can't drift apart.
function InputController.run(action: string)
	if not State.ready then
		return
	end
	local slot = tonumber((action:match("^slot(%d)$")))
	if slot == 1 then
		Bridge.open:Fire("inventory")
	elseif slot == 2 and Facts.tools(State.me) >= 1 then
		Bridge.hammer:Fire(PlacementController.mode() ~= "hammer")
	elseif slot == 3 and Facts.tools(State.me) >= 2 then
		Bridge.open:Fire("colony", "map")
	elseif slot then
		local id = InputController.itemIn(slot)
		if id then
			Bridge.place:Fire(id)
		end
	elseif action == "shop" then
		Market.go("shop")
	elseif action == "map" then
		Bridge.open:Fire("colony")
	elseif action == "research" then
		Bridge.open:Fire("research")
	elseif action == "move" or action == "stash" or action == "sell" then
		PlacementController.quick(action)
	elseif action == "focus" then
		task.spawn(focus)
	elseif action == "home" then
		task.spawn(goHome)
	end
end

function InputController.Init()
	Bridge.selected:Connect(function(uid: string?)
		opened = uid
	end)
	for _, b in InputController.BINDINGS do
		local function run(
			_name: string,
			state: Enum.UserInputState,
			input: InputObject
		): Enum.ContextActionResult
			local steering = (GuiService.SelectedObject :: GuiObject?) ~= nil and input.KeyCode ~= b.key -- a gamepad moving through a menu
			if steering or UserInputService:GetFocusedTextBox() then
				return Enum.ContextActionResult.Pass
			end
			if b.action == "collect" then
				-- with nothing to collect the key belongs to the market's stalls
				local took = state == Enum.UserInputState.Begin and State.ready and Stores.collectNearest()
				return if took then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				Bridge.did:Fire("key:" .. b.action)
				InputController.run(b.action)
			end
			return Enum.ContextActionResult.Sink
		end
		if b.pad then
			ContextActionService:BindAction("key_" .. b.action, run, false, b.key, b.pad)
		else
			ContextActionService:BindAction("key_" .. b.action, run, false, b.key)
		end
	end
end
return InputController
