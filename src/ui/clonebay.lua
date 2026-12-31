--[[
	The Clone bay pane of the Station window, at stations with a clone bay
	(src/clones.lua). Shows whether you are registered here, the fee, the
	bay's cell stock and the pilots waiting in it, with a button to
	register: you then wake here when you die, wherever you last docked.

	This only draws and reports clicks; src/ui/station_info.lua owns the pane.
]]
local HUD = require("src.hud")
local Station = require("src.ui.station")
local Sheet = require("src.ui.shipsheet")
local L = require("src.locations")
local T = require("src.tuning")
local text = require("src.ui.kit").text
local inRect = require("src.ui.kit").inside

local View = {}
local PAD = 14

local function key(game)
	local p = game.player
	local st = game.state == "docked" and p and p.dockState and p.dockState.station
	return st and not st.sat and L.canonical(st.locationId or st.key) or nil
end

function View.offered(game)
	return require("src.clones").hasBay(key(game))
end

local function button()
	local x, y, w = Station.body()
	return { x = x + w - PAD - 240, y = y + PAD + 6, w = 240, h = 34 }
end

function View.draw(game, mx, my)
	local k = key(game)
	if not k then return end
	local u = game.universe
	local Clones = require("src.clones")
	local x, y, w, h = Station.body()
	Station.panel(x, y, w, h)
	local registered = u.cloneRegistration == k
	text(x + PAD, y + PAD, w - PAD * 2, "CLONE BAY", 13, HUD.DIM)
	text(x + PAD, y + PAD + 20, w - PAD * 2 - 260,
		registered and "You are registered here." or "You are not registered here.", 20)
	local where = u.cloneRegistration and L.byId[u.cloneRegistration]
	local now = registered and "You wake here when you lose your ship."
		or where and ("You wake at %s when you lose your ship."):format(where.name)
		or "You wake at the nearest clone bay to the last station you docked at."
	text(x + PAD, y + PAD + 48, w - PAD * 2, now, 14, HUD.DIM)
	local b = button()
	Sheet.button(b, registered and "Registered" or "Register here", inRect(b, mx or 0, my or 0), Sheet.GREEN, not registered)
	local stock = require("src.stockpile").available(u, k, Clones.item)
	local waiting = 0
	for _, c in pairs(u.cloneBay or {}) do if c.bay == k then waiting = waiting + 1 end end
	local cy = y + PAD + 90
	text(x + PAD, cy, w - PAD * 2, ("Revival fee: %s, paid when you wake"):format(HUD.credits(T.cloneFee)), 15)
	text(x + PAD, cy + 26, w - PAD * 2, ("Cell stock on hand: %d (one per revival)"):format(stock), 15)
	text(x + PAD, cy + 52, w - PAD * 2, waiting == 1 and "1 pilot waiting for a ship" or ("%d pilots waiting for a ship"):format(waiting), 15)
end

-- What a click asks for: { register = station id } or nil.
function View.mousepressed(game, mx, my, button_)
	if button_ ~= 1 then return nil end
	local k = key(game)
	if k and inRect(button(), mx, my) and game.universe.cloneRegistration ~= k then return { register = k } end
end

return View
