local Live=require('src.live_ships')
--[[
	Squads and battlegroups: NPCs that work as a group.

	A squad is a saved record of ships that move and fight together. Its
	leader chooses the work and the members follow: they go wherever the
	leader goes, dock where it docks and hold where it holds. When the
	leader dies the highest-ranked member takes over. A squad that has lost
	half its ships, or is badly hurt, goes home to regroup: it repairs there
	while new recruits join it.

	A battlegroup is a set of squads plus a flagship (a large hull) in one
	planet system. The flagship patrols the planet on its own; the squads
	sweep the planet and its moons on their own. When the flagship comes
	under attack, the group calls the nearest free squads to it. A squad
	losing a fight calls one other squad for backup the same way.

	  u.squads = { nextId, squads = { [id] = squad }, groups = { [id] = group } }
	  squad = { id, kind, group, faction, size, leader, members = {ids},
	            goal = 'patrol' | 'respond' | 'regroup', respond = {node, untilT},
	            beat (sweep position), regroups }
	  group = { id, kind, faction, system, flagship, flagshipDue, sizes = {n...},
	            callUntil }
	  record: r.squad = squad id, r.battlegroup = group id, r.flagship = true

	Everything here is generic: a kind's profile (Squads.profiles) says how
	big its squads are, what its flagship flies and where it sweeps. Police
	were the first kind; mining crews and bounty hunter crews follow.

	Crews (miners, hunters) are a choice, not a rule: each ship rolls once
	against its independence trait (src/personality.lua) whether it is the
	kind that joins a crew (r.crewMinded); loners never do. A crew flies
	and works together: the boss takes a job off the board, and each
	member takes the same kind of job at the same place where the board
	has one (another mine job at the boss's drill site), going to where
	that job is picked up if it has to. Where there is only the one job
	(a site bounty), members fly with the boss as escorts, as police
	squad members do.

	Who pays a squad's members is part of its profile. Police are paid by
	their faction. A mining crew's members are paid a wage by their leader
	(the crew boss), who takes a cut of every load they sell. Members of a
	squad paid by its leader have a loyalty (0..1, r.loyalty): it rises
	while they are paid and falls while they aren't, or while another crew
	in the system pays clearly better. At zero they quit and work alone for
	a while; below T.squadPoachLoyalty a better-paying crew with room takes
	them. The same rules run whether the ships are on screen or not, since
	they only touch records.

	  squad.payer = 'faction' | 'leader' | 'player';  squad.wage = credits an hour

	The player leads one squad of hires (B-064), squad/player, under the
	same rules: its leader is 'player', wages come out of the player's
	credits, and a hire who goes unpaid or is offered clearly more by a
	crew in its system quits or is poached like any member. Hires follow
	the player's last known place (the station it is docked at, else the
	nearest buoy or station). The player hires and releases them by hailing
	(src/npc_chat.lua calls S.hire and S.dismiss).
]]
local L=require('src.locations')
local Fields=require('src.fields')
local T=require('src.tuning')
local Tasks=require('src.tasks')
local G=require('src.travelgraph')
local data=require('src.data')
local Trace=require('src.alife_trace')
local S={profiles={}}

local function alive(r) return r and r.state~='dead' and r.state~='escaped' end
local function hash(s,salt)
 local n=salt or 17
 for i=1,#s do n=(n*31+s:byte(i))%2147483647 end
 for _=1,3 do n=(n*48271)%2147483647 end
 return n
end

function S.state(u)
 u.squads=u.squads or {nextId=0,squads={},groups={}}
 return u.squads
end
function S.get(u,id) return id and S.state(u).squads[id] end
function S.group(u,id) return id and S.state(u).groups[id] end
-- A ship's squad, only if the squad still lists it: a squad id the ship
-- kept after leaving may now belong to another group's squad, and
-- following that leader drags it off its beat.
function S.of(u,r)
 local q=r and S.get(u,r.squad)
 if not q or q.group~=r.battlegroup then return end
 for _,id in ipairs(q.members) do if id==r.id then return q end end
