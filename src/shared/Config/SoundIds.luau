--!strict
-- Roblox asset ids of the files in assets/audio. 0 = not uploaded yet: effects then use Roblox's own built-in clips, and
-- music and ambience stay silent. Steps for the owner: docs/AUDIO.md.
return {
	effects = 137910461138210, -- effects.ogg
	effects_more = 0, -- effects_more.ogg: the Ant Games, the wheel, Amber, raids, lessons
	music_day1 = 109702524913622,
	music_day2 = 73224403134146,
	music_battle = 94695475699915,
	music_night = 92921816501095,
	music_race = 0,
	music_catch = 0,
	music_dash = 0,
	music_trial = 0,
	music_amber = 0,
	music_digging = 0,
	music_lucky = 0,
	music_helpers = 0,
	music_sugar = 0,
	music_boss = 0,
	ambience_meadow = 108799033804251,
	ambience_rain = 101046095979802,
	ambience_night = 108121141955779,
} :: { [string]: number }
