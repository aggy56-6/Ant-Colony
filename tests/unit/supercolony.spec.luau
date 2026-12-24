-- The rules that change a supercolony's shared document.
local Harness = require("../harness")

local h = Harness.new()
local Logic = h:shared("Logic/Supercolony")
local Config = h:shared("Config/Supercolony")
local NOW = 1767225600

local function info(name, strength, seq)
	return { name = name, strength = strength or 100, seq = seq or 0 }
end
local function group(...)
	local doc = Logic.found("g", "ANT", "Ants", 1, "leaf", "1", info("P1"), NOW)
	for i, uid in { ... } do
		assert(Logic.join(doc, uid, info("P" .. uid), NOW + i, NOW + i))
	end
	return doc
end
local function batch(seq, sugar, trophies, quests, week)
	return {
		seq = seq,
		sealed = true,
		sugar = sugar or 0,
		trophies = trophies or 0,
		week = week or Logic.week(NOW),
		quests = quests or {},
	}
end

return {
	["roles: only those above may kick, promote, answer, buy and set the door"] = function(t)
		local doc = group("2", "3", "4")
		doc.funds = 1e12
		t.ok(Logic.setRole(doc, "1", "2", "council"))
		doc.requests["9"] = { name = "P9", strength = 1, seq = 0, at = NOW }
		for _, attempt in
			{
				{ "kick", "3", "4", NOW },
				{ "kick", "2", "1", NOW },
				{ "kick", "2", "2", NOW },
				{ "kick", "99", "3", NOW },
				{ "setRole", "2", "3", "council" },
				{ "setRole", "3", "3", "matriarch" },
				{ "setRole", "1", "1", "member" },
				{ "setRole", "1", "99", "council" },
				{ "answer", "3", "9", true, NOW },
				{ "buy", "3", "digging", 1 },
				{ "buy", "99", "digging", 1 },
				{ "setDoor", "2", false, 0 },
			}
		do
			t.ok(
				not Logic[attempt[1]](doc, table.unpack(attempt, 2)),
				table.concat({ attempt[1], attempt[2] }, " by ")
			)
		end
		t.ok(Logic.kick(doc, "2", "3", NOW), "council sends a member away")
		t.ok(Logic.buy(doc, "2", "digging", 1))
		t.ok(Logic.answer(doc, "2", "9", true, NOW))
		t.eq(doc.members["9"].role, "member")
	end,
	["the council has a fixed number of seats, and a new matriarch swaps places with the old one"] = function(
		t
	)
		local doc = group("2", "3", "4", "5", "6", "7", "8")
		for i = 2, 1 + Config.MAX_COUNCIL do
			t.ok(Logic.setRole(doc, "1", tostring(i), "council"))
		end
		t.ok(not Logic.setRole(doc, "1", "8", "council"))
		t.ok(Logic.setRole(doc, "1", "2", "matriarch"))
		t.eq({ doc.members["1"].role, doc.members["2"].role }, { "council", "matriarch" })
		t.ok(Logic.setRole(doc, "2", "8", "matriarch"))
		local queens, council = 0, 0
		for _, m in doc.members do
			queens += if m.role == "matriarch" then 1 else 0
			council += if m.role == "council" then 1 else 0
		end
		t.eq(queens, 1)
		t.ok(council <= Config.MAX_COUNCIL)
	end,
	["the longest-serving council member inherits, then members; the last one out disbands"] = function(t)
		local doc = group("2", "3", "4")
		Logic.setRole(doc, "1", "4", "council")
		Logic.setRole(doc, "1", "3", "council")
		Logic.leave(doc, "1", NOW + 9)
		t.eq(doc.members["3"].role, "matriarch")
		Logic.kick(doc, "3", "4", NOW + 10)
		Logic.leave(doc, "3", NOW + 11)
		t.eq(doc.members["2"].role, "matriarch")
		t.ok(not doc.disbanded)
		Logic.leave(doc, "2", NOW + 12)
		t.ok(doc.disbanded)
		t.ok(not Logic.join(doc, "5", info("P5"), NOW + 13, NOW + 13))
	end,
	["joining: strength, closed door, room, bans and invitations"] = function(t)
		local doc = group("2")
		Logic.setDoor(doc, "1", true, 500)
		t.ok(not Logic.join(doc, "3", info("P3", 499), NOW, NOW))
		local ok, how = Logic.join(doc, "3", info("P3", 500), NOW, NOW)
		t.eq({ ok, how }, { true, "joined" })
		Logic.setDoor(doc, "1", false, 0)
		ok, how = Logic.join(doc, "4", info("P4"), NOW, NOW)
		t.eq({ ok, how }, { true, "asked" })
		t.eq(doc.members["4"], nil)
		ok, how = Logic.join(doc, "5", info("P5"), NOW, NOW, "2")
		t.eq(how, "asked", "a plain member's invitation opens no doors")
		ok, how = Logic.join(doc, "5", info("P5"), NOW, NOW, "1")
		t.eq(how, "joined")
		t.eq(doc.requests["5"], nil)
		Logic.setDoor(doc, "1", true, 0)
		Logic.kick(doc, "1", "5", NOW + 5)
		t.ok(not Logic.join(doc, "5", info("P5"), NOW + 6, NOW + 6), "sent away")
		t.ok(Logic.join(doc, "5", info("P5"), NOW + 6, NOW + 6, "1"), "but invited back")
		for i = 100, 200 do
			Logic.join(doc, tostring(i), info("x"), NOW, NOW)
		end
		t.eq(Logic.count(doc.members), Config.size(0))
		doc.trophies = 1000
		t.ok(Logic.join(doc, "300", info("x"), NOW, NOW), "trophies make room")
	end,
	["an abandoned join can't land later"] = function(t)
		local doc = group()
		Logic.leave(doc, "2", NOW + 10) -- given up on
		t.ok(not Logic.join(doc, "2", info("P2"), NOW + 5, NOW + 11))
		t.ok(Logic.join(doc, "2", info("P2"), NOW + 12, NOW + 12))
	end,
	["a delivery counts once, also after leaving and coming back"] = function(t)
		local doc = group("2")
		t.ok(Logic.deliver(doc, "2", { batch(1, 10, 2), batch(2, 5) }, info("P2"), NOW))
		t.ok(not Logic.deliver(doc, "2", { batch(1, 10, 2), batch(2, 5) }, info("P2"), NOW))
		t.eq({ doc.funds, doc.trophies, doc.members["2"].donated }, { 15, 2, 15 })
		Logic.leave(doc, "2", NOW + 5)
		t.ok(not Logic.deliver(doc, "2", { batch(3, 100) }, info("P2"), NOW), "not a member")
		t.eq(Logic.received(doc, "2"), 2)
		Logic.join(doc, "2", info("P2", 1, 3), NOW + 6, NOW + 6) -- batch 3 was refunded in between
		t.ok(not Logic.deliver(doc, "2", { batch(2, 5), batch(3, 100) }, info("P2"), NOW))
		t.eq(doc.funds, 15)
	end,
	["perks: a level is bought once, in order, and only with enough funds"] = function(t)
		local doc = group("2")
		local costs = Config.perkById.digging.costs
		doc.funds = costs[1] + 1
		t.ok(not Logic.buy(doc, "1", "digging", 2))
		t.ok(not Logic.buy(doc, "1", "digging", #costs + 1))
		t.ok(not Logic.buy(doc, "1", "nonsense", 1))
		t.ok(Logic.buy(doc, "1", "digging", 1))
		t.ok(Logic.buy(doc, "1", "digging", 1), "the second click is no error")
		t.eq(doc.funds, 1)
		t.ok(not Logic.buy(doc, "1", "digging", 2))
	end,
	["weekly quests: progress resets on Monday and the chest needs XP and a hand"] = function(t)
		local doc = group("2")
		local week = Logic.week(NOW)
		t.eq(os.date("!%A %H:%M", Logic.weekEnds(NOW)), "Monday 00:00")
		local all = {}
		local total = 0
		for _, quest in Config.quests(week) do
			all[quest.id] = quest.target * 2
			total += quest.xp
		end
		t.ok(Logic.chestBlocked(doc, "2", 0, NOW))
		Logic.deliver(doc, "2", { batch(1, 0, 0, all) }, info("P2"), NOW)
		t.eq(Logic.xp(doc, NOW), total)
		t.eq(Logic.chestBlocked(doc, "2", 0, NOW), nil)
		t.ok(Logic.chestBlocked(doc, "2", week, NOW), "opened already")
		t.ok(Logic.chestBlocked(doc, "1", 0, NOW), "did not help")
		local later = NOW + 7 * 86400
		t.eq(Logic.xp(doc, later), 0)
		Logic.deliver(doc, "1", { batch(1, 7, 0, all, week) }, info("P1"), later)
		t.eq(doc.funds, 7, "late Sugar still counts")
		t.eq(Logic.xp(doc, later), 0, "late quest progress does not")
	end,
	["who took a request back was never a member; who left or was sent away stays known as one for a week"] = function(
		t
	)
		local doc = group("2", "3")
		Logic.leave(doc, "9", NOW)
		t.ok(not Logic.parted(doc, "9", NOW))
		Logic.leave(doc, "2", NOW)
		Logic.kick(doc, "1", "3", NOW)
		Logic.leave(doc, "2", NOW + 5) -- a retry
		for _, uid in { "2", "3" } do
			t.ok(Logic.parted(doc, uid, NOW + Config.PARTED - 1), uid)
			t.ok(not Logic.parted(doc, uid, NOW + Config.PARTED + 5), uid)
		end
		t.ok(not Logic.parted(doc, "1", NOW), "still here")
	end,
	["every week offers enough XP for the chest"] = function(t)
		for week = 0, 30 do
			local total, seen = 0, {}
			for _, quest in Config.quests(week) do
				total += quest.xp
				t.ok(not seen[quest.id], "same quest twice")
				seen[quest.id] = true
			end
			t.ok(total > Config.CHEST_XP)
		end
	end,
}