end
function S.isLeader(u,r) local q=S.of(u,r);return q~=nil and q.leader==r.id end
function S.members(u,q)
 local out={}
 for _,id in ipairs(q.members) do local m=u.npcs[id];if alive(m) and m.squad==q.id then out[#out+1]=m end end
 return out
end
local function armorFraction(r)
 local max=require('src.npc_repair').maximum(r)
 return max>0 and (r.ship.armor or 0)/max or 1
end
-- Do a and b fight on the same side as one group (squadmates, or a squad
-- and its battlegroup's flagship)?
function S.allied(u,a,b)
 if not a or not b or a==b or not u.squads then return false end
 if a.squad and a.squad==b.squad then return true end
 return a.battlegroup~=nil and a.battlegroup==b.battlegroup
end
-- How many of r's allies are in its area right now.
function S.alliesHere(u,r)
 if not r or not (r.squad or r.battlegroup) or not u.squads then return 0 end
 local n=0
 for _,o in pairs(u.npcs) do
  if o~=r and alive(o) and o.area==r.area and S.allied(u,r,o) then n=n+1 end
 end
 return n
end

-- Profiles ---------------------------------------------------------------------
-- profile = {
--   sizes = {min, max}          squad size, rolled once per squad slot
--   squads(area) -> n           how many squads a system keeps
--   flagshipHull(faction) -> hull id or nil
--   sweep(group, squad) -> list of nodes the squad leader works through
--   authorize(r, group)         grants the ship needs to work the whole system
-- }
function S.profile(kind,def) S.profiles[kind]=def end

-- The planet a map belongs to (a moon's parent, or itself).
function S.system(area)
 local m=Fields.moons[area]
 return m and m.parent or area
end
-- The places in a system a squad may work: the planet and the moons its
-- faction holds (or nobody holds). Dark grids are never on a police beat.
function S.systemAreas(system,faction)
 local Access=require('src.npc_access')
 local areas={system}
 for _,moon in ipairs(Fields.moonsOf(system)) do
  local m=Fields.moons[moon]
  if Fields[moon] and not m.dark and not require('src.dark').isDarkArea(moon) then
   local owner=Access.owner(moon)
   if owner==nil or owner==faction then areas[#areas+1]=moon end
  end
 end
 return areas
end
-- A node to visit in an area: a patrol station, else any station, else a
-- buoy, else its holding point. (Several so squads don't stack up.)
local function areaNodes(area)
 local f=Fields[area];local out={}
 for _,id in ipairs(L.stations(area,'patrol')) do out[#out+1]=id end
 if #out==0 then for _,id in ipairs(L.stations(area)) do out[#out+1]=id end end
 for _,id in ipairs(f.buoyIds or {}) do out[#out+1]=id end
 if #out==0 and f.holdingId then out[1]=f.holdingId end
 return out
end

S.profile('police',{
 sizes={1,4},
 squads=function(area) local f=Fields[area];return math.max(2,f.alifeSecurity and f.alifeSecurity.patrol or 2) end,
 -- the heaviest hull in the faction's own service fleet
 flagshipHull=function(faction)
  local fleets=require('src.npc_templates').patrol.purchase.fleets or {}
  local best,armor
  for _,id in ipairs(fleets[faction or ''] or {}) do
   local h=data.hulls[id]
   if h and (not armor or (h.armor or 0)>armor) then best,armor=id,h.armor or 0 end
  end
  return best
 end,
 -- planet node, moon node, planet node, next moon node ... each squad
 -- starts on a different moon so they spread round the system
 sweep=function(group,q)
  local areas=S.systemAreas(group.system,group.faction)
  local planet=areaNodes(group.system)
  local beat={}
  local n=tonumber((q.id or ''):match('%d+$')) or 0
  if #areas==1 then
   for i=1,#planet do beat[#beat+1]=planet[(i+n-1)%#planet+1] end
   return beat
  end
  for i=2,#areas do
   local moon=areaNodes(areas[(i+n-2)%(#areas-1)+2])
   if #planet>0 then beat[#beat+1]=planet[(i+n)%#planet+1] end
   if #moon>0 then beat[#beat+1]=moon[(n%#moon)+1] end
  end
  return beat
 end,
 authorize=function(r,group)
  r.authorizations=r.authorizations or {}
  for _,area in ipairs(S.systemAreas(group.system,group.faction)) do
   if not require('src.npc_access').authorized(r,'police',group.faction,area) then
    r.authorizations[#r.authorizations+1]={kind='police',issuer=group.faction,jurisdiction=area}
   end
  end
 end,
})

-- Mining crews: a boss and a few miners sharing a system, working the
-- boss's drill site together.
S.profile('miner',{
 sizes={2,4},
 payer='leader',
 boardWork=true,
 squads=function() return 0 end,
 flagshipHull=function() return nil end,
 sweep=function() return {} end,
 authorize=function() end,
 -- each crew pays a little differently, so some pay better than others
 wage=function(q) return T.minerCrewWage*(.8+(hash(q.id,5)%41)/100) end,
})

-- Bounty hunter crews: the boss takes the bounty, the crew flies with it
-- and shares its fights (S.sharedTarget); the boss pays them out of it.
S.profile('hunter',{
 sizes={2,3},
 payer='leader',
 boardWork=true,
 squads=function() return 0 end,
 flagshipHull=function() return nil end,
 sweep=function() return {} end,
 authorize=function() end,
 wage=function(q) return T.hunterCrewWage*(.8+(hash(q.id,7)%41)/100) end,
})

-- Groups -----------------------------------------------------------------------
function S.ensureGroup(u,kind,system,faction)
 local state=S.state(u)
 local id='bg/'..kind..'/'..system
 local g=state.groups[id]
 if g then return g end
 local profile=S.profiles[kind]
 g={id=id,kind=kind,system=system,faction=faction,sizes={},squads={}}
 for i=1,profile.squads(system) do
  local lo,hi=profile.sizes[1],profile.sizes[2]
  g.sizes[i]=lo+hash(id..'/'..i)%(hi-lo+1)
 end
 state.groups[id]=g
 return g
end
-- How many ships a group wants: its flagship plus every squad slot.
function S.desired(u,kind,system,faction)
 if not faction then return 0 end
 local g=S.ensureGroup(u,kind,system,faction)
 local n=S.profiles[kind].flagshipHull(faction) and 1 or 0
 for _,size in ipairs(g.sizes) do n=n+size end
 return n
end
local function newSquad(u,g,slot)
 local state=S.state(u)
 state.nextId=state.nextId+1
 local q={id='squad/'..state.nextId,kind=g.kind,group=g.id,faction=g.faction,slot=slot,
  size=g.sizes[slot] or g.sizes[#g.sizes] or 2,members={},goal='patrol',beat=0,regroups=0}
 local profile=S.profiles[g.kind]
 q.payer=profile.payer or 'faction'
 if profile.wage then q.wage=profile.wage(q) end
 state.squads[q.id]=q
 g.squads[#g.squads+1]=q.id
 return q
end
-- Give a freshly built ship the flagship's hull.
local function refit(u,r,hull,area)
 local Supply=require('src.npc_ship_supply')
 -- a faction with a military yard needs a finished one on its lot
 local owner=require('src.npc_access').owner(area)
 if require('src.dealers').serviceYard(owner) then
  local ship=Supply.fromYard(u,owner,{hulls={hull}})
  if not ship then return false end
  r.ship=ship
  return true
 end
 -- no yard: the faction fields no flagship (ships aren't made on the spot)
 do return false end
 return true
end
-- The squad's members fly at the pace of its slowest ship.
local function pace(u,q)
 local slow
 for _,m in ipairs(S.members(u,q)) do
  m.ownSpeed=m.ownSpeed or m.speed
  if not slow or m.ownSpeed<slow then slow=m.ownSpeed end
 end
 local leader=u.npcs[q.leader]
 for _,m in ipairs(S.members(u,q)) do
  m.speed=slow or m.speed
  -- one lane for the whole squad, so they fly it side by side
  if leader and m~=leader and leader.spread then m.spread=leader.spread+((#m.id%3)-1)*120 end
 end
end
function S.join(u,q,r)
 for _,id in ipairs(q.members) do if id==r.id then return end end
 q.members[#q.members+1]=r.id
 r.squad=q.id;r.battlegroup=q.group
 if q.payer~='faction' then r.loyalty=r.loyalty or T.squadJoinLoyalty end
 if q.payer~='player' and (not q.leader or not alive(u.npcs[q.leader])) then q.leader=r.id end
 pace(u,q)
end
function S.leave(u,r)
 local q=S.of(u,r)
 if q then
  for i,id in ipairs(q.members) do if id==r.id then table.remove(q.members,i);break end end
  if q.leader==r.id then q.leader=nil end
 end
 r.squad=nil;r.loyalty=nil
end

-- The squad kind a ship serves in, if any.
-- The crew kind a ship's work fits (miner, hunter), whatever its mind.
function S.crewKind(r)
 if r.wildcat then return end
 local kind=r.squadKind
 if not kind then
  if r.populationGroup=='miner' then kind='miner' elseif r.populationGroup=='hunter' then kind='hunter' end
 end
 return kind and S.profiles[kind] and S.profiles[kind].payer=='leader' and kind or nil
end
function S.kindOf(r)
 if r.populationGroup=='patrol' then return 'police' end
 return S.crewKind(r) or r.squadKind
end
-- Does this captain join crews at all? Rolled once, saved: the more
-- independent, the likelier a loner (T.crewIndependence weights it).
function S.crewMinded(r)
 if r.crewMinded==nil then
  local roll=hash(r.id or '',29)/2147483647
  r.crewMinded=roll>=require('src.personality').independence(r)*T.crewIndependence
 end
 return r.crewMinded
end
-- Can r found a crew? An ambitious captain with the money to pay one.
function S.founder(r)
 return (require('src.personality').ensure(r).ambition or 0)>=T.crewFounderAmbition
  and (r.credits or 0)>=T.crewFounderCredits
end
-- A crew-kind ship with no crew: a founder starts one and hires; a
-- crew-minded one signs on with the best-paying crew in its system that
-- has room and a boss who can pay; anyone else works alone. Crews have
-- no fixed slots: they exist because someone founded them.
function S.crewUp(game,r)
 local u=game.universe or game
 local kind=S.crewKind(r)
 if not kind or not alive(r) or S.of(u,r) then return end
 local system=S.system(r.home or r.area)
 local faction=require('src.npc_access').owner(system) or 'independent'
 local g=S.ensureGroup(u,kind,system,faction)
 local clock=u.clock or 0
 if S.founder(r) then
  local q=newSquad(u,g,#g.squads+1)
  local lo,hi=S.profiles[kind].sizes[1],S.profiles[kind].sizes[2]
  q.size=lo+hash(q.id,11)%(hi-lo+1)
  S.join(u,q,r)
  Trace.note(r,clock,'squad','founded '..q.id..' (hiring at '..math.floor(q.wage)..'/h)')
  return q
 end
 if not S.crewMinded(r) then return end
 local best
 for _,id in ipairs(g.squads) do
  local q=S.get(u,id);local boss=q and u.npcs[q.leader or '']
  if q and alive(boss) and #S.members(u,q)<q.size and (boss.credits or 0)>=q.wage*T.crewHireHours
   and (not best or q.wage>best.wage) then best=q end
 end
 if best then
  S.join(u,best,r)
  Trace.note(r,clock,'squad','signed on with '..best.id)
  return best
 end
end
-- Put a ship into its system's battlegroup: as the flagship if there is
-- none (fresh ships only: an existing one isn't rebuilt), else into the
-- squad that most needs it, else a new squad.
function S.enlist(game,r,fresh)
 local u=game.universe or game
 local kind=S.kindOf(r)
 local profile=kind and S.profiles[kind]
 if not profile or not alive(r) then return end
 if profile.payer=='leader' then return S.crewUp(game,r) end
 local system=S.system(r.home or r.area)
 local faction=require('src.npc_access').owner(system)
 -- (police serve a faction; a mining crew works wherever it lives)
 if not faction and profile.payer=='leader' then faction='independent' end
 if not faction then return end
 local g=S.ensureGroup(u,kind,system,faction)
 r.battlegroup=g.id
 profile.authorize(r,g)
 local clock=u.clock or 0
 local hull=profile.flagshipHull(faction)
 if fresh and hull and not alive(u.npcs[g.flagship or '']) and clock>=(g.flagshipDue or 0) then
  if refit(u,r,hull,system) then
   g.flagship=r.id;r.flagship=true;r.label=(r.label or 'Police')..' Flagship'
   Trace.note(r,clock,'squad','took command of '..g.id..' as flagship ('..hull..')')
   return
  end
 end
 -- the slot furthest below strength, then any slot with no squad at all
 local best,gap
 local used={}
 for _,id in ipairs(g.squads) do
  local q=S.get(u,id)
  if q then
   used[q.slot or 0]=true
   local missing=q.size-#S.members(u,q)
   if missing>0 and (not gap or missing>gap) then best,gap=q,missing end
  end
 end
 if not best then
  for slot=1,#g.sizes do if not used[slot] then best=newSquad(u,g,slot);break end end
 end
 if not best and profile.payer=='leader' then return end
 if not best then
  -- every squad is full: the smallest takes the extra ship
  for _,id in ipairs(g.squads) do
   local q=S.get(u,id)
   if q and (not best or #q.members<#best.members) then best=q end
  end
 end
 best=best or newSquad(u,g,1)
 S.join(u,best,r)
 Trace.note(r,clock,'squad','joined '..best.id..(best.leader==r.id and ' as leader' or ''))
 return best
end

-- Tasks ------------------------------------------------------------------------
-- These are never on the board: the squad hands them out.
local function route(node,target,clock)
 if L.canonical(node)==L.canonical(target) then return {node,node} end
 return G.live(node,target,clock)
end
local function squadTask(kind,docking)
 return {
  docks=function(r,id) return r.task.dock and L.canonical(id)==L.canonical(r.task.target) end,
  stay=function(r) return r.task.duration or T.patrolInspect end,
  eligible=function() return false end,
  plan=function(t,node,clock) return route(node,t.target,clock) end,
  complete=function(u,r,t,node) return L.canonical(node)==L.canonical(t.target) end,
 }
end
Tasks.register('squad_sweep',squadTask('squad_sweep'))
Tasks.register('squad_follow',squadTask('squad_follow'))
Tasks.register('squad_respond',squadTask('squad_respond'))
Tasks.register('squad_regroup',squadTask('squad_regroup'))

local function give(u,r,kind,target,clock,dock,duration,phase)
 u.squads.taskSerial=(u.squads.taskSerial or 0)+1
 r.task={id='squad-task/'..u.squads.taskSerial,kind=kind,target=target,source=r.node,
  dock=dock and L.get(target).kind=='station' or false,duration=duration,phase=phase,assigned=clock}
 r.taskWorker=true;r.taskStatus=phase
 return r.task
end
-- A leader's next stop on its beat. Docks now and then (or when it needs
-- repair or supplies) like any patrol.
local function nextSweep(u,r,q,g,node,clock)
 local profile=S.profiles[q.kind]
 local beat=profile.sweep(g,q)
 if #beat==0 then return end
 local Repairs=require('src.npc_repair');local Supplies=require('src.supplies')
 for _=1,#beat do
  q.beat=(q.beat or 0)%#beat+1
  local target=beat[q.beat]
  if L.canonical(target)~=L.canonical(node) and route(node,target,clock) then
   local station=L.get(target).kind=='station'
   local dock=false
   if station then
    q.stationVisits=(q.stationVisits or 0)+1
    dock=q.stationVisits%T.patrolDockEvery==0 or (Repairs.needs(r) and Repairs.supports(target))
     or (Supplies.needs(r) and Supplies.supports(target))
   end
   -- (how long it holds and looks: shorter once its faction is leaderless, src/worldstate.lua)
   local hold=T.squadSweepHold*(u.worldstate and require('src.worldstate').mul(u,'inspections','faction:'..g.faction) or 1)
   local t=give(u,r,'squad_sweep',target,clock,dock,dock and Repairs.stay(r,target,T.patrolDockStay) or hold,
    'sweeping '..L.get(target).area)
   return t
  end
 end
end
local function planFor(u,r,node,clock)
 local t=r.task
 local path=route(node,t.target,clock)
 if not path then Tasks.release(u,r,'no route',clock);return {wait=5} end
 return {route=path,wait=t.duration,dock=t.dock}
end
-- What the leader works on: the squad's goal first, then the beat.
local function leaderPlan(u,r,q,node,clock)
 local g=S.group(u,q.group)
 if q.goal=='respond' and q.respond then
  -- (the call came from a place that's since gone: a closed hideout's door)
  if clock<q.respond.untilT and L.byId[q.respond.node] then
   give(u,r,'squad_respond',q.respond.node,clock,false,math.min(T.squadRespondHold,q.respond.untilT-clock),'answering a call to '..L.get(q.respond.node).area)
   return planFor(u,r,node,clock)
  end
  q.goal='patrol';q.respond=nil
 end
 if q.goal=='regroup' then
  local home=require('src.npc_home').get(r,u)
  if home and L.get(home).kind=='station' then
   if L.canonical(node)==L.canonical(home) and (q.regroupAt or 0)>0 and clock>=q.regroupAt then
    -- back to strength, or waited long enough: back on the beat
    if #S.members(u,q)>=math.ceil(q.size/2) or q.regroups>=T.squadRegroupTries then q.goal='patrol';q.regroups=0
    else q.regroups=q.regroups+1;q.regroupAt=clock+T.squadRegroupStay end
   end
   if q.goal=='regroup' then
    q.regroupAt=q.regroupAt and q.regroupAt>clock and q.regroupAt or clock+T.squadRegroupStay
    give(u,r,'squad_regroup',home,clock,true,T.squadRegroupStay,'regrouping at '..home)
    return planFor(u,r,node,clock)
   end
  else q.goal='patrol' end
 end
 if not g then return end
 if nextSweep(u,r,q,g,node,clock) then return planFor(u,r,node,clock) end
end
-- Members: go where the leader is going, do what it does there.
local function memberPlan(u,r,q,node,clock)
 local leader=u.npcs[q.leader]
 if not alive(leader) then return {wait=2} end
 local target,dock,stay
 if leader.state=='travel' or leader.state=='transit' then
  target=leader.route and leader.route[#leader.route]
  dock=leader.task and leader.task.dock
  stay=leader.task and leader.task.duration or T.patrolInspect
 else
  target=leader.node or (leader.route and leader.route[leader.index])
  dock=leader.state=='docked'
  stay=math.max(2,require('src.npc').readyAt(leader)-clock)
 end
 if not target then return {wait=2} end
 if L.canonical(target)==L.canonical(node) then
  -- already with the leader: wait for it to move
  if dock and r.state~='docked' and L.get(node).kind=='station' then
   give(u,r,'squad_follow',target,clock,true,stay,'with squad leader')
   return {route={node,node},wait=stay,dock=true}
  end
  r.taskStatus='holding with squad leader'
  return {wait=math.min(5,stay)}
 end
 give(u,r,'squad_follow',target,clock,dock,stay,'following squad leader')
 return planFor(u,r,node,clock)
end
-- The NPC controller asks this before the task board. A plan, or nil to
-- use the board as usual (flagships and loners).
function S.plan(c)
 local u,r=c.u,c.r
 if not r.squad or not u.squads then return end
 local q=S.of(u,r)
 if not q then r.squad=nil;return end
 if q.payer=='player' then return S._hirePlan(u,r,q,L.canonical(c.node),c.clock,c.game) end
 -- crews take their work off the board, together
 if S.profiles[q.kind] and S.profiles[q.kind].boardWork then
  if q.leader==r.id then return end
  return S._crewPlan(c,u,r,q)
 end
 local node=L.canonical(c.node)
 if q.leader==r.id then return leaderPlan(u,r,q,node,c.clock) end
 return memberPlan(u,r,q,node,c.clock)
end

-- Calls for help -------------------------------------------------------------
-- Send up to `count` free squads of group g to `node`. Squads already in
-- the node's area answer first.
function S.call(game,g,node,clock,reason,count,except)
 local u=game.universe
 local area=L.get(node).area
 local free={}
 for _,id in ipairs(g.squads) do
  local q=S.get(u,id);local leader=q and u.npcs[q.leader]
  if q and q~=except and q.goal=='patrol' and alive(leader) and #S.members(u,q)>0 then
   free[#free+1]={q=q,here=leader.area==area and 0 or 1}
  end
 end
 table.sort(free,function(a,b) return a.here<b.here or a.here==b.here and a.q.id<b.q.id end)
 local sent=0
 for i=1,math.min(count or T.squadRespondCount,#free) do
  local q=free[i].q
  q.goal='respond';q.respond={node=node,untilT=clock+T.squadRespondTime,reason=reason}
  sent=sent+1
  for _,m in ipairs(S.members(u,q)) do
   Trace.note(m,clock,'squad','called to '..node..': '..reason)
   -- drop the current leg: decide again now (a docked ship leaves when
   -- its live counterpart is let go; a moving one turns round)
   if m.task and m.task.kind:match('^squad_') then Tasks.release(u,m,'called away',clock) end
   if m.state=='idle' or m.state=='docked' then m.untilTime=math.min(m.untilTime or clock,clock);m.nextDecisionAt=nil
   elseif m.state=='travel' and m.id==q.leader then
    if require('src.npc').travel(game,m,node,clock) then
     give(u,m,'squad_respond',node,clock,false,T.squadRespondHold,'answering a call to '..area)
    end
   end
  end
 end
 return sent
end
local function underAttack(game,r)
 if r.encounter then return true end
 local e=Live.find(game,r.id)
 return e and e.aggressor and not e.aggressor.dead and e.lastHitTime and game.time-e.lastHitTime<T.squadHitMemory or false
end
local function whereIs(r) return r.node or (r.route and r.route[r.index]) end

function S.civilianDistress(game,victim,clock,node)
 local u=game.universe
 local state=u.squads
 if not state or not state.groups then return false end
 local g=state.groups['bg/police/'..S.system(victim.area)]
 if not g then return false end
 local assigned=false
 for _,area in ipairs(S.systemAreas(g.system,g.faction)) do
  if area==victim.area then assigned=true;break end
 end
 if not assigned then return false end
 node=node or (victim.route and victim.route[victim.index]) or victim.node
 local place=L.byId[node]
 if not place or place.area~=victim.area then return false end
 if clock<(g.distressUntil or 0) then return false end
 if S.call(game,g,node,clock,'civilian under attack',1)==0 then return false end
 g.distressUntil=clock+T.squadRespondTime*.5
 return true
end

-- Upkeep ----------------------------------------------------------------------
-- Runs with the A-Life tick: enlists unassigned ships,
-- drops the dead, re-elects leaders, starts regroups and answers calls.
function S.update(game,clock)
 local u=game.universe
 if clock<(u.squadsNext or 0) then return end
 local paidFor=clock-(u.squadsPaid or clock)
 u.squadsNext=clock+T.squadTick;u.squadsPaid=clock
 local state=S.state(u)
 -- police are on the faction's payroll: a wage for the time served
 if paidFor>0 then
  local wage=T.policeWage*paidFor/3600
  local Accounts=require('src.accounts')
  for _,r in pairs(u.npcs) do
   if alive(r) and r.battlegroup and (r.squad or r.flagship) then
    local g=state.groups[r.battlegroup]
    local wage=Accounts.factionPay(u,g and g.faction,wage)
    r.credits=(r.credits or 0)+wage;r.wageEarnings=(r.wageEarnings or 0)+wage
   end
  end
 end
 -- ships with no squad yet (and ones saved before squads existed)
 local ids={}
 -- (a squad id it no longer belongs to counts as none)
 for id,r in pairs(u.npcs) do
  if r.squad and not S.of(u,r) then
   r.squad=nil
   -- and stop following that squad's leader
   if r.task and r.task.kind:match('^squad_') then Tasks.release(u,r,'left squad',clock) end
  end
  local kind=alive(r) and not r.squad and not r.flagship and S.kindOf(r)
  if kind and (kind=='police' or clock>=(r.squadFreeUntil or 0)) then ids[#ids+1]=id end
  -- a flagship its group lost track of takes command again
  if alive(r) and r.flagship and r.battlegroup then
   local g=state.groups[r.battlegroup]
   if g and not alive(u.npcs[g.flagship or '']) then g.flagship=r.id end
  end
 end
 table.sort(ids)
 for _,id in ipairs(ids) do S.enlist(game,u.npcs[id],false) end
 local hires=state.squads[S.PLAYER]
 if hires then
  -- (kept on the squad so offline steps without a game still know it)
  local node,docked=S.playerNode(game)
  if node then hires.playerNode,hires.playerDocked=node,docked end
  local list={};for _,m in ipairs(S.members(u,hires)) do list[#list+1]=m.id end
  -- (one that was on the list and is dead now was lost since the last update)
  for _,id in ipairs(hires.members or {}) do
   local m=u.npcs[id]
   if m and m.state=='dead' and not m.hireLost then
    m.hireLost=true;require('src.hires').lost(u,m,'was killed')
    -- (a clone of it comes back to the squad: src/clones.lua)
    m.hireSquad=hires.id
   end
  end
  hires.members=list
  require('src.hires').flush(game)
 end
 -- (a long offline step pays hour by hour, so a boss that runs out of
 -- money part way misses only the hours it can't cover)
 local left=paidFor
 while left>0 do local step=math.min(left,3600);S.payroll(u,clock,step);left=left-step end
 local gids={};for id in pairs(state.groups) do gids[#gids+1]=id end;table.sort(gids)
 for _,gid in ipairs(gids) do
  local g=state.groups[gid]
  local flag=u.npcs[g.flagship or '']
  if g.flagship and not alive(flag) then
   g.flagship=nil;g.flagshipDue=clock+T.flagshipRebuild
  end
  -- the flagship calls when it is attacked
  if alive(flag) and underAttack(game,flag) and clock>=(g.callUntil or 0) then
   local node=whereIs(flag)
   if node and S.call(game,g,node,clock,'flagship under attack')>0 then
    g.callUntil=clock+T.squadRespondTime*.5
    Trace.note(flag,clock,'squad','called for help at '..node)
   end
  end
  local keep={}
  for _,qid in ipairs(g.squads) do
   local q=state.squads[qid]
   if q then
    local live=S.members(u,q)
    local list={};for _,m in ipairs(live) do list[#list+1]=m.id end
    q.members=list
    if #live==0 then state.squads[qid]=nil
    else
     keep[#keep+1]=qid
     -- a new leader: the most experienced member left
     if not alive(u.npcs[q.leader or '']) or u.npcs[q.leader].squad~=q.id then
      table.sort(live,function(a,b) return (a.rankXp or 0)>(b.rankXp or 0) or (a.rankXp or 0)==(b.rankXp or 0) and a.id<b.id end)
      q.leader=live[1].id
      Trace.note(live[1],clock,'squad','took over '..q.id)
      pace(u,q)
     end
     local leader=u.npcs[q.leader]
     local hurt=armorFraction(leader)<T.squadRegroupArmor
     if q.goal~='regroup' and (#live<math.ceil(q.size/2) or hurt) and not leader.encounter then
      q.goal='regroup';q.respond=nil;q.regroupAt=nil
      Trace.note(leader,clock,'squad','regrouping '..q.id..' ('..#live..'/'..q.size..(hurt and ', hurt' or '')..')')
     end
     -- a squad losing a fight asks for backup
     if q.goal=='patrol' or q.goal=='respond' then
      for _,m in ipairs(live) do
       if underAttack(game,m) and armorFraction(m)<.6 and clock>=(q.callUntil or 0) then
        local node=whereIs(m)
        if node and S.call(game,g,node,clock,q.id..' needs backup',1,q)>0 then q.callUntil=clock+T.squadRespondTime*.5 end
        break
       end
      end
     end
     if q.goal=='respond' and q.respond and clock>=q.respond.untilT then q.goal='patrol';q.respond=nil end
     -- a boss alone and out of money gives up the crew
     if q.payer=='leader' and #live==1 and (leader.credits or 0)<q.wage*T.crewHireHours then
      S.leave(u,leader);state.squads[qid]=nil;keep[#keep]=nil
      Trace.note(leader,clock,'squad','gave up '..qid..': no money to hire')
     end
     -- a crew goes home to regroup only on a fight, never short-handed
     if S.profiles[q.kind] and S.profiles[q.kind].boardWork then q.goal='patrol' end
    end
   end
  end
  g.squads=keep
 end
end

-- The player's squad ----------------------------------------------------------
S.PLAYER='squad/player'
function S.playerSquad(u,make)
 local state=S.state(u)
 local q=state.squads[S.PLAYER]
 if not q and make then
  q={id=S.PLAYER,kind='hire',payer='player',leader='player',size=T.hireMax,members={},goal='patrol',wage=0}
  state.squads[S.PLAYER]=q
 end
 return q
end
function S.hires(u) local q=S.playerSquad(u);return q and S.members(u,q) or {} end
-- Is r one of the player's hires? (src/combat.lua: they're on its side)
function S.hiredBy(u,r)
 if not r or not r.squad or not u.squads then return false end
 local q=S.of(u,r)
 return q~=nil and q.payer=='player'
end
-- Can the player hire r? (false, why) if not.
function S.canHire(u,r)
 if not alive(r) or not r.ship then return false,'not available' end
 if r.flagship or S.kindOf(r)=='police' or r.wildcat then return false,'not for hire' end
 local q=S.playerSquad(u)
 if q and S.of(u,r)==q then return false,'already hired' end
 if q and #S.members(u,q)>=q.size then return false,'squad full' end
 local own=S.of(u,r)
 if own and own.leader==r.id then return false,'leads its own crew' end
 return true
end
-- Hire r at a wage (credits an hour; default T.hireWage). It leaves its
-- crew, stops its own work and starts following the player.
function S.hire(game,r,wage)
 local u=game.universe or game
 local ok,why=S.canHire(u,r)
 if not ok then return false,why end
 if r.squad then S.leave(u,r) end
 if r.task then Tasks.release(u,r,'hired',u.clock or 0) end
 local q=S.playerSquad(u,true)
 r.hireWage=wage or T.hireWage
 S.join(u,q,r);r.loyalty=T.squadJoinLoyalty
 Trace.note(r,u.clock or 0,'squad','hired by the player at '..math.floor(r.hireWage)..'/h')
 require('src.npc_history').note(u,r,'hired')
 return true
end
-- What a record keeps only while it's the player's hire (src/hires.lua).
local function unhire(r) r.hireWage,r.hireOrder,r.hireHold,r.hireDock,r.hireGuarding=nil,nil,nil,nil,nil end
-- quit: it walked out (the history says so already), not released.
function S.dismiss(game,r,quit)
 local u=game.universe or game
 local q=S.playerSquad(u)
 if not q or S.of(u,r)~=q then return false end
 S.leave(u,r);unhire(r)
 if not quit then require('src.npc_history').note(u,r,'released') end
 if r.task and r.task.kind:match('^squad_') then Tasks.release(u,r,'dismissed',u.clock or 0) end
 return true
end
-- Where the player is, as a node hires can fly to: its dock, else the
-- nearest buoy or station (Hires.place). Nil on a cycler's hull.
function S.playerNode(game)
 local p=game.player
 if not p or p.dead then return end
 if p.dockState and p.dockState.station then
  return require('src.stockpile').key(p.dockState.station),true
 end
 -- on a lane: where it comes out, so hires set off after the player;
 -- out in system space: the planet map's node nearest (src/hires.lua)
 -- (a cycler's hull moves: hires off your wing catch up where you get off)
 if require('src.cyclers').isHull(game.fieldId or '') then return end
 local _,node=require('src.hires').place(game)
 return node,node and false or nil
end
-- A hire's order (src/hires.lua) names where it should be; follow, the
-- default, is wherever the player is.
local function hireGoal(u,r,q,game)
 local order=r.hireOrder
 if order=='hold' and r.hireHold and L.byId[r.hireHold] then return r.hireHold,false,'holding where you said' end
 if order=='dock' and r.hireDock and L.byId[r.hireDock] then return r.hireDock,true,'docked, waiting for you' end
 if order=='home' then
  local home=require('src.npc_home').get(r,u)
  if home and L.byId[home] then return home,L.get(home).kind=='station','home, waiting for you' end
 end
 -- (read live when there's a game: the squad's copy is up to a squad tick
 -- old, and a hire planning just as you docked read you as still flying
 -- and launched off to a buoy)
 if game and game.universe==u and not game.sideScene then
  local node,docked=S.playerNode(game)
  if node then q.playerNode,q.playerDocked=node,docked end
 end
 return q.playerNode,q.playerDocked,'with the player'
end
-- Somewhere just off a station to launch to: its area's nearest buoy.
local function launchPoint(node,clock)
 local place=L.byId[node]
 if not place then return end
 local x,y=L.position(node,clock)
 local best,bd
 for _,o in ipairs(L.list(place.area)) do
  if o.kind=='buoy' or o.id==(Fields[place.area] or {}).holdingId then
   local ox,oy=L.position(o.id,clock);local d=(ox-x)^2+(oy-y)^2
   if not bd or d<bd then best,bd=o.id,d end
  end
 end
 return best
end
local function hirePlan(u,r,q,node,clock,game)
 local target,docked,phase=hireGoal(u,r,q,game)
 if not target or not L.byId[target] then r.taskStatus='waiting for the player';return {wait=5} end
 if L.canonical(target)==L.canonical(node) then
  if docked and r.state~='docked' and L.get(node).kind=='station' then
   give(u,r,'squad_follow',target,clock,true,10,phase)
   return {route={node,node},wait=10,dock=true}
  end
  -- (the player launched from where they were both docked: out after it.
  -- A docked record reads idle while it decides, so go by the node)
  if not docked and L.get(node).kind=='station' and phase=='with the player' then
   local out=launchPoint(node,clock)
   if out then
    give(u,r,'squad_follow',out,clock,false,1,'following the player')
    return planFor(u,r,node,clock)
   end
  end
  r.taskStatus=phase=='with the player' and 'holding with the player' or phase
  return {wait=5}
 end
 give(u,r,'squad_follow',target,clock,docked,10,phase=='with the player' and 'following the player' or 'on its way: '..phase)
 return planFor(u,r,node,clock)
end
S._hirePlan=hirePlan
-- A crew member with no job: the same job as its boss where there's one
-- to take, else go where that job is picked up, else fly with the boss.
function S._crewPlan(c,u,r,q)
 local node,clock=L.canonical(c.node),c.clock
 local boss=u.npcs[q.leader or '']
 if not alive(boss) then return {wait=2} end
 local bt=boss.task
 if not bt then r.taskStatus='waiting on the crew boss';return {wait=5} end
 local function same(o) return o.kind==bt.kind and o.target==bt.target end
 if Tasks.choose(u,r,node,clock,same) then return end
 -- (a job picked up at a station: go there and look again)
 local def=Tasks.definitions[bt.kind]
 if def and def.localPickup and bt.source and L.canonical(bt.source)~=node then
  local open=false
  for _,o in pairs(Tasks.state(u).offers) do
   if same(o) and o.state=='available' and o.source==bt.source then open=true;break end
  end
  if open then
   give(u,r,'squad_follow',bt.source,clock,L.get(bt.source).kind=='station',2,'joining the crew job')
   return planFor(u,r,node,clock)
  end
 end
 return memberPlan(u,r,q,node,clock)
end

-- Wages and loyalty ---------------------------------------------------------
-- Who pays a squad: a record (its leader) or the universe (the player).
local function purse(u,q)
 if q.payer=='player' then return u end
 local leader=u.npcs[q.leader or '']
 return leader and alive(leader) and leader or nil
end
local function wageOf(q,m) return q.payer=='player' and (m.hireWage or T.hireWage) or q.wage end
-- The best-paying squad that would take m, other than q: one of m's own
-- kind in its system, paid by a leader, with room for one more.
function S.bestOffer(u,q,m)
 local g=S.group(u,q.group)
 if not g and m then
  local kind=S.kindOf(m);local system=S.system(m.home or m.area or '')
  g=kind and S.state(u).groups['bg/'..kind..'/'..system]
 end
 local best
 for _,id in ipairs(g and g.squads or {}) do
  local o=S.get(u,id)
  if o and o~=q and o.payer=='leader' and o.wage and #S.members(u,o)<o.size and purse(u,o)
   and (not best or o.wage>best.wage) then best=o end
 end
 return best
end
-- Pay every member of every leader-paid squad for dt seconds, then move
-- loyalty: up while paid, down while unpaid or while a clearly better
-- offer is in the system. Members at zero quit; members below the poach
-- line go to the better offer.
function S.payroll(u,clock,dt)
 local state=S.state(u)
 local qids={};for id,q in pairs(state.squads) do if q.payer=='player' or q.payer=='leader' and q.wage then qids[#qids+1]=id end end
 table.sort(qids)
 local hours=dt/3600
 for _,qid in ipairs(qids) do
  local q=state.squads[qid]
  local boss=q and purse(u,q)
  if boss then
   local shared=q.payer~='player' and S.bestOffer(u,q)
   for _,m in ipairs(S.members(u,q)) do
    if m~=boss and m.squad==q.id then
     local offer=shared or q.payer=='player' and S.bestOffer(u,q,m)
     local wage=wageOf(q,m)
     local due=wage*hours
     local delta
     if (boss.credits or 0)>=due then
      boss.credits=boss.credits-due
      m.credits=(m.credits or 0)+due;m.wageEarnings=(m.wageEarnings or 0)+due
      delta=T.squadLoyaltyPaid*hours
     else
      delta=-T.squadLoyaltyUnpaid*hours
      q.unpaid=(q.unpaid or 0)+due
     end
     if offer and offer.wage>wage*(1+T.squadPoachMargin) then delta=delta-T.squadLoyaltyPull*hours end
     m.loyalty=math.max(0,math.min(1,(m.loyalty or T.squadJoinLoyalty)+delta))
     if m.loyalty<=0 then
      if q.payer=='player' then
       require('src.npc_history').note(u,m,'quit')
       require('src.hires').lost(u,m,'quit: '..((boss.credits or 0)<due and 'unpaid' or 'better pay elsewhere'))
      end
      S.leave(u,m);m.squadFreeUntil=clock+T.squadQuitRest;unhire(m)
      Trace.note(m,clock,'squad','quit '..q.id..' (unpaid or underpaid)')
     elseif offer and m.loyalty<T.squadPoachLoyalty and offer.wage>wage*(1+T.squadPoachMargin)
      and #S.members(u,offer)<offer.size then
      if q.payer=='player' then
       require('src.npc_history').note(u,m,'quit')
       require('src.hires').lost(u,m,'left for a better offer')
      end
      S.leave(u,m);unhire(m);S.join(u,offer,m);m.loyalty=T.squadJoinLoyalty
      Trace.note(m,clock,'squad','poached from '..q.id..' by '..offer.id)
     end
    end
   end
  end
 end
end
-- A crew member's cut of a sale to its boss. Returns what the member keeps.
function S.cut(u,r,amount)
 local q=S.of(u,r)
 if not q or q.payer~='leader' or q.leader==r.id or amount<=0 then return amount end
 local boss=purse(u,q)
 if not boss then return amount end
 local cut=math.floor(amount*T.squadBossCut+.5)
 boss.credits=(boss.credits or 0)+cut
 return amount-cut
end
-- The drill site a crew member's boss is working, if any.
function S.crewSite(u,r)
 local q=r.squad and S.of(u,r)
 local boss=q and q.leader~=r.id and u.npcs[q.leader or '']
 local t=boss and alive(boss) and boss.task
 return t and t.kind=='mine' and t.target or nil
end

-- Onscreen: a squad ship takes its leader's target, and anyone who shoots
-- an ally of its own group is fair game.
function S.sharedTarget(game,e,hostile)
 local u=game.universe;local r=e.alifeRecord or u.npcs[e.alifeId or '']
 local q=r and S.of(u,r)
 if not q then return end
 if q.payer=='player' then return require('src.hires').target(game,e,hostile) end
 local online=game.alifeOnline or {}
 local leader=online[q.leader or '']
 if leader and leader~=e and leader.combatTarget and hostile(game,e,leader.combatTarget) then return leader.combatTarget end
end
function S.attackedAlly(game,e,o)
 local u=game.universe;local r=e.alifeRecord or u.npcs[e.alifeId or '']
 if not r or not (r.squad or r.battlegroup) or not u.squads then return false end
 -- the player's hires: whoever the player is fighting
 if S.hiredBy(u,r) and require('src.hires').foe(game,e,o) then return true end
 local online=game.alifeOnline or {}
 for id,other in pairs(online) do
  if other~=e and other.aggressor==o and other.lastHitTime and game.time-other.lastHitTime<T.squadHitMemory
   and S.allied(u,r,u.npcs[id]) then return true end
 end
 return false
end
return S
