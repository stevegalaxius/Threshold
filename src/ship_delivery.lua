--[[
	Ship deliveries: new ships moving from a shipyard's lot to a dealer
	that sells them but doesn't build them, carried on a ship hauler's
	berths (src/berths.lua).

	Everything here reads the data, so new hull designs need no edits:
	  * a hauler is any NPC whose hull has berths (capability "berths");
	    a hauler bought for delivery (workProfile ship_hauler) buys whichever
	    such hull it can afford
	  * a delivery fits a hauler when some free berth of its hull takes the
	    ship's hull (Berths.fits: length and width)
	  * a dealer wants a delivery for each hull on its list it has no lot
	    of, sourced from any shipyard with that hull on its lot

	Deliveries are the only way a dealer that doesn't build ships restocks
	(past its opening stock): nothing is conjured if no hauler comes.
]]
local Tasks = require("src.tasks")
local L = require("src.locations")
local G = require("src.travelgraph")
local T = require("src.tuning")
local data = require("src.data")
local Berths = require("src.berths")
local copy = require("src.persistence").copy

local SD = {}
local HOUR = 3600
local PICKUP_WINDOW=2*HOUR
T.shipDeliveryPatience = T.shipDeliveryPatience or 6     -- game hours before a dealer restocks anyway
T.shipDeliveryRate = T.shipDeliveryRate or 0.03          -- share of the ship's price paid per delivery
T.shipDeliveryPerAU = T.shipDeliveryPerAU or 1500        -- plus credits per AU of route

local function Transport() return require("src.transport") end
-- A player order still to settle: on the board, or on a hauler's berth.
local function active(order) return order.status=='listed' or order.status=='in transit' end
local function Dealers() return require("src.dealers") end

-- A stand-in carrier for berth checks on an NPC record.
local function carrierOf(r)
	return { hull = data.hulls[r.ship.hull], carried = r.ship.carried or {} }
end

local function offers(u, fn)
	local deliveries,board=Tasks.offersOfKind(u,"ship_delivery")
 for id,o in pairs(deliveries) do if board[id]==o then fn(o) end end
end

