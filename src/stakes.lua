--[[
	Station stakes (B-065): the player buys a percentage of a station for a
	large sum. Its perks there are in proportion to the stake:
	  - your market stall's rent drops by your share (src/stalls.lua)
	  - your share of the station's interior hangar cells and of its
	    outside berths is yours rent-free; ships past that pay berth
	    rent (src/berth_rent.lua)
	  - a daily dividend: your share of Stakes.payout of what the station's
	    account gained that day (a station losing money pays nothing)

	Stakes are only for sale when a station offers them. A station offers
	one when it needs money: its account (src/accounts.lua) has run down
	below T.stakeOfferBelow, so the sale pays its debts. Quests and events
	can put up an offer anywhere with Stakes.offer. Faction-run stations
	(A.factionRun) never sell.

	Strategic stations (any industry, or homes) sell at most
	T.stakePublicCap of themselves, cost more and, being busy, pay more:
	their faction won't let the player decide what they make. A station
	with neither (a freeport) can be bought outright; a data field
	place.stakeCap overrides the rule for one station. Cyclers never sell.

	  u.stakes = { [station key] = { held = 0..1, paidTo, mark, paid, cost } }
	  u.stakeOffers = { [station key] = { share, price, reason, expires } }
]]
local L = require("src.locations")
local A = require("src.accounts")
local T = require("src.tuning")
local Stakes = { DAY = 86400 }

local function key(st) return L.canonical(type(st) == "table" and (st.key or st.locationId) or st) end
function Stakes.state(u) u.stakes = u.stakes or {}; return u.stakes end
function Stakes.offers(u) u.stakeOffers = u.stakeOffers or {}; return u.stakeOffers end
function Stakes.get(u, st) return u.stakes and u.stakes[key(st)] end
function Stakes.held(u, st) local h = Stakes.get(u, st); return h and h.held or 0 end
-- The station's own parking: its interior hangar's cells and its outside
-- berths (its design, data/stations/).
function Stakes.space(st)
	local ok, def = pcall(L.stationDefinition, key(st))
	if not ok or not def then return 0, 0 end
	local w = def.hangar and def.hangar.w or T.hangarW
	local h = def.hangar and def.hangar.h or T.hangarH
	return w * h, #(def.berths or {})
end
-- What you may park here rent-free: your share of its hangar cells and of
-- its outside berths, to the nearest whole one. Returns cells, berths, and the
-- station's totals.
function Stakes.allowance(u, st)
	local held = Stakes.held(u, st)
	local cells, berths = Stakes.space(st)
	return math.floor(held * cells + 0.5), math.floor(held * berths + 0.5), cells, berths
end
-- The whole station: only then may you decide what it makes (industry is
-- set by its sole owner). Only a station with no industry and no homes can
-- get here; its faction stays its flag (Rep.ofNode).
function Stakes.ownsAll(u, st) return Stakes.held(u, st) >= 0.995 end
function Stakes.offerAt(u, st) return u.stakeOffers and u.stakeOffers[key(st)] end

function Stakes.forSale(st)
	local k = key(st)
	local place = L.byId[k]
	return place ~= nil and place.kind == "station" and not place.cycler and not A.factionRun(k)
end
-- Strategic: the station makes something (any facility with output) or
-- has homes. Its faction won't let it go: at most T.stakePublicCap. A
-- station with neither, a freeport or a bare trading post, sells outright.
function Stakes.strategic(st)
	local place = L.byId[key(st)]
	if not place then return false end
	-- a minor station is small whatever it holds: it sells whole
	if place.size == "minor" then return false end
	-- a few hundred homes (Charterhouse) don't make a station strategic
	if place.residential ~= nil and (place.residential.population or 0) >= T.stakeStrategicHomes then return true end
	for _, f in pairs(place.facilities or {}) do
		if (f.capacity or 0) > 0 then return true end
	end
	return false
end
Stakes.public = Stakes.strategic
-- The most of this station anyone outside its owners may hold.
function Stakes.cap(st)
	local place = L.byId[key(st)]
	if place and place.stakeCap then return place.stakeCap end
	return Stakes.strategic(st) and T.stakePublicCap or 1
end
-- What a whole percent costs here.
function Stakes.pricePerPercent(st)
	return Stakes.public(st) and T.stakePercentPublic or T.stakePercentPrivate
end

-- Put up a stake: share (0..1) for price, until expires. Quests call
-- this for their own events; Stakes.tick calls it for stations in debt.
-- Clamped to what the station can still sell.
function Stakes.offer(u, st, share, reason, price, expires)
	local k = key(st)
	if not Stakes.forSale(k) then return nil end
	share = math.min(share, Stakes.cap(k) - Stakes.held(u, k))
	if share < 0.01 then return nil end
	share = math.floor(share * 100) / 100
	local o = { share = share, price = price or math.floor(share * 100 * Stakes.pricePerPercent(k)),
		reason = reason or "raising money", expires = expires or (u.clock or 0) + T.stakeOfferDays * Stakes.DAY }
	Stakes.offers(u)[k] = o
	return o
end

function Stakes.canBuy(u, st)
	local o = Stakes.offerAt(u, st)
	if not o then return false, "This station isn't selling a stake" end
	if (u.credits or 0) < o.price then return false, "Not enough credits" end
	return true
end
function Stakes.buy(u, st)
	local k = key(st)
	local ok, why = Stakes.canBuy(u, k)
	if not ok then return false, why end
	local o = Stakes.offerAt(u, k)
	u.credits = u.credits - o.price
	-- (the money goes into the station's account: that's what it sold for)
	A.receive(u, k, o.price, "sold", "stake")
	local h = Stakes.state(u)[k]
	if not h then
		h = { held = 0, paidTo = (u.clock or 0) + Stakes.DAY, paid = 0, cost = 0 }
		Stakes.state(u)[k] = h
	end
	h.held, h.cost = h.held + o.share, h.cost + o.price
	h.mark = A.balance(u, k)
	Stakes.offers(u)[k] = nil
	return true, o
end

-- Daily: dividends, expired offers off, and stations in debt offer a stake.
function Stakes.tick(u)
	local clock = u.clock
	if not clock then return end
	if clock < (u.stakesNext or 0) then return end
	u.stakesNext = clock + 3600
	local keys = {}
	for k in pairs(u.stakes or {}) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local h = u.stakes[k]
		while h.paidTo <= clock do
			h.paidTo = h.paidTo + Stakes.DAY
			local bal = A.balance(u, k)
			local gain = bal - (h.mark or bal)
			local div = gain > 0 and math.floor(gain * T.stakePayout * h.held) or 0
			if div > 0 and A.reserve(u, k, div) then
				require("src.economy").ledger(u, k, "bought", div, "dividend")
				u.credits = (u.credits or 0) + div
				h.paid = h.paid + div
			end
			h.mark = A.balance(u, k)
		end
	end
	local offers = Stakes.offers(u)
	for k, o in pairs(offers) do if clock >= o.expires then offers[k] = nil end end
	local all = {}
	for id, place in pairs(L.byId) do if place.kind == "station" and not place.accessOf then all[#all + 1] = id end end
	table.sort(all)
	for _, k in ipairs(all) do
		if not offers[k] and Stakes.forSale(k) and (u.accounts or {})[A.of(k)]
			and A.balance(u, k) < T.stakeOfferBelow then
			Stakes.offer(u, k, T.stakeOfferShare, "paying its debts")
		end
	end
end

return Stakes
