--!strict
-- Offers a returning player the land that went free while they were away (`derived.landBack`): one card, after the welcome
-- and at a quiet moment. Closed without an answer it comes back once; the server ends the offer by itself.
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)

local THINK = 0.5 -- seconds between two looks
local QUIET = 2 -- nothing else may have been going on for so long
local AGAIN = 120 -- until it comes back
local TIMES = 2

local LandController = {}

function LandController.Start()
	local quietAt, nextAt = os.clock(), 0
	local shown, showing = 0, false
	while true do
		task.wait(THINK)
		local now = os.clock()
		local offer = State.me.derived.landBack
		Calm.land = offer ~= nil and shown == 0 and not showing
		if
			showing
			or offer == nil
			or shown >= TIMES
			or Calm.opening()
			or Calm.guided
			or Calm.offering
			or not Calm.quiet()
		then
			quietAt = now
		elseif now - quietAt >= QUIET and now >= nextAt then
			showing = true
			Bridge.landBack:Fire(function(answered: boolean, turned: boolean?)
				showing = false
				if not turned then -- a phone that is turned loses its cards: that is no answer
					shown = if answered then TIMES else shown + 1
					nextAt = os.clock() + AGAIN
				end
			end)
		end
	end
end
return LandController
