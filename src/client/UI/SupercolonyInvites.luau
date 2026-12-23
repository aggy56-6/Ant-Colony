--!strict
-- Supercolony invitations waiting for an answer. The server only announces them, so they are remembered until they lapse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local State = require(script.Parent.Parent.State)
local Config = require(Shared.Config.Supercolony)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)

export type Invite = { id: string, name: string, tag: string, from: string }
local pending: { [string]: { invite: Invite, expires: number } } = {}
local Invites = { changed = Signal.new() :: Signal.Signal<> }

function Invites.list(): { Invite }
	local out: { Invite } = {}
	for _, row in pending do
		if row.expires > os.clock() then
			table.insert(out, row.invite)
		end
	end
	return out
end
function Invites.add(invite: Invite)
	pending[invite.id] = { invite = invite, expires = os.clock() + Config.INVITE_TTL }
	Invites.changed:Fire()
	task.delay(Config.INVITE_TTL + 0.1, function()
		Invites.changed:Fire()
	end)
end
function Invites.clear(id: string)
	pending[id] = nil
	Invites.changed:Fire()
end

-- Keeps a badge at the number of invitations, or of requests this player may answer. Returns a stop function.
function Invites.badge(set: (string?) -> ()): () -> ()
	local function paint()
		local doc: Types.Supercolony? = State.me.derived and State.me.derived.supercolony
		local uid = tostring((Players.LocalPlayer :: Player).UserId)
		local n = if doc
			then (if Logic.rank(doc, uid) >= 2 then Logic.count(doc.requests) else 0)
			else #Invites.list()
		set(if n > 0 then tostring(n) else nil)
	end
	local connection = Invites.changed:Connect(paint)
	local stop = State.observe("me.derived.supercolony", paint)
	return function()
		connection:Disconnect()
		stop()
	end
end
return Invites
