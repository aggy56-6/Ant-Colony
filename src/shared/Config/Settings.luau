--!strict
-- Every setting a client may store, with its default. Numbers are clamped to `min`..`max` by the server.
export type SettingDef = { default: boolean | number | string, min: number?, max: number? }
return {
	music = { default = 0.5, min = 0, max = 1 },
	sfx = { default = 0.8, min = 0, max = 1 },
	lowDetail = { default = false },
	showHealth = { default = true },
	cameraShake = { default = true },
	notifications = { default = true },
	tips = { default = true },
	tipsDone = { default = "" }, -- Config/Tips: a letter for each one the player has used
	tipsShown = { default = "" }, -- and for each one they have been shown
	offers = { default = true }, -- a card that suggests a pass now and then
	passCards = { default = "" }, -- Config/PassCards: when each was shown
	walk = { default = "" }, -- Config/Walkthroughs: the lesson that is on, and how far
	walksDone = { default = "" }, -- a letter for each one that is over or was refused twice
	walksLater = { default = "" }, -- and for each one put off once
	warCards = { default = "" }, -- Config/WarLessons: a letter for each card shown
	tutorial = { default = 0, min = 0, max = 100 }, -- last hint step finished
	goalSmall = { default = false }, -- the next goal at the top of the screen is folded into a pill
	autoSellAt = { default = 0, min = 0, max = 3 }, -- Auto Sell pass: lowest price multiplier to sell at; 0 = off
	pin4 = { default = "" }, -- building ids pinned to hotbar slots 4 to 8, "" = empty
	pin5 = { default = "" },
	pin6 = { default = "" },
	pin7 = { default = "" },
	pin8 = { default = "" },
} :: { [string]: SettingDef }
