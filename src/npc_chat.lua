--[[
	Talking to NPC captains: the player hails a ship (C with no hail
	waiting), and the captain answers from the pools in data/chat.lua. The
	conversation itself is a comms script (src/dialogs/chat.lua), so it
	shows in the same window as a patrol's scan or a pirate's demand.

	Modeled on the dynamic NPC dialogs of Call of the Zone: every captain
	has the same handful of questions (who are you, how's it going, heard
	anything, any work, fly with me), and answers each from pools of lines
	chosen by its line of work and by what it thinks of the player. Rumors
	run dry: a captain tells T.chatRumors of them, then has nothing new
	until T.chatRumorRest has passed.

	What a captain remembers of you is on its record (r.chat), so it saves:
	  r.chat = { last = { [pool] = index }, rumors = n, rumorAt = clock }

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

-- The kind of work a captain's lines come from.
function Chat.work(r)
 if not r then return 'any' end
 if r.populationGroup=='miner' then return 'miner' end
 return r.workProfile or 'generalist'
end

local function node(game) return (S().playerNode(game)) end
function Chat.attitude(game,r) return Rep().attitude(game.universe,r,node(game)) end
function Chat.mood(game,r) return Rep().tier(Chat.attitude(game,r)).id end

-- A pool's lines for this captain: its work's list plus `any`.
function Chat.pool(name,r)
 local p=Lines[name]
 if not p then return {} end
 if p[1] then return p end
 local out={}
 for _,l in ipairs(p[Chat.work(r)] or {}) do out[#out+1]=l end
 for _,l in ipairs(p.any or {}) do out[#out+1]=l end
 return out
end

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

-- A recent headline the papers ran, for rumors.
local function headline(game)
 local N=require('src.news')
 local s=N.state(game.universe)
 local n=#s.stories
 if n==0 then return nil end
 local st=s.stories[math.random(math.max(1,n-9),n)]
 local h=st and N.headline(st)
 return h and h~='' and h:sub(1,1):lower()..h:sub(2) or nil
end

-- The captain's terms: wage an hour and the fee to sign.
function Chat.terms(r)
 local amb=r and r.ambition
 if amb==nil and r then require('src.personality').ensure(r);amb=r.ambition end
 local wage=math.floor(T.hireWage*(.75+.5*(amb or .5))/50+.5)*50
 return wage,math.floor(wage*T.hireFeeHours)
end

-- Fill a line's tokens for a conversation (ch.v.record is the captain).
function Chat.fill(ch,text)
 local game,r=ch.game,ch.v.record
 local C=require('src.comms')
 local wage,fee=Chat.terms(r)
 local vars={
  name=C.nameOf(ch.speaker,game),player=C.nameOf(ch.listener,game),
  faction=C.factionName(game,ch.speaker),wage=wage,fee=fee,
 }
 return (text:gsub('{(%w+)}',function(k)
  if vars[k]~=nil then return tostring(vars[k]) end
  if k=='home' then return placeName(r and r.homeStation) or 'nowhere in particular' end
  if k=='place' then
   local list=L().stations(game.fieldId)
   return placeName(list[math.random(math.max(1,#list))]) or 'the nearest station'
  end
  if k=='headline' then return headline(game) or 'nothing worth repeating' end
  return '{'..k..'}'
 end))
end

-- A line from a pool, filled.
function Chat.say(ch,name,sub)
 local r=ch.v.record
 local list=sub and (Lines[name] or {})[sub] or Chat.pool(name,r)
 return Chat.fill(ch,Chat.pick(list,r,sub and name..'.'..sub or name))
end

-- A rumor, or nothing new: false once this captain has run dry.
function Chat.rumor(ch)
 local r,clock=ch.v.record,ch.game.universe.clock or 0
 local m=memory(r)
 if m.rumorAt and clock-m.rumorAt>T.chatRumorRest then m.rumors=0 end
 if (m.rumors or 0)>=T.chatRumors then return false end
 m.rumors=(m.rumors or 0)+1;m.rumorAt=clock
 local list=Lines.rumor
 -- headline rumors only when the papers have run something
 if #require('src.news').state(ch.game.universe).stories==0 then
  local plain={};for _,l in ipairs(list) do if not l:find('{headline}',1,true) then plain[#plain+1]=l end end
  list=plain
 end
 return Chat.fill(ch,Chat.pick(list,r,'rumor'))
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

-- Hail a ship. Returns the channel, or nil and why.
function Chat.hail(game,e)
 e=e or Chat.target(game)
 if not e then return nil,'no ship in hailing range' end
 local r=Chat.record(game,e)
 if not r then return nil,'no answer' end
 if e.comms then return nil,'busy on another channel' end
 local C=require('src.comms')
 return C.open(game,'chat',e,game.player,{record=r,quiet=true})
end

return Chat
