-- Talking to an NPC captain the player hailed (src/npc_chat.lua opens it,
-- finds what the captain knows, and words it from data/chat.lua). The
-- captain is the speaker, the player the listener. ch.v: record (the
-- captain's A-Life record), quiet (no incoming-hail notice: the player
-- called), facts (what it knows, gathered when the call opens), fact (the
-- one just told, for "Mark it").
--
-- Three rows at the top: what have you seen (while it has something
-- new), business (signing on, or release for your own hires), bye.
local Chat=require('src.npc_chat')
local T=require('src.tuning')
local Lines=require('data.chat')

local function label(key) return function(ch) return Chat.fill(ch,Lines.labels[key]) end end
local function r(ch) return ch.v.record end
local function hired(ch) return Chat.isHired(ch.game,r(ch)) end
local function hostile(ch) return Chat.mood(ch.game,r(ch))=='hostile' end
local function hasNews(ch) return Chat.untold(ch.game,r(ch),ch.v.facts)~=nil end

local function menu(ch)
 return {
  { label('seen'), go='seen', show=hasNews },
  { label('mark'), show=function(c) return c.v.fact~=nil and c.v.fact.mark~=nil end,
    pick=function(c) return Chat.mark(c.game,c.v.fact) and 'marked' or 'notHere' end },
  { label('business'), go='business', show=function(c) return not hired(c) end },
  { label('orders'), go='orders', show=hired },
  { label('bye'), go='bye' },
 }
end
local function line(pool)
 return { enter=function(ch) ch.v.fact=nil end, text=function(ch) return Chat.say(ch,pool) end, options=menu, hold=true }
end

-- Flying out of range ends the call.
local function leash(ch)
 local a,b=ch.speaker,ch.listener
 if not (a.body and b.body) or a.body:isDestroyed() or b.body:isDestroyed() then return end
 local ax,ay=a.body:getPosition();local bx,by=b.body:getPosition()
 if (ax-bx)^2+(ay-by)^2>(T.hailRange*T.hailLeash)^2 then require('src.comms').close(ch,'lost contact') end
end

local function gather(ch) ch.v.facts=Chat.facts(ch.game,r(ch)) end

local script={
 start='greet',
 -- the captain's record is saved by id, not copied; facts are gathered again
 save=function(ch) return {recordId=r(ch) and r(ch).id,quiet=true} end,
 restore=function(game,ch,saved)
  local rec=saved and saved.recordId and game.universe.npcs[saved.recordId]
  if not rec then return false end
  ch.v={record=rec,quiet=true}
  gather(ch)
 end,
 nodes={
  greet={
   enter=function(ch)
    if ch.v.refused then return 'refused' end
    if ch.v.busy then return 'busy' end
    gather(ch)
   end,
   text=function(ch)
    return Chat.say(ch,'greeting',hired(ch) and 'hired' or Chat.mood(ch.game,r(ch)))
   end,
   options=menu, hold=true },
  seen={
   text=function(ch)
    ch.v.fact=nil
    if hostile(ch) then return Chat.say(ch,'refuseInfo') end
    local f=Chat.untold(ch.game,r(ch),ch.v.facts)
    if not f then return Chat.say(ch,'nothing') end
    ch.v.fact=f
    return Chat.tell(ch,f)
   end,
   options=menu, hold=true },
  marked=line('marked'),
  notHere=line('notHere'),
  business={
   enter=function(ch) ch.v.fact=nil end,
   text=function() return '' end,
   options={
    { label('recruit'), go='recruit', show=function(c) return not hired(c) end },
    { label('dismiss'), go='dismiss', show=hired },
    { label('back'), go='back' },
   }, hold=true },
  back={ text=function() return '' end, options=menu, hold=true },
  -- a hire's orders (src/hires.lua). Out in space it can hold or take your
  -- target; on a call from a station only the ones that make sense there.
  orders={
   enter=function(ch) ch.v.fact=nil end,
   text=function() return '' end,
   options=function(ch)
    local out={}
    local flying=ch.game.state~='docked'
    for _,o in ipairs({'follow','hold','attack','dock','home'}) do
     local show=true
     if o=='hold' or o=='attack' then show=flying end
     if o=='attack' then show=show and ch.game.player and ch.game.player.lock~=nil end
     if show then
      out[#out+1]={ label(o), pick=function(c)
       local ok,why=require('src.hires').command(c.game,r(c),o)
       c.v.order,c.v.why=o,why
       return ok and 'ordered' or 'cantOrder'
      end }
     end
    end
    out[#out+1]={ label('dismiss'), go='dismiss' }
    out[#out+1]={ label('back'), go='back' }
    return out
   end, hold=true },
  ordered={ text=function(ch) return Chat.say(ch,'ordered',ch.v.order) end, options=menu, hold=true },
  cantOrder={ text=function(ch)
    local why=ch.v.why
    return Chat.say(ch,'cantOrder',Lines.cantOrder[why or ''] and why or 'any')
   end, options=menu, hold=true },
  recruit={
   enter=function(ch)
    local ok,why=Chat.canRecruit(ch.game,r(ch))
    if not ok then ch.v.refuse=why;return 'refuse' end
   end,
   text=function(ch) return Chat.say(ch,'recruitOffer') end,
   hold=true,
   options={
    { label('accept'),
      enabled=function(ch) return (ch.game.universe.credits or 0)>=select(2,Chat.terms(r(ch))) end,
      pick=function(ch)
       local ok,why=Chat.recruit(ch.game,r(ch))
       if ok then
        ch.game:toast((require('src.comms').nameOf(ch.speaker,ch.game)..' joined your squad'):upper(),2.5)
        return 'joined'
       end
       ch.v.refuse=why;return 'refuse'
      end },
    { label('decline'), go='declined' },
   } },
  refuse={
   text=function(ch)
    local why=ch.v.refuse or 'any'
    return Chat.say(ch,'recruitRefuse',Lines.recruitRefuse[why] and why or 'any')
   end,
   options=menu, hold=true },
  joined=line('recruitAccept'),
  declined=line('recruitDecline'),
  dismiss={
   enter=function(ch) ch.v.fact=nil;require('src.squads').dismiss(ch.game,r(ch)) end,
   text=function(ch) return Chat.say(ch,'dismiss') end, options=menu, hold=true },
  bye={ text=function(ch) return Chat.say(ch,'goodbye') end },
  -- it can't stand you: one line, and it cuts the channel
  refused={ text=function(ch) return Chat.say(ch,'refuseCall') end },
  -- fighting, docking, on a run: it answers but doesn't stop
  busy={ text=function(ch) return Chat.say(ch,'busy',Lines.busy[ch.v.busy] and ch.v.busy or 'occupied') end },
 },
}
for _,n in pairs(script.nodes) do n.tick=leash end
return script
