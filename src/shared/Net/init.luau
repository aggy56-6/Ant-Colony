--!strict
-- Creates (server) or finds (client) the remotes described in Remotes.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Remotes = require(script.Remotes)

local Net = {}
local FOLDER = "Remotes"

local function folder(): Folder
	if RunService:IsServer() then
		local found = ReplicatedStorage:FindFirstChild(FOLDER)
		if found then
			return found :: Folder
		end
		local f = Instance.new("Folder")
		f.Name = FOLDER
		for name in Remotes.requests do
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = f
		end
		for name, opts in Remotes.events do
			local r: Instance = if opts.unreliable
				then Instance.new("UnreliableRemoteEvent")
				else Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
		f.Parent = ReplicatedStorage
		return f
	end
	return ReplicatedStorage:WaitForChild(FOLDER) :: Folder
end

---------------------------------------------------------------- server

local buckets: { [Player]: { [string]: { tokens: number, at: number } } } = {}

local function allow(player: Player, name: string, rate: number): boolean
	if not player.Parent then
		return false -- sent before leaving, handled after: forget() has already run
	end
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local b = mine[name]
	if not b then
		b = { tokens = rate * 2, at = now }
		mine[name] = b
	end
	b.tokens = math.min(rate * 2, b.tokens + (now - b.at) * rate)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- Handler returns (ok, messageOrResult). It runs only with valid arguments, within the rate limit.
function Net.handle(name: string, handler: (player: Player, ...any) -> (boolean, any?))
	local spec = Remotes.requests[name] or error("undeclared request " .. name)
	local remote = folder():WaitForChild(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any): (boolean, any?)
		if not allow(player, name, spec.rate) then
			return false, "Slow down!"
		end
		if select("#", ...) > #spec.args then
			return false, "Bad request"
		end
		for i, check in spec.args do
			if not check((select(i, ...))) then
				return false, "Bad request"
			end
		end
		local ran, ok, result = pcall(handler, player, ...)
		if not ran then
			warn(`[Net] {name} failed for {player.Name}: {ok}`)
			return false, "Something went wrong"
		end
		return ok, result
	end
end

function Net.forget(player: Player)
	buckets[player] = nil
end

function Net.fire(player: Player, name: string, ...: any)
	(folder():WaitForChild(name) :: RemoteEvent):FireClient(player, ...)
end
function Net.fireAll(name: string, ...: any)
	(folder():WaitForChild(name) :: RemoteEvent):FireAllClients(...)
end

---------------------------------------------------------------- client

-- Yields. Returns (ok, messageOrResult); a transport error becomes ok = false.
function Net.request(name: string, ...: any): (boolean, any?)
	assert(Remotes.requests[name], "undeclared request " .. name)
	local remote = folder():WaitForChild(name) :: RemoteFunction
	local ran, ok, result = pcall(remote.InvokeServer, remote, ...)
	if not ran then
		return false, "Connection problem"
	end
	return ok, result
end
function Net.on(name: string, handler: (...any) -> ()): RBXScriptConnection
	assert(Remotes.events[name], "undeclared event " .. name)
	return (folder():WaitForChild(name) :: RemoteEvent).OnClientEvent:Connect(handler)
end
return Net
