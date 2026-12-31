--[[
	The Station window (docked): the place itself, one pane at a time.

	  overview   who runs it and what it's for, your standing with it and
	             what that opens, its funds, who lives here and where they
	             go, and what you have here
	  industry   its production lines and slots (src/ui/industry.lua)
	  supplies   food, water and shore leave (src/ui/services.lua)
	  stake      your share of it and any it's selling (src/ui/stall.lua)
	  clonebay   register to wake here (src/ui/clonebay.lua)

	Info.line and Info.role also give the short description under a
	station's name (the service bar, the full screens' header).
]]
local HUD, Station = require("src.hud"), require("src.ui.station")
local Kit = require("src.ui.kit")
local L = require("src.locations")
local Rep = require("src.reputation")
local Stall, StallView = require("src.stalls"), require("src.ui.stall")
local Hold = require("src.inventory.hold")
local text, inside = Kit.text, Kit.inside
local lg = love.graphics
local Info = { pane = "overview" }

-- What a station is for, by its most defining role.
function Info.role(st, id, place)
	local uses = place.uses or {}
	if uses.pirateBase then return "Pirate base" end
	if require("src.dark").isDarkNode(id) then return "Dark station" end
	local dealer = require("src.dealers").def(id)
	if uses.military or dealer and dealer.service then return "Military" end
	if place.hub then return "Logistics hub" end
	if place.customs then return "Customs house" end
	if place.residential then return "Residential" end
	if uses.fence then return "Dark station" end
	if require("src.ui.industry").has(st) then return "Industrial" end
	return "Trade station"
end

-- The name of the area a place is in ("Luna"), and its planet's system.
function Info.where(id)
	local Fields = require("src.fields")
	local place = L.byId[id]
	local F = place and Fields[place.area]
	local sys = require("src.quests").system(id)
	local S = sys and Fields[sys]
	return F and F.name, S and S.name
end
-- "Thule Prime (Luna, Earth)": a station with its location.
function Info.placed(id)
	local place = L.byId[id]
	if not place then return tostring(id) end
	local area, sys = Info.where(id)
	if area and sys and area ~= sys then return ("%s (%s, %s)"):format(place.name, area, sys) end
	-- (a cycler is its own place)
	return area and area ~= place.name and ("%s (%s)"):format(place.name, area) or place.name
end

