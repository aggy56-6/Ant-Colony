--!strict
-- Roblox asset ids of the files in assets/audio. 0 = not uploaded yet: effects then use Roblox's own built-in clips, and
-- music and ambience stay silent. Steps for the owner: docs/AUDIO.md.
return {
	effects = 0, -- effects.ogg
	music_day1 = 0,
	music_day2 = 0,
	music_battle = 0,
	music_night = 0,
	ambience_meadow = 0,
	ambience_rain = 0,
	ambience_night = 0,
} :: { [string]: number }
