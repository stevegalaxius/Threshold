-- Player freight uses the shared offers, cargo reservations and settlement.
-- Only the task/owner record is saved here; the real player ship owns cargo.
-- Ship deliveries (src/ship_delivery.lua) work the same way: the new hull
-- rides on the player's own berths (p.carried), copied to and from the
-- owner record around each shared call like the hold.
local Tasks,Transport=require('src.tasks'),require('src.transport')
local Hold,Ship=require('src.inventory.hold'),require('src.ship')
local Stock,L=require('src.stockpile'),require('src.locations')
local copy=require('src.persistence').copy
local C={}
local function owner(u)
 local state=Tasks.state(u)
 state.player=state.player or {id='player',player=true}
 return state.player
end
function C.active(game) return owner(game.universe).task end
-- The origin tag a contract's cargo carries in the player's hold.
function C.tag(t) return {kind='contracted',contract=t.id} end
-- Clear that tag (delivery, cancellation, loss).
function C.untag(game,t)
 local p=game.player
 if not (t and p and p.hold) then return end
 for _,line in ipairs(t.manifest or {t}) do
  if line.item then Hold.retag(p.hold,line.item,math.huge,C.tag(t),nil) end
 end
 p.cargo=Hold.totals(p.hold)
end
function C.activeTask(u) return owner(u).task end
function C.station(game)
 local p=game.player;local ds=p and not p.dead and p.dockState
 return game.state=='docked' and ds and ds.done and Stock.key(ds.station) or nil
end
local function attach(game)
 local r=owner(game.universe);local p=game.player
 r.ship={hull=p.hull.id,loadout=p.loadout,cargo=copy(p.cargo),hold=p.hold and Hold.serialize(p.hold),carried=copy(p.carried or {})}
 r.credits=0
 return r
end
local function detach(game,r,changed)
 if changed then
  local p=game.player
  p.cargo=r.ship.cargo
  if r.ship.hold then p.hold=Hold.deserialize(r.ship.hold) end
  p.carried=r.ship.carried or {}
  Ship.updateMass(p)
  game.universe.credits=game.universe.credits+(r.credits or 0)
 end
 r.ship=nil;r.credits=nil
