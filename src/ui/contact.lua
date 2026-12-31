--[[
	The Contact window: whoever you clicked while docked. A captain shows as
	in the Captains window (with Talk, when they're docked here too); any
	other ship, a station or a satellite gets its few lines of who and what.
]]
local HUD, Station = require("src.hud"), require("src.ui.station")
local Kit = require("src.ui.kit")
local Chat = require("src.npc_chat")
local text = Kit.text
local View = { entity = nil }

local function gone(e) return not e or e.dead or e.removed or not e.body or e.body:isDestroyed() end
function View.shown() if gone(View.entity) then View.entity = nil end return View.entity ~= nil end

-- The ship, station or satellite nearest a point in the world, if one is there.
function View.pick(game, wx, wy)
	local best, bd
	for _, e in ipairs(game.entities) do
		if not gone(e) and e ~= game.player and (e.kind == "ship" or e.kind == "station" or e.sat) then
			local x, y = e.body:getPosition()
			local r = (e.radius or e.halfLength or 60) + 12 / game.camera.zoom
			local d = (x - wx) ^ 2 + (y - wy) ^ 2
			-- (a ship on a station's berth is in front of the station)
			local score = d + (e.kind == "station" and 1e12 or 0)
			if d < r * r and (not bd or score < bd) then best, bd = e, score end
		end
	end
	return best
end

-- The captain aboard, as Chat.station lists them, and whether you can talk.
local function captain(game, e)
	local r = Chat.record(game, e)
	if not r or not r.ship then return nil end
	for _, c in ipairs(Chat.station(game)) do if c.record == r then return c, true end end
	return { record = r, entity = e, hired = Chat.isHired(game, r), attitude = Chat.attitude(game, r) }, false
end

function View.title(game)
	local e = View.entity
	if not e then return "Contact" end
	local r = e.kind == "ship" and Chat.record(game, e)
	return r and require("src.origins").display(r) or e.name or e.hull and e.hull.name or "Contact"
end

function View.draw(game)
	local e = View.entity
	if gone(e) then return end
	local x, y, w, h = Station.body()
	local Captains = require("src.ui.captains")
	View.talkRect = nil
	if e.kind == "ship" then
		local c, here = captain(game, e)
		if c then
			-- (the Captains window keeps its own button)
			local theirs = Captains.talkRect
			Captains.talkRect = nil
			Captains.profile(game, c, { x = x, y = y, w = w, h = h }, here)
			View.talkRect, Captains.talkRect = Captains.talkRect, theirs
			return
		end
		text(x, y, w, e.hull and e.hull.name or "Ship", 18)
		text(x, y + 28, w, require("src.comms").factionName(game, e), 13, HUD.DIM)
		text(x, y + 50, w, e.unpiloted and "Unmanned" or "They aren't answering calls.", 13, HUD.DIM)
		return
	end
	if e.sat then
		local r = require("src.satellites").get(game.universe, e.sat) or {}
		text(x, y, w, r.name or e.name or "Satellite", 18)
		text(x, y + 28, w, r.owner == "player" and "Yours" or "Satellite", 13, HUD.DIM)
		return
	end
	local Info = require("src.ui.station_info")
	local id = require("src.locations").canonical(e.key or e.locationId)
	text(x, y, w, Info.placed(id), 18)
	text(x, y + 28, w, Info.line(game, e), 13, HUD.DIM)
	local names, have = {}, require("src.game").stationServices(e)
	for _, s in ipairs({ { "market", "market" }, { "repair", "repairs" }, { "hangar", "hangar" }, { "shipyard", "shipyard" } }) do
		if have[s[1]] then names[#names + 1] = s[2] end
	end
	text(x, y + 70, w, #names > 0 and "Services: " .. table.concat(names, ", ") or "No services", 13)
	return 100
end

function View.press(game, mx, my, button)
	local e = View.entity
	local Captains = require("src.ui.captains")
	if button == 1 and View.talkRect and Kit.inside(View.talkRect, mx, my) then
		local c, here = captain(game, e)
		if c and here then Captains.talk(game, c) end
	end
end

return View
