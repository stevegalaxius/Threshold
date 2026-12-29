--[[
	Talking to NPC captains: the player hails a ship (C with no hail
	waiting), and the captain tells what it knows. The conversation is a
	comms script (src/dialogs/chat.lua), so it shows in the same window as
	a patrol's scan or a pirate's demand; the wording is in data/chat.lua.

	No small talk: every answer is a fact from the simulation (Chat.FACTS),
	best first. Its own job (cargo, route, the prices it got), wildcat
	crews in this system (found or not), what the police and its faction
	say about you, and now and then (T.chatNewsChance) a story the papers
	ran about this system. A fact with a place can be marked on the nav
	strip. A captain tells each fact once, and forgets what it told you
	after T.chatRest; with nothing left the question leaves the menu.

	What a captain remembers of you is on its record, so it saves:
	  r.chat = { last = { [pool] = index }, told = { [fact key] = true }, toldAt }

	Recruiting goes through src/squads.lua (S.canHire, S.hire, S.dismiss):
	a captain names its wage from T.hireWage and its ambition, asks a
	signing fee of T.hireFeeHours of that wage, and says no if it thinks
	poorly of the player (below T.recruitMinAttitude) or can't be hired.
]]
local T=require('src.tuning')
local Lines=require('data.chat')
local Chat={}

local function Rep() return require('src.reputation') end
local function L() return require('src.locations') end
local function S() return require('src.squads') end

function Chat.record(game,e)
 if not e or e.isPlayer then return nil end
 return e.alifeRecord or (e.alifeId and game.universe.npcs[e.alifeId]) or nil
end

local function node(game) return (S().playerNode(game)) end
function Chat.attitude(game,r) return Rep().attitude(game.universe,r,node(game)) end
function Chat.mood(game,r) return Rep().tier(Chat.attitude(game,r)).id end

local function memory(r)
 if not r then return {last={}} end
 r.chat=r.chat or {last={}}
 r.chat.last=r.chat.last or {}
 return r.chat
end

