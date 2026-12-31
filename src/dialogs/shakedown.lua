-- The player's shakedown call to a station (src/shakedown.lua owns the rule).
local function Shake() return require('src.shakedown') end
return {
 start='hello',
 nodes={
  hello={text='"{speaker.name} traffic control. State your business."',
   options={
    {'Demand tribute, or else',pick=function(ch)
      local u=ch.game.universe
      local ok,why=Shake().can(u,ch.v.station,{entity=ch.listener})
      if not ok then ch.v.why=why;return 'cannot' end
      local outcome,_,total=Shake().demand(ch.game,ch.v.station,{entity=ch.listener})
      ch.v.total=total
      return outcome=='paid' and (total>0 and 'paid' or 'empty') or 'refused'
     end},
    {'Nothing. Out.',pick=function() return 'bye' end},
   }},
  cannot={text='"Is that so." The line goes dead. ({why})'},
  paid={text='"All right, all right. {total} units are coming out of the airlock. Take them and go. The police are on their way, and they know your face."'},
  empty={text='"Take what you like, there\'s nothing here." The police are on their way.'},
  refused={text='"Try it. Our police are already on their way."'},
  bye={text='"Traffic control out."'},
 },
}
