-- Talking to an NPC captain the player hailed (src/npc_chat.lua opens it
-- and picks the lines from data/chat.lua). The captain is the speaker,
-- the player the listener. ch.v: record (the captain's A-Life record),
-- quiet (no incoming-hail notice: the player called).
local Chat=require('src.npc_chat')
local T=require('src.tuning')
local Lines=require('data.chat')

local function label(key) return function(ch) return Chat.fill(ch,Lines.labels[key]) end end
local function r(ch) return ch.v.record end
local function hired(ch) return Chat.isHired(ch.game,r(ch)) end
local function hostile(ch) return Chat.mood(ch.game,r(ch))=='hostile' end

-- The questions every captain answers. Each answer comes back here.
local function menu(ch)
 return {
  { label('about'), go='about' },
  { label('banter'), go='banter' },
  { label('rumor'), go='rumor', show=function(c) return not hostile(c) end },
  { label('work'), go='work', show=function(c) return not hired(c) end },
  { label('recruit'), go='recruit', show=function(c) return not hired(c) end },
  { label('dismiss'), go='dismiss', show=hired },
  { label('bye'), go='bye' },
 }
end

local function answer(pool)
 return { text=function(ch) return Chat.say(ch,pool) end, options=menu, hold=true }
end

-- Flying out of range ends the call.
local function leash(ch)
 local a,b=ch.speaker,ch.listener
 if not (a.body and b.body) or a.body:isDestroyed() or b.body:isDestroyed() then return end
 local ax,ay=a.body:getPosition();local bx,by=b.body:getPosition()
 if (ax-bx)^2+(ay-by)^2>(T.hailRange*T.hailLeash)^2 then require('src.comms').close(ch,'lost contact') end
end

local script={
 start='greet',
 -- the captain's record is saved by id, not copied
 save=function(ch) return {recordId=r(ch) and r(ch).id,quiet=true} end,
 restore=function(game,ch,saved)
  local rec=saved and saved.recordId and game.universe.npcs[saved.recordId]
  if not rec then return false end
  ch.v={record=rec,quiet=true}
 end,
 nodes={
  greet={
   text=function(ch)
    if hired(ch) then return Chat.say(ch,'hiredGreeting') end
    return Chat.say(ch,'greeting',Chat.mood(ch.game,r(ch)))
   end,
   options=menu, hold=true },
  about=answer('about'),
  banter=answer('banter'),
  work=answer('work'),
  rumor={ text=function(ch) return Chat.rumor(ch) or Chat.say(ch,'rumorDry') end, options=menu, hold=true },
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
        ch.game:toast((require('src.comms').nameOf(ch.speaker,ch.game)..' JOINED YOUR SQUAD'):upper(),2.5)
        return 'joined'
       end
       ch.v.refuse=why;return 'refuse'
      end },
    { label('decline'), go='declined' },
   } },
  refuse={
   text=function(ch)
    local why=ch.v.refuse or 'any'
    local list=Lines.recruitRefuse[why] and why or 'any'
    return Chat.say(ch,'recruitRefuse',list)
   end,
   options=menu, hold=true },
  joined={ text=function(ch) return Chat.say(ch,'recruitAccept') end, options=menu, hold=true },
  declined={ text=function(ch) return Chat.say(ch,'recruitDecline') end, options=menu, hold=true },
  dismiss={
   enter=function(ch) require('src.squads').dismiss(ch.game,r(ch)) end,
   text=function(ch) return Chat.say(ch,'dismiss') end, options=menu, hold=true },
  bye={ text=function(ch) return Chat.say(ch,'goodbye') end },
 },
}
for _,n in pairs(script.nodes) do n.tick=leash end
return script
