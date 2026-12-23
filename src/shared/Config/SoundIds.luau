--!strict
-- Roblox asset ids of the files in assets/audio. 0 = not uploaded yet: effects then use Roblox's own built-in clips, and
-- music and ambience stay silent. Steps for the owner: docs/AUDIO.md.
return {
	effects = 137910461138210, -- effects.ogg
	music_day1 = 109702524913622,
	music_day2 = 73224403134146,
	music_battle = 94695475699915,
	music_night = 92921816501095,
	ambience_meadow = 108799033804251,
	ambience_rain = 101046095979802,
	ambience_night = 108121141955779,
} :: { [string]: number }
