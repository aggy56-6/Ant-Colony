-- Subscribers of Roblox Plus and Premium: the benefits come and go with the subscription, and the gift comes once a day.
local Harness = require("../harness")
local DAY = 86400

local function boot(options)
	options = options or {}
	options.bots = false
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, plus)
	local p = h:join("Maple", 7)
	if plus then
		p.HasRobloxSubscription = true
	end
	h:advance(1)
	h:settle(p)
	return p, h:serverModule("Services/ColonyService").get(p)
end
local function plot(h, c)
	return h:serverModule("World").root.plots[c.slot]
end

return {
	["subscribing during a visit works at once, and ending it takes everything away again"] = function(t)
		local h = boot()
		local p, c = join(h)
		local income, room = c:stat("income"), c:stat("offline.room")
		t.eq(c.data.derived.member, false)
		t.eq(h:request(p, "ClaimMember"), false)
		p.HasRobloxSubscription = true
		h:advance(0.5)
		t.eq(c.data.derived.member, true)
		t.eq(plot(h, c).member, true)
		t.near(c:stat("income"), income * 1.1, 1e-6)
		t.near(c:stat("offline.room"), room * 1.1, 1e-6)
		p.HasRobloxSubscription = false
		h:advance(0.5)
		t.eq(c.data.derived.member, false)
		t.eq(plot(h, c).member, nil)
		t.near(c:stat("income"), income, 1e-6)
		t.eq(h:request(p, "ClaimMember"), false)
		h:assertClean()
	end,
	["the older Premium counts too"] = function(t)
		local h = boot()
		local p, c = join(h)
		p.MembershipType = h:env("server").genv.Enum.MembershipType.Premium
		h:advance(0.5)
		t.eq(c.data.derived.member, true)
		h:assertClean()
	end,
	["the gift comes once a day, also with the calendar, and not twice after a rejoin"] = function(t)
		local h = boot()
		local p, c = join(h, true)
		h:advance(1)
		local amber = c.data.amber
		local ok, got = h:request(p, "ClaimMember")
		t.eq(ok, true)
		t.eq(got, 25)
		h:advance(2)
		t.eq(h:request(p, "ClaimMember"), false)
		t.eq(c.data.amber, amber + 25)
		h:leave(p)
		h:advance(1)
		local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 60, jobId = "b" })
		local p2, c2 = join(h2, true)
		t.eq(c2.data.derived.member, true)
		t.eq(h2:request(p2, "ClaimMember"), false)
		h2:leave(p2)
		h2:advance(1)
		local h3 = boot({ stores = h.stores, epoch = h.epoch + DAY + 60, jobId = "c" })
		local p3, c3 = join(h3, true)
		t.eq(h3:request(p3, "ClaimDaily"), true)
		t.eq(c3.data.member.day, h3.epoch // DAY)
		h3:advance(2)
		t.eq(h3:request(p3, "ClaimMember"), false, "the calendar brought it")
		h3:assertClean()
	end,
	["a member counts as one from the first second, and a lapsed one soon no more"] = function(t)
		local h = boot()
		local p = join(h, true)
		h:leave(p)
		h:advance(1)
		local h2 = boot({ stores = h.stores, epoch = h.epoch + 3600, jobId = "b" })
		local _, c2 = join(h2)
		t.eq(c2.data.derived.member, true, "Roblox may not know yet")
		h2:advance(15)
		t.eq(c2.data.derived.member, false)
		t.eq(c2.data.member.was, false)
		h2:assertClean()
	end,
}
