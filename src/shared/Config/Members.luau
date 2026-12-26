--!strict
-- What a Roblox subscription brings: Roblox Plus, and the older Premium for those who still have it. Kept well below the
-- passes, and never better odds or soldiers. MemberService applies it, UI/Members shows it.
local Types = require(script.Parent.Parent.Types)

local Members = {
	SIGN = utf8.char(0xE001), -- Roblox's own Premium symbol, built into every Roblox font
	AMBER = 25, -- a gift once a UTC day, for whoever claims it
	INCOME = 0.1,
	OFFLINE = 0.1,
	WAIT = 12, -- seconds after joining until "no" is believed: Roblox may not know yet
}
Members.modifiers = {
	{ stat = "income", op = "pct", value = Members.INCOME },
	{ stat = "offline.room", op = "pct", value = Members.OFFLINE },
	{ stat = "offline.minutes", op = "pct", value = Members.OFFLINE },
} :: { Types.Modifier }

-- Whether today's gift is still to be had.
function Members.waiting(me: Types.Profile, now: number): boolean
	return me.member.day ~= now // 86400
end
return Members
