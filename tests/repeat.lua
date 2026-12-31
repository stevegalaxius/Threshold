-- Two runs of one seed must be the same world: love . --repeattest
-- (about 40 s; --seed N for another world).
--
-- LuaJIT orders string keys differently on every launch, so this can't be
-- checked inside one process: the game is launched twice, side by side.
-- Each launch flies the start map for a while, then runs the world offline,
-- and writes a fingerprint of every part of the universe at each mark. The
-- first mark that differs is reported with the parts that differ: that's
-- where to look for the loop, clock or address the order leaked in through.
-- REPEAT_DUMP=<folder> also writes both runs' whole state there, to diff;
-- REPEAT_LIVE (seconds) and REPEAT_MINUTES (offline) make a longer run.
local Ordered=require('src.ordered')
local raw=Ordered.raw
local LIVE=tonumber(os.getenv('REPEAT_LIVE') or '') or 20
local MINUTES=tonumber(os.getenv('REPEAT_MINUTES') or '') or 5
local STEP=1/120

-- Every number, string and flag reachable from the universe, one a line, in
-- sorted order (its own sort, so it doesn't lean on what it checks).
local function lines(root)
 local out,seen={},{}
 local function walk(v,path)
  local t=type(v)
  if t=='table' then
   if seen[v] then out[#out+1]=path..' = ^'..seen[v];return end
   seen[v]=path
   local keys,objects={},0
   for k in raw(v) do
    if type(k)=='number' or type(k)=='string' then keys[#keys+1]=k else objects=objects+1 end
   end
   table.sort(keys,function(a,b) if type(a)~=type(b) then return type(a)=='number' end return a<b end)
   if objects>0 then out[#out+1]=path..' has '..objects..' keyed by object' end
   for _,k in ipairs(keys) do walk(v[k],path..'.'..tostring(k)) end
  elseif t=='number' then out[#out+1]=path..' = '..('%.17g'):format(v)
  elseif t=='string' or t=='boolean' then out[#out+1]=path..' = '..tostring(v) end
 end
 walk(root,'u')
 return out
end

-- One of the two launches.
local function run(game,name)
 local u=game.universe
 local dump=os.getenv('REPEAT_DUMP')
 local file=assert(love.filesystem.newFile(name,'w'))
 local function mark(label,bodies)
  local all=lines(u)
  if bodies then for i,e in ipairs(game.entities) do if e.body and not e.body:isDestroyed() then
   local x,y=e.body:getPosition()
   all[#all+1]=('entity.%d = %s %.17g %.17g %.17g'):format(i,tostring(e.kind),x,y,e.body:getAngle())
  end end end
  -- one fingerprint per part (one NPC, one station's stock)
  local part,text,order={},{},{}
  for _,l in ipairs(all) do
   local p=l:match('^[^%. ]+%.[^%. ]+%.[^%. ]+') or l:match('^%S+')
   if not text[p] then text[p]={};order[#order+1]=p end
   text[p][#text[p]+1]=l
  end
  for _,p in ipairs(order) do
   part[#part+1]=label..'\t'..p..'\t'..love.data.encode('string','hex',love.data.hash('md5',table.concat(text[p],'\n')))
  end
  file:write(table.concat(part,'\n')..'\n')
  if dump then
   local f=assert(io.open(dump..'/'..name..'.'..label:gsub(' ','_'),'w'))
   f:write(table.concat(all,'\n'),'\n');f:close()
  end
 end
 mark('start')
 for i=1,LIVE/STEP do
  game:step(STEP)
  if i%(5/STEP)==0 then game:captureALife(false);mark('live '..i*STEP..' s',true) end
 end
 -- everyone off screen: the offline world, as the soak's fast mode runs it
 game:captureALife(true);game.alifeOnline={}
 require('src.supplies').universe=u
 local Encounters,Squads,Wildcats=require('src.encounters'),require('src.squads'),require('src.wildcats')
 local Director,Sats,Stalls,Rent=require('src.director'),require('src.satellites'),require('src.stalls'),require('src.berth_rent')
 local start=math.ceil(u.clock/60)*60
 for clock=start,start+MINUTES*60,5 do
  u.clock=clock
  local ids={};for id in pairs(u.npcs) do ids[#ids+1]=id end
  for _,id in ipairs(ids) do
   local r=u.npcs[id]
   if r then game:alifeVisit(id,r,clock,nil,nil,true,true) end
  end
  Encounters.update(game,clock);Squads.update(game,clock);Wildcats.tick(game,clock)
  if clock%60==0 then
   game.alifeStage=1
   while game.alifeStage and game.alifeStage<=4 do game:alifeChore(clock,true) end
   game.alifeStage=nil
   Director.update(u);Sats.tick(u);Stalls.tick(u,game);Rent.tick(u,game)
   mark('offline '..(clock-start)/60 ..' min')
  end
 end
 file:write('end\n');file:close()
end

local function orderedPairs()
 local t={b=1,a=2,[2]=3,[1]=4,[true]=5}
 local got={}
 for k in Ordered.pairs(t) do got[#got+1]=tostring(k) end
 assert(table.concat(got,' ')=='1 2 a b true','pairs order: '..table.concat(got,' '))
 -- a big table keeps its sorted list: it must notice a key swapped for
 -- another, a key gone, and a key cleared while a loop runs
 local big={};for i=1,40 do big[('k%02d'):format(i)]=i end
 local function keys() local o={};for k in Ordered.pairs(big) do o[#o+1]=k end return table.concat(o,' ') end
 local before=keys();assert(before==keys())
 big.k05=nil;big.a=1
 local after=keys()
 assert(after:sub(1,5)=='a k01' and not after:find('k05'),'a swapped key missed: '..after)
 local n=0
 for k in Ordered.pairs(big) do n=n+1;if k=='a' then big.k01=nil end;assert(k~='k01','a cleared key visited') end
 assert(n==39,'visited '..n)
end

return function(game)
 local seed
 for i,a in ipairs(arg) do
  if a=='--repeatout' then return run(game,arg[i+1]) end
  if a=='--seed' then seed=tonumber(arg[i+1]) end
 end
 orderedPairs()
 local names,pipes={'repeat_a.txt','repeat_b.txt'},{}
 local windows=love.system.getOS()=='Windows'
 for i,name in ipairs(names) do
  love.filesystem.remove(name)
  local command=('"%s" "%s" --repeattest --seed %d --repeatout %s 2>&1'):format(arg[-2],love.filesystem.getSource(),seed or 1,name)
  -- (cmd.exe drops the outer quotes of a line that starts with one)
  if windows then command='"'..command..'"' end
  pipes[i]=assert(io.popen(command,'r'))
 end
 local runs={}
 for i,name in ipairs(names) do
  local said=pipes[i]:read('*a');pipes[i]:close()
  local text=love.filesystem.read(name)
  assert(text and text:match('\nend\n$'),'run '..i..' did not finish:\n'..said)
  local r={marks={},at={}}
  for label,part,hash in text:gmatch('([^\t\n]+)\t([^\t\n]+)\t(%x+)') do
   if not r.at[label] then r.at[label]={};r.marks[#r.marks+1]=label end
   r.at[label][part]=hash
  end
  runs[i]=r
  love.filesystem.remove(name)
 end
 local a,b=runs[1],runs[2]
 for i,label in ipairs(a.marks) do
  assert(b.marks[i]==label,'the runs have different marks at '..label)
  local differ,seen={},{}
  for _,side in ipairs({a,b}) do for part in raw(side.at[label]) do
   if not seen[part] and a.at[label][part]~=b.at[label][part] then seen[part]=true;differ[#differ+1]=part end
  end end
  if #differ>0 then
   table.sort(differ)
   error(('two runs of one seed differ at %s in %d parts: %s'):format(label,#differ,table.concat(differ,', ',1,math.min(12,#differ))),0)
  end
 end
 assert(#a.marks==#b.marks and #a.marks>1)
 print(('ok  two runs of one seed are the same world at all %d marks (%d s flown, %d min offline)'):format(#a.marks,LIVE,MINUTES))
end
