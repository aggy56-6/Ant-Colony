-- The clock of the trailer's film copy. `install.luau` puts this module in ReplicatedStorage of the copy and makes every
-- script use the `os`, `task`, RunService and TweenService below, so the whole game slows down together.
-- Workspace.FilmRate (set on the server) is the speed: 1 = real time, 0.2 = a fifth. Never part of the game itself.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local rate = 1
local realBase, filmBase = os.clock(), os.clock()
local function clock()
	return filmBase + (os.clock() - realBase) * rate
end

-- Server time, shared by both sides: the server writes "real|film|rate" whenever the speed changes.
local serverReal, serverFilm, serverRate = 0, 0, 1
local function serverTime()
	return serverFilm + (Workspace:GetServerTimeNow() - serverReal) * serverRate
end

local function paceEmitter(inst)
	if inst:IsA("ParticleEmitter") then
		inst.TimeScale = rate
	end
end
local function read()
	local parts = string.split(Workspace:GetAttribute("FilmClock") or "0|0|1", "|")
	filmBase, realBase = clock(), os.clock()
	serverReal, serverFilm, serverRate = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
	rate = serverRate
	if RunService:IsClient() then
		for _, inst in game:GetDescendants() do
			pcall(paceEmitter, inst)
		end
	end
end
if RunService:IsServer() then
	Workspace:GetAttributeChangedSignal("FilmRate"):Connect(function()
		local wanted = math.clamp(tonumber(Workspace:GetAttribute("FilmRate")) or 1, 0.02, 8)
		local film, real = serverTime(), Workspace:GetServerTimeNow()
		Workspace:SetAttribute("FilmClock", string.format("%.6f|%.6f|%.6f", real, film, wanted))
	end)
end
Workspace:GetAttributeChangedSignal("FilmClock"):Connect(read)
read()
if RunService:IsClient() then
	Workspace.DescendantAdded:Connect(function(inst)
		if rate ~= 1 then
			paceEmitter(inst)
		end
	end)
end

local Film = { now = serverTime }
Film.os = setmetatable({ clock = clock }, { __index = os })

-- Film seconds. Watches the clock, so a change of speed in the middle of a wait counts from that moment.
local function wait(seconds)
	local start = clock()
	repeat
		task.wait(if seconds then math.max(0, (seconds - (clock() - start)) / rate * 0.5) else 0)
	until not seconds or clock() - start >= seconds
	return clock() - start
end
Film.task = setmetatable({
	wait = wait,
	delay = function(seconds, fn, ...)
		return task.spawn(function(...)
			wait(seconds)
			task.spawn(fn, ...)
		end, ...)
	end,
}, { __index = task })

local signals = {}
local function signal(name)
	local real = RunService[name]
	local self = {}
	function self:Connect(fn)
		return real:Connect(function(a, b)
			if b then -- Stepped passes the time first
				fn(a, b * rate)
			else
				fn(a * rate)
			end
		end)
	end
	function self:Once(fn)
		return real:Once(function(dt)
			fn(dt * rate)
		end)
	end
	function self:Wait()
		return real:Wait() * rate
	end
	return self
end
local Run = {}
function Run:BindToRenderStep(name, priority, fn)
	RunService:BindToRenderStep(name, priority, function(dt)
		fn(dt * rate)
	end)
end
Film.RunService = setmetatable(Run, {
	__index = function(_, key)
		local value = RunService[key]
		if typeof(value) == "RBXScriptSignal" then
			signals[key] = signals[key] or signal(key)
			return signals[key]
		elseif type(value) == "function" then
			return function(_, ...)
				return value(RunService, ...)
			end
		end
		return value
	end,
})

local Tweens = {}
function Tweens:Create(inst, info, goal)
	return TweenService:Create(
		inst,
		TweenInfo.new(
			info.Time / rate,
			info.EasingStyle,
			info.EasingDirection,
			info.RepeatCount,
			info.Reverses,
			info.DelayTime / rate
		),
		goal
	)
end
function Tweens:GetValue(...)
	return TweenService:GetValue(...)
end
Film.TweenService = Tweens

return Film