-- Under the station's name: who runs it, what kind of place it is, the
-- system it's in, and how they regard you.
function Info.line(game, st)
	if st.sat then return "Satellite" end
	local id = L.canonical(st.key or st.locationId)
	local place = L.byId[id]
	if not place then return "" end
	local parts = {}
	-- aboard a cycler: whose it is, its loop, and where it is now
	if place.cycler then
		local Cyclers, Fields = require("src.cyclers"), require("src.fields")
		local cl, h = Cyclers.hullOf(place.area)
		local owner = Rep.FACTIONS[cl.def.owner]
		if owner then parts[#parts + 1] = owner.name end
		parts[#parts + 1] = "Cycler on the " .. cl.def.name
		local s = Cyclers.state(cl, h, game.universe.clock)
		parts[#parts + 1] = s.phase == "pass" and ("Passing " .. Fields[s.planet].name) or ("Riding to " .. Fields[cl.stops[s.to]].name)
		return table.concat(parts, "  \194\183  ")
	end
	local f = Rep.ofNode(id)
	if f and Rep.FACTIONS[f] then parts[#parts + 1] = Rep.FACTIONS[f].name end
	parts[#parts + 1] = Info.role(st, id, place)
	local _, sys = Info.where(id)
	if sys then parts[#parts + 1] = sys .. " system" end
	parts[#parts + 1] = "Standing: " .. Rep.tierName(Rep.stationAttitude(game.universe, id))
	return table.concat(parts, "  \194\183  ")
end

function Info.station(game)
	local p = game.player
	local st = game.state == "docked" and p and p.dockState and p.dockState.station
	return st or nil
end
function Info.offered(game)
	local st = Info.station(game)
	return st ~= nil and not st.sat
end

local PANES = { { id = "overview", label = "Overview" }, { id = "industry", label = "Industry" }, { id = "supplies", label = "Supplies" },
	{ id = "stake", label = "Ownership" }, { id = "clonebay", label = "Clone bay" } }
function Info.panes(game)
	local st = Info.station(game)
	local x, y, w = Station.body()
	local out = {}
	for _, p in ipairs(PANES) do
		if (p.id ~= "industry" or require("src.ui.industry").has(st)) and (p.id ~= "clonebay" or require("src.ui.clonebay").offered(game)) then
			out[#out + 1] = { id = p.id, label = p.label, y = y, h = 26 }
		end
	end
	local step, on = math.min(116, math.floor(w / math.max(1, #out))), false
	for i, p in ipairs(out) do p.x, p.w = x + (i - 1) * step, step - 6; on = on or p.id == Info.pane end
	if not on then Info.pane = "overview" end
	return out
end

local function overview(game, st, x, y, w)
	local u, top = game.universe, y
	local id = L.canonical(st.key or st.locationId)
	local place = L.byId[id] or {}
	local card, bar, GOLD, GOOD = StallView.card, StallView.bar, StallView.GOLD, StallView.GOOD
	-- who runs it
	local faction = Rep.FACTIONS[Rep.ofNode(id, u) or ""]
	local area, sys = Info.where(id)
	card(x, y, w, 112, "THIS STATION")
	text(x + 14, y + 36, w - 28, Info.placed(id), 16)
	text(x + 14, y + 60, w - 28, place.cycler and Info.line(game, st) or ("%s, run by %s"):format(Info.role(st, id, place), faction and faction.name or "nobody in particular"), 13, HUD.DIM)
	text(x + 14, y + 82, w - 28, Station.funds(game), 13, HUD.DIM)
	y = y + 122
	-- how they see you, with the line stalls open at marked
	local att = Rep.stationAttitude(u, id)
	card(x, y, w, 104, "YOUR STANDING HERE")
	text(x + 14, y + 36, w - 28, ("%s (%d)"):format(Rep.tierName(att), math.floor(att)), 15)
	local bx, by, bw = x + 14, y + 62, w - 28
	bar(bx, by, bw, 10, (att + 100) / 200, att >= Stall.minRep and GOOD or HUD.WARN)
	lg.setColor(GOLD); lg.rectangle("fill", bx + (Stall.minRep + 100) / 200 * bw - 1, by - 3, 2, 16)
	text(x + 14, y + 80, w - 28, att >= Stall.minRep and "Friendly enough to rent a market stall here" or "Market stalls open at Friendly", 12, att >= Stall.minRep and GOOD or HUD.DIM)
	y = y + 114
	-- what you have here
	local held, kinds = 0, 0
	for _, n in pairs(Hold.totals(game:stationStorage(st))) do held = held + n; kinds = kinds + 1 end
	local ships = #game:hangar(st)
	local home = u.home and L.canonical(u.home.key or "") == id
	card(x, y, w, 84, "YOURS HERE")
	text(x + 14, y + 36, w - 28, ("%d ship%s parked  \194\183  %d item%s in storage (%d kinds)"):format(ships, ships == 1 and "" or "s", held, held == 1 and "" or "s", kinds), 13)
	text(x + 14, y + 58, w - 28, home and "Your home: the last station you docked at" or "Not your home yet", 12, HUD.DIM)
	y = y + 94
	-- the people who live here
	local P = require("src.passengers")
	local c = P.config(id)
	if c then
		local lines = { ("Population about %d, home to %d of %d ships"):format(c.population or 0, #P.residents(u, id), c.homes or 0) }
		local dest = {}
		for _, route in ipairs(c.routes or {}) do
			dest[#dest + 1] = (L.byId[route.to] and L.byId[route.to].name or route.to) .. (route.kind == "work" and " (work)" or " (visit)")
		end
		if #dest > 0 then lines[#lines + 1] = "Passengers travel to " .. table.concat(dest, ", ") end
		local open, free = P.offers(u, function(o) return o.home == id end), 0
		for _, o in ipairs(open) do if o.state == "available" then free = free + 1 end end
		lines[#lines + 1] = ("%d passenger contracts out (at most %d), %d open: find them in Jobs, under Freight"):format(#open, P.cap(id), free)
		local f, h = HUD.font(13), 36
		for _, l in ipairs(lines) do local _, wrapped = f:getWrap(l, w - 28); h = h + #wrapped * 18 + 4 end
		card(x, y, w, h + 6, "RESIDENTS")
		local ly = y + 36
		for _, l in ipairs(lines) do
			text(x + 14, ly, w - 28, l, 13)
			local _, wrapped = f:getWrap(l, w - 28)
			ly = ly + #wrapped * 18 + 4
		end
		y = y + h + 16
	end
	return y - top
end

function Info.draw(game)
	local st = Info.station(game)
	if not st then return end
	local x, y, w, h = Station.body()
	local mx, my = Kit.mouse()
	lg.setFont(HUD.font(13))
	for _, p in ipairs(Info.panes(game)) do Station.button(p, p.label, Info.pane == p.id) end
	y, h = y + 36, h - 36
	if Info.pane == "overview" then return 36 + overview(game, st, x, y, w) end
	if Info.pane == "industry" then require("src.ui.industry").draw(game, mx, my, x, y, w, h) return end
	if Info.pane == "supplies" then return 36 + (require("src.ui.services").draw(game, mx, my, x, y, w, h) or 0) end
	return 36 + (Info.sub(function()
		if Info.pane == "stake" then
			StallView.pane = "stake"
			StallView.draw(game)
			return 380 + (StallView.layout(game).extra or 0)
		end
		require("src.ui.clonebay").draw(game, mx, my)
		return 200
	end) or 0)
end

-- The body under the pane buttons, for views that ask Station for theirs.
function Info.sub(f)
	local v = Station.view
	local x, y, w, h = Station.body()
	Station.view = { x = x, y = y + 36, w = w, h = h - 36 }
	local r = f()
	Station.view = v
	return r
end

function Info.press(game, mx, my, button)
	for _, p in ipairs(Info.panes(game)) do
		if button == 1 and inside(p, mx, my) then Info.pane = p.id; return true end
	end
	if Info.pane == "industry" then
		if button == 1 then require("src.ui.industry").mousepressed(game, mx, my) end
	elseif Info.pane == "stake" then
		Info.sub(function() StallView.pane = "stake"; StallView.mousepressed(game, mx, my, button) end)
	elseif Info.pane == "clonebay" then
		local act
		Info.sub(function() act = require("src.ui.clonebay").mousepressed(game, mx, my, button) end)
		if act and act.register then
			game.universe.cloneRegistration = act.register
			game:toast("CLONE REGISTERED AT " .. L.get(act.register).name:upper(), 2)
		end
	end
	return true
end

function Info.wheel(game, dy)
	if Info.pane ~= "industry" then return false end
	require("src.ui.industry").wheelmoved(game, dy)
	return true
end

return Info