end
local function supported(o)
 -- Mining, salvage and police duties stay NPC work by design.
 -- (not a buy order of the player's own: src/buy_orders.lua)
 if o.kind=='passenger' then return L.byId[o.source] and L.byId[o.target] and true or false end
 -- a dealer's restock, or an NPC buyer's spare to its home station or its
 -- forward base (you may dock at that base while you carry it, Sat.permits).
 -- Not a ship you ordered yourself: that's paid for already.
 if o.kind=='ship_delivery' then
  return not o.playerDelivery and L.byId[o.source] and L.byId[o.target] and true or false
 end
 return o.kind=='transport' and o.order and (o.stocked or o.mine) and not o.playerOrder and not o.trade and L.byId[o.source] and L.byId[o.target]
end
-- What a ship needs for each capability an offer can require (src/npc_access.lua).
local NEEDS={cargo='a cargo hold',climate='a climate-controlled hold',berths='ship berths',drill='a mining drill',armed='weapons'}
local function needs(name)
 if name=='bulk' then return ('a bulk hold (%d m3 or more)'):format(require('src.tuning').trunkMinHold) end
 return NEEDS[name] or name
end
-- Can the player's ship take offer o? false and why not, if it can't.
local function access(game,o)
 local A=require('src.npc_access');local p=game.player
 local r={id='player',player=true,ship={hull=p.hull.id,loadout=p.loadout}}
 local caps=A.capabilities(r)
 if A.eligible(r,o,caps) and A.eligible(r,Tasks.definitions[o.kind],caps) then return true end
 local missing,seen={},{}
 local function add(s) if not seen[s] then seen[s]=true;missing[#missing+1]=s end end
 for _,req in ipairs({o.requires,Tasks.definitions[o.kind] and Tasks.definitions[o.kind].requires}) do
  for _,name in ipairs(req and req.capabilities or {}) do if not caps[name] then add(needs(name)) end end
  if req and req.authorization then add(req.authorization..' authorization') end
 end
 return false,#missing>0 and ('Needs '..table.concat(missing,' and ')) or 'Requirements not met'
end
function C.quote(game,o)
 local u=game.universe
 if not o or not supported(o) then return nil,'Not a player contract' end
 if o.state~='available' or (o.readyAt or 0)>u.clock then return nil,'Job no longer available' end
 local ok,why=access(game,o)
 if not ok then return nil,why end
 if o.kind=='transport' and Transport.embargoed(o) then return nil,'This shipment is embargoed' end
 if o.kind=='ship_delivery' then
  local Berths=require('src.berths');local p=game.player
  if not Berths.free({hull=p.hull,carried=p.carried or {}},o.hull) then return nil,'No free berth on your ship fits this hull' end
  if not require('src.dealers').find(u,o.source,o.lot) then return nil,'That ship is no longer on the lot' end
  return {amount=1,payment=o.npcFee or require('src.ship_delivery').payment(o,u.clock),routeAU=o.routeAU,ship=true}
 end
 if o.kind=='passenger' then
  -- the fare this ship would lock in now, and its parts
  local P=require('src.passengers');local p=game.player
  local ship={hull=p.hull.id,loadout=p.loadout}
  local seats=P.seatCount(ship)
  if seats<o.party then return nil,('Party of %d: %d climate seats aboard'):format(o.party,seats) end
  if Ship.canFit(p,o.item or P.item,o.party)<o.party then return nil,'Clear your climate hold for the party' end
  if o.notable then
   local Rep=require('src.reputation')
   if Rep.standing(u,o.faction)<(o.standingMin or -math.huge) then return nil,"Their staff won't book a captain "..Rep.FACTIONS[o.faction].name.." distrusts" end
   if (P.comfort(ship,o.party) or 0)<(o.comfortMin or 0) then return nil,'Needs a more comfortable seat (a climate pod or better)' end
  end
  local fare,detail=P.fare(o,ship)
  return {amount=o.party,payment=fare,detail=detail,routeAU=o.routeAU,passenger=true}
 end
 local fit,stock=Ship.canFit(game.player,o.item,o.amount),Transport.available(u,o.source,o.item,o.id)
 local trusted=Transport.trustedUnits(u,owner(u),o)
 if trusted<1 then return nil,"Insufficient courier standing for this cargo" end
 local amount=math.floor(math.min(o.amount,fit,stock,trusted))
 local limit=amount<o.amount and (amount==trusted and 'standing' or stock<fit and 'stock' or 'hold') or nil
 if amount<1 then return nil,'No cargo space or available stock' end
 Transport.quote(o,u.clock,u)
 local t=copy(o);t.amount=amount
 local bill=Transport.invoice(t)
 return {amount=amount,limit=limit,payment=bill.total,routeAU=t.routeAU,volume=bill.volume,handling=bill.handling}
end
function C.list(game)
 local out={}
 for _,o in pairs(Tasks.state(game.universe).offers) do
  if supported(o) and o.state=='available' and (o.readyAt or 0)<=game.universe.clock then out[#out+1]=o end
 end
 local here=C.station(game)
 table.sort(out,function(a,b)
  if (a.source==here)~=(b.source==here) then return a.source==here end
  local an,bn=L.byId[a.source].name or a.source,L.byId[b.source].name or b.source
  return an<bn or an==bn and a.id<b.id
 end)
 return out
end
-- The curated freight list for one system: what the player is shown out
-- of the whole board there. The raw board is NPC work and runs to hundreds
-- of small routine runs; the player sees only the ones they can take now,
-- best paying first, a few of each kind. How many depends on their standing
-- with the faction that owns each pickup (T.curatedSlots by tier: Wary
-- gets a couple, Trusted a long list, Hostile none), and standing also
-- tips the order toward the factions that like them. systemOf maps a
-- station id to its system. Returns the list and how many takeable offers
-- were left off it.
local curatedCache=setmetatable({},{__mode='k'})
function C.curated(game,sys,systemOf)
 local u=game.universe;local T=require('src.tuning');local Rep=require('src.reputation')
 local stamp=math.floor(u.clock)
 local cache=curatedCache[u]
 if cache and cache.stamp==stamp and cache.sys==sys and cache.ship==game.player then return cache.list,cache.hidden end
 local byKind={}
 for _,o in ipairs(C.list(game)) do
  if systemOf(o.source)==sys then
   local q=C.quote(game,o)
   if q then
    local f=Rep.ofNode(L.canonical(o.source))
    local standing=f and Rep.standing(u,f) or 0
    local list=byKind[o.kind] or {};byKind[o.kind]=list
    list[#list+1]={o=o,faction=f,standing=standing,score=q.payment*(1+math.max(0,standing)*T.curatedStandingWeight)}
   end
  end
 end
 local out,hidden={},0
 for kind,list in pairs(byKind) do
  table.sort(list,function(a,b) return a.score>b.score or a.score==b.score and a.o.id<b.o.id end)
  local used={}
  for _,e in ipairs(list) do
   local key=tostring(e.faction)
   local cap=(T.curatedSlots[Rep.tier(e.standing).id] or 0)
   if (used[key] or 0)<cap then used[key]=(used[key] or 0)+1;out[#out+1]=e.o else hidden=hidden+1 end
  end
 end
 local here=C.station(game)
 table.sort(out,function(a,b)
  if (a.source==here)~=(b.source==here) then return a.source==here end
  if a.kind~=b.kind then return a.kind<b.kind end
  local an,bn=L.byId[a.source].name or a.source,L.byId[b.source].name or b.source
  return an<bn or an==bn and a.id<b.id
 end)
 curatedCache[u]={stamp=stamp,sys=sys,ship=game.player,list=out,hidden=hidden}
 return out,hidden
end
function C.accept(game,id)
 local here=C.station(game)
 if not here then return nil,'Dock at a station to accept work' end
 if C.active(game) then return nil,'Finish or cancel your current contract first' end
 local u=game.universe;local o=Tasks.state(u).offers[id]
 local q,why=C.quote(game,o);if not q then return nil,why end
 local t=copy(o);t.amount=q.amount;t.phase='prepare';t.assigned=u.clock;t.state=nil
 -- a contract with a time limit is due this long after booking (C.expire)
 if o.timeLimit then t.deadline=u.clock+o.timeLimit end
 local r=attach(game);local def=Tasks.definitions[t.kind]
 if not def.eligible(u,r,t,here,u.clock) then detach(game,r);return nil,'This freight order is no longer eligible' end
 if not def.feasible(u,r,t,here,u.clock) then detach(game,r);return nil,'No route to pickup or delivery' end
 if t.kind=='passenger' then
  local ok=def.prepare(u,r,t,here,u.clock)
  if not ok then detach(game,r);return nil,'The party does not fit aboard' end
  o.owner=r.id;o.state='reserved';r.task=t;r.contractLoss=nil
  detach(game,r,true)
  return true,('Contract accepted at %s: '):format(require('src.hud').credits(t.fare))..(t.phase=='delivery' and 'party aboard' or 'collect the party at the pickup')
 end
 if t.kind=='ship_delivery' then
  t.pay=q.payment
  local ok=def.prepare(u,r,t,here,u.clock)
  if not ok then detach(game,r);return nil,'The ship or its parking at the dealer is unavailable' end
  o.owner=r.id;o.state='reserved';r.task=t;r.contractLoss=nil
  detach(game,r,true)
  return true,t.phase=='delivery' and 'Contract accepted: ship on your berth' or 'Contract accepted: collect the ship at the shipyard'
 end
 -- Explicitly accept the displayed amount; do not bundle other offers.
 local amount=o.amount;o.amount=t.amount
 local ok=def.prepare(u,r,t,here,u.clock)
 if not ok then o.amount=amount;detach(game,r);return nil,'Cargo is unavailable or does not fit' end
 o.owner=r.id;o.state='reserved';r.task=t;r.contractLoss=nil
 if amount>t.amount then
  local remainder=copy(o);remainder.amount=amount-t.amount;remainder.owner=nil;remainder.manifestRoot=nil;remainder.loaded=nil
  Tasks.post(u,remainder)
 end
 detach(game,r,true)
 return true,t.phase=='delivery' and 'Contract accepted: cargo loaded' or 'Contract accepted: collect cargo at the source'
end
function C.finishRecovery(game)
 local t,station=C.active(game),C.station(game)
 if not t or not station or t.recoveryStop~=station then return end
 if (game.player.cargo[t.item] or 0)<=0 then return false,'Recover or replace cargo before unloading' end
 local r=attach(game)
 local mode=Transport.unloadRecovery(game.universe,r,t,station,game.universe.clock)
 local pay=r.credits or 0
 detach(game,r,mode~=nil)
 if not mode then return false,'Recovery unavailable here. Choose another stop.' end
 if mode=='return' then return true,'Freight returned to origin' end
 return true,pay>0 and ('Freight transferred · paid %d CR'):format(pay) or 'Freight transferred to the station'
end

function C.chooseRecovery(game,mode)
 local t,p=C.active(game),game.player
 if not t or t.kind~='transport' or t.phase~='delivery' or not p or p.dead then return nil,'No loaded freight contract' end
 if mode=='resume' then
  t.recoveryStop=nil
  require('src.hud').navTarget=L.byId[t.target] and L.byId[t.target].name or nil
  return true,'Delivery resumed'
 end
 if (p.cargo[t.item] or 0)<=0 then return nil,'Recover or replace cargo before arranging a handoff' end
 local u=game.universe
 local clock=u.clock
 local px,py=p.body:getPosition()
 local station
 if mode=='return' then
  local origin=Transport.returnStation(t)
  local from=C.station(game) or L.nearest(game.fieldId,px,py,clock)
  if Transport.recoveryMode(u,t,origin,clock)=='return' and (from==origin or Transport.route(from,origin,clock))
   and require('src.dock_room').capacity(origin,p.hull.id)>0 then station=origin end
 elseif mode=='transfer' then
  local profile={player=true,ship={hull=p.hull.id}}
  for _,option in ipairs(Transport.recoveryStops(u,profile,t,game.fieldId,px,py,clock)) do
   if option.mode=='transfer' then station=option.station;break end
  end
 end
 if not station then return nil,mode=='return' and 'No available route to return this freight' or 'No available freight transfer station in this area' end
 t.recoveryStop=station
 if C.station(game)==station then return C.finishRecovery(game) end
 require('src.hud').navTarget=L.get(station).name
 return true,('Dock at %s to %s the freight'):format(L.get(station).name,mode)
end

function C.advance(game)
 local here=C.station(game);local t=C.active(game)
 if not here or not t then return nil,'No active contract at this station' end
 if t.recoveryStop then
  if here==t.recoveryStop then return C.finishRecovery(game) end
  return nil,'Dock at the selected recovery station'
 end
 if t.kind=='transport' and Transport.embargoed(t) then
  return nil,t.phase=='pickup' and 'This shipment is embargoed. Cancel the pickup.'
   or 'This shipment is embargoed. Arrange a return to origin.'
 end
 local destination=C.destination(t)
 if here~=destination then return nil,t.phase=='pickup' and 'Dock at the pickup station' or 'Dock at the delivery station' end
 if t.kind=='ship_delivery' then return C.advanceShip(game,t,here) end
 if t.kind=='passenger' and t.phase=='pickup' and Ship.canFit(game.player,t.item,t.amount)<t.amount then return nil,'Clear your climate hold for the party' end
 if t.phase=='pickup' and Ship.canFit(game.player,t.item,t.amount)<t.amount then return nil,'Make room for the contracted cargo first' end
 local r=attach(game);local clock=game.universe.clock
 if t.kind=='passenger' then
  if t.phase=='pickup' then
   local ok=require('src.passengers').board(game.universe,r,t);detach(game,r,ok)
   return ok,ok and 'Party aboard' or 'Clear your climate hold for the party'
  end
  local fare=t.fare or 0
  local done=Tasks.arrive(game.universe,r,here,clock,game)
  detach(game,r,done)
  return done,done and ('Passengers delivered: paid '..fare..' CR') or 'Passengers missing'
 end
 if t.phase=='pickup' then
  local ok=Transport.load(game.universe,r,t);detach(game,r,ok)
  -- the loaded cargo is marked as the contract's (src/cargo_tags.lua)
  if ok and game.player.hold then
   for _,line in ipairs(t.manifest or {t}) do Hold.retag(game.player.hold,line.item,line.amount,false,C.tag(t)) end
  end
  return ok,ok and 'Contract cargo loaded' or 'Pickup stock is unavailable'
 end
 -- (delivery takes the contract's own stacks, not lookalikes)
 detach(game,r,false);C.untag(game,t);r=attach(game)
 local done=Tasks.arrive(game.universe,r,here,clock,game)
 local payment=r.credits or 0
 detach(game,r,done)
 return done,done and ('Delivered: paid '..payment..' CR') or 'Delivery could not be completed'
end
-- Where the contract's next step is done: a ship for a forward base is
-- handed over docked at the base itself, not at the node it's reached by.
function C.destination(t)
 if t.phase=='pickup' then return t.source end
 if t.kind=='ship_delivery' and t.fob then return 'sat:'..t.fob end
 return t.recoveryStop or t.target
end
-- Is the player carrying a ship to forward base satId? (They may dock there.)
function C.deliveringTo(u,satId)
 local t=owner(u).task
 return t and t.kind=='ship_delivery' and t.phase=='delivery' and t.fob==satId or false
end
-- The ship on your berth whose delivery this is, and its slot.
function C.contractShip(game,t)
 for slot,rec in pairs(game.player.carried or {}) do
  if rec.delivery==t.id then return rec,slot end
 end
end
function C.advanceShip(game,t,here)
 local u=game.universe;local clock=u.clock
 if t.phase=='pickup' then
  local r=attach(game)
  local def=Tasks.definitions[t.kind]
  def.complete(u,r,t,here,clock,game)
  local ok=t.phase=='delivery'
  detach(game,r,ok)
  if ok then return true,'Ship loaded onto your berth' end
  if not owner(u).task then return false,'The ship is no longer available: contract released' end
  return false,'No free berth fits the ship, or the dealer has no parking for it'
 end
 if not C.contractShip(game,t) then return false,'The contracted ship is not on your berths' end
 local r=attach(game)
 if t.fob and not t.fobMoored then
  -- moor it on a free mooring of the base (the same handover NPC haulers do)
  local SD=require('src.ship_delivery')
  local base=require('src.satellites').get(u,t.fob)
  local status,why=SD.handover({u=u,r=r,game=game},{sat=base})
  if status~='done' then detach(game,r,false);return false,why=='no free mooring fits the ship' and 'No free mooring here fits the ship' or 'The ship could not be moored' end
  here=t.target
 end
 local done=Tasks.arrive(u,r,here,clock,game)
 local pay=r.credits or 0
 detach(game,r,done)
 if done then return true,('Ship delivered: paid %d CR'):format(pay) end
 return false,'No parking free at the dealer yet. Try again shortly.'
end
local function failLoaded(game,r,reason)
 local u,t=game.universe,r.task
 C.untag(game,t)
 -- Loaded goods already left source inventory. The failed shipment
 -- must never go back on the board as an available pickup.
 Tasks.release(u,r,reason,u.clock)
 Tasks.state(u).offers[t.id]=nil
 r.contractLoss={kind=t.kind,reason=reason}
 return C.lossNotice(game)
end

function C.lossNotice(game)
 local loss=owner(game.universe).contractLoss
 if not loss then return end
 local leg=loss.kind=='passenger' and 'Passenger' or loss.kind=='ship_delivery' and 'Ship delivery' or 'Freight'
 local cause=loss.reason=='ship wrecked' and 'ship wrecked' or 'cargo reported lost'
 return ('%s contract failed · %s · no payment'):format(leg,cause)
end

function C.onWreck(game,ship)
 local r=owner(game.universe)
 local t=r.task
 if not t then return end
 if t.phase=='pickup' then
  Tasks.release(game.universe,r,'ship wrecked before pickup',game.universe.clock)
  return 'Contract released · pickup still available'
 end
 if t.phase~='delivery' then return end
 if t.kind=='transport' and (ship.cargo[t.item] or 0)>0 then
  -- The cargo is still in the world. Keep the shipment and its
  -- settlement open so the replacement ship can recover and deliver it.
  return 'Freight contract still active · recover cargo from the wreck'
 end
 if t.kind=='ship_delivery' then return failLoaded(game,r,'ship wrecked') end
 if t.kind=='passenger' and (ship.cargo[t.item or 'passengers'] or 0)>0 then
  if t.notable then require('src.notables').survived(game.universe,t.notable,t.source) end
  return failLoaded(game,r,'ship wrecked')
 end
end

-- The VIP left the ship in flight (src/notables.lua N.airlock): the
-- contract ends there, unpaid, and nobody is coming to collect.
function C.endVIP(game,reason)
 local u=game.universe;local r=owner(u);local t=r.task
 if not (t and t.notable) then return end
 Tasks.state(u).offers[t.id]=nil
 t.settled=true   -- (no courier-standing charge: the faction is about to learn far worse)
 Tasks.release(u,r,reason,u.clock)
 r.contractLoss={kind=t.kind,reason=reason}
end

-- Time limits. A contract with t.deadline (set from the offer's
-- timeLimit when it's booked) that runs over lapses: the faction it was
-- for takes the standing hit (t.lapseStanding), and the job is off. If
-- what was carried is still aboard, it stays there, held, until the next
-- dock, where the station's staff take it off (C.collectLapsed). Any
-- contract kind can use it; only VIP runs set a time limit today.
function C.expire(u,clock)
 local r=owner(u);local t=r.task
 if not (t and t.deadline and not t.lapsed and clock>t.deadline) then return end
 t.lapsed=true
 local Rep=require('src.reputation')
 local f=t.faction or Rep.ofNode(L.canonical(t.target))
 Rep.addStanding(u,f,t.lapseStanding or -10)
 local who=t.vipName or (t.kind=='passenger' and 'The party' or 'The cargo')
 if t.phase=='delivery' then
  if t.notable then require('src.notables').held(u,t.notable) end
  require('src.notify').post(u,{kind='contract',title='Contract overdue',text=who..' is overdue. The next station you dock at will take them off your ship.'})
 else
  Tasks.release(u,r,'overdue',clock)
  require('src.notify').post(u,{kind='contract',title='Contract overdue',text='You never made the pickup. The booking is cancelled.'})
 end
end
-- Docked with a lapsed contract's goods or party aboard: they're taken off
-- here and the contract ends unpaid. Returns a message, or nil.
function C.collectLapsed(game)
 local here=C.station(game);local u=game.universe;local r=owner(u);local t=r.task
 if not (here and t and t.lapsed) then return end
 C.untag(game,t)
 local p=game.player;local item=t.item;local n=math.min(t.amount or t.party or 0,p.cargo[item] or 0)
 if n>0 then
  if p.hold then Hold.take(p.hold,item,n);p.cargo=Hold.totals(p.hold) else p.cargo[item]=p.cargo[item]-n end
  Ship.updateMass(p)
  -- goods are impounded into the station's stock; people walk off
  if not require('src.data').items[item].passengers then Stock.add(u,here,item,n) end
 end
 Tasks.state(u).offers[t.id]=nil
 t.settled=true
 Tasks.release(u,r,'lapsed',u.clock)
 if t.notable then require('src.notables').leftAt(u,t.notable,L.canonical(here)) end
 return n>0 and ('Station staff took %s off your ship'):format(t.vipName or ('%d %s'):format(n,require('src.data').items[item].name)) or nil
end

function C.cargoMissing(game)
 local t=C.active(game)
 return game.player and t and t.kind=='transport' and t.phase=='delivery'
  and (game.player.cargo[t.item] or 0)<t.amount
end

function C.reportLoss(game)
 if not C.station(game) or not C.cargoMissing(game) then return nil,'Dock with missing freight to report a loss' end
 return true,failLoaded(game,owner(game.universe),'cargo reported lost')
end

function C.cancel(game)
 local here=C.station(game);local t=C.active(game)
 if not here or not t then return nil,'Dock at a station to cancel your contract' end
 C.untag(game,t)
 if t.kind=='passenger' then
  -- the party gets off here, unpaid
  local p=game.player;local item=t.item or 'passengers';local n=math.min(t.party or 0,p.cargo[item] or 0)
  if n>0 then
   if p.hold then Hold.take(p.hold,item,n);p.cargo=Hold.totals(p.hold) else p.cargo[item]=p.cargo[item]-n end
   Ship.updateMass(p)
  end
  if t.phase=='delivery' then Tasks.state(game.universe).offers[t.id]=nil end
  Tasks.release(game.universe,owner(game.universe),'cancelled',game.universe.clock)
  if t.notable and t.phase=='delivery' and n>0 then
   -- a VIP put down where someone wants them is a VIP handed over (the
   -- cartel holds anyone; a power hostile to the cartel arrests its people)
   local NB,Rep=require('src.notables'),require('src.reputation')
   local captor=Rep.ofNode(L.canonical(here))
   if here~=t.source and NB.capture(game.universe,t.notable,here) then
    return true,('%s handed over to %s'):format(t.vipName or 'The VIP',Rep.FACTIONS[captor].name)
   end
   NB.leftAt(game.universe,t.notable,L.canonical(here))
   return true,('Contract cancelled: %s got off here'):format(t.vipName or 'the VIP')
  end
  return true,t.phase=='delivery' and 'Contract cancelled: the party got off here' or 'Contract cancelled'
 end
 if t.kind=='ship_delivery' then
  if t.phase=='delivery' then
   -- the ship goes back on the lot it came from
   local rec,slot=C.contractShip(game,t)
   if here~=t.source then return nil,'Bring the ship back to the shipyard to cancel' end
   if rec then
    local s=require('src.dealers').state(game.universe,here)
    if not s then return nil,'The shipyard cannot take the ship back' end
    local lot=rec.lot or {hull=rec.hull,loadout=rec.loadout,price=t.price}
    lot.armor=rec.armor or lot.armor
    -- (a ship you ordered: release refunds the order, so the lot is for sale again)
    lot.soldTo=nil
    s.lots[#s.lots+1]=lot
    -- an NPC buyer paid up front: its money comes back (as in A.pendingDeliveries)
    local buyer=t.npcOwner and game.universe.npcs[t.npcOwner]
    if buyer then
     buyer.credits=(buyer.credits or 0)+(t.price or 0)+(t.npcFee or 0)
     require('src.accounts').pay(game.universe,here,t.price or 0,'bought','ship:'..tostring(t.hull))
    end
    game.player.carried[slot]=nil;Ship.updateMass(game.player)
   end
  end
  Tasks.release(game.universe,owner(game.universe),'cancelled',game.universe.clock)
  return true,'Contract cancelled'
 end
 if t.phase=='delivery' then
  if here~=Transport.returnStation(t) then return nil,'Return the cargo to its origin to cancel' end
  if Transport.recoveryMode(game.universe,t,here,game.universe.clock)=='return' then
   t.recoveryStop=here
   return C.finishRecovery(game)
  end
  if (game.player.cargo[t.item] or 0)<t.amount then return nil,'Replace missing cargo before returning it' end
  local p=game.player
  if p.hold then assert(Hold.take(p.hold,t.item,t.amount)==t.amount);p.cargo=Hold.totals(p.hold)
  else p.cargo[t.item]=p.cargo[t.item]-t.amount end
  Stock.add(game.universe,t.source,t.item,t.amount);Ship.updateMass(p)
 end
 Tasks.release(game.universe,owner(game.universe),'cancelled',game.universe.clock)
 return true,'Contract cancelled'
end
return C
