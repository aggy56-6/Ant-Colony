-- Gifts for the minutes played today: counting, opening, a new day, and the button on the main screen.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local DAY = 86400
local START = 20000 * DAY + 3600 -- an hour after midnight, so that a test never runs into the next day
local function boot(options)
	options = options or {}
	options.epoch = options.epoch or START
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id, bare)
	local p = h:join(name, id)
	h:advance(1)
	h:settle(p)
	if not bare then
		h:request(p, "Ready")
	end
	local c = h:serverModule("Services/ColonyService").get(p)
	c:set({ "settings", "tutorial" }, 100)
	return p, c
end
local function own(c)
	local n = 0
	for _, count in c.data.inventory do
		n += count
	end
	return n
end

return {
	["what is inside follows the player, and is something they can use"] = function(t)
		local h = boot()
		local _, c = join(h, "A", 1)
		local PlayGifts, Rarity = h:shared("Config/PlayGifts"), h:shared("Config/Rarity")
		local Buildings, Stock = h:shared("Config/Buildings"), h:shared("Logic/Stock")
		local last, amber = 0, 0
		for i, gift in PlayGifts.list do
			t.ok(gift.at > last, "later and later")
			last = gift.at
			amber += gift.amber or 0
			for tier = 1, #Rarity.order do
				c.data.shop.tier = tier
				local haul = PlayGifts.haul(c.data, i, {})
				t.ok(next(haul) ~= nil, "never empty")
				if gift.forager then
					local def = Buildings.byId[t.ok(next(haul.buildings))]
					t.ok(Stock.open(c.data, def) and def.kind == "forager", def.id)
					local rank = table.find(Rarity.order, def.rarity)
					t.ok(rank >= 2 and rank <= 5, `{def.rarity} for tier {tier}`)
				end
			end
		end
		t.eq(last, 120)
		t.ok(amber >= 60 and amber <= 85, `{amber} Amber a day`)
		local function word(i, tier)
			return PlayGifts.rarity(PlayGifts.list[i].forager, tier)
		end
		t.eq({ word(3, 1), word(3, 3), word(3, 9) }, { "Uncommon", "Rare", "Legendary" })
		t.eq({ word(5, 1), word(5, 2), word(5, 3), word(5, 4), word(5, 7) }, {
			"Rare",
			"Rare",
			"Epic",
			"Epic",
			"Legendary",
		})
		t.eq({ word(8, 1), word(8, 4), word(8, 9) }, { "Epic", "Legendary", "Legendary" })
	end,
	["a gift comes after its minutes, once, and pays what it shows"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local PlayGifts = h:shared("Config/PlayGifts")
		t.eq(h:request(p, "ClaimPlayGift", 1), false, "not yet")
		h:advance(120, 1)
		t.eq(h:request(p, "ClaimPlayGift", 1), false, "not after two minutes")
		h:advance(75, 1)
		local shown = PlayGifts.haul(c.data, 1, h:serverModule("World").root.market.prices)
		local sugar = c.data.sugar
		local ok, got = h:request(p, "ClaimPlayGift", 1)
		t.ok(ok, got)
		t.ok(got.haul.sugar >= 500 and got.haul.sugar >= shown.sugar, "at least what was shown")
		t.ok(c.data.sugar >= sugar + got.haul.sugar, "paid")
		t.eq(h:request(p, "ClaimPlayGift", 1), false, "once")
		t.eq(h:request(p, "ClaimPlayGift", 2), false, "the next one is not ready")
		t.eq(h:request(p, "ClaimPlayGift", 9), false, "there is no ninth")

		-- all of the others, in any order
		c:set({ "playGifts", "seconds" }, 7200)
		for _, i in { 8, 3, 5, 2, 4, 6, 7 } do
			h:advance(1)
			local items, amber = own(c), c.data.amber
			local haul = PlayGifts.haul(c.data, i, {})
			local fine, result = h:request(p, "ClaimPlayGift", i)
			t.ok(fine, result)
			t.eq(result.haul.buildings, haul.buildings)
			t.eq(own(c) - items, if haul.buildings then 1 else 0, "in the Stash")
			t.eq(c.data.amber - amber, haul.amber or 0, "Amber of gift " .. i)
			if haul.buildings then
				local id = next(haul.buildings)
				t.eq(c.data.playGifts.claimed[tostring(i)], id, "the row remembers")
				t.eq(c.data.kept[id], 1, "a present, so prestige leaves it")
			elseif i == 4 then
				t.ok(c.data.boosts.sugar > h.epoch + h.time, "Double Sugar runs")
			elseif i == 6 then
				t.eq(c.data.eggs.silver, 1, "the first queen")
			end
		end
		t.eq(PlayGifts.next(c.data), nil)
		c.data.playGifts.claimed["6"] = nil
		t.eq(PlayGifts.haul(c.data, 6, {}).eggs, nil, "one egg; after that it is Amber")
		h:assertClean()
	end,
	["nothing counts during the tutorial, and the count is saved"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "settings", "tutorial" }, 10)
		h:advance(60, 1)
		t.eq(c.data.playGifts.seconds, 0)
		c:set({ "settings", "tutorial" }, 100)
		h:advance(200, 1)
		t.ok(h:request(p, "ClaimPlayGift", 1))
		local seconds = c.data.playGifts.seconds
		t.ok(seconds >= 190 and seconds <= 200, tostring(seconds))
		h:leave(p)
		h:advance(1)
		local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 600, jobId = "job-2" })
		local p2, c2 = join(h2, "A", 1)
		h2:advance(10)
		t.ok(c2.data.playGifts.seconds >= seconds, "time goes on where it was")
		t.ok(c2.data.playGifts.seconds < seconds + 60, "and time away is no play")
		t.eq(h2:request(p2, "ClaimPlayGift", 1), false, "a new server is not a new day")
		h2:assertClean()
	end,
	["a new day starts the row again and hands over what was left"] = function(t)
		local h = boot({ epoch = START - 3600 + DAY - 60 })
		local p, c = join(h, "A", 1)
		h:advance(6)
		c:set({ "playGifts", "seconds" }, 1000)
		t.ok(h:request(p, "ClaimPlayGift", 1))
		local amber, items, day = c.data.amber, own(c), c.data.playGifts.day
		h:advance(70, 1)
		t.eq(c.data.playGifts.day, day + 1)
		t.eq(c.data.playGifts.claimed, {})
		t.ok(c.data.playGifts.seconds < 60)
		t.eq(c.data.amber - amber, 10, "gift 2")
		t.eq(own(c) - items, 1, "gift 3")
		t.eq(h:request(p, "ClaimPlayGift", 1), false, "from the start")
		h:assertClean()
	end,
	["prestige leaves the row alone"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:advance(6)
		c:set({ "playGifts" }, { day = c.data.playGifts.day, seconds = 1000, claimed = { ["1"] = "-" } })
		c:set({ "stats", "earn" }, h:shared("Logic/Prestige").need(0) * 1.1)
		local ok, why = h:request(p, "Prestige", h:shared("Logic/Permanent").NOTHING)
		t.ok(ok, why)
		h:advance(1)
		t.eq(c.data.prestige.level, 1)
		t.eq(c.data.playGifts.claimed["1"], "-", "nothing is given twice")
		t.ok(h:request(p, "ClaimPlayGift", 2), "and what was earned is still there")
		h:assertClean()
	end,
	["the button counts down, turns into Claim! and opens the gift on the spot"] = function(t)
		for _, size in { roblox.Vector2.new(667, 375), roblox.Vector2.new(1920, 1080) } do
			local h = boot({ viewport = size, touch = size.X < 1000 })
			local p, c = join(h, "A", 1, true)
			c:set({ "claims", "welcome" }, true)
			c:set({ "daily", "day" }, 1e9)
			c:set({ "stats", "play" }, 2000)
			h:runScripts("client", p)
			h:advance(2)
			local gui = p.PlayerGui
			local gifts = gui.Hud.Root.Hud.Gifts
			local function words(root)
				local out = {}
				for _, d in root:GetDescendants() do
					if d:IsA("TextLabel") then
						table.insert(out, d.Text)
					end
				end
				return table.concat(out, "\n")
			end
			local function calm() -- on a phone nothing stands beside a notice
				for _ = 1, 60 do
					if not gui:FindFirstChild("Notice") then
						break
					end
					h:advance(1)
				end
				h:advance(0.5)
			end
			calm()
			t.ok(gifts.NextGift.Visible and not gifts.PlayGift.Visible, "counting")
			t.ok(words(gifts.NextGift):find("%d:%d%d"), words(gifts.NextGift))
			h:fire(gifts.NextGift, "Activated")
			h:advance(1)
			local panel = t.ok(gui.Windows.Root:FindFirstChild("Panel"), "the whole row")
			t.ok(words(panel):find("Next gift in"), "says when")
			h:fire(panel.Close, "Activated")
			h:advance(1)
			c:set({ "playGifts" }, { day = c.data.playGifts.day, seconds = 185, claimed = {} })
			calm()
			t.ok(gifts.PlayGift.Visible and not gifts.NextGift.Visible, "ready")
			local shown = 0
			for _, child in gifts:GetChildren() do
				shown += if child:IsA("GuiButton") and child.Visible then 1 else 0
			end
			t.ok(shown <= (if size.X < 1000 then 1 else 2), "no crowd")
			h:fire(gifts.PlayGift, "Activated")
			h:fire(gifts.PlayGift, "Activated")
			h:advance(1)
			t.eq(c.data.playGifts.claimed["1"], "-")
			t.ok(words(gui.Overlay.Root):find("Play gift!"), "what was inside")
			t.ok(not gifts.PlayGift.Visible and gifts.NextGift.Visible, "and on to the next")
			h:assertClean()
		end
	end,
}
