-- Sound (src/sound.lua, src/sound/): every recipe renders clean at the sizes
-- the game asks for, the steady sounds stay in bounds, the mixer lets go of
-- what has stopped, every weapon has a sound, and listening to the game
-- changes nothing in it. The audio thread itself needs a device: play, or
-- the live run in docs/sound.md.
return function()
 local data=require('src.data')
 local ffi=require('ffi')
 local Synth,Voices,Mixer,Sound=require('src.sound.synth'),require('src.sound.voices'),require('src.sound.mixer'),require('src.sound')
 local BLOCK=Mixer.BLOCK
 local function finite(x) return x==x and x<1e6 and x>-1e6 end

 -- Cargo: something for every item, and a bigger pile never sounds smaller.
 for _,kind in ipairs({'pickup','eject'}) do
  for id in pairs(data.items) do assert(data.sounds[Sound.cargo(kind,id,1)],id..' has no '..kind..' sound') end
  assert(data.sounds[Sound.cargo(kind,'nothing at all')],'an unknown item should still make a sound')
  assert(Sound.cargo(kind,'rounds_s',1)==kind..'_tiny' and Sound.cargo(kind,'rounds_s',50)==kind..'_small' and Sound.cargo(kind,'cargo_container',1)==kind..'_large',kind..' should go by how much there is')
 end

 -- Recipes: no gaps, no NaN, no click at the end, not far over their level.
 for _,id in ipairs(data.list.sounds) do
  local r=data.sounds[id]
  for _,scale in ipairs({0.4,1,2.5}) do
   local buf,n,right=Synth.render(r,scale,3)
   assert((right~=nil)==Synth.stereo(r),id..' should be in stereo when something in it is off to a side')
   local peak,sum=0,0
   for i=0,n-1 do
    local other=right and right[i] or 0
    assert(finite(buf[i]) and finite(other),id..' has a bad sample at scale '..scale)
    peak=math.max(peak,math.abs(buf[i]),math.abs(other));sum=sum+buf[i]
   end
   assert(peak>0.02 and peak<=(r.gain or 0.8)+0.001,('%s peaks at %.3f at scale %g'):format(id,peak,scale))
   assert(math.abs(buf[n-1])<0.002,id..' ends on a click')
   assert(math.abs(sum/n)<0.02,id..' sits off centre')
   assert(n/Synth.RATE<=7,id..' runs too long')
  end
 end
 -- the same take twice is the same sound, and a paused render matches
 local a,n=Synth.render(data.sounds.explosion,1,5)
 local job=coroutine.wrap(function() local b,m=Synth.render(data.sounds.explosion,1,5,coroutine.yield);return b,m,true end)
 local b,m,done
 repeat b,m,done=job() until done
 assert(n==m and ffi.string(a,n*4)==ffi.string(b,m*4),'a render in slices differs from one in a go')

 -- Voices: a speaker always sounds the same and another one doesn't, and only
 -- what's said aloud is spoken.
 local Babble=require('src.sound.babble')
 local words='"Hauling 20 iron ore from Callisto. What is it?"'
 local one,length=Babble.line(words,'npc_1')
 assert(#one%Babble.STEP==0 and #one>40 and length>1 and length<4,'a line is spoken at a talking pace')
 assert(table.concat(one,',')==table.concat(Babble.line(words,'npc_1'),','),'a captain changed voice')
 assert(table.concat(one,',')~=table.concat(Babble.line(words,'npc_2'),','),'two captains sound the same')
 for i=1,#one,Babble.STEP do assert(data.sounds[one[i+1]],'no sound '..one[i+1]);assert(i==1 or one[i]>=one[i-Babble.STEP],'syllables out of order') end
 assert(#Babble.line('You tune out the satellite.','x')==0 and #Babble.line('[NEWS] Iron is dear.','x')>0,'narration was read aloud')

 -- Steady sounds, pushed to every corner.
 local out=ffi.new('float[?]',BLOCK)
 for kind,fill in pairs(Voices) do
  for _,scale in ipairs({0.35,1,3.5}) do
   local v={p1=0,p2=0,p3=0,bend=1,scale=scale,char=0.6,rng=77}
   for i=1,300 do
    v.p1,v.p2,v.p3=i%7<4 and 1 or 0,i%5<2 and 1 or 0,i%3==0 and 1 or 0
    v.bend=i%2==0 and 0.75 or 1.3
    fill(v,out,BLOCK)
    for k=0,BLOCK-1 do assert(finite(out[k]) and math.abs(out[k])<2.5,kind..' runs away') end
   end
  end
 end

 -- The mixer.
 local mixer=Mixer.new(data.sounds)
 local pcm=ffi.new('int16_t[?]',BLOCK*2)
 local function run(blocks) local peak=0;for _=1,blocks do mixer:block(pcm,0);for i=0,BLOCK*2-1 do peak=math.max(peak,math.abs(pcm[i])) end end;return peak end
 assert(run(50)==0,'silence is not silent')
 local engine={'e1','engine',1,0.5,0.5,0,20000,0.1,1,1,0,0,0}
 mixer:receive({voices=engine,volume=1})
 assert(run(100)>500 and #mixer.order==1,'an engine makes no sound')
 mixer:receive({voices={}});run(400)
 assert(#mixer.order==0,'a stopped engine is still being mixed')
 local many={}
 for _=1,120 do for _,x in ipairs({'explosion',1,1,0,20000,0.3,1,0}) do many[#many+1]=x end end
 mixer:receive({shots=many})
 assert(#mixer.shots<=Mixer.MAX_SHOTS,'too many sounds at once')
 assert(run(200)<=32767*0.93,'the limiter let a pile of explosions through')
 -- something off to the right reaches the right ear first and louder, and
 -- an engine moving across from one side to the other doesn't click
 local side=Mixer.new({tick={layers={{wave='noise',d=0.004}},takes=1}})
 side:receive({volume=1,shots={'tick',1,1,1,20000,0,1,0.6}});side.vol=1
 local ear=ffi.new('int16_t[?]',BLOCK*8)
 for b=0,3 do side:block(ear,b*BLOCK) end
 local first,loud={},{0,0}
 for i=0,BLOCK*8-1 do local e=i%2+1;local x=math.abs(ear[i]);loud[e]=math.max(loud[e],x);if x>200 and not first[e] then first[e]=math.floor(i/2) end end
 assert(first[2] and first[1] and first[1]-first[2]>=20 and loud[2]>loud[1]*1.5,'a sound on the right should reach the right ear first and louder')
 side=Mixer.new({})
 local last,jump=0,0
 for b=0,200 do
  local pan=math.sin(b/20)
  side:receive({volume=1,voices={'t','station',1,0.5,0.5,pan,20000,0,1,1,0,0,0.5}});side:block(ear,0)
  for i=0,BLOCK-1 do if b>60 then jump=math.max(jump,math.abs(ear[i*2]-last)) end;last=ear[i*2] end
 end
 assert(jump<2500,'a sound crossing over clicks: '..jump)
 -- a blast far off keeps its weight and loses its edge
 local function edge(far)
  local m=Mixer.new(data.sounds);m:receive({volume=1,shots={'explosion',1,0.5,0,20000,0,1,far}});m.vol=1
  local sum,diff,was=0,0,0
  for _=1,60 do m:block(ear,0);for i=0,BLOCK-1 do local x=ear[i*2];sum=sum+x*x;diff=diff+(x-was)^2;was=x end end
  return diff/sum
 end
 assert(edge(0.4)<edge(0)*0.3,'a far blast should be muted')
 -- a size that isn't ready borrows a near one, and is made next
 local take,bend=mixer:take('explosion',1.35)
 assert(take and bend~=1,'an unready size should borrow a near one')
 while mixer:prepare() do end
 take,bend=mixer:take('explosion',1.35)
 assert(take and bend==1,'the size asked for was never made')

 -- Every weapon, with everything it can load.
 for _,id in ipairs(data.list.modules) do
  local w=data.modules[id].weapon
  if w and not w.beam and w.kind~='drill' then
   for _,ammo in ipairs(w.kind=='laser' and {false} or data.ammoOptions(data.modules[id])) do
    local sound,scale=Sound.fireSound({w=w,ammo=ammo or nil})
    assert(sound and data.sounds[sound],('%s with %s has no firing sound'):format(id,tostring(ammo)))
    assert(scale>0.2 and scale<4,id..' has an odd scale')
   end
  end
 end

 -- Watching a real map: the right messages go out and the world isn't touched.
 assert(not Sound.on,'sound should be off in a test run')
 Sound.update(nil);Sound.ui('ui_click')
 local events=require('src.events')
 local g=require('src.game').new();g.autosaveOff=true
 local sent
 local link={inbox={push=function(_,x) sent=x end,getCount=function() return 0 end},outbox={pop=function() end},
  thread={getError=function() end,isRunning=function() return true end,wait=function() end}}
 Sound.start(link)
 local ok,err=xpcall(function()
  for id,r in pairs(Sound.recipes()) do
   for _,k in ipairs({'layers','gain','drive','vary','takes','max','room','shell','lp','big','muted'}) do assert(r[k]==data.sounds[id][k],id..' lost its '..k..' on the way to the audio thread') end
  end
  assert(sent.want and #sent.want>40,'nothing was asked for ahead of time')
  local p=g.player
  g.camera.x,g.camera.y=p.body:getPosition()
  local before=love.math.getRandomState()
  Sound.update(g)
  local function has(list,what,step,at) for i=1,#list,step do if list[i+at]==what then return i end end end
  assert(has(sent.voices,'engine',Mixer.VOICE,1) and #sent.voices%Mixer.VOICE==0,'your own engine is silent')
  assert(#sent.shots==0,'something played by itself')
  local x,y=p.body:getPosition()
  local foe=g:spawnEnemy('gunner',x+300,y)
  before=love.math.getRandomState()
  events.emit('fire',p,p.weapons[1].w.beam and p.weapons[2] or p.weapons[1])
  events.emit('explosion',g,x+100,y,90,50,'missile')
  local ex,ey=foe.body:getPosition()
  events.emit('explosion',g,ex,ey,foe.halfLength*1.6,0)
  events.emit('kill',foe,p)
  events.emit('explosion',g,x+1e6,y,90,50,'missile')
  Sound.update(g)
  assert(has(sent.shots,'fire_gun',Mixer.SHOT,0),'your gun is silent')
  local blasts=0
  for i=1,#sent.shots,Mixer.SHOT do if tostring(sent.shots[i]):find('^explosion') then blasts=blasts+1 end end
  assert(blasts==1 and has(sent.shots,'ship_death',Mixer.SHOT,0),'a dying ship should be heard once, and a blast far away not at all')
  assert(love.math.getRandomState()==before,'sound drew on the world\'s random numbers')
  -- a round on you is crisp, the same round on someone else is dull
  events.emit('hit',p,20,foe,'shot');events.emit('hit',foe,20,p,'shot')
  Sound.update(g)
  local own,other=has(sent.shots,'hit_own',Mixer.SHOT,0),has(sent.shots,'hit_other',Mixer.SHOT,0)
  assert(own and other and sent.shots[own+4]>10000 and sent.shots[other+4]<=2500,'a hit on you should be crisp and one on another ship dull')
  -- someone calling you doesn't sound like the news
  for kind,id in pairs({comms='message',robbery='message',news='notify',ship='notify'}) do
   events.emit('notice',{kind=kind});Sound.update(g)
   assert(has(sent.shots,id,Mixer.SHOT,0),'a '..kind..' notice should play '..id)
  end
  -- a missile after you is heard coming, faster as it closes; one after
  -- somebody else isn't
  local clock,now=love.timer.getTime,love.timer.getTime()+5
  love.timer.getTime=function() return now end
  local okay,why=pcall(function()
   local function pulses(distance,target)
    local px,py=p.body:getPosition()
    local m={kind='missile',target=target,x=px+distance,y=py,vx=-600,vy=0,size='S'}
    g.projectiles[#g.projectiles+1]=m
    local n=0
    for _=1,60 do now=now+1/60;Sound.update(g);if has(sent.shots,'missile_warning',Mixer.SHOT,0) then n=n+1 end end
    table.remove(g.projectiles)
    return n
   end
   local far,close=pulses(3000,p),pulses(400,p)
   assert(far>=1 and close>far*2,('a missile should pulse faster up close: %d, then %d'):format(far,close))
   assert(pulses(400,foe)==0,'a missile after someone else warned you')
   -- an empty gun clicks once however long you hold the trigger
   local clicks=0
   for _=1,10 do events.emit('dry',p,p.weapons[1]);now=now+0.3;Sound.update(g);if has(sent.shots,'dry_fire',Mixer.SHOT,0) then clicks=clicks+1 end end
   assert(clicks==1,'an empty gun clicked '..clicks..' times')
   events.emit('flare',g,p);Sound.update(g);assert(has(sent.shots,'flares',Mixer.SHOT,0),'flares are silent')
   -- three seconds of work, then done; cut short, it's dropped
   local function work(stop)
    local heard={mend=0,mend_done=0,mend_off=0}
    p.casting={id='satellite_package',t=0,time=3}
    for _=1,200 do
     now=now+1/60
     if p.casting then
      p.casting.t=p.casting.t+1/60
      if stop and p.casting.t>=stop then p.casting=nil;events.emit('use_cancel',p,'satellite_package')
      elseif p.casting.t>=3 then p.casting=nil;events.emit('use_finish',p,'satellite_package') end
     end
     Sound.update(g)
     for id in pairs(heard) do if has(sent.shots,id,Mixer.SHOT,0) then heard[id]=heard[id]+1 end end
    end
    return heard.mend..heard.mend_done..heard.mend_off
   end
   local done,dropped=work(),work(1.5)
   assert(done=='310' and dropped=='201','using something sounds wrong: '..done..', cut short '..dropped)
   -- a beam is heard for as long as it holds something
   local function heard(id) now=now+1;Sound.update(g);return has(sent.shots,id,Mixer.SHOT,0)~=nil end
   local function steady(kind) now=now+.1;Sound.update(g);local at=has(sent.voices,kind,Mixer.VOICE,1);return at and sent.voices[at+10] end
   assert(not steady('tow'),'a tow is heard with nothing in tow')
   p.towTarget={kind='container'};assert(steady('tow') and steady('tow'),'a tow does not last')
   assert(not steady('tractor'),'the beam still hums as if it were looking for something')
   p.towTarget=nil;assert(not steady('tow'),'the tow is heard after it was lost')
   events.emit('drone_back',p,'drone_s');assert(heard('drone_back'),'a drone came back silently')
   -- the repair bay, for as long as the armor goes up, and nothing at the end
   local armor=p.armor
   p.repairOrder={};local bolts=0
   for _=1,40 do now=now+.1;p.armor=p.armor+.1;Sound.update(g);for n=1,3 do if has(sent.shots,'wrench_'..n,Mixer.SHOT,0) then bolts=bolts+1 end end end
   assert(bolts==2,'repairs sound wrong: '..bolts..' bolts in 4 s')
   p.repairOrder=nil;now=now-.9;assert(not heard('mend_done'),'the repairs end with a noise close up')
   p.repairOrder={};now=now+1;assert(not heard('wrench_1') and not heard('wrench_2') and not heard('wrench_3'),'a bay with no steel is at work')
   p.repairOrder=nil;p.armor=armor
   for what,id in pairs({up='up_tiny',down='down_tiny',fit='fit',unfit='unfit'}) do events.emit('handled',what,'fuel',0.01);assert(heard(id),what..' is silent') end
   -- jobs and bounties, and a payout is not a notice as well
   for what,id in pairs({quest_completed='job_done',quest_failed='job_failed',contract_done='job_done',contract_failed='job_failed'}) do events.emit(what,{});assert(heard(id),what..' is silent') end
   events.emit('notice',{kind='news',paid=true});Sound.update(g)
   assert(has(sent.shots,'bounty',Mixer.SHOT,0) and not has(sent.shots,'notify',Mixer.SHOT,0),'a bounty paid out sounds like any notice')
   -- the police scan only while they scan, from end to end and back, and not by eye
   local ch={scriptId='inspection',node='scanning',listener=p,v={scanner=true}}
   p.comms=ch;local from=steady('scan');now=now+1.4;local to=steady('scan')
   assert(from and from<.1 and to>.9,'a police scan does not go over the ship')
   ch.v.scanner=false;assert(not steady('scan'),'they scan you without a scanner')
   ch.v.scanner=true;ch.node='clean';assert(not steady('scan'),'the scan went on after the verdict');p.comms=nil
  end)
  love.timer.getTime=clock;assert(okay,why)
  -- a captain's line is spoken, a syllable at a time, until the call ends
  local Comms,CommsUI=require('src.comms'),require('src.ui.comms')
  local clock,now=love.timer.getTime,love.timer.getTime()+10
  love.timer.getTime=function() return now end
  local okay,why=pcall(function()
   local ch=Comms.open(g,'inspection',foe,p,{quiet=true})
   local opened=0
   local function spoken(seconds)
    local n,ended=0,false
    for _=1,seconds*60 do
     now=now+1/60;CommsUI.update(g);Sound.update(g)
     for i=1,#sent.shots,Mixer.SHOT do local id=tostring(sent.shots[i]);if id:find('^say_[aeiou]$') then n=n+1 end;ended=ended or id=='say_end';if id=='comms' then opened=opened+1 end end
    end
    return n,ended
   end
   assert(spoken(1)==0,'a hail you have not answered should not talk')
   CommsUI.openId=ch.id
   local n,ended=spoken(6)
   assert(n>10 and ended,'the patrol did not speak its line')
   CommsUI.openId=nil;spoken(0.1);CommsUI.openId=ch.id
   assert(spoken(2)==0,'a line already heard was spoken again')
   ch.log[#ch.log+1]={who='speaker',text='"Hold your position, captain, and wait for the scan."'}
   assert(spoken(0.5)>0);Comms.close(ch,'ended')
   n,ended=spoken(1);assert(n==0 and ended,'the voice went on after the call ended')
   assert(opened==1,'the line should open once a call, not '..opened..' times')
   CommsUI.openId=nil
  end)
  love.timer.getTime=clock;assert(okay,why)
  Sound.update(g,true)
  assert(sent.quiet==1 and #sent.shots==0,'a sound played twice')
 end,debug.traceback)
 Sound.stop()
 assert(ok,err)
 assert(not Sound.on,'sound did not stop')
 print('sound: '..#data.list.sounds..' recipes, every weapon heard')
end
