--!strict
-- Minimal typed signal. Handlers run in their own thread, so one failing handler can't stop the others.
export type Connection = { Disconnect: (Connection) -> () }
export type Signal<T...> = {
	Connect: (Signal<T...>, (T...) -> ()) -> Connection,
	Fire: (Signal<T...>, T...) -> (),
}

local Signal = {}
function Signal.new<T...>(): Signal<T...>
	local handlers: { any } = {}
	local self = {}
	function self.Connect(_: any, fn: any): Connection
		local entry = { fn = fn }
		table.insert(handlers, entry)
		return {
			Disconnect = function()
				local i = table.find(handlers, entry)
				if i then
					table.remove(handlers, i)
				end
			end,
		} :: any
	end
	function self.Fire(_: any, ...: any)
		for _, entry in table.clone(handlers) do
			task.spawn(entry.fn, ...)
		end
	end
	return self :: any
end
return Signal
