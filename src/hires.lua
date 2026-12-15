-- The player's hires out in the world: who they fight, where they fly and
-- what they've been told to do. The squad itself (pay, loyalty, the
-- offline plan) is in src/squads.lua; this is the part that needs a live
-- ship or the player's orders.
--
-- Orders are kept on the record (r.hireOrder), so they save and the
-- offline plan follows them too:
--   follow  (the default) fly on the player's wing, dock where it docks,
--           and take the lane or cycler after it
--   hold    stay at the place it was told (r.hireHold, a node)
--   dock    dock at a station and wait there (r.hireDock)
--   home    go back to its home station and wait there
-- "Attack my target" isn't a standing order: each live hire takes the
-- player's current lock (e.hireTarget) until it's dead or gone.
local T=require('src.tuning')
local L=require('src.locations')
local S=require('src.squads')
local H={}

H.ORDERS={'follow','hold','attack','dock','home'}

local function gone(o) return not o or o.dead or o.removed or not o.body or o.body:isDestroyed() end

function H.record(game,e)
 if not e or e.isPlayer or e.drone then return end
 local u=game.universe
 local r=e.alifeRecord or (e.alifeId and u.npcs[e.alifeId])
 return r and S.hiredBy(u,r) and r or nil
end

function H.order(r) return r and r.hireOrder or 'follow' end

