--[[
	Everything on screen that isn't the world, the HUD or a menu: which
	windows there are (src/ui/windows.lua draws and moves them), the station
	screens, and who gets each click and key. main.lua sends input here once
	the pause menu, editor and map have had theirs.

	Docked, you're a parked ship with a free camera: drag to look around,
	wheel to zoom, click a ship or station to see who it is. The service bar
	above the hotbar opens the station's tabs, and it never moves or changes
	with what's open. Every tab is a window like any other: several at a
	time, a click brings one to the front, and its button opens it, brings it
	out from behind another, or closes it.

	Your own windows (inventory, jobs, business, squad, standing, news, messages,
	map) open anywhere, docked or flying. The ship follows the mouse and the
	guns fire while they're up, except with the pointer over one.

	Desk.TABS are the station's; a tab this station doesn't offer isn't
	shown. Windows marked station = true close when you undock, and the ones
	that were open come back at the next dock.
]]
local Game = require("src.game")
local HUD = require("src.hud")
local T = require("src.tuning")
local Kit = require("src.ui.kit")
local Station = require("src.ui.station")
local WM = require("src.ui.windows")
local Cargo = require("src.ui.cargo")
local Hangar = require("src.ui.hangar")
local Ships = require("src.ui.ships_desk")
local StallView = require("src.ui.stall")
local Info = require("src.ui.station_info")
local Captains = require("src.ui.captains")
local Cyclers = require("src.ui.cyclers")
local Contact = require("src.ui.contact")
local Jobs, News, Messages = require("src.ui.jobs"), require("src.ui.news"), require("src.ui.messages")
local Business, Standing = require("src.ui.business"), require("src.ui.reputation")
local CommsUI, Squad = require("src.ui.comms"), require("src.ui.squad")
local GateWarning, GateList = require("src.ui.gate_warning"), require("src.ui.gate_list")
local LocalMap = require("src.ui.localmap")
local Notify = require("src.notify")
local Hotbar = require("src.hotbar")
local inside = Kit.inside
local lg = love.graphics
local floor, max, min = math.floor, math.max, math.min

-- pane: which pane the market and the ships window are on.
local Desk = { pane = { market = "shops", ships = "hangar" } }
local look            -- the free camera's drag: { mx, my, x, y, moved }
local suspended = {}  -- station windows open at the last undock
local wasDocked = false

local function docked(game) return game.state == "docked" and game.player ~= nil and game.player.dockState ~= nil end
local function station(game) return docked(game) and game.player.dockState.station or nil end

-- The windows ------------------------------------------------------------------

-- Where windows open the first time: left, right, or the middle, clear of
-- the bars at the bottom.
local function low(sh, h) return max(8, min(floor(sh * 0.13), sh - h - 190)) end
local function left(k) return function(_, sh, _, h) return 16 + (k or 0) * 36, low(sh, h) + (k or 0) * 30 end end
local function right(k) return function(sw, sh, w, h) return sw - w - 16 - (k or 0) * 36, low(sh, h) + (k or 0) * 30 end end
local function middle(sw, sh, w, h) return (sw - w) / 2, max(8, (sh - h) / 2 - 40) end

local function alive(game) return game.player ~= nil and not game.player.dead end

-- The inventory: narrower in flight, where it's only your hold; docked, tall
-- enough for your hold over the station's storage. Wide screens have room
-- for your equipment too, with the whole market beside it.
local WIDE = 1812
local function inventoryW(sw) return sw >= WIDE and 754 or wasDocked and 494 or 620 end
WM.define("hold", { title = function(game) return "Inventory \194\183 " .. game.player.hull.name end, offered = alive,
	w = inventoryW, h = function(sh) return (wasDocked or Cargo.loot) and 860 or 470 end, minW = 300, minH = 200,
	place = function(_, sh, _, h) return 8, wasDocked and 8 or low(sh, h) end,
	draw = Cargo.drawInventory, press = Cargo.press, wheel = Cargo.wheel,
	onClose = function(game) Cargo.windowClosed(game, "hold") end })

local function view(id, title, V, def)
	def.title = title
	def.draw = def.draw or function(game) return V.draw(game) end
	def.press = def.press or V.press or V.mousepressed
	def.wheel = def.wheel or V.wheel
	WM.define(id, def)
end
-- (older views return nothing from their wheel: they always use it)
local function wheel(V) return function(game, dy) V.wheelmoved(game, dy); return true end end