-- The dealer stations that build ships, and the ones that only sell.
local function stations()
	local D, factories, shops = Dealers(), {}, {}
	for key, place in pairs(L.byId) do
		if place.kind == "station" and not place.accessOf then
			local def = D.def(key)
			if def and not def.usedOnly then
				if D.buildsShips(key) then factories[#factories + 1] = key else shops[#shops + 1] = key end
			end
		end
	end
	table.sort(factories); table.sort(shops)
	return factories, shops
end
SD.stations = stations

-- Is a delivery for this target and hull already on the board?
function SD.pending(u, target, hull)
	local found
	offers(u, function(o) if not o.playerDelivery and not o.owned and o.target == target and (not hull or o.hull == hull) then found = o end end)
	return found
end

-- Should dealer `key` still wait for a hauler rather than restock hull?
function SD.waiting(u, key, hull, clock)
	local o = SD.pending(u, key, hull)
	return o and (o.state == "reserved" or clock < (o.placed or clock) + T.shipDeliveryPatience * HOUR) or false
end

-- Post a delivery for every hull a shop lacks that a shipyard has on its lot.
function SD.refresh(u, clock)
	local D = Dealers()
	local factories, shops = stations()
	-- lots already promised to a delivery
	local promised = {}
	offers(u, function(o) promised[o.source .. "/" .. tostring(o.lot)] = true end)
	for _, target in ipairs(shops) do
		local s, def = D.state(u, target)
		if s and #s.lots < (def.lots or 6) then
			local have = {}
			for _, lot in ipairs(s.lots) do have[lot.hull] = true end
			for _, hull in ipairs(def.hulls or {}) do
				if not have[hull] and not SD.pending(u, target, hull) and data.hulls[hull] then
					for _, source in ipairs(factories) do
						local lot
						for _, l in ipairs(D.lots(u, source)) do
							if l.hull == hull and not l.playerOrder and not l.soldTo and not l.used and not promised[source .. "/" .. tostring(l.id)] then lot = l break end
						end
						if lot and G.itinerary(source,target,clock,true) then
							promised[source .. "/" .. tostring(lot.id)] = true
							Tasks.post(u, { kind = "ship_delivery", source = source, target = target, hull = hull, lot = lot.id,
								price = lot.price, placed = clock, cooldown = 120, requires = { capabilities = { "berths" } } })
							break
						end
					end
				end
			end
		end
	end
	-- drop offers whose ship has gone (sold off the lot) before pickup
	local state = Tasks.state(u)
	for id, o in pairs(state.offers) do
		if o.kind == "ship_delivery" and o.state == "available" and not o.owned and not D.find(u, o.source, o.lot) then state.offers[id] = nil end
	end
 SD.updatePlayerOrders(u,clock)
end

local function payment(o, clock)
	Transport().quote(o, clock)
	-- (out to a forward base in system space: a flat charge on top, src/tuning.lua)
	local to = L.byId[o.target]
	return math.floor((o.price or 50000) * T.shipDeliveryRate + (o.routeAU or 0) * T.shipDeliveryPerAU + (to and to.sat and T.fobShipFee or 0))
end

SD.payment=payment

local function playerOrders(u)
 local board=Tasks.state(u)
 board.shipPurchases=board.shipPurchases or {}
 local orders=board.shipPurchases
 return orders
end

-- Forward bases (src/satellites.lua, kind "fob"). A ship ordered to one
-- goes like any other delivery as far as a node in the base's own field
-- (the one satellite jobs use, src/sat_jobs.lua J.places); from there the
-- hauler flies out to the base, holds on its berth while the ship is
-- unclamped (operation "fobdeliver"), and the ship goes on a mooring.
function SD.fobTarget(u,fobId)
 local r=require('src.satellites').get(u,fobId)
 if not r or r.lost then return nil end
 -- (out in a system space: its own node, src/satellites.lua Sat.node)
 local Sat=require('src.satellites')
 if Sat.inSpace(r.field) then return Sat.node(r) end
 local _,here=require('src.sat_jobs').places(r.field)
 return here
end
function SD.fobRoom(u,fobId,except)
 local Sat=require('src.satellites')
 local r=Sat.get(u,fobId)
 if not r or r.lost then return false end
 local n=#Sat.moored(u,r)+#(u.stations and u.stations['sat:'..fobId] and u.stations['sat:'..fobId].tenants or {})
 for id,order in pairs(playerOrders(u)) do
  if order.fob==fobId and id~=except and active(order) then n=n+1 end
 end
 -- and an NPC's own orders out to its base (SD.orderNpc)
 for id,o in pairs(Tasks.state(u).offers) do
  if o.kind=='ship_delivery' and o.npcOwner and o.fob==fobId and id~=except then n=n+1 end
 end
 return n<#Sat.moorings(r)
end
function SD.fobOrders(u,fobId)
 local list={}
 for _,order in pairs(playerOrders(u)) do if order.fob==fobId then list[#list+1]=order end end
 table.sort(list,function(a,b) return tonumber(a.id:match('%d+$'))>tonumber(b.id:match('%d+$')) end)
 return list
end

-- Every ship you've ordered, wherever it's going.
function SD.allPlayerOrders(u)
 local list={}
 for _,order in pairs(playerOrders(u)) do list[#list+1]=order end
 table.sort(list,function(a,b) return tonumber(a.id:match('%d+$'))>tonumber(b.id:match('%d+$')) end)
 return list
end
function SD.playerOrders(u,target)
 local list={}
 for _,order in pairs(playerOrders(u)) do
  if order.target==target then list[#list+1]=order end
 end
 table.sort(list,function(a,b)
  return tonumber(a.id:match('%d+$'))>tonumber(b.id:match('%d+$'))
 end)
 return list
end


-- The board holds the parking claim, so cancellation and settlement cannot
-- leave a second saved reservation behind.
local function destinationParking(u,offer)
 -- for a forward base: one of its moorings (SD.fobRoom), not a station's
 if offer.fob then return SD.fobRoom(u,offer.fob,offer.id) and {fob=offer.fob} or nil end
 local Parking=require('src.dealer_parking')
 -- a buyer's ship (yours, or an NPC's) parks as theirs, not as dealer stock
 local private=offer.playerDelivery or offer.npcOwner or offer.owned
 if not private and not offer.parking then
  local stock,def=Dealers().state(u,offer.target)
  if not stock then return end
  local used=#stock.lots
  for _,claim in ipairs(Parking.claims(u,offer.target)) do
   if claim.dealerStock then used=used+1 end
  end
  if used>=(def.lots or 6) then return end
 end
 local prefer=not private and 'outside' or nil
 local spot=Parking.plan(u,offer.target,offer.hull,1,prefer,private and true or nil,offer.parking)[1]
 if spot then
  spot.hull=offer.hull
  spot.dealerStock=not private
 end
 return spot
end

local function reserveParking(u,task)
 local offer=Tasks.state(u).offers[task.id]
 if not offer then return end
 local spot=destinationParking(u,offer)
 if spot then offer.parking=spot end
 return spot
end

local function deliveryCarrier(u,offer)
 local busy={}
 local board=Tasks.state(u)
 for _,order in pairs(playerOrders(u)) do
  local task=board.offers[order.id]
  if active(order) and task then
   local id=task.owner
   if id then busy[id]=true end
  end
 end
 local W=require('src.work_preferences')
 local Access=require('src.npc_access')
 local best
 for id,r in pairs(u.npcs or {}) do
  local node=r.node or r.route and r.route[r.index]
  if not busy[id] and r.ship and r.state~='dead' and r.state~='escaped'
   and not r.service and not r.suspendedTask and not r.worldRecovery
   and r.fuelStatus~='stranded' and r.fuelStatus~='empty'
   and L.byId[node] and W.weight(r,'ship_delivery')>0
   and Berths.free(carrierOf(r),offer.hull) and Access.eligible(r,offer,Access.capabilities(r),u)
   and (node==offer.source or G.itinerary(node,offer.source,u.clock)) then
   if not best or id<best then best=id end
  end
 end
 return best
end

function SD.hasCarrier(u,quote)
 local offer=copy(quote)
 offer.requires={capabilities={'berths'}}
 return deliveryCarrier(u,offer)~=nil
end

local function carrierExists(hullId)
 for _,hull in pairs(data.hulls) do
  for _,berth in ipairs(hull.berths or {}) do
   if Berths.fitsSize(berth,hullId) then return true end
  end
 end
 return false
end
-- An NPC buys lot ship `lot` at station `source` and has a hauler fly it
-- out to its forward base fobId, or with no base to station `station`
-- (its home; src/npc_assets.lua). It pays the price and the hauler's fee
-- now (the dealer banks the price); the ship goes on a free mooring of the
-- base, or parks at the station, as the owner's spare. Returns the offer, or nil.
function SD.orderNpc(u,r,source,lot,fobId,station)
 local target=fobId and SD.fobTarget(u,fobId) or station
 if target and not fobId and (target==source or not (L.byId[target] and L.byId[target].kind=='station')) then return nil end
 if not target or lot.playerOrder or lot.soldTo then return nil end
 if not carrierExists(lot.hull) or not G.itinerary(source,target,u.clock,true) then return nil end
 local offer={kind='ship_delivery',source=source,target=target,hull=lot.hull,lot=lot.id,price=lot.price,placed=u.clock,
  requires={capabilities={'berths'}},order=true,fob=fobId,npcOwner=r.id}
 if not fobId then offer.parking=nil end
 offer.npcFee=payment(offer,u.clock)
 if (r.credits or 0)<lot.price+offer.npcFee then return nil end
 offer.parking=destinationParking(u,offer)
 if not offer.parking then return nil end
 local posted=Tasks.post(u,offer)
 lot.soldTo=posted.id
 r.credits=r.credits-lot.price-offer.npcFee
 require('src.accounts').receive(u,source,lot.price,'sold','ship:'..lot.hull)
 return posted
end
function SD.catalogue(u,target,clock)
 local D=Dealers()
 local sources={}
 for key,place in pairs(L.byId) do
  if key~=target and place.kind=='station' and not place.accessOf and D.def(key) then sources[#sources+1]=key end
 end
 table.sort(sources)
 local cheapest,compatible,promised={},{},{}
 offers(u,function(o) if o.lot then promised[o.source.."/"..o.lot]=true end end)
 for _,source in ipairs(sources) do
  local lots=D.lots(u,source)
  local route
  for _,lot in ipairs(lots) do
   if compatible[lot.hull]==nil then compatible[lot.hull]=carrierExists(lot.hull) end
   if compatible[lot.hull] and not lot.playerOrder and not lot.soldTo and not promised[source..'/'..lot.id] then
    if route==nil then route=G.itinerary(source,target,clock,true) or false end
    if route then
     local offer={kind='ship_delivery',source=source,target=target,hull=lot.hull,lot=lot.id,price=lot.price,placed=clock}
     offer.fee=payment(offer,clock)
     offer.eta=Transport().eta(source,target,clock)
     local old=cheapest[lot.hull]
     if not old or offer.price+offer.fee<old.price+old.fee then cheapest[lot.hull]=offer end
    end
   end
  end
 end
 local choices={}
 for _,o in pairs(cheapest) do choices[#choices+1]=o end
 table.sort(choices,function(a,b) return data.hulls[a.hull].name<data.hulls[b.hull].name end)
 return choices
end

function SD.orderPlayer(u,quote)
 local target=quote.target
 if quote.fob then target=SD.fobTarget(u,quote.fob);quote.target=target end
 if not L.byId[target] or (L.byId[target].kind~='station' and not quote.fob) then return nil,quote.fob and 'No route to this base' or 'No delivery station' end
 local orders=playerOrders(u)
 local D=Dealers()
 local def=D.def(quote.source)
 local lot=def and not def.service and D.find(u,quote.source,quote.lot)
 if not lot or lot.hull~=quote.hull or lot.playerOrder or lot.soldTo or lot.price~=quote.price then return nil,'That ship is no longer for sale' end
 local promised=false
 offers(u,function(o) if o.source==quote.source and o.lot==quote.lot then promised=true end end)
 if promised then return nil,'That ship is already promised to a delivery' end
 if not carrierExists(lot.hull) then return nil,'No carrier design can transport this hull' end
 if not G.itinerary(quote.source,target,u.clock,true) then return nil,'No delivery route' end
 local offer={kind='ship_delivery',source=quote.source,target=target,hull=lot.hull,lot=lot.id,price=lot.price,placed=u.clock}
 local price,fee=lot.price,payment(offer,u.clock)
 if u.credits<price+fee then return nil,'Not enough credits' end
 offer.requires={capabilities={'berths'}}
 offer.playerDelivery=true
 offer.fob=quote.fob
 offer.parking=destinationParking(u,offer)
 if not offer.parking then return nil,quote.fob and 'Both moorings are taken or promised' or 'No suitable parking at this station' end
 offer.order=true
 -- (no NPC is held to it: any hauler with a fitting berth, or you, takes
 -- it off the board; SD.hasCarrier only tells the shop screen one exists)
 local posted=Tasks.post(u,offer)
 u.credits=u.credits-price-fee
 lot.soldTo=posted.id
 orders[posted.id]={id=posted.id,hull=lot.hull,source=offer.source,target=target,fob=quote.fob,lot=lot.id,price=price,fee=fee,
  status='listed',pickupBy=u.clock+PICKUP_WINDOW}
 return orders[posted.id]
end

-- Owned ships ------------------------------------------------------------------
-- A ship you, or an NPC, already own, parked at one station, carried to
-- another on the same board as everything else. It stays parked, marked
-- with its order (rec.deliveryOrder), until a hauler loads it; only the
-- hauler's fee is paid. If the hauler is lost with it aboard, the owner
-- gets the ship's resale value and the fee back (as a lost factory order
-- refunds): never more than selling it, so losing it on purpose gains nothing.

-- The parked record an owned-ship offer o is for, with its list and index.
function SD.ownedRec(u,o)
 local list
 if o.npcOwner then list=require('src.npc_assets').tenants(u,o.source)
 else list=require('src.stockpile').record(u,o.source).hangar or {} end
 for i,rec in ipairs(list) do if rec.deliveryOrder==o.id then return rec,i,list end end
end
-- The player's order for parked record rec, if it's promised to one.
function SD.orderOf(u,rec)
 local order=rec and rec.deliveryOrder and playerOrders(u)[rec.deliveryOrder]
 return order and active(order) and order or nil
end
local function canCarry(hullId) return carrierExists(hullId) end

-- Stations an owned ship at source could be sent to: every station with a
-- route from it, by name. (Parking at the far end is checked on order.)
function SD.ownedTargets(u,source,clock)
 local list={}
 for key,place in pairs(L.byId) do
  if key~=source and place.kind=='station' and not place.accessOf and L.canonical(key)==key
   and G.itinerary(source,key,clock,true) then list[#list+1]=key end
 end
 table.sort(list,function(a,b) return (L.byId[a].name or a)<(L.byId[b].name or b) end)
 return list
end

-- Your stored ships parked at other stations that could be brought to
-- station here: a list of { source, rec }, by station name then hull.
function SD.ownedElsewhere(u,here,clock)
 local list={}
 for key,record in pairs(u.stations or {}) do
  if key~=here and L.byId[key] and L.byId[key].kind=='station' then
   local route
   for _,rec in ipairs(record.hangar or {}) do
    if not SD.orderOf(u,rec) and canCarry(rec.hull) then
     if route==nil then route=G.itinerary(key,here,clock,true) and true or false end
     if route then list[#list+1]={source=key,rec=rec} end
    end
   end
  end
 end
 local function name(e) return (L.byId[e.source].name or e.source)..'/'..((data.hulls[e.rec.hull] or {}).name or e.rec.hull) end
 table.sort(list,function(a,b) return name(a)<name(b) end)
 return list
end

-- What sending rec from source to target costs: the offer, with its fee.
function SD.ownedQuote(u,source,rec,target,clock)
 local offer={kind='ship_delivery',source=source,target=target,hull=rec.hull,owned=true,
  price=require('src.game').shipValue(rec),placed=clock}
 offer.fee=payment(offer,clock)
 offer.eta=Transport().eta(source,target,clock)
 return offer
end

function SD.orderOwned(u,source,rec,target)
 local list=require('src.stockpile').record(u,source).hangar or {}
 local here=false
 for _,r in ipairs(list) do if r==rec then here=true end end
 if not here then return nil,'That ship is not parked here' end
 if SD.orderOf(u,rec) then return nil,'That ship is already waiting for a hauler' end
 if not (L.byId[target] and L.byId[target].kind=='station') then return nil,'No delivery station' end
 if require('src.berth_rent').owed(rec)>0 then return nil,'Pay the rent it owes first' end
 if not canCarry(rec.hull) then return nil,'No carrier design can transport this hull' end
 if not G.itinerary(source,target,u.clock,true) then return nil,'No delivery route' end
 local offer=SD.ownedQuote(u,source,rec,target,u.clock)
 local fee=offer.fee
 offer.fee,offer.eta=nil,nil
 if u.credits<fee then return nil,'Not enough credits' end
 offer.requires={capabilities={'berths'}}
 offer.playerDelivery=true
 offer.order=true
 offer.parking=destinationParking(u,offer)
 if not offer.parking then return nil,'No suitable parking at that station' end
 local posted=Tasks.post(u,offer)
 u.credits=u.credits-fee
 rec.deliveryOrder=posted.id
 local orders=playerOrders(u)
 orders[posted.id]={id=posted.id,hull=rec.hull,source=source,target=target,price=0,fee=fee,value=offer.price,owned=true,
  status='listed',pickupBy=u.clock+PICKUP_WINDOW}
 return orders[posted.id]
end

-- NPC r sends its spare rec, parked at station source, to station target
-- (its new home: src/npc_assets.lua A.rehome). It pays the fee now and
-- the spare parks there as its own on arrival. Returns the offer, or nil.
function SD.orderNpcSpare(u,r,source,rec,target)
 if rec.deliveryOrder or rec.owner~=r.id then return nil end
 if not (L.byId[target] and L.byId[target].kind=='station') or target==source then return nil end
 if not canCarry(rec.hull) or not G.itinerary(source,target,u.clock,true) then return nil end
 local offer={kind='ship_delivery',source=source,target=target,hull=rec.hull,owned=true,npcOwner=r.id,
  price=require('src.game').shipValue(rec),placed=u.clock,requires={capabilities={'berths'}},order=true}
 offer.npcFee=payment(offer,u.clock)
 if (r.credits or 0)<offer.npcFee then return nil end
 offer.parking=destinationParking(u,offer)
 if not offer.parking then return nil end
 local posted=Tasks.post(u,offer)
 rec.deliveryOrder=posted.id
 r.credits=r.credits-offer.npcFee
 return posted
end

-- Take an owned ship off its parking for a hauler: its ship table.
local function takeOwned(u,t)
 local rec,i,list=SD.ownedRec(u,t)
 if not rec then return nil end
 if t.npcOwner then
  local ship=copy(require('src.npc_assets').unpark(u,u.npcs and u.npcs[t.npcOwner],t.source,rec) or {hull=rec.hull,loadout=rec.loadout})
  ship.hull,ship.color,ship.paint=rec.hull,ship.color or copy(rec.color),ship.paint or rec.paint
  return ship
 end
 table.remove(list,i)
 rec.deliveryOrder,rec.bay,rec.mooring=nil,nil,nil
 return rec
end

-- An owned ship lost with its hauler: the owner is paid its resale value.
local function ownedLost(u,t,order,rec)
 local value=require('src.game').shipSellPrice(rec or {hull=t.hull})
 if order then
  order.status='lost'
  u.credits=u.credits+order.fee+value
  require('src.notify').post(u,{kind='ship',title='Ship lost in transit',
   text=(data.hulls[t.hull] and data.hulls[t.hull].name or t.hull)..': the hauler pays '..value..' cr and the fee back',key='ownedlost:'..t.id})
 elseif t.npcOwner then
  local owner=u.npcs and u.npcs[t.npcOwner]
  if owner and owner.state~='dead' and owner.state~='escaped' then owner.credits=(owner.credits or 0)+value+(t.npcFee or 0) end
 end
end

local function refundOrder(u,order,status)
 if order.owned then
  -- your own ship, still parked: it stays yours, just no longer promised
  local rec=SD.ownedRec(u,{id=order.id,source=order.source})
  if rec then rec.deliveryOrder=nil end
 else
  local lot=Dealers().find(u,order.source,order.lot)
  if lot and lot.soldTo==order.id then lot.soldTo=nil end
 end
 Tasks.state(u).offers[order.id]=nil
 u.credits=u.credits+order.price+order.fee
 order.status=status
end

function SD.cancelPlayer(u,id)
 local order=playerOrders(u)[id]
 if not order or order.status~='listed' then return nil,'The ship has already been picked up' end
 refundOrder(u,order,'cancelled')
 return true
end

function SD.updatePlayerOrders(u,clock)
 local offers=Tasks.state(u).offers
 for _,order in pairs(playerOrders(u)) do
  if active(order) and not offers[order.id] then
   refundOrder(u,order,'lost')
  elseif order.status=='listed' and order.pickupBy and clock>=order.pickupBy then
   refundOrder(u,order,'expired')
  elseif active(order) and not offers[order.id].parking then
   reserveParking(u,order)
  end
 end
end

-- Keep a hauler that's flying in the scene in step with its record: its
-- entity draws and collides with what's on its berths.
local function mirror(game, r)
	if not (game and game.entities) then return end
	for _, e in ipairs(game.entities) do
		if e.alifeId == r.id and not e.removed then
			e.carried = r.ship.carried and copy(r.ship.carried) or nil
			require("src.ship").updateMass(e)
		end
	end
end

-- Load the promised ship onto a free berth. False if it's gone or won't fit.
local function load(u, r, t)
 if t.owned then
  if t.playerDelivery then
   local order=playerOrders(u)[t.id]
   if not order or order.status~='listed' or u.clock>=order.pickupBy then return false end
  end
  local rec=SD.ownedRec(u,t)
  if not rec then return false end
  local slot=Berths.free(carrierOf(r),rec.hull)
  if not slot then return false end
  if not reserveParking(u,t) then return false,"destination parking unavailable" end
  local ship=takeOwned(u,t)
  ship.delivery,ship.ownedDelivery=t.id,true
  r.ship.carried=r.ship.carried or {}
  r.ship.carried[slot]=ship
  if t.playerDelivery then playerOrders(u)[t.id].status='in transit' end
  Tasks.state(u).offers[t.id].loaded=true
  t.berth,t.phase=slot,"delivery"
  return true
 end
	local D = Dealers()
	local lot = D.find(u, t.source, t.lot)
	if not lot or lot.soldTo and lot.soldTo~=t.id then return false end
 if t.playerDelivery and lot.soldTo~=t.id then return false end
 if t.playerDelivery then
  local order=playerOrders(u)[t.id]
  if not order or order.status~='listed' or u.clock>=order.pickupBy then return false end
 end
	local slot = Berths.free(carrierOf(r), lot.hull)
	if not slot then return false end
	if not reserveParking(u,t) then return false,"destination parking unavailable" end
	D.take(u, t.source, t.lot)
	local rec = D.ship(lot)
	rec.delivery, rec.lot = t.id, copy(lot)
	r.ship.carried = r.ship.carried or {}
	r.ship.carried[slot] = rec
 if t.playerDelivery then
  local order=playerOrders(u)[t.id]
  order.status='in transit'
 end
 Tasks.state(u).offers[t.id].loaded=true
	t.berth, t.phase = slot, "delivery"
	return true
end

-- The last leg to a forward base: at the target node, fly out to the
-- base's berth (src/sat_jobs.lua's satellite target) and hold there.
local function fobLeg(ctx)
 local r,t=ctx.r,ctx.r.task
 if not t.fob or t.phase~='delivery' or t.fobMoored then return end
 local s=require('src.satellites').get(ctx.u,t.fob)
 if not s or s.lost then
  if r.state=='idle' and L.canonical(r.node or '')==L.canonical(t.target) then Tasks.release(ctx.u,r,'forward base lost',ctx.clock) end
  return
 end
 local spec=require('src.sat_stop').next(ctx,s,'fobdeliver',t,t.target)
 if spec and spec.kind=='work' then r.taskStatus='delivering a ship' end
 return spec
end

Tasks.register("ship_delivery", {
	requires = { capabilities = { "berths" } },
	-- a forward base delivery holds off its target node, not docked: the
	-- handover is out at the base (fobLeg)
	docks = function(r, id)
		local t = r.task
		if t and t.fob and t.phase == "delivery" and L.canonical(id) == L.canonical(t.target) then return false end
		local j = require("src.npc").controller
		return j and j.docks and j.docks(r, id) or false
	end,
	nextAction = fobLeg,
	actionEnded = function(ctx, a, status, reason)
		if a.operation == "fobdeliver" and status == "failed" then Tasks.release(ctx.u, ctx.r, reason or "forward base delivery failed", ctx.clock) end
	end,
	plan = function(t, station, clock)
		if t.phase == "pickup" then return G.itinerary(station,t.source,clock,true) end
		return G.itinerary(station,t.target,clock,true)
	end,
	eligible = function(u, r, o, station, clock)
  if o.playerDelivery then
   local order=playerOrders(u)[o.id]
   if not order or order.status~='listed' or clock>=order.pickupBy then return false end
  end
		if station ~= o.source and (r.task or not L.byId[station]) then return false end
		if not (L.byId[o.source] and L.byId[o.target]) then return false end
		if o.owned then
			if not SD.ownedRec(u,o) then return false end
		else
			local lot=Dealers().find(u,o.source,o.lot)
			if not lot or lot.soldTo and lot.soldTo~=o.id then return false end
		end
		return Berths.free(carrierOf(r), o.hull) ~= nil
	end,
	feasible = function(u, r, o, station, clock)
		return (station == o.source or G.itinerary(station,o.source,clock,true) ~= nil)
   and G.itinerary(o.source,o.target,clock,true) ~= nil and destinationParking(u,o)~=nil
	end,
	score = function(u, r, o, station, clock)
		local pay = payment(o, clock)
		return pay / math.max(60, Transport().duration(o, station, clock)) * 100 - (station ~= o.source and 50 or 0)
	end,
	prepare = function(u, r, t, station, clock)
		t.route = G.itinerary(t.source,t.target,clock,true)
		if not t.route then return false end
		t.phase = "pickup"
		t.parking=nil
		if station ~= t.source then return reserveParking(u,t)~=nil end
		return load(u, r, t)
	end,
 release = function(u,r,t)
  local board=Tasks.state(u).offers
  if t.owned and not t.settled and t.phase=='delivery' then
   -- lost with the hauler (or dropped on the way): the owner is paid for it
   local carried=r.ship and r.ship.carried
   local rec=carried and t.berth and carried[t.berth]
   if rec and rec.delivery==t.id then carried[t.berth]=nil;if not next(carried) then r.ship.carried=nil end end
   local order=t.playerDelivery and playerOrders(u)[t.id]
   ownedLost(u,t,order and order.status=='in transit' and order or nil,rec)
   board[t.id]=nil
   return
  end
  if not t.playerDelivery then
   if t.phase=='delivery' then board[t.id]=nil
   elseif board[t.id] then board[t.id].parking=nil end
   return
  end
  if t.settled or t.phase~='delivery' then return end
  local order=playerOrders(u)[t.id]
  if order and order.id==t.id and order.status=='in transit' then
   order.status='lost'
   u.credits=u.credits+order.price+order.fee
   Tasks.state(u).offers[t.id]=nil
  end
 end,
	complete = function(u, r, t, station, clock, game)
		if t.settled then return true end
		if t.phase == "pickup" then
			if station ~= t.source then return false end
			local loaded,reason=load(u,r,t)
   if not loaded then Tasks.release(u,r,reason or "ship gone",clock) else mirror(game,r) end
			return false
		end
		if station ~= t.target then return false end
		local carried = r.ship.carried or {}
		local rec = t.berth and carried[t.berth]
		-- (a forward base delivery has already left the berth: the handover
		-- moored it, t.fobMoored. Checking the berth here called those lost,
		-- so the hauler went unpaid and a player's order was refunded too.)
		if not t.fobMoored and not (rec and rec.delivery == t.id) then Tasks.release(u, r, "ship lost", clock) return false end
  if t.npcOwner and t.fob then
   -- an NPC's spare out to its base: done once it's moored there
   if not t.fobMoored then return false end
   r.credits=(r.credits or 0)+(t.npcFee or 0)
   r.freightEarnings=(r.freightEarnings or 0)+(t.npcFee or 0)
   t.settled=true
   return true
  end
  if t.npcOwner and not t.fob then
   -- an NPC's spare to its home station: parked there as its own
   -- (or one waiting in a clone bay for a ship: src/clones.lua)
   local owner=u.npcs and u.npcs[t.npcOwner] or require('src.clones').record(u,t.npcOwner)
   if owner and owner.state~='dead' and owner.state~='escaped' then
    local ship={}
    for k,v in pairs(rec) do if k~='delivery' and k~='lot' and k~='bay' and k~='mooring' and k~='ownedDelivery' then ship[k]=v end end
    ship.cargo=ship.cargo or {}
    -- (the board's claim on the spot is let go so the owner's parking can use it)
    local offer=Tasks.state(u).offers[t.id]
    if offer then offer.parking=nil end
    if not require('src.npc_assets').park(u,owner,station,ship) then return false end
    carried[t.berth]=nil
    if not next(carried) then r.ship.carried=nil end
    mirror(game,r)
    r.credits=(r.credits or 0)+(t.npcFee or 0)
    r.freightEarnings=(r.freightEarnings or 0)+(t.npcFee or 0)
    t.settled=true
    return true
   end
   -- the buyer is gone: the ship goes on the dealer's lot below, and the hauler is paid from the fee
   r.credits=(r.credits or 0)+(t.npcFee or 0)
   t.npcFee=0
  end
  if t.playerDelivery and t.fob then
   -- out at the base: nextAction flies it there; done once it's moored
   local order=playerOrders(u)[t.id]
   if not order or order.status~='in transit' or not t.fobMoored then return false end
   require('src.accounts').receive(u,t.source,order.price,'sold','ship:'..t.fobMoored)
   r.credits=(r.credits or 0)+order.fee
   r.freightEarnings=(r.freightEarnings or 0)+order.fee
   order.status='delivered'
   t.settled=true
   return true
  end
  if t.playerDelivery then
   local order=playerOrders(u)[t.id]
   if not order or order.status~='in transit' then return false end
   local parking=reserveParking(u,t)
   if not parking then order.waitingParking=true;return false end
   order.waitingParking=nil
   rec.delivery,rec.lot,rec.ownedDelivery=nil,nil,nil
   rec.bay,rec.mooring=parking.bay,parking.mooring
   local record=require('src.stockpile').record(u,station)
   record.hangar=record.hangar or {}
   record.hangar[#record.hangar+1]=rec
   carried[t.berth]=nil
   if not next(carried) then r.ship.carried=nil end
   mirror(game,r)
   if t.owned then
    -- your own ship: its rent is owed here from now on
    require('src.berth_rent').lease(u,station,rec)
    require('src.notify').post(u,{kind='ship',title='Ship delivered',text=(data.hulls[rec.hull] and data.hulls[rec.hull].name or rec.hull)..' parked at '..(L.byId[station].name or station),key='owneddeliver:'..t.id})
   else
   require('src.accounts').receive(u,t.source,order.price,'sold','ship:'..rec.hull)
   end
   r.credits=(r.credits or 0)+order.fee
   r.freightEarnings=(r.freightEarnings or 0)+order.fee
   order.status='delivered'
   t.settled=true
   return true
  end
		-- onto the dealer's lot, parked outside while there's room
		local D = Dealers()
		local s = D.state(u, station)
		local lot = rec.lot or { hull = rec.hull, loadout = rec.loadout, price = t.price }
		lot.armor = rec.armor or lot.armor
		local parking = reserveParking(u,t)
		if not parking then return false end   -- no room yet: wait docked
		s.serial=(s.serial or 0)+1
		lot.id=s.serial
		lot.bay, lot.mooring, lot.dealerStock, lot.deliveredAt = parking.bay, parking.mooring, true, clock
		s.lots[#s.lots + 1] = lot
		carried[t.berth] = nil
		if not next(carried) then r.ship.carried = nil end
		mirror(game, r)
		local pay = require("src.accounts").pay(u, station, payment(t, clock), "freight")
		r.credits = (r.credits or 0) + pay
		r.freightEarnings = (r.freightEarnings or 0) + pay
		t.settled = true
		return true
	end,
})

-- On a forward base's berth: hold there a moment, then the ship on the
-- hauler's berth goes onto a free mooring of the base.
local function handover(ctx,target)
 local Sat=require('src.satellites')
 local u,r,t=ctx.u,ctx.r,ctx.r.task
 local carried=r.ship.carried or {}
 local rec=t and t.berth and carried[t.berth]
 if not rec or rec.delivery~=t.id then return 'failed','ship lost' end
 if t.npcOwner then
  -- an NPC's own base: the ship becomes its spare there (src/npc_assets.lua)
  local Assets=require('src.npc_assets')
  local owner=u.npcs and u.npcs[t.npcOwner]
  local ship={}
  for k,v in pairs(rec) do if k~='delivery' and k~='lot' then ship[k]=v end end
  ship.cargo=ship.cargo or {}
  if not (owner and Assets.park(u,owner,'sat:'..target.sat.id,ship)) then return 'failed','no free mooring fits the ship' end
  carried[t.berth]=nil
  if not next(carried) then r.ship.carried=nil end
  mirror(ctx.game,r)
  t.fobMoored=rec.hull
  return 'done'
 end
 local list=Sat.moored(u,target.sat)
 local berth=Sat.freeMooring(target.sat,list,rec.hull)
 if not berth then return 'failed','no free mooring fits the ship' end
 rec.delivery,rec.lot,rec.bay,rec.mooring,rec.fobBerth=nil,nil,nil,nil,berth
 list[#list+1]=rec
 carried[t.berth]=nil
 if not next(carried) then r.ship.carried=nil end
 mirror(ctx.game,r)
 t.fobMoored=rec.hull
 if t.playerDelivery then
  require('src.notify').post(u,{kind='ship',title='Ship delivered',text=(data.hulls[rec.hull] and data.hulls[rec.hull].name or rec.hull)..' moored at '..(target.sat.name or 'your forward base'),key='fobdeliver:'..t.id})
 end
 return 'done'
end
SD.handover=handover
require('src.sat_stop').register('fobdeliver',{stay=function() return require('src.sat_jobs').stay end,effect=handover,missing='forward base gone'})

-- Ship-delivery berths an area wants among its haulers: one where a
-- shipyard builds ships for sale, while any shop sells what they build.
-- (The hauler population in src/alife.lua adds these to its target and
-- buys a berth hull for the next arrival while they're missing.)
local function deliveryBerths(area)
	if not L.station(area, "trade") then return 0 end
	local factories, shops = stations()
	if #shops == 0 then return 0 end
	for _, key in ipairs(factories) do
		if L.byId[key] and L.byId[key].area == area then return 1 end
	end
	return 0
end
-- (plus one where a salvage yard takes whole wrecks: src/wreck_haul.lua)
function SD.berthsWanted(area)
	return deliveryBerths(area) + require("src.wreck_haul").berthsWanted(area)
end
-- Haulers homed here working ship delivery.
function SD.berthHaulers(u, area)
	local n = 0
	for _, r in pairs(u.npcs or {}) do
		if r.populationGroup == "hauler" and r.workProfile == "ship_hauler" and r.home == area
			and r.state ~= "dead" and r.state ~= "escaped" then n = n + 1 end
	end
	return n
end

return SD
