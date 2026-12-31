--!strict
-- The full network surface. Client -> server entries list a validator per argument and a rate limit;
-- nothing reaches a service unless every argument passes. Add here first, then implement.
local Game = require(script.Parent.Parent.Config.Game)
local Trial = require(script.Parent.Parent.Config.Trial)
local Minigames = require(script.Parent.Parent.Config.Minigames)
local T = require(script.Parent.Guard)

export type Request = { args: { T.Check }, rate: number } -- calls per second (burst = 2x)

local uid = T.str(16)
local id = T.str(40)
local tile = T.int(0, Game.PLOT_TILES - 1)

return {
	-- Client -> server. Every request returns (ok: boolean, messageOrResult: any).
	requests = {
		Ready = { args = {}, rate = 1 },
		Admin = { args = { T.str(12), T.str(24), T.optional(T.str(200)) }, rate = 4 }, -- what to do, user id, with what. Owner only, see AdminService
		ShareScreen = { args = { T.bytes(400000) }, rate = 16 }, -- the sender's screen, while the owner watches; see SpectateService
		-- building
		Place = { args = { id, tile, tile, T.int(0, 3) }, rate = 12 },
		Move = { args = { uid, tile, tile, T.int(0, 3) }, rate = 12 },
		PickUp = { args = { uid }, rate = 12 }, -- back to the Stash; what was dug of an unfinished one is lost
		SellBuilding = { args = { uid }, rate = 12 },
		SellItem = { args = { id, T.int(1, 1000) }, rate = 12 }, -- buildings out of the Stash
		PrioritizeDig = { args = { uid }, rate = 5 },
		FocusDig = { args = { uid }, rate = 5 }, -- every digger on this one building; again to spread them out
		BuyLand = { args = { T.int(0, 7), T.int(0, 7) }, rate = 5 },
		-- economy
		Collect = { args = { uid }, rate = 20 },
		CollectAll = { args = {}, rate = 2 },
		ClaimAway = { args = {}, rate = 1 }, -- everything that waits, into the player's hands; result { [material] = amount }
		Sell = { args = { T.optional(id) }, rate = 5 }, -- nil = everything
		BuyItem = { args = { id, T.int(1, 10) }, rate = 15 },
		WishItem = { args = { T.optional(id) }, rate = 5 }, -- the shop brings it soon; nil = no wish any more
		WishBuilding = { args = { id }, rate = 5 }, -- says which building a Robux purchase is for; result = product id
		BuyNightItem = { args = { id }, rate = 5 },
		SetAutoBuy = { args = { id, T.bool }, rate = 5 },
		-- progression
		StartResearch = { args = { id }, rate = 5 },
		QueueResearch = { args = { id, T.bool }, rate = 5 }, -- true adds it to the end of the queue, false takes it out
		RollQueen = { args = {}, rate = 2 },
		HatchEgg = { args = { id }, rate = 2 }, -- kind of egg, see Config/Eggs; result as for RollQueen
		AnswerQueen = { args = { T.bool }, rate = 3 }, -- the guest in queens.pending: true keeps her, false takes the Amber
		EquipQueen = { args = { id, T.bool }, rate = 5 },
		SellQueen = { args = { id }, rate = 4 }, -- one copy; the last one steps down first. Result = Amber
		Craft = { args = { id }, rate = 3 },
		ClaimCraft = { args = { T.str(2) }, rate = 5 },
		UnlockCraftTier = { args = { T.int(2, 3) }, rate = 2 },
		ClaimQuest = { args = { T.int(1, 12) }, rate = 5 },
		ClaimQuestTier = { args = {}, rate = 3 },
		ClaimHourly = { args = { T.int(1, 3) }, rate = 5 },
		ClaimHourlyBonus = { args = {}, rate = 2 }, -- for all of this hour's quests
		ClaimChallenges = { args = { T.optional(id) }, rate = 5 }, -- every step reached, of one challenge or of all
		TakeDrop = { args = { T.str(16) }, rate = 5 }, -- derived.drop.id, standing near it
		TakeRain = { args = { T.bytes(64) }, rate = 8 }, -- tokens of the Amber Rain run over, Logic/Rain.encodeIds; result = own tokens
		RedeemCode = { args = { T.str(24) }, rate = 1 },
		ClaimDaily = { args = {}, rate = 1 },
		ClaimPlayGift = { args = { T.int(1, 8) }, rate = 3 }, -- row of Config/PlayGifts; result { index, haul = PlayGifts.Haul }
		ClaimGroupGift = { args = {}, rate = 1 }, -- beside the gate; result { sugar, prizes, first }, or false and "join"
		ClaimMember = { args = {}, rate = 1 }, -- today's gift for subscribers; result = Amber
		ClaimWelcome = { args = {}, rate = 1 },
		TutorialGive = { args = { T.str(10) }, rate = 1 }, -- kind of building a beginner has none of and can't afford
		ClaimGoal = { args = { id }, rate = 2 }, -- the current goal from Config/Goals, once it is reached
		-- starts over for good; the building for the permanent stash, or Permanent.NOTHING; result { level }
		Prestige = { args = { T.optional(id) }, rate = 1 },
		-- war
		-- army key, territory id; nil = come home. true = go even if that ends the player's new-player protection
		SendArmy = { args = { T.str(1), T.optional(id), T.optional(T.bool) }, rate = 5 },
		Defend = { args = { id }, rate = 2 }, -- every army with living soldiers marches to this place; result = how many armies
		AssignBarracks = { args = { uid, T.str(1) }, rate = 12 },
		RenameArmy = { args = { T.str(1), T.str(20) }, rate = 1 },
		QueueConquest = { args = { T.str(1), T.array(id, 10), T.optional(T.bool) }, rate = 2 }, -- needs feature:auto_conquer; true as above
		EndProtection = { args = {}, rate = 1 }, -- gives up new-player protection for good
		GiveUpTerritory = { args = { id }, rate = 2 }, -- territory id; only land the player holds
		-- a crowned queen, where to in the yard; true = go even if that ends the player's new-player protection. See SpellService
		CastSpell = { args = { id, T.num(-1000, 1000), T.num(-1000, 1000), T.optional(T.bool) }, rate = 2 },
		-- Last Ant Standing, see TrialService
		TrialStart = { args = { id }, rate = 1 }, -- queen id; result { id, seed, entry } for Logic/Trial
		-- run id, number of the first input, the inputs, Logic/Trial.mark after them; result { played, state?, outcome? }
		TrialMoves = { args = { T.str(16), T.int(0, 1e6), T.bytes(Trial.BATCH), T.int(0, 2 ^ 31) }, rate = 5 },
		TrialStop = { args = { T.str(16) }, rate = 2 }, -- result TrialService.Outcome
		-- The other games at the ant mound, see MinigameService
		GameStart = { args = { id }, rate = 1 }, -- game id; result { id, seed } for Logic/Games
		-- run id, number of the first input, the inputs; result { played, outcome? }
		GameMoves = { args = { T.str(16), T.int(0, 1e6), T.bytes(Minigames.BATCH) }, rate = 6 },
		GameStop = { args = { T.str(16) }, rate = 2 }, -- result MinigameService.Outcome
		SpinWheel = { args = {}, rate = 2 }, -- hands over minigames.spin; result { Types.WheelSlice }, what was given
		-- social
		RequestAlly = { args = { T.str(20) }, rate = 2 }, -- user id; accepting = requesting back
		BreakAlly = { args = { T.str(20), T.optional(T.bool) }, rate = 2 }, -- false = without telling them; also declines a request
		SendMaterials = { args = { T.str(20), id, T.int(1, 1000000) }, rate = 2 },
		-- supercolonies; group ids are opaque strings, players are user ids
		FoundSupercolony = { args = { T.str(80), T.str(4), T.int(1, 10), T.str(16) }, rate = 1 }, -- name, tag, colour, emblem
		-- by tag, or nil for the best ones; { yard = summaries, top = summaries } or { found = summaries }
		BrowseSupercolonies = { args = { T.optional(T.str(4)) }, rate = 1 },
		JoinSupercolony = { args = { id }, rate = 1 }, -- also accepts an invitation; result "joined" or "asked"
		CancelSupercolonyRequest = { args = {}, rate = 1 },
		LeaveSupercolony = { args = {}, rate = 1 },
		InviteToSupercolony = { args = { T.str(20) }, rate = 2 },
		AnswerSupercolonyRequest = { args = { T.str(20), T.bool }, rate = 3 },
		KickFromSupercolony = { args = { T.str(20) }, rate = 2 },
		SetSupercolonyRole = { args = { T.str(20), T.oneOf({ "matriarch", "council", "member" }) }, rate = 2 },
		SetSupercolonyDoor = { args = { T.bool, T.int(0, 1000000) }, rate = 1 }, -- open to all, strength needed
		DonateToSupercolony = { args = { T.int(1, 1e15) }, rate = 3 },
		BuySupercolonyPerk = { args = { id, T.int(1, 10) }, rate = 2 }, -- perk id, level to buy
		OpenSupercolonyChest = { args = {}, rate = 1 },
		TakeGranary = { args = {}, rate = 1 }, -- the free one of the lesson about room, once
		TakeLandBack = { args = { T.bool }, rate = 2 }, -- land held at the last visit: false = no thanks; result = how many places
		ThrowCoin = { args = { T.oneOf({ "sugar", "amber" }) }, rate = 5 }, -- into the wishing well; result = the coins in it
		-- misc
		SetSetting = { args = { T.str(24), T.setting }, rate = 10 },
		SetIdentity = { args = { T.str(60), T.int(1, 10), T.str(16) }, rate = 1 },
		Track = { args = { T.oneOf({ "device", "doing", "offer", "card", "walk" }), T.str(40) }, rate = 4 }, -- for analytics; see Config/Tracking
		Teleport = { -- to a place, or to a stall of Config/Kiosks
			args = {
				T.oneOf({
					"home",
					"picnic",
					"trial",
					"gift",
					"shop",
					"sell",
					"nightMarket",
					"queens",
					"passes",
				}),
			},
			rate = 1,
		},
		Visit = { args = { id }, rate = 1 }, -- a territory (home_<slot> = that base) or a termite outpost; result = where one stands
	} :: { [string]: Request },

	-- Server -> client. `unreliable` ones may drop or reorder and must stay under ~900 bytes.
	events = {
		State = {}, -- batched patches, see Net/Patch
		Toast = {}, -- (kind: "info"|"quiet"|"good"|"bad"|"war"|"reward", text: string); quiet = info that has its own sound elsewhere; war = somebody attacks
		-- Economy effects: "sale" { total, tribute, items = { [material] = amount }, auto }, "tribute" { from, amount },
		-- "mutation" { uid, mutation, from, to } (goods a second), "autoBuy" { [buildingId] = count },
		-- "queenRoll" QueenService.Roll, "allyRequest" { from = user id, name }, "purchase" product key,
		-- "drip" { uid, amber } from an Amber Seep, "prestige" { from, level }
		-- "supercolonyInvite" { id, name, tag, from = colony name }
		-- War effects: "captured" { territory }, "reinforcements" { territory, x, z, left = waves still to come, count = soldiers, unit = the strongest of them, elite }, "beaten" { territory }: nearly all who attacked that wild place fell, once per attack, "bossDefeated" { unit, share, amber, first, sugar = more Amber and Sugar for the first one }, "rivalBeaten" { name, sugar, amber, building },
		-- "rainOver" { tokens, amber, bonus, total, goal, top = { Types.RainRow } } when the Amber Rain ends
		-- "thornShots" { { slot, uid, target = unit nid } } from Thorn Towers
		-- "spell" { queen, x, z, homeX, homeZ, by = plot slot }: it lands Config/Spells.DELAY seconds later, for everyone to see
		Effect = {}, -- (name: string, data: any) one-shot visuals, e.g. "sale", "queenRoll", "captured"
		Units = {}, -- (spawns: buffer?, deaths: buffer?, marks: buffer?) see Net/UnitCodec
		Rain = {}, -- (new tokens: buffer?, numbers of those taken: buffer?) see Logic/Rain
		-- Spectating, see SpectateService: "share" with whether to send one's screen; to who watches "watch" with a name,
		-- "frame" with a buffer of client/Spectate/Codec, "over" with the reason
		Mirror = {},
		UnitMoves = { unreliable = true }, -- buffer
		UnitShots = { unreliable = true }, -- buffer
	} :: { [string]: { unreliable: boolean? } },
}
