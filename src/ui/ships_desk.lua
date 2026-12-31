--[[
	The ships window (docked: src/ui/desk.lua), one pane at a
	time: the hangar, repairs, the shipyard, ordering a ship delivered here,
	and the moorings at one of your forward bases. The panes only draw and
	report what a click asked for; this does it.
]]
local Game = require("src.game")
local HUD = require("src.hud")
local Dealers = require("src.dealers")
local Hangar = require("src.ui.hangar")
local Shipyard = require("src.ui.shipyard")
local Repair = require("src.ui.repair")
local FobView = require("src.ui.fob")
local StallView = require("src.ui.stall")
local Cargo = require("src.ui.cargo")

local Ships = {}

-- The panes this station has, in order.
function Ships.panes(game, st)
	local have, out = Game.stationServices(st), {}
	local dealer = Dealers.def(st)
	local function add(id, label, on) if on then out[#out + 1] = { id = id, label = label } end end
	add("hangar", "Hangar", have.hangar)
	add("repair", "Repair", have.repair)
	add("moorings", "Moorings", FobView.has(st))
	add("shipyard", "Shipyard", dealer and dealer.assembly and not dealer.service and Dealers.buildsShips(st))
	add("deliveries", "Order a ship", not st.sat or st.fob)
	return out
end

-- The line beside the panes, by pane: a title, and a dimmer half after it.
Ships.HINT = {
	hangar = { "Drag a ship to another spot in the bay or onto a free berth outside.", "Click selects  \194\183  R rotates while dragging  \194\183  Double-click flies  \194\183  Mouse wheel scrolls berths" },
	repair = { "Repairs restore armor at this station's rate per point.", "Short on credits? Repair fixes as much as you can pay for." },
	moorings = { "Your forward base moors up to two spare hulls.", "Fly swaps you into one  \194\183  a carrier can moor or take aboard the ship on its berth" },
	shipyard = { "Order a new hull, built here to order.", "Pick a paint before you pay  \194\183  Collect it from the hangar when it's done" },
	deliveries = { "Ship deliveries", "Select a ship to review its fit and quote. An NPC carrier brings it here." },
}

function Ships.draw(game, pane, mx, my)
	if pane == "hangar" then Hangar.draw(game, mx, my)
	elseif pane == "repair" then Repair.draw(game, mx, my)
	elseif pane == "moorings" then FobView.draw(game, mx, my)
	elseif pane == "shipyard" then Shipyard.draw(game, mx, my)
	else StallView.pane = "deliveries"; StallView.draw(game) end
end

local function hangarPressed(game, mx, my, button)
	local act = Hangar.mousepressed(game, mx, my, button)
	if act and act.fly then
		Cargo.other = nil
		game:flyFromHangar(act.fly)
	elseif act and act.cargo ~= nil then
		-- its hold, in your inventory's other half
		if act.cargo then Cargo.other, Cargo.half = act.cargo, "parked" else Cargo.equipment = true end
		require("src.ui.windows").show(game, "hold")
	elseif act and act.sell then
		local st = game.player.dockState.station
		local rec = game:hangar(st)[act.sell]
		local paid, why = game:sellShip(st, act.sell)
		if paid then
			if Cargo.other == rec then Cargo.other = nil end
			game:toast(("SOLD FOR %d CR"):format(paid), 1.4)
		else game:toast(why, 1.4) end
   elseif act and act.buy then
    local st=game.player.dockState.station
    local rec,why=game:buyShip(st,act.buy,{tradeIn=act.tradeIn})
    if rec then
     if act.tradeIn and Cargo.other==act.tradeIn then Cargo.other=nil end
     Hangar.focus(game,rec)
     game:toast(act.buy.playerOrder and 'SHIP COLLECTED' or 'SHIP BOUGHT',1.5)
    else game:toast(why,1.5) end
	elseif act and (act.load or act.unload) then
		local B, st = require('src.berths'), game.player.dockState.station
		local ok, why
		if act.load then ok, why = B.load(game, st, act.load) else ok, why = B.unload(game, st) end
		if ok then
			Hangar.sel = game.player
			game:toast(why or (act.load and "SHIP LOADED ONTO BERTH" or "SHIP UNLOADED"), 1.2)
		else game:toast(why, 1.4) end
	elseif act and act.deliver then
		local order, why = require("src.ship_delivery").orderOwned(game.universe, act.source, act.deliver, act.target)
		game:toast(order and "DELIVERY POSTED: A HAULER WILL COLLECT IT" or tostring(why):upper(), 1.8)
	elseif act and act.cancelDelivery then
		local ok, why = require("src.ship_delivery").cancelPlayer(game.universe, act.cancelDelivery)
		game:toast(ok and "DELIVERY CANCELED. FEE RETURNED" or tostring(why):upper(), 1.6)
	elseif act and act.toast then
		game:toast(act.toast:upper(), 1.4)
	elseif act and act.move then
    local ok,why=game:moveStationShip(game.player.dockState.station,act.move,act.outside)
    if not ok then game:toast(why,1.4) end
	end
end

local function mooringsPressed(game, mx, my, button)
	local act = FobView.mousepressed(game, mx, my, button)
	local st = game.player.dockState.station
	local Sat = require("src.satellites")
	local ok, why
	if act and act.fly then ok, why = Sat.fobSwap(game, act.fly)
	elseif act and act.load then ok, why = Sat.fobLoad(game, st, act.load)
	elseif act and act.unload then ok, why = Sat.fobUnload(game, st, act.unload)
	elseif act and act.order then
		local SD = require("src.ship_delivery")
		local cost = act.order.price + act.order.fee
		if game.universe.credits < cost then ok, why = false, "NOT ENOUGH CREDITS"
		else ok, why = SD.orderPlayer(game.universe, act.order) end
		if ok then why = nil end
	elseif act and act.cancel then ok, why = require("src.ship_delivery").cancelPlayer(game.universe, act.cancel) end
	if act then
		local done = act.fly and "SHIPS SWAPPED" or act.load and "SHIP TAKEN ABOARD" or act.order and "HULL ORDERED: A HAULER WILL BRING IT"
			or act.cancel and "ORDER CANCELED. FUNDS RETURNED" or "SHIP MOORED"
		game:toast(ok and done or (why and tostring(why):upper()) or "CAN'T", 1.8)
	end
end

local function repairPressed(game, mx, my, button)
	local act = Repair.mousepressed(game, mx, my, button)
	local st = game.player.dockState.station
	if act and act.cancelRepair then
		act.cancelRepair.repairOrder=nil;game:toast('REPAIRS CANCELLED',1.4)
	elseif act and act.repair then
		local pts, paid = game:repairShip(st, act.repair)
		if pts then game:toast(("REPAIRING %d ARMOR, UP TO %s"):format(pts, HUD.credits(paid):upper()), 1.4)
		else game:toast(paid, 1.4) end
	elseif act and act.repairAll then
		local owners = { game.player }
		for _, rec in ipairs(game:hangar(st)) do owners[#owners + 1] = rec end
		local pts, paid = 0, 0
		for _, o in ipairs(owners) do
			local a, b = game:repairShip(st, o)
			if a then pts, paid = pts + a, paid + b end
		end
		game:toast(pts > 0 and ("REPAIRING %d ARMOR, UP TO %s"):format(pts, HUD.credits(paid):upper()) or "NO REPAIR ORDERS STARTED", 1.4)
	end
end

function Ships.press(game, pane, mx, my, button)
	if pane == "hangar" then hangarPressed(game, mx, my, button)
	elseif pane == "repair" then repairPressed(game, mx, my, button)
	elseif pane == "moorings" then mooringsPressed(game, mx, my, button)
	elseif pane == "shipyard" then
		local action, lot = Shipyard.mousepressed(game, mx, my, button)
		if action == "collect" then
			require("src.ui.desk").setTab(game, "ships", "hangar")
			Hangar.focus(game, Dealers.find(game.universe, game.player.dockState.station, lot))
		end
	else StallView.pane = "deliveries"; StallView.mousepressed(game, mx, my, button) end
end

function Ships.wheel(game, pane, dy)
	if pane == "hangar" then Hangar.wheelmoved(game, dy)
	elseif pane == "moorings" then FobView.wheelmoved(game, dy)
	elseif pane == "shipyard" then Shipyard.wheelmoved(game, dy)
	elseif pane == "deliveries" then StallView.pane = "deliveries"; StallView.wheelmoved(game, dy) end
end

return Ships
