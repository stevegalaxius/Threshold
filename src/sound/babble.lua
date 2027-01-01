--[[
	What a captain on the radio sounds like: nobody's language, but the
	words on the screen are what shapes it. Each syllable of the line is one
	of five garbled vowels, led in by a hiss or a tap if it starts on one, and
	the voice rests at the commas and stops. Every speaker has a pitch, a pace
	and a lilt of their own, always the same ones, so you get to know them.

	  Babble.line(text, who)  ->  { at, id, rate, gain, ... }, seconds it takes

	who: anything that names the speaker. The ids are recipes in
	data/sounds.lua. Plain Lua: no LÖVE calls, no random numbers.
]]
local Babble = { STEP = 4, LONGEST = 60 }

-- Only what's said aloud: what is in quotes, or a bulletin being read out
-- ("[NEWS] ..."). The rest of a line describes.
function Babble.spoken(text)
	if text:sub(1, 1) == "[" then return (text:gsub("^%[.-%]%s*", "")) end
	local said = {}
	for part in text:gmatch('"([^"]*)"?') do said[#said + 1] = part end
	return table.concat(said, " ")
end

local VOWEL = { a = "a", e = "e", i = "i", o = "o", u = "u", y = "i" }
local HISS = { s = true, f = true, h = true, c = true, z = true, x = true }
local TAP = { t = true, k = true, p = true, d = true, b = true, g = true, q = true, j = true }
-- zero, one, two... by the vowel you hear in each
local DIGIT = { ["0"] = "zero", ["1"] = "wan", ["2"] = "tu", ["3"] = "fri", ["4"] = "for", ["5"] = "fav", ["6"] = "siks", ["7"] = "seven", ["8"] = "et", ["9"] = "nan" }

local function hash(name)
	local n = 7
	for i = 1, #name do n = (n * 31 + name:byte(i)) % 2147483647 end
	for _ = 1, 3 do n = (n * 48271) % 2147483647 end
	return n
end

function Babble.line(text, who)
	local n = hash(tostring(who))
	local pitch = 0.8 * 2 ^ ((n % 1000) / 1000 * 0.85)          -- 0.8 to 1.44
	local pace = 0.088 + (math.floor(n / 1000) % 100) / 100 * 0.026
	local lilt = 0.035 + (math.floor(n / 100000) % 100) / 100 * 0.06
	local out, t, count, sinceStop = {}, 0, 0, 0
	local function add(at, id, rate, gain)
		local i = #out
		out[i + 1], out[i + 2], out[i + 3], out[i + 4] = at, id, rate, gain
	end
	text = Babble.spoken(text):lower():gsub("%d", function(d) return " " .. DIGIT[d] .. " " end)
	for word, stop in text:gmatch("([%a']+)([^%a']*)") do
		-- (a last e is silent, unless it's the only vowel there is)
		if #word > 3 and word:find("[aeiouy].*[^aeiouy]e$") then word = word:sub(1, -2) end
		local question = stop:find("?", 1, true)
		local from = 1
		while count < Babble.LONGEST do
			local a, b = word:find("[aeiouy]+", from)
			if not a then break end
			local lead = a > from and word:sub(from, from) or nil
			if lead and HISS[lead] then add(t, "say_s", pitch ^ 0.3, 0.5); t = t + 0.03
			elseif lead and TAP[lead] then add(t, "say_t", pitch ^ 0.3, 0.6); t = t + 0.014 end
			local vowel, last = word:sub(a, a), not word:find("[aeiouy]", b + 1)
			-- the voice wanders, sinks as the sentence goes on, and lifts at a question
			local wander = math.sin(count * 2.4 + n % 7) + 0.6 * math.sin(count * 5.3 + vowel:byte())
			local rate = pitch * (1 + lilt * wander) * (1.05 - 0.012 * math.min(10, sinceStop))
			if question and last then rate = rate * 1.22 end
			-- (the long words carry the weight, on their first syllable; the small
			-- ones between them are hurried past)
			local small = #word < 4
			add(t, "say_" .. VOWEL[vowel], rate, (small and 0.5 or from == 1 and 1 or 0.62) * (1 + 0.15 * math.sin(count * 1.7)))
			t = t + pace * (b > a and 1.2 or 1) * (small and 0.85 or 1) * (stop:find("[%.!?,;:]") and last and 1.3 or 1)
			count, sinceStop, from = count + 1, sinceStop + 1, b + 1
		end
		if stop:find("[%.!?;:]") then t = t + 0.2; sinceStop = 0
		elseif stop:find(",", 1, true) then t = t + 0.11
		else t = t + 0.03 end
	end
	if count > 0 then add(t, "say_end", 1, 0.8) end
	return out, t
end

return Babble
