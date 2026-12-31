-- The player's shakedown of a station (src/shakedown.lua owns the rule and
-- the standoff; this is the player's side of the call). The station's
-- answer follows its stance as it changes: fire on it and a counter-offer
-- grows or it gives in; police close in and it stops talking.
local function Shake() return require('src.shakedown') end
local NODE={pay='givingIn',counter='counter',stall='stall',refuse='refused'}
local function so(ch) return ch.v.so end
local function nodeFor(ch)
 local s=so(ch)
 if not s then return 'refused' end
 if s.closed then return s.outcome=='paid' and (s.total>0 and 'paid' or 'empty') or s.outcome=='refused' and 'refused' or 'bye' end
 return NODE[s.stance] or 'refused'
end
local function sync(ch)
 local s=so(ch)
 if s then
  ch.v.total=s.total
  ch.v.cut=s.offer and s.share>0 and math.floor(s.offer/s.share*100+.5) or 0
  ch.v.left=math.max(0,math.ceil(s.deadline-(ch.game.universe.clock or 0)))
 end
end
-- (moved on when the standoff has: a new stance, or over)
local function tick(ch)
 sync(ch)
 local want=nodeFor(ch)
 if want~=ch.node then return want end
end
local function left(ch) local s=so(ch);return s and not s.closed and math.max(0,s.deadline-(ch.game.universe.clock or 0)) or nil end
local function take(ch) Shake().accept(ch.game,so(ch));sync(ch);return nodeFor(ch) end
local function backOff(ch) Shake().backOff(ch.game,so(ch));return 'bye' end
local function waiting(text,options)
 return {text=text,tick=tick,timeout=left,onTimeout='deadline',hold=true,
  enter=function(ch) sync(ch) end,options=options}
end
return {
 start='hello',
 nodes={
  hello={text='"{speaker.name} traffic control. State your business."',
   options={
    {'Demand tribute, or else',pick=function(ch)
      local s,why=Shake().open(ch.game,ch.v.station,{entity=ch.listener})
      if not s then ch.v.why=why;return 'cannot' end
      ch.v.so=s;sync(ch)
      return nodeFor(ch)
     end},
    {'Nothing. Out.',pick=function() return 'bye' end},
   }},
  cannot={text='"Is that so." The line goes dead. ({why})'},
  counter=waiting('"We can\'t give you everything. {cut}% of it, and you leave." ({left} s before they stop talking)',{
   {'Take the {cut}%',pick=take},
   {'Hold out for all of it (fire on the station to press them)',pick=function() return false end},
   {'Back off',pick=backOff},
  }),
  stall=waiting('"We\'re... checking with the manager. Hold on." They\'re playing for time: the police are on their way. ({left} s)',{
   {'Back off',pick=backOff},
  }),
  givingIn=waiting('"All right! All right. Don\'t shoot. It\'s yours."',{
   {'Take it',pick=take},
   {'Back off',pick=backOff},
  }),
  deadline={text='',enter=function(ch) Shake().finish(ch.game,so(ch));sync(ch);return nodeFor(ch) end},
  paid={text='"{total} units are coming out of the airlock. Take them and go. The police are on their way, and they know your face."',enter=sync},
  empty={text='"Take what you like, there\'s nothing here." The police are on their way.'},
  refused={text='"Try it. Our police are already on their way."'},
  bye={text='"Traffic control out."'},
 },
}
