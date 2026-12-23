--!strict
local Format = {}
local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

-- 1234 -> "1.23K"; keeps three significant digits.
function Format.short(n: number): string
	if n ~= n then
		return "0"
	end
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		return sign
			.. (
				if n % 1 == 0 or n >= 100
					then tostring(math.floor(n))
					else (string.format("%.1f", n):gsub("%.0$", ""))
			)
	end
	local i = math.min(math.floor(math.log10(n) / 3), #SUFFIX - 1)
	local v = n / 1000 ^ i
	local digits = if v >= 100 then 0 elseif v >= 10 then 1 else 2
	local scale = 10 ^ digits
	v = math.floor(v * scale) / scale -- floor, so the UI never shows more than the player has
	local text = string.format("%." .. digits .. "f", v)
	if digits > 0 then
		text = text:gsub("0+$", ""):gsub("%.$", "")
	end
	return sign .. text .. SUFFIX[i + 1]
end

function Format.commas(n: number): string
	local text = string.format("%.0f", math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (text:gsub("^,", ""))
end

-- 3725 -> "1h 2m", 65 -> "1:05", 9 -> "9s"
function Format.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s < 60 then
		return s .. "s"
	elseif s < 3600 then
		return string.format("%d:%02d", s // 60, s % 60)
	elseif s < 86400 then
		return string.format("%dh %dm", s // 3600, s % 3600 // 60)
	end
	return string.format("%dd %dh", s // 86400, s % 86400 // 3600)
end

function Format.percent(multiplier: number): string
	return string.format("%+d%%", math.round((multiplier - 1) * 100))
end
return Format
