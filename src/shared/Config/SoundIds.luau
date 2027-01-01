--!strict
-- Roblox asset ids of the files in assets/audio. 0 = not uploaded yet: effects then use Roblox's own built-in clips, and
-- music and ambience stay silent. Steps for the owner: docs/AUDIO.md.
return {
	effects = 137910461138210, -- effects.ogg
	effects_more = 116964071495521, -- effects_more.ogg: the Ant Games, the wheel, Amber, raids, lessons
	effects_new = 107799633634375, -- effects_new.ogg: Amber Rain, stars, wheel push and stop, big news, spells, prestige
	effects_tunnel = 116881632742785, -- effects_tunnel.ogg: Tunnel Dash: digging, and the mole close behind
	effects_land = 0, -- effects_land.ogg: land given back, the free Granary, Amber from a boss. Not uploaded yet
	music_day1 = 109702524913622,
	music_day2 = 73224403134146,
	music_battle = 94695475699915,
	music_night = 92921816501095,
	music_race = 82126050597600,
	music_catch = 124747989002513,
	music_dash = 99590890141959,
	music_trial = 78187698943852,
	music_amber = 135552889700996,
	music_digging = 129988668377190,
	music_lucky = 118773139703839,
	music_helpers = 125881390952980,
	music_sugar = 75759251411146,
	music_boss = 105524728915176,
	ambience_meadow = 108799033804251,
	ambience_rain = 101046095979802,
	ambience_night = 108121141955779,
} :: { [string]: number }
