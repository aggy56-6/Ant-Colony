--!strict
-- Sends a request from a button: busy while it is in flight, and a refusal is shown as a toast.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Bridge = require(script.Parent.Parent.Bridge)
local Ui = require(script.Parent.Ui)

local Actions = {}

-- onDone runs only when the server accepted, with its result.
function Actions.send(button: Ui.Button?, onDone: ((any) -> ())?, name: string, ...: any)
	local args = table.pack(...)
	task.spawn(function()
		if button then
			button.setBusy(true)
		end
		local ok, result = Net.request(name, table.unpack(args, 1, args.n))
		if button then
			button.setBusy(false)
			if not ok then
				button.shake()
			end
		end
		if not ok then
			Bridge.sound:Fire("error")
			Bridge.toast:Fire("bad", if type(result) == "string" then result else "That didn't work")
			return
		end
		Bridge.did:Fire(name, args[1])
		if onDone then
			onDone(result)
		end
	end)
end

function Actions.setting(key: string, value: boolean | number | string)
	Actions.send(nil, nil, "SetSetting", key, value)
end
return Actions
