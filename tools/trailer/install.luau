-- Run in Edit mode of the film copy: makes its scripts use FilmClock, or with ON = false puts them back as they were.
-- Only for a place whose Workspace has the attribute Trailer = true. The files in `src` are never touched.
local ON = true --[[ON]]
local CLOCK = [==[--[[CLOCK]]]==]

assert(not game:GetService("RunService"):IsRunning(), "stop the playtest first")
assert(workspace:GetAttribute("Trailer") == true, "not the film copy")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HEAD =
	'local __film = require(game:GetService("ReplicatedStorage"):WaitForChild("FilmClock")) local os, task = __film.os, __film.task; '
local SWAPS = {
	{ 'game:GetService("RunService")', "(__film.RunService :: any)" },
	{ 'game:GetService("TweenService")', "(__film.TweenService :: any)" },
	{ "Workspace:GetServerTimeNow()", "__film.now()" },
}
local function swap(text, from, to)
	return table.concat(string.split(text, from), to)
end

local changed = 0
for _, root in
	{
		ReplicatedStorage.Shared,
		game:GetService("ServerScriptService").Server,
		game:GetService("StarterPlayer").StarterPlayerScripts.Client,
	}
do
	for _, inst in root:GetDescendants() do
		if inst:IsA("LuaSourceContainer") then
			local was = inst.Source
			local text = was
			if string.sub(text, 1, #HEAD) == HEAD then
				text = string.sub(text, #HEAD + 1)
				for _, s in SWAPS do
					text = swap(text, s[2], s[1])
				end
			end
			if ON then
				for _, s in SWAPS do
					text = swap(text, s[1], s[2])
				end
				text = HEAD .. text
			end
			if text ~= was then
				inst.Source = text
				changed += 1
			end
		end
	end
end

local old = ReplicatedStorage:FindFirstChild("FilmClock")
if old then
	old:Destroy()
end
if ON then
	local module = Instance.new("ModuleScript")
	module.Name = "FilmClock"
	module.Source = CLOCK
	module.Parent = ReplicatedStorage
end
return `{if ON then "film clock in" else "film clock out"}, {changed} scripts changed`