-- The live ships of the player's hires, in squad order, on the player's map.
function H.online(game)
 local list={}
 local online=game.alifeOnline or {}
 for _,r in ipairs(S.hires(game.universe)) do
  local e=online[r.id]
  if e and not gone(e) then list[#list+1]=e end
 end
 return list
end

-- Where a record is, as a node it could be told to hold at.
local function nodeOf(game,r,e)
 if e and not gone(e) and game.fieldId and require('src.fields')[game.fieldId] then
  local x,y=e.body:getPosition()
  return L.nearest(game.fieldId,x,y,game.universe.clock or 0)
 end
 return r.node or (r.route and r.route[r.index])
end

-- Give r an order. Returns true, or false and why not.
function H.command(game,r,order)
 local u=game.universe
 if not S.hiredBy(u,r) then return false,'not hired' end
 local e=(game.alifeOnline or {})[r.id]
 if order=='attack' then
  local t=game.player and game.player.lock
  if gone(t) or t.dockState or require('src.combat').allied(u,game.player,t) then return false,'no target' end
  if not e then return false,'not here' end
  -- (it won't turn its guns on its own faction or crew for you)
  if require('src.combat').allied(u,e,t) then return false,'own side' end
  e.hireTarget=t
  return true
 end
 r.hireHold,r.hireDock=nil,nil
 if e then e.hireTarget,e.hireHoldX,e.hireHoldY=nil,nil,nil end
 if order=='hold' then
  local node=nodeOf(game,r,e)
  if not node then return false,'nowhere to hold' end
  r.hireHold=node
  if e then e.hireHoldX,e.hireHoldY=e.body:getPosition() end
 elseif order=='dock' then
  -- the player's station if docked, else the station nearest the hire
  local st,docked=S.playerNode(game)
  if not docked then
   st=nil
   local area=e and game.fieldId or r.area
   local f=area and require('src.fields')[area]
   local best,bd
   local x,y
   if e then x,y=e.body:getPosition() end
   for _,id in ipairs(f and f.stationIds or {}) do
    local sx,sy=L.position(id,u.clock or 0)
    local d=x and (sx-x)^2+(sy-y)^2 or 0
    if not bd or d<bd then best,bd=id,d end
   end
   st=best
  end
  if not st then return false,'no station here' end
  r.hireDock=st
 elseif order=='home' then
  if not require('src.npc_home').get(r,u) then return false,'no home' end
 elseif order~='follow' then return false,'unknown order' end
 r.hireOrder=order~='follow' and order or nil
 -- (a new order replaces whatever the squad plan gave it)
 if r.task and r.task.kind:match('^squad_') then
  require('src.tasks').release(u,r,'new orders',u.clock or 0)
 end
 return true
end

-- Every hire at once (the squad orders menu). Returns how many took it.
function H.commandAll(game,order)
 local n,why=0
 for _,r in ipairs(S.hires(game.universe)) do
  local ok,w=H.command(game,r,order)
  if ok then n=n+1 else why=why or w end
 end
 return n,why
end

-- Who a live hire should be shooting, if anyone: the ship the player told
-- it to take, else whoever is shooting the player, else whatever the
-- player is fighting. hostile is src/security.lua's test.
function H.target(game,e,hostile)
 local p=game.player
 if not p or p.dead or gone(p) then return end
 local t=e.hireTarget
 if t and (gone(t) or t.dockState) then e.hireTarget,t=nil,nil end
 if t then return t end
 local a=p.aggressor
 if a and not gone(a) and p.lastHitTime and game.time-p.lastHitTime<T.squadHitMemory and hostile(game,e,a) then return a end
 local l=p.lock
 if l and not gone(l) and l.aggressor==p and hostile(game,e,l) then return l end
end

-- Is o fair game for hire e because of the player? (src/security.lua)
function H.foe(game,e,o)
 local p=game.player
 if not p or p.dead or not o then return false end
 if o==e.hireTarget then return true end
 if o==p.aggressor and p.lastHitTime and game.time-p.lastHitTime<T.squadHitMemory then return true end
 local actor=require('src.combat').controller(o)
 return actor.aggressor==p or o.aggressor==p
end

-- Formation slots on the player's wing: a wedge behind it, alternating
-- sides, a step further back and out for each pair.
function H.slot(i)
 local rank=math.ceil(i/2)
 local side=i%2==1 and -1 or 1
 return -T.hireWingBack*rank,side*T.hireWingSpread*rank
end

-- Where live hire e should be right now if it's flying with the player:
-- x, y, the player's velocity and the heading to face. Nil when it
-- shouldn't be flying in formation (fighting near the player, holding,
-- docking, or the player isn't flying on this map).
function H.station(game,e,r,fighting)
 local p=game.player
 if not p or p.dead or gone(p) or p.dockState or game.state=='docked' then return end
 local order=H.order(r)
 local x,y=e.body:getPosition()
 if order=='hold' then
  if fighting or not e.hireHoldX then return end
  return e.hireHoldX,e.hireHoldY,0,0,nil
 end
 if order~='follow' then return end
 local px,py=p.body:getPosition()
 local far=(px-x)^2+(py-y)^2>T.hireLeash^2
 -- (a fight is fine close by; strung out past the leash it breaks off)
 if fighting and not far then return end
 local index=1
 for i,o in ipairs(H.online(game)) do if o==e then index=i end end
 local vx,vy=p.body:getLinearVelocity()
 local speed=math.sqrt(vx*vx+vy*vy)
 local a=speed>T.hireHeadingSpeed and math.atan2(vy,vx) or p.body:getAngle()
 local back,side=H.slot(index)
 local c,s=math.cos(a),math.sin(a)
 return px+c*back-s*side,py+s*back+c*side,vx,vy,a
end

-- What hires say about themselves in the roster and on the HUD.
local PHASE={follow='On your wing',hold='Holding',dock='Docked, waiting',home='Home, waiting'}
local GOING={hold='Going to hold',dock='Going to dock',home='Heading home'}
function H.status(game,r)
 local e=(game.alifeOnline or {})[r.id]
 if e and e.hireTarget and not gone(e.hireTarget) then return 'Attacking your target' end
 if e and e.aiCombat then return 'Fighting' end
 local order=H.order(r)
 local docked=(e and e.dockState) or (not e and r.state=='docked')
 if order=='follow' then
  local q=S.playerSquad(game.universe)
  local with=q and q.playerNode and L.canonical(r.node or '')==L.canonical(q.playerNode)
  if docked then return with and q.playerDocked and 'Docked with you' or 'Docked' end
  if not e then return with and 'With you' or 'Catching up' end
 end
 if (order=='dock' or order=='home') and not docked then return GOING[order] end
 if order=='hold' and not e and r.state~='idle' and r.taskStatus~='holding where you said' then return GOING.hold end
 return PHASE[order] or order
end

-- Where a hire is, in words: its station or area.
function H.where(game,r)
 local e=(game.alifeOnline or {})[r.id]
 if e and game.player and not game.player.dead then
  local px,py=game.player.body:getPosition();local x,y=e.body:getPosition()
  return ('%.1f km away'):format(math.sqrt((px-x)^2+(py-y)^2)/1000)
 end
 local node=r.node or (r.route and r.route[r.index])
 if r.state=='transit' then return 'In transit' end
 local loc=node and L.byId[node]
 if loc then
  local f=require('src.fields')[loc.area]
  local name=loc.kind=='station' and loc.name or nil
  local area=f and f.name or loc.area
  return name and name..' ('..area..')' or area
 end
 return '?'
end

-- A hire is gone (killed, or quit): kept for the roster, and told to the
-- player as a toast the next time the squad updates with a game (H.flush).
function H.lost(u,r,how)
 if not r then return end
 local name=require('src.origins').display(r) or r.id
 u.hireLosses=u.hireLosses or {}
 table.insert(u.hireLosses,1,{id=r.id,name=name,how=how,clock=u.clock or 0,ship=r.ship and r.ship.hull})
 while #u.hireLosses>T.hireLossKeep do table.remove(u.hireLosses) end
 u.hireNotices=u.hireNotices or {}
 u.hireNotices[#u.hireNotices+1]=name..' '..how
end
function H.flush(game)
 local u=game.universe
 local list=u.hireNotices
 if not list or #list==0 then return end
 u.hireNotices=nil
 for _,line in ipairs(list) do if game.toast then game:toast(line:upper(),3) end end
end

-- The player died (B-064). Its hires stay where it fell, by the wreck,
-- until it wakes and they come to it; each loses loyalty, and any that
-- had little left walks out of the contract.
function H.playerDied(game)
 local u=game.universe
 for _,r in ipairs(S.hires(u)) do
  r.loyalty=math.max(0,(r.loyalty or T.squadJoinLoyalty)-T.hireDeathLoyalty)
  if r.loyalty<=0 then
   require('src.npc_history').note(u,r,'quit')
   S.dismiss(game,r,true)
   r.squadFreeUntil=(u.clock or 0)+T.squadQuitRest
   H.lost(u,r,'left your squad when you died')
  elseif H.order(r)=='follow' then
   -- (the wreck's node: S.playerNode has nothing while you're dead)
   local e=(game.alifeOnline or {})[r.id]
   local node=nodeOf(game,r,e)
   if node then r.hireOrder,r.hireHold='hold',node;r.hireGuarding=true end
  end
 end
end
-- Awake again: hires guarding the wreck come back to the player.
function H.playerWoke(game)
 for _,r in ipairs(S.hires(game.universe)) do
  if r.hireGuarding then r.hireGuarding=nil;H.command(game,r,'follow') end
 end
end

return H
