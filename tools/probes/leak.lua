io.stdout:setvbuf("no")
print("[probe] loaded")
local T=require("src.tuning")
local P={t=0,frames=0,cost=0,wave=0,base=nil}
local ou,od=love.update,love.draw
local function count(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function sizes(root,prefix,out,depth,seen)
  if depth>2 or seen[root] then return end seen[root]=true
  for k,v in pairs(root) do if type(v)=="table" and type(k)=="string" then
    local n=count(v) local key=prefix..k out[key]=n
    if n<5000 then sizes(v,key..".",out,depth+1,seen) end end end
end
local function snap(g,label)
  collectgarbage("collect")
  local s=P.stats or love.graphics.getStats()
  local w=g.world local kinds={}
  for _,e in ipairs(g.entities) do local k=e.kind or "?" if k=="ship" then k="ship"..(e.team or "")..(e.dead and "d" or "")..(e.npcId and "n" or "") end kinds[k]=(kinds[k] or 0)+1 end
  local ks={} for k,v in pairs(kinds) do ks[#ks+1]=k.."="..v end table.sort(ks)
  print(("[probe %s t=%.0f] ms/draw=%.2f ms/upd=%.2f gcKB=%.0f draws=%d canv=%d img=%d texMB=%.1f bodies=%d contacts=%d ents=%d %s"):format(
    label,P.t,P.frames>0 and P.cost/P.frames*1000 or 0,P.frames>0 and (P.up or 0)/P.frames*1000 or 0,collectgarbage("count"),s.drawcalls,s.canvases,s.images,s.texturememory/2^20,
    w and w:getBodyCount() or -1,w and w:getContactCount() or -1,#g.entities,table.concat(ks," ")))
  P.frames,P.cost,P.up=0,0,0
  local out={} sizes(g,"",out,0,{})
  sizes(require("src.events"),"EV.",out,0,{})
  if not P.base then P.base=out else
    local d={} for k,v in pairs(out) do local b=P.base[k] or 0 if v-b>=20 then d[#d+1]={k,b,v} end end
    table.sort(d,function(a,b) return a[3]-a[2]>b[3]-b[2] end)
    for i=1,math.min(15,#d) do print(("   grow %s %d -> %d"):format(d[i][1],d[i][2],d[i][3])) end
  end
end
function love.update(dt)
  local g=_G.__game
  local t0=love.timer.getTime() ou(dt) P.up=(P.up or 0)+love.timer.getTime()-t0
  g=_G.__game if not g or not g.player then return end
  T.dev=T.dev or {} T.dev.god=true
  P.t=P.t+dt P.frames=P.frames+1
  if not P.next then P.next=10 end
  if P.t>=P.next then P.next=P.next+10 snap(g,P.wave>0 and "w"..P.wave or "base") end
  if P.t>=20 and P.t<=140 and math.floor((P.t-20)/20)+1>P.wave then
    P.wave=P.wave+1 local px,py=g.player.body:getPosition()
    for i=1,4 do local a=i*1.57 g:spawnEnemy("gunner",px+math.cos(a)*600,py+math.sin(a)*600) end
  end
  if P.wave>0 and P.t>150 and not P.killed then P.killed=true end
  if P.t>=(20*P.wave+15) and P.t<150 then for _,e in ipairs(g.entities) do if e.kind=="ship" and e.team==2 and not e.dead then g:damage(e,1e6,g.player,"probe") end end end
  if P.t>260 then love.event.quit() end
end
function love.draw() local t0=love.timer.getTime() od() P.stats=love.graphics.getStats() P.cost=P.cost+love.timer.getTime()-t0 end
local Game=getmetatable(_G.__game) and getmetatable(_G.__game).__index or nil
P.prof={}
local depth=0
if Game then for k,f in pairs(Game) do if type(f)=="function" then
  -- (every value passed back: a method with more than four, tryHangarTractor's dock, came back nil)
  local function out(k,t0,...) depth=depth-1
    local r=P.prof[k] or {0,0} r[1]=r[1]+love.timer.getTime()-t0 r[2]=r[2]+1 P.prof[k]=r return ... end
  Game[k]=function(...) depth=depth+1 return out(k,love.timer.getTime(),f(...)) end end end end
local os_=snap
snap=function(g,l) os_(g,l)
  local L={} for k,v in pairs(P.prof) do L[#L+1]={k,v[1],v[2]} end table.sort(L,function(a,b) return a[2]>b[2] end)
  local o={} for i=1,12 do if L[i] then o[#o+1]=("%s=%.0fms/%d"):format(L[i][1],L[i][2]*1000,L[i][3]) end end
  print("   prof "..table.concat(o," ")) P.prof={} end
