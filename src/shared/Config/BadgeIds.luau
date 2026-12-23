--!strict
-- Ids from the Creator Dashboard, Engagement > Badges. 0 = not created yet: the badge is then never awarded, and whoever
-- has earned it gets it at their first visit after the id is filled in. See docs/BADGES.md.
return {
	first_forager = 0, -- First Crumbs
	first_sale = 0, -- Sweet Deal
	first_camp = 0, -- Flag Planted
	first_instinct = 0, -- Bright Idea
	together = 0, -- Better Together
	night_market = 0, -- Night Owl
	first_queen = 0, -- Royal Visit
	first_boss = 0, -- Giant Slayer
	millionaire = 0, -- Sugar Millionaire
	collector = 0, -- Collector
	week = 0, -- Seven Days Underground
	supercolony = 0, -- Supercolony
	picnic = 0, -- Lunch Is Served
	all_bosses = 0, -- Pest Control
	royal_family = 0, -- Royal Family
	veteran = 0, -- Ten Thousand Jaws
	titan = 0, -- Titan
	all_instincts = 0, -- Hive Mind
	trillionaire = 0, -- Sugar Trillionaire
	secret = 0, -- ???
} :: { [string]: number }