view("jobs", "Jobs", Jobs, { w = 780, h = 520, minW = 560, minH = 260, place = left(1), wheel = wheel(Jobs) })
view("captains", "Captains", Captains, { w = 960, h = 540, minW = 640, minH = 300, place = middle, station = true,
	offered = function(game) return docked(game) and Captains.offered(game) end, wheel = function(game, dy) return Captains.wheelmoved(game, dy) end })
view("station", function(game) local st = station(game); return st and st.name or "Station" end, Info,
	{ w = 640, h = 520, minW = 480, minH = 260, place = middle, station = true, offered = Info.offered })
view("departures", function(game) local _, hull = Cyclers.where(game); return hull and "Stops ahead" or "Cycler departures" end, Cyclers,
	{ w = 840, h = 360, minW = 560, minH = 180, place = middle, station = true, offered = function(game) return docked(game) and Cyclers.offered(game) end })
view("news", "News", News, { w = 980, h = 500, minW = 620, minH = 260, place = left(3), wheel = wheel(News) })
view("business", "Business", Business, { w = 620, h = 560, minW = 440, minH = 240, place = right(1) })
view("squad", function(game) return ("Squad  (%d of %d)"):format(#require("src.squads").hires(game.universe), T.hireMax) end, Squad,
	{ w = 520, h = 330, minW = 420, minH = 180, place = right(), key = Squad.key })
view("standing", "Standing", Standing, { w = 760, h = 560, minW = 480, minH = 240, place = left(1),
	draw = function(game, c) return Standing.draw(game, { x = c.x, y = c.y - (WM.scroll.standing or 0), w = c.w }) end })
view("messages", "Messages", Messages, { w = 560, h = 440, minW = 360, minH = 200, place = left(2) })
view("map", "Local map", LocalMap, { w = 360, h = 360, minW = 200, minH = 200, place = function(sw, _, w) return sw - w - 16, 60 end,
	draw = function(game, c) LocalMap.drawSmall(game, c) end, press = function() end, wheel = function(_, dy) return LocalMap.wheelSmall(dy) end })
view("contact", Contact.title, Contact, { w = 480, h = 420, minW = 320, minH = 180, place = right(1), station = true,
	shown = function(game) if not docked(game) then Contact.entity = nil end return Contact.shown() end, onClose = function() Contact.entity = nil end })
-- (low and short in flight: it opens by itself, and mustn't hide your ship)
local function callClear() return wasDocked and WM.CLEAR or 128 end
view("call", CommsUI.title, CommsUI, { w = 760, h = function(sh) return sh < 900 and 240 or 340 end, clear = callClear, minW = 420, minH = 200, keepFocus = true, key = CommsUI.key,
	place = function(sw, sh, w, h) return max(354, (sw - w) / 2), sh - h - callClear() end,
	shown = CommsUI.isOpen, onClose = function(game) CommsUI.hide(game) end })
local function leaveGate(game) game:closeDriverMenu() end
view("gates", GateList.title, GateList, { w = 540, h = 340, minW = 360, minH = 160, place = middle, keepFocus = true, key = GateList.keypressed,
	press = GateList.mousepressed, shown = GateList.isOpen, onClose = leaveGate })
view("warning", GateWarning.title, GateWarning, { w = 580, h = 330, minW = 420, minH = 250, place = middle, keepFocus = true, key = GateWarning.keypressed,
	press = GateWarning.mousepressed, shown = GateWarning.isOpen, onClose = leaveGate })

-- The station's tabs -------------------------------------------------------------

-- In order: trade, ships and work first, then the people and the place.
Desk.TABS = { { id = "market", label = "Market" }, { id = "ships", label = "Ships" }, { id = "jobs", label = "Jobs" },
	 { id = "captains", label = "Captains" }, { id = "station", label = "Station" },
	{ id = "departures", label = "Departures" }, { id = "news", label = "News" } }
-- Your own windows, on the bar's second row (jobs and news are station tabs
-- while docked).
local OWN = { { id = "hold", label = "Inventory" }, { id = "jobs", label = "Jobs", flight = true }, { id = "business", label = "Business" },
	{ id = "squad", label = "Squad" }, { id = "standing", label = "Standing" }, { id = "news", label = "News", flight = true },
	{ id = "messages", label = "Messages" }, { id = "map", label = "Map" } }

-- The panes of the market or the ships window at this station.
function Desk.panes(game, id)
	local st = station(game)
	if not st then return {} end
	if id == "ships" then return Ships.panes(game, st) end
	local out = {}
	if Game.stationServices(st).market then out[#out + 1] = { id = "shops", label = "Shops" } end
	-- (a satellite has neither; a forward base of yours only takes orders)
	if not st.sat then out[#out + 1] = { id = "stall", label = "Your stall" } end
	if not st.sat or st.fob then out[#out + 1] = { id = "orders", label = "Order goods" } end
	return out
end

function Desk.tabs(game)
	local out = {}
	if not docked(game) then return out end
	for _, t in ipairs(Desk.TABS) do
		local ok
		ok = WM.offered(game, t.id)
		-- (a satellite posts no work of its own, but one of your guests' bases does)
		if t.id == "jobs" then local st = station(game); ok = not st.sat or st.fobGuest end
		if ok then out[#out + 1] = t end
	end
	return out
end

-- The pane showing, or the first this station has.
local function paneOf(game, id)
	local list = Desk.panes(game, id)
	for _, p in ipairs(list) do if p.id == Desk.pane[id] then return p.id, list end end
	Desk.pane[id] = list[1] and list[1].id
	return Desk.pane[id], list
end

-- Is the market up, on its shops? (Then your goods can go on its counter.)
local function atShops(game)
	Cargo.market = docked(game) and WM.isOpen("market") and paneOf(game, "market") == "shops"
	return Cargo.market
end

-- Open one of the station's tabs, on a certain pane if given. False if this
-- station doesn't have it (or something is in hand).
function Desk.setTab(game, id, pane)
	if Cargo.hand then return false end
	local tab
	for _, t in ipairs(Desk.tabs(game)) do if t.id == id then tab = t end end
	if not tab then return false end
	if pane then
		local has = false
		for _, p in ipairs(Desk.panes(game, id)) do if p.id == pane then has = true end end
		if not has then return false end
		Desk.pane[id] = pane
	end
	local fresh = not WM.isOpen(id)
	Cargo.menu, Cargo.shopOpen = nil, false
	if id == "ships" then Hangar.cancel() end
	-- (what you sell comes out of your inventory, so that opens too)
	if id == "market" and fresh and not WM.isOpen("hold") then WM.show(game, "hold") end
	WM.show(game, id)
	if id == "market" and atShops(game) and (fresh or pane) then Cargo.openMarket(game) end
	if id == "ships" and paneOf(game, id) == "hangar" then Hangar.focus(game) end
	return true
end

-- The service bar ------------------------------------------------------------------

local ROW, GAP = 26, 6
local function rowOf(items, font)
	local w = 0
	for _, t in ipairs(items) do t.w, t.h = font:getWidth(t.label) + 22, ROW; w = w + t.w + (w > 0 and GAP or 0) end
	return w
end

-- What's on the bar and where, or nil while it's away: docked it's always
-- there, in flight only while a window is open.
function Desk.bar(game)
	if not game.player or game.player.dead then return nil end
	local at = docked(game)
	if not at and #WM.open == 0 then return nil end
	local font = HUD.font(13)
	local rows = {}
	if at then
		local tabs = {}
		for _, t in ipairs(Desk.tabs(game)) do tabs[#tabs + 1] = { id = t.id, label = t.label, tab = true } end
		tabs[#tabs + 1] = { id = "undock", label = "Undock [E]", undock = true }
		rows[1] = tabs
	end
	local own = {}
	for _, t in ipairs(OWN) do if not (at and t.flight) then own[#own + 1] = { id = t.id, label = t.label } end end
	rows[#rows + 1] = own
	local w = 0
	for _, r in ipairs(rows) do r.w = rowOf(r, font); w = max(w, r.w) end
	local sw = lg.getWidth()
	w = min(sw - 16, w + 20)
	local h = (at and 26 or 0) + #rows * (ROW + GAP) + 10
	-- beside the status panel when there's room (it hides when there isn't)
	local x = floor((sw - w) / 2)
	local clear = true
	if x < 354 then
		if 354 + w <= sw - 8 then x = 354 else clear = false end
	end
	local B = { x = x, y = Hotbar.top() - 8 - h, w = w, h = h, items = {}, clear = clear, docked = at }
	local y = B.y + (at and 30 or 8)
	for _, r in ipairs(rows) do
		local ix = x + floor((w - r.w) / 2)
		for _, t in ipairs(r) do
			t.x, t.y = ix, y
			ix = ix + t.w + GAP
			B.items[#B.items + 1] = t
		end
		y = y + ROW + GAP
	end
	return B
end

local function drawBar(game)
	local B = Desk.bar(game)
	if not B then return end
	local mx, my = love.mouse.getPosition()
	if WM.at(mx, my) then mx, my = -1e5, -1e5 end
	Station.panel(B.x, B.y, B.w, B.h)
	if B.docked then
		local st = station(game)
		local credits = HUD.credits(game:credits())
		local cw = HUD.font(13):getWidth(credits)
		lg.setFont(HUD.font(15)); lg.setColor(HUD.INK); lg.print(st.name, B.x + 12, B.y + 7)
		local nw = HUD.font(15):getWidth(st.name) + 24
		lg.setFont(HUD.font(12)); lg.setColor(HUD.DIM)
		lg.print(Kit.fit(HUD.font(12), Info.line(game, st), max(0, B.w - nw - cw - 28)), B.x + nw, B.y + 9)
		lg.setFont(HUD.font(13)); lg.setColor(HUD.INK); lg.print(credits, B.x + B.w - cw - 12, B.y + 8)
	end
	lg.setFont(HUD.font(13))
	for _, t in ipairs(B.items) do
		Station.button(t, t.label, WM.isOpen(t.id) or inside(t, mx, my))
	end
end

local function pressBar(game, B, mx, my)
	for _, t in ipairs(B.items) do
		if inside(t, mx, my) then
			if t.undock then Desk.undock(game)
			elseif t.tab and not WM.isOpen(t.id) then Desk.setTab(game, t.id)
			else WM.press(game, t.id) end
			return
		end
	end
end

function Desk.undock(game)
	if Cargo.hand then return end
	Cargo.clearTrade(game)
	game:undock()
end

-- The market and the ships window --------------------------------------------------

local MARKET_HINT = {
	stall = { "Your market stall", "NPCs who dock here shop it alongside the house shelves. Your Business window has the sales from all of them." },
	orders = { "Buy orders", "NPC haulers bring goods to your storage or market stall." },
}

-- The panes as buttons in the title bar.
local function paneRects(game, id)
	local r = WM.headerRect(game, id)
	local out, x = {}, r.x
	for i, p in ipairs(Desk.panes(game, id)) do
		local w = HUD.font(13):getWidth(p.label) + 24
		out[i] = { id = p.id, label = p.label, x = x, y = r.y, w = w, h = r.h }
		x = x + w + 6
	end
	return out, { x = x + 10, y = r.y, w = r.x + r.w - x - 10, h = r.h }
end

local function paned(id, title, def)
	def.station = true
	def.title = title
	def.offered = function(game) return docked(game) and #Desk.panes(game, id) > 0 end
	def.header = function(game, _, on)
		local mx, my = love.mouse.getPosition()
		local now = paneOf(game, id)
		local rects, rest = paneRects(game, id)
		lg.setFont(HUD.font(13))
		for _, p in ipairs(rects) do Station.button(p, p.label, p.id == now or on and inside(p, mx, my)) end
		local s = Station.status
		if not s or rest.w < 60 then return end
		local font, small = HUD.font(13), HUD.font(12)
		local what = Kit.fit(font, s.title or "", rest.w)
		lg.setFont(font); lg.setColor(s.warn and HUD.WARN or HUD.INK); lg.print(what, rest.x, rest.y + 5)
		local dx = font:getWidth(what) + 16
		if rest.w - dx > 60 then
			lg.setFont(small); lg.setColor(HUD.DIM); lg.print(Kit.fit(small, s.details or "", rest.w - dx), rest.x + dx, rest.y + 6)
		end
	end
	def.headerPress = function(game, mx, my)
		for _, p in ipairs(paneRects(game, id)) do if inside(p, mx, my) then Desk.setTab(game, id, p.id) return true end end
	end
	WM.define(id, def)
end

-- Wide enough for the whole trade grid and shelf, when the screen leaves
-- that much beside the inventory.
paned("market", "Market", {
	w = function(sw) return min(1028, max(560, sw - inventoryW(sw) - 24)) end, h = 860, minW = 420, minH = 260,
	place = function(sw, _, w) return sw - w - 8, 8 end,
	onClose = function(game) Cargo.windowClosed(game, "market"); Cargo.market = false end,
	draw = function(game)
		local pane = paneOf(game, "market")
		if pane == "shops" then return Cargo.drawMarket(game) end
		StallView.pane = pane
		StallView.draw(game)
		Station.footer(MARKET_HINT[pane][1], MARKET_HINT[pane][2])
	end,
	press = function(game, mx, my, button, mods)
		local pane = paneOf(game, "market")
		if pane == "shops" then Cargo.press(game, mx, my, button, mods) return end
		StallView.pane = pane
		StallView.mousepressed(game, mx, my, button)
	end,
	wheel = function(game, dy, dx)
		local pane = paneOf(game, "market")
		if pane == "shops" then return Cargo.marketWheel(game, dy, dx) end
		StallView.pane = pane
		StallView.wheelmoved(game, dy)
		return true
	end,
})
paned("ships", "Ships", {
	w = 1160, h = 720, minW = 760, minH = 340, place = function(sw, _, w) return sw - w - 24, 40 end,
	onClose = function() Hangar.cancel() end,
	draw = function(game)
		local pane = paneOf(game, "ships")
		Ships.draw(game, pane, Kit.mouse())
		Station.footer(Ships.HINT[pane][1], Ships.HINT[pane][2])
	end,
	press = function(game, mx, my, button) Ships.press(game, paneOf(game, "ships"), mx, my, button) end,
	wheel = function(game, dy) Ships.wheel(game, paneOf(game, "ships"), dy) return true end,
	key = function(game, key) return paneOf(game, "ships") == "hangar" and Hangar.keypressed(game, key) end,
})
-- (src/ui/station.lua: where the market and ships views are when nothing is
-- being drawn or clicked)
Station.area = function()
	local id = StallView.pane == "deliveries" and WM.isOpen("ships") and "ships" or WM.isOpen("market") and "market" or "ships"
	local c = WM.content(id)
	return c.x, c.y - (WM.scroll[id] or 0), c.w, c.h
end

-- Who has the pointer ----------------------------------------------------------------

-- Is (mx, my) on any of this, rather than the world?
function Desk.over(game, mx, my)
	if WM.at(mx, my) then return true end
	local B = Desk.bar(game)
	if B and inside(B, mx, my) then return true end
	if WM.isOpen("hold") and Hotbar.slotAt(mx, my) then return true end
	local chip = CommsUI.chip(game)
	return chip ~= nil and inside(chip, mx, my)
end

-- Should the guns and the aim leave the mouse alone just now?
function Desk.blocksMouse(game)
	return WM.busy() or Cargo.hand ~= nil or Cargo.menu ~= nil or docked(game) or Desk.over(game, love.mouse.getPosition())
end

-- The arrow instead of the aim reticle.
function Desk.wantsCursor(game) return Desk.blocksMouse(game) end

-- Every frame ------------------------------------------------------------------------

function Desk.update(game, dt)
	local now = docked(game)
	if wasDocked and not now then
		-- undocked: the station's windows go, and come back at the next dock
		suspended = {}
		for _, id in ipairs(WM.open) do if WM.defs[id].station and not WM.defs[id].shown then suspended[#suspended + 1] = id end end
		game.freeCam, look = nil, nil
	elseif now and not wasDocked then
		for _, id in ipairs(suspended) do WM.show(game, id) end
		suspended = {}
		Desk.home(game)
	end
	wasDocked = now
	if now and not game.freeCam then Desk.home(game) end
	CommsUI.update(game)
	Cargo.update(game)
	WM.update(game)
	atShops(game)
	if now then
		if look and not (love.mouse.isDown(1) or love.mouse.isDown(3)) then look = nil end
		if look then Desk.mousemoved(game, love.mouse.getPosition()) end
		-- W A S D: nothing else for them to do while you're parked
		local k = love.keyboard.isDown
		if not Cargo.hand and not look then
			local step = T.dockPanSpeed * (dt or 0) / game.camera.zoom
			local dx = ((k("d") or k("right")) and 1 or 0) - ((k("a") or k("left")) and 1 or 0)
			local dy = ((k("s") or k("down")) and 1 or 0) - ((k("w") or k("up")) and 1 or 0)
			if dx ~= 0 or dy ~= 0 then Desk.lookBy(game, dx * step, dy * step) end
		end
	end
end

-- Look back at your own ship.
function Desk.home(game) game.freeCam = { x = 0, y = 0 } end

function Desk.lookBy(game, dx, dy)
	local c = game.freeCam
	if not c then return end
	local x, y = c.x + dx, c.y + dy
	local d = math.sqrt(x * x + y * y)
	if d > T.dockPan then x, y = x * T.dockPan / d, y * T.dockPan / d end
	-- (straight away, not eased like following a ship: it's under your hand)
	game.camera.x, game.camera.y = game.camera.x + x - c.x, game.camera.y + y - c.y
	c.x, c.y = x, y
end

function Desk.draw(game)
	drawBar(game)
	CommsUI.drawChip(game)
	WM.draw(game)
	News.drawTip()
	Cargo.drawTop(game)
end

-- What the HUD should know (src/hud.lua).
function Desk.hud(game)
	local B = Desk.bar(game)
	local hide = B ~= nil and not B.clear
	return { over = Desk.blocksMouse(game), hideStatus = hide, notifyBottom = hide and B.y or nil }
end

-- Input --------------------------------------------------------------------------------

-- True if the press was for the screen, not the world.
function Desk.mousepressed(game, mx, my, button, mods)
	if not game.player then return false end
	-- (a carried stack: only letting go of it matters)
	if Cargo.hand then WM.take(button) return true end
	WM.sync(game)
	-- (the open list of shops takes any click, wherever it lands)
	if Cargo.shopOpen then WM.take(button); Cargo.press(game, mx, my, button) return true end
	if Cargo.menuPressed(game, mx, my, button) then WM.take(button) return true end
	if WM.mousepressed(game, mx, my, button, mods) then return true end
	local B = Desk.bar(game)
	if B and inside(B, mx, my) then
		WM.take(button)
		if button == 1 then pressBar(game, B, mx, my) end
		return true
	end
	local chip = CommsUI.chip(game)
	if chip and inside(chip, mx, my) then
		WM.take(button)
		if button == 1 then CommsUI.pressChip(game) end
		return true
	end
	-- right-click a hotbar slot to clear it, while your hold is open
	local slot = WM.isOpen("hold") and Hotbar.slotAt(mx, my)
	if slot then
		WM.take(button)
		if button == 2 then Hotbar.clear(game.player, slot) end
		return true
	end
	-- (a notification takes the click, but not the aim: it sits in view of a fight)
	if button == 1 and Notify.at(mx, my) then
		WM.take(button)
		WM.show(game, "messages")
		return true
	end
	if docked(game) then
		WM.take(button)
		if button == 1 or button == 3 then look = { mx = mx, my = my, moved = false, click = button == 1 } end
		return true
	end
	return false
end

function Desk.mousemoved(game, mx, my)
	if not look then return end
	local dx, dy = mx - look.mx, my - look.my
	if not look.moved and dx * dx + dy * dy < 25 then return end
	look.moved = true
	look.mx, look.my = mx, my
	Desk.lookBy(game, -dx / game.camera.zoom, -dy / game.camera.zoom)
end

function Desk.mousereleased(game, mx, my, button)
	if look then
		local was = look
		look = nil
		if was.click and not was.moved and docked(game) then
			Contact.entity = Contact.pick(game, game.camera:toWorld(mx, my)) or nil
			if Contact.entity then WM.show(game, "contact") end
		end
	end
	WM.mousereleased(mx, my, button)
	if button == 1 and WM.isOpen("ships") and Desk.pane.ships == "hangar" and docked(game) then
		WM.view("ships", function() Hangar.mousereleased(game, mx, my) end)
	end
	return Cargo.mousereleased(game, mx, my, button)
end

function Desk.wheelmoved(game, dy, dx)
	local mx, my = love.mouse.getPosition()
	return WM.wheelmoved(game, mx, my, dy, dx)
end

function Desk.keypressed(game, key)
	if not game.player or game.player.dead then return false end
	WM.sync(game)
	if Cargo.keypressed(game, key) then return true end
	if key == "tab" then
		if not Cargo.hand then WM.press(game, "hold") end
		return true
	end
	if WM.keypressed(game, key) then return true end
	if CommsUI.keypressed(game, key) then return true end
	if key == "v" then WM.toggle(game, "squad") return true end
	if key == "home" and docked(game) then Desk.home(game) return true end
	if key == "m" and love.keyboard.isDown("lshift", "rshift") then WM.toggle(game, "map") return true end
	return false
end

return Desk
