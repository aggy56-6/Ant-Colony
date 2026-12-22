--!strict
-- Collects things to clean up together: Instances, connections, functions, threads and nested Troves.
export type Trove = {
	add: <T>(Trove, T) -> T,
	clean: (Trove) -> (),
}
local Trove = {}
function Trove.new(): Trove
	local items: { any } = {}
	local self = {}
	function self.add(_: any, item: any): any
		table.insert(items, item)
		return item
	end
	function self.clean(_: any)
		local old = items
		items = {}
		for i = #old, 1, -1 do
			local item = old[i]
			local kind = typeof(item)
			if kind == "function" then
				item()
			elseif kind == "thread" then
				pcall(task.cancel, item)
			elseif kind == "Instance" then
				item:Destroy()
			elseif kind == "RBXScriptConnection" then
				item:Disconnect()
			elseif kind == "table" then
				if item.clean then
					item:clean()
				elseif item.Destroy then
					item:Destroy()
				elseif item.Disconnect then
					item:Disconnect()
				end
			end
		end
	end
	return self :: any
end
return Trove
