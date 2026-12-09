--[[
	Station shares (B-065): the player can buy a share of a station and is
	paid dividends out of the station's own account (src/accounts.lua).

	Every station that keeps its own account is split into Shares.TOTAL
	shares. Faction-run stations (A.factionRun) aren't for sale. A share
	is priced at the station's book value: its balance over the total,
	never under Shares.minPrice. Buying pays the station; selling takes
	the price back out of its account.

	Once a game day (Shares.tick, from the A-Life update) a station pays
	out Shares.payout of what its balance gained over the day, split by
	share. Only real gains pay: a station losing money pays nothing, and
	a dividend never comes from the subsidy that keeps accounts afloat.

	  u.shares = { [station key] = { held = n, paidTo = clock, mark = balance,
	                                 paid = lifetime dividends, cost = paid in } }
]]
local L = require("src.locations")
local A = require("src.accounts")
local Shares = { TOTAL = 100, minPrice = 500, payout = 0.5, DAY = 86400 }

local function key(st) return L.canonical(type(st) == "table" and (st.key or st.locationId) or st) end
function Shares.state(u) u.shares = u.shares or {}; return u.shares end
function Shares.get(u, st) return u.shares and u.shares[key(st)] end
function Shares.held(u, st) local h = Shares.get(u, st); return h and h.held or 0 end

function Shares.forSale(st)
	local k = key(st)
	local place = L.byId[k]
	return place ~= nil and place.kind == "station" and not A.factionRun(k)
end
function Shares.price(u, st)
	return math.max(Shares.minPrice, math.floor(A.balance(u, key(st)) / Shares.TOTAL + 0.5))
end

function Shares.buy(u, st, n)
	local k = key(st)
	n = math.floor(n or 1)
	if not Shares.forSale(k) then return false, "This station's shares aren't for sale" end
	if n < 1 or Shares.held(u, k) + n > Shares.TOTAL then return false, "Not that many shares left" end
	local cost = Shares.price(u, k) * n
	if (u.credits or 0) < cost then return false, "Not enough credits" end
	u.credits = u.credits - cost
	A.receive(u, k, cost, "sold", "shares")
	local s = Shares.state(u)
	local h = s[k]
	if not h then
		local clock = u.clock or 0
		h = { held = 0, paidTo = clock + Shares.DAY, mark = A.balance(u, k), paid = 0, cost = 0 }
		s[k] = h
	end
	h.held, h.cost = h.held + n, h.cost + cost
	return true, cost
end
function Shares.sell(u, st, n)
	local k = key(st)
	local h = Shares.get(u, k)
	n = math.floor(n or 1)
	if not h or n < 1 or n > h.held then return false, "You don't hold that many" end
	local back = A.pay(u, k, Shares.price(u, k) * n, "bought", "shares")
	u.credits = (u.credits or 0) + back
	h.held = h.held - n
	if h.held <= 0 then Shares.state(u)[k] = nil end
	return true, back
end

-- Daily dividends. Returns the total paid this call.
function Shares.tick(u)
	local clock = u.clock
	if not clock or not u.shares then return 0 end
	local keys = {}
	for k in pairs(u.shares) do keys[#keys + 1] = k end
	table.sort(keys)
	local total = 0
	for _, k in ipairs(keys) do
		local h = u.shares[k]
		while h.paidTo <= clock do
			h.paidTo = h.paidTo + Shares.DAY
			local bal = A.balance(u, k)
			local gain = bal - (h.mark or bal)
			local div = gain > 0 and math.floor(gain * Shares.payout * h.held / Shares.TOTAL) or 0
			if div > 0 and A.reserve(u, k, div) then
				require("src.economy").ledger(u, k, "bought", div, "dividend")
				u.credits = (u.credits or 0) + div
				h.paid, total = h.paid + div, total + div
			end
			h.mark = A.balance(u, k)
		end
	end
	return total
end

return Shares