-- One line of a list, not the same one this captain said last time.
function Chat.pick(list,r,key)
 if #list==0 then return '' end
 local m=memory(r)
 local i=math.random(#list)
 if #list>1 and i==m.last[key] then i=i%#list+1 end
 m.last[key]=i
 return list[i]
end

local function placeName(id)
 local p=id and L().byId[id]
 if not p then return nil end
 local F=require('src.fields')[p.area]
 return p.name..' ('..(F and F.name or p.area)..')'
end
Chat.placeName=placeName

-- What a captain's ship is called: its hull (Gila, Bison), which tells
-- two haulers apart where the profile name ("Hauler") doesn't.
function Chat.shipName(r)
 local h=r and r.ship and require('src.data').hulls[r.ship.hull]
 return h and h.name or nil
end

-- The captain's terms: wage an hour and the fee to sign.
function Chat.terms(r)
 local amb=r and r.ambition
 if amb==nil and r then require('src.personality').ensure(r);amb=r.ambition end
 local wage=math.floor(T.hireWage*(.75+.5*(amb or .5))/50+.5)*50
 return wage,math.floor(wage*T.hireFeeHours)
end

-- Fill a line's tokens for a conversation (ch.v.record is the captain).
function Chat.fill(ch,text,extra)
 local game,r=ch.game,ch.v.record
 local C=require('src.comms')
 local wage,fee=Chat.terms(r)
 local vars={
  name=require('src.origins').fullName(r) or Chat.shipName(r) or C.nameOf(ch.speaker,game),
  ship=Chat.shipName(r) or C.nameOf(ch.speaker,game),player=C.nameOf(ch.listener,game),
  faction=C.factionName(game,ch.speaker),wage=wage,fee=fee,
 }
 for k,v in pairs(extra or {}) do vars[k]=v end
 return (text:gsub('{(%w+)}',function(k)
  if vars[k]~=nil then return tostring(vars[k]) end
  if k=='home' then return placeName(r and r.homeStation) or 'nowhere in particular' end
  if k=='place' then
   local list=L().stations(game:playerArea())
   return placeName(list[math.random(math.max(1,#list))]) or 'the nearest station'
  end
  return '{'..k..'}'
 end))
end

-- A line from a pool (sub: a key inside it, such as a mood), filled.
function Chat.say(ch,name,sub,vars)
 local r=ch.v.record
 local list=Lines[name] or {}
 if sub then list=list[sub] or {} end
 return Chat.fill(ch,Chat.pick(list,r,sub and name..'.'..sub or name),vars)
end

-- Facts --------------------------------------------------------------------
-- What a captain can tell you, best first: { key, kind, vars, mark, score }.
-- key is what it remembers having told you; mark is where "Mark it" points
-- ({station=id} or {area=fieldId}).
local function itemName(id)
 local d=id and require('src.data').items[id]
 return d and d.name or id or 'cargo'
end
local function sameSystem(a,b)
 local F=require('src.fields')
 return a and b and (a==b or F.systemOf(a)==F.systemOf(b))
end
local function areaOfStation(id) local p=id and L().byId[id];return p and p.area end
local function bodyName(area) local F=require('src.fields')[area];return F and F.name or area end

local function hashOf(str)
 local n=7
 for i=1,#str do n=(n*31+str:byte(i))%2147483647 end
 for _=1,3 do n=(n*48271)%2147483647 end
 return n
end

local FACTS={}
-- its own job: what it carries, where, and the prices it saw
FACTS[#FACTS+1]=function(game,r,add)
 local t=r.task
 if not t then return end
 if t.kind=='transport' and t.item and t.source and t.target then
  local vars={item=itemName(t.item),from=placeName(t.source),to=placeName(t.target),amount=t.amount or 'a load of'}
  if t.commodityBuyPrice and t.commoditySellPrice then
   vars.buy=math.floor(t.commodityBuyPrice+.5);vars.sell=math.floor(t.commoditySellPrice+.5)
   add{key='job:'..tostring(t.id),kind='haul',vars=vars,mark={station=t.target},score=3}
  else
   add{key='job:'..tostring(t.id),kind='haul_plain',vars=vars,mark={station=t.target},score=2}
  end
 elseif t.kind=='mine' and t.item and t.source then
  add{key='job:'..tostring(t.id),kind='mine',vars={item=itemName(t.item),from=placeName(t.source)},mark={station=t.source},score=2}
 end
end
-- wildcat crews working this planet's system
FACTS[#FACTS+1]=function(game,r,add)
 local F=require('src.fields')
 local sys=F.systemOf(game.fieldId or '') or game.fieldId
 for id,inst in pairs(require('src.sites').list(game.universe)) do
  if inst.home==sys and inst.crew then
   local b=inst.bounty and inst.bounty.station
   if inst.discovered and b then
    add{key='site:'..id,kind='wildcats',vars={place=bodyName(inst.home),from=placeName(b)},mark={station=b},score=4}
   elseif not inst.discovered then
    add{key='site:'..id,kind='wildcats_hidden',vars={place=bodyName(inst.home)},score=5}
   end
  end
 end
end
-- what's said about you: police heat where you are, its faction's opinion
FACTS[#FACTS+1]=function(game,r,add)
 local u=game.universe
 local at=node(game)
 if at and Rep().heat(u,at)>=T.chatHeat then
  local st=L().byId[at] and L().byId[at].kind=='station' and at or L().station(game:playerArea(),'trade')
  add{key='heat:'..at,kind='heat',vars={place=placeName(st) or bodyName(game:playerArea())},score=6}
 end
 local f=Rep().ofRecord(r) or Rep().crewFaction(r)
 local def=f and Rep().FACTIONS[f]
 if def and Rep().standing(u,f)<=T.chatDisliked then
  add{key='rep:'..f,kind='disliked',vars={faction=def.name},score=1}
 end
end
-- now and then, a story from the papers about this system
FACTS[#FACTS+1]=function(game,r,add)
 local N=require('src.news')
 local s=N.state(game.universe)
 local clock=game.universe.clock or 0
 for i=#s.stories,1,-1 do
  local st=s.stories[i]
  if clock-(st.clock or 0)>N.T.storyLife then break end
  local area=st.area or areaOfStation(st.station)
  -- (whether this captain read it is fixed per captain and story, so
  -- calling again doesn't change what it knows)
  local seed=hashOf(r.id..'/'..tostring(st.id))
  if sameSystem(area,game.fieldId) and seed%1000<T.chatNewsChance*1000 then
   local h=N.headline(st)
   if h and h~='' then
    h=h:gsub('%.$','')
    add{key='news:'..tostring(st.id),kind='news',vars={headline=h:sub(1,1):lower()..h:sub(2)},
     mark=st.station and {station=st.station} or nil,score=0}
    return
   end
  end
 end
end
Chat.FACTS=FACTS

-- Everything this captain knows right now, best first.
function Chat.facts(game,r)
 local out={}
 local function add(f) out[#out+1]=f end
 for _,fn in ipairs(FACTS) do fn(game,r,add) end
 table.sort(out,function(a,b) if a.score~=b.score then return a.score>b.score end return a.key<b.key end)
 return out
end

-- The best fact it hasn't told you yet (it forgets what it told you after
-- T.chatRest), or nil.
local function told(game,r)
 local m=memory(r)
 local clock=game.universe.clock or 0
 if m.toldAt and clock-m.toldAt>T.chatRest then m.told=nil end
 m.told=m.told or {}
 return m
end
function Chat.untold(game,r,facts)
 local m=told(game,r)
 for _,f in ipairs(facts or {}) do if not m.told[f.key] then return f end end
end
function Chat.tell(ch,f)
 local m=told(ch.game,ch.v.record)
 m.told[f.key]=true;m.toldAt=ch.game.universe.clock or 0
 return Chat.say(ch,'fact',f.kind,f.vars)
end

-- Point the nav strip at a fact's place. true, or false when it's out of
-- this system (the strip only lists what's here).
function Chat.mark(game,f)
 local m=f and f.mark
 if not m then return false end
 local area=m.area or areaOfStation(m.station)
 if not sameSystem(area,game.fieldId) then return false end
 local HUD=require('src.hud')
 if require('src.fields').holds(game,area) and m.station then HUD.navTarget=L().byId[m.station].name
 else HUD.navTarget=bodyName(area) end
 return true
end

-- Will this captain sign on? true, or false and why (a data/chat.lua
-- recruitRefuse key).
function Chat.canRecruit(game,r)
 local ok,why=S().canHire(game.universe,r)
 if not ok then return false,why end
 if Chat.attitude(game,r)<T.recruitMinAttitude then return false,'mood' end
 return true
end
function Chat.recruit(game,r)
 local ok,why=Chat.canRecruit(game,r)
 if not ok then return false,why end
 local wage,fee=Chat.terms(r)
 local u=game.universe
 if (u.credits or 0)<fee then return false,'broke' end
 local hired,hwhy=S().hire(game,r,wage)
 if not hired then return false,hwhy end
 u.credits=u.credits-fee
 return true
end
function Chat.isHired(game,r)
 local q=S().playerSquad(game.universe)
 return r and q~=nil and S().of(game.universe,r)==q
end

-- Who C hails: the A-Life ship nearest the cursor (within
-- T.hailCursorRange of it), else the nearest one to the player, within
-- T.hailRange of the player either way.
function Chat.target(game)
 local p=game.player
 if not p or p.dead or not p.body or p.body:isDestroyed() then return nil end
 local px,py=p.body:getPosition()
 local ax,ay=p.intent and p.intent.aimX,p.intent and p.intent.aimY
 local best,bestD,near,nearD
 require('src.live_ships').each(game,function(e,x,y)
  if e~=p and e.kind=='ship' and Chat.record(game,e) and not e.sat then
   local d=(x-px)^2+(y-py)^2
   if d<=T.hailRange^2 then
    if not nearD or d<nearD then near,nearD=e,d end
    if ax then
     local c=(x-ax)^2+(y-ay)^2
     if c<=T.hailCursorRange^2 and (not bestD or c<bestD) then best,bestD=e,c end
    end
   end
  end
 end)
 return best or near
end

-- Too busy to stop and talk: fighting, docking, running a robbery or an
-- encounter, stranded. It still answers, briefly (the dialog's busy node).
function Chat.busy(game,e)
 local r=Chat.record(game,e)
 -- (your own hires always take your call: that's how they get orders)
 if r and Chat.isHired(game,r) then return nil end
 local function live(o) return o and not o.dead and not o.removed end
 if live(e.aggressor) or live(e.aiFightTarget) or live(e.combatTarget) then return 'fighting' end
 if e.dockState then return r and r.state=='docked' and 'docked' or 'docking' end
 if r and (r.piracy or r.encounter or r.liveFight or r.fuelStatus=='stranded') then return 'occupied' end
 return nil
end
-- Is this ship holding still for a call with the player? (src/ai.lua
-- keeps it on station; nothing else of its job runs meanwhile.)
function Chat.holding(game,e)
 local ch=e.comms
 if not ch or ch.closed or ch.scriptId~='chat' or ch.speaker~=e or ch.v.busy then return false end
 if ch.node=='bye' then return false end
 -- (a hire is already with you, and goes on with its orders while you talk)
 if require('src.hires').record(game,e) then return false end
 local p=game.player
 return p and not p.dead and p.body and not p.body:isDestroyed() and e.body and not e.body:isDestroyed() and not e.dockState
end

-- Captains docked where the player is docked: { record, entity }, your
-- hires first, then the friendliest. A captain that isn't awake on the
-- map gets a stand-in entity for the call (proxy=true: no body).
function Chat.station(game)
 local p=game.player
 local st=game.state=='docked' and p and p.dockState and p.dockState.station
 if not st or st.sat then return {} end
 local key=require('src.stockpile').key(st)
 if not key then return {} end
 local out,seen={},{}
 for _,e in ipairs(game.entities) do
  local r=Chat.record(game,e)
  if r and e.kind=='ship' and e.dockState and e.dockState.station==st then
   out[#out+1]={record=r,entity=e};seen[r.id]=true
  end
 end
 for id,r in pairs(game.universe.npcs) do
  if not seen[id] and r.state=='docked' and r.ship and L().canonical(r.node)==key and not r.flagship then
   out[#out+1]={record=r}
  end
 end
 for _,c in ipairs(out) do
  c.hired=Chat.isHired(game,c.record);c.attitude=Chat.attitude(game,c.record)
 end
 table.sort(out,function(a,b)
  if a.hired~=b.hired then return a.hired end
  if a.attitude~=b.attitude then return a.attitude>b.attitude end
  return a.record.id<b.record.id
 end)
 return out
end
-- The entity a docked captain talks through: its live ship, else a stand-in.
function Chat.entityFor(game,c)
 if c.entity and not c.entity.dead and not c.entity.removed then return c.entity end
 c.proxy=c.proxy or {kind='ship',proxy=true,alifeId=c.record.id,alifeRecord=c.record,
  def=require('src.npc_profile').of(c.record),hull=require('src.data').hulls[c.record.ship.hull]}
 return c.proxy
end

-- Hail a ship. Returns the channel, or nil and why.
function Chat.hail(game,e,docked)
 e=e or Chat.target(game)
 if not e then return nil,'no ship in hailing range' end
 local r=Chat.record(game,e)
 if not r then return nil,'no answer' end
 if e.comms then return nil,'busy on another channel' end
 local C=require('src.comms')
 if not docked then
  local ignore=Chat.ignores(game,e,r)
  if ignore then return nil,'no answer from '..(Chat.shipName(r) or C.nameOf(e,game)),ignore end
 end
 local refused=not docked and Chat.mood(game,r)=='hostile' or nil
 return C.open(game,'chat',e,game.player,{record=r,quiet=true,docked=docked or nil,refused=refused,
  busy=not docked and not refused and Chat.busy(game,e) or nil})
end

-- A hail nobody answers (nil when it would answer): a ship docked at a
-- station (talk to it inside), an outlaw that doesn't take calls, or a
-- captain you hung up on less than T.chatRehail ago.
function Chat.ignores(game,e,r)
 if Chat.isHired(game,r) then return nil end
 if r.state=='docked' then return 'docked' end
 if r.wildcat or r.workProfile=='raider' or r.workProfile=='wildcat' then return 'outlaw' end
 local m=r.chat
 if m and m.hungUpAt and (game.universe.clock or 0)-m.hungUpAt<T.chatRehail then return 'hung up' end
 return nil
end
-- The player closed the call: it ends there, and the captain remembers.
function Chat.hangUp(game,ch)
 local r=ch.v.record
 if r and not ch.v.docked then memory(r).hungUpAt=game.universe.clock or 0 end
 require('src.comms').close(ch,'ended')
end

return Chat
