--!strict
-- Interface sounds from files every Roblox client ships with, so nothing has to be uploaded.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

type Clip = { file: string, volume: number, speed: number }
local CLIPS: { [string]: Clip } = {
	click = { file = "clickfast.wav", volume = 0.5, speed = 1.15 },
	place = { file = "snap.mp3", volume = 0.6, speed = 0.85 },
	collect = { file = "electronicpingshort.wav", volume = 0.35, speed = 1.5 },
	sell = { file = "electronicpingshort.wav", volume = 0.5, speed = 1.1 },
	error = { file = "button.wav", volume = 0.45, speed = 0.7 },
	reward = { file = "electronicpingshort.wav", volume = 0.5, speed = 0.9 },
	capture = { file = "electronicpingshort.wav", volume = 0.6, speed = 0.65 },
	alarm = { file = "swoosh.wav", volume = 0.6, speed = 0.8 },
}
local FALLBACK = "electronicpingshort.wav" -- if a client ever stops shipping one of the others
local MIN_GAP = 0.05 -- the same sound twice in one frame is only louder
local SPREAD = 0.06 -- random pitch, so repeats don't grate

local SoundController = {}
local sounds: { [string]: Sound } = {}
local last: { [string]: number } = {}
local rng = Random.new()

function SoundController.play(name: string)
	local clip, sound = CLIPS[name], sounds[name]
	if not clip or os.clock() - (last[name] or -1) < MIN_GAP then
		return
	end
	last[name] = os.clock()
	sound.PlaybackSpeed = clip.speed * (1 + rng:NextNumber(-SPREAD, SPREAD))
	sound:Play()
end

function SoundController.Init()
	local group = Instance.new("SoundGroup")
	group.Name = "Interface"
	group.Volume = Settings.sfx.default :: number
	group.Parent = SoundService
	for name, clip in CLIPS do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = "rbxasset://sounds/" .. clip.file
		sound.Volume = clip.volume
		sound.SoundGroup = group
		sound.Parent = group
		sounds[name] = sound
	end
	task.spawn(function()
		local list: { any } = {}
		for _, sound in sounds do
			table.insert(list, sound)
		end
		ContentProvider:PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
			if status == Enum.AssetFetchStatus.Failure then
				for _, sound in sounds do
					if sound.SoundId == id then
						sound.SoundId = "rbxasset://sounds/" .. FALLBACK
					end
				end
			end
		end)
	end)
	Bridge.sound:Connect(SoundController.play)
	State.observe("me.settings", function(settings: any)
		group.Volume = settings.sfx or Settings.sfx.default
	end)
end
return SoundController
