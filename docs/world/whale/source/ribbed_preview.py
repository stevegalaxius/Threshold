exec(open('/tmp/love/shot.py').read().split("print(E(")[0])
call("key",key="h");E("require('src.tuning').dev.god=true")
name=pre
E("game:loadField('milliways')");time.sleep(1)
print(E("""local f=assert(io.open('/tmp/whale/NAME.lua','r'));local s=f:read('*a');f:close();local D=loadstring(s)()
local HS=require('src.hullshape');local bad=0
local function def(l) local d={id='w',parts={}};for _,p in ipairs(l) do if HS.check(p.shape) then d.parts[#d.parts+1]=p else bad=bad+1 end end;HS.prepare(d);return d end
local torn,metal,sleeve=def(D.torn),def(D.metal),def(D.sleeve)
f=assert(io.open('/tmp/whale/NAME.bin','rb'));s=f:read('*a');f:close()
local lg=love.graphics
local mesh=lg.newMesh({{'VertexPosition','float',2},{'Normal','float',3},{'Hide','float',3},{'Met','float',1}},#s/36,'triangles','static')
mesh:setVertices(love.data.newByteData(s))
local sh=lg.newShader([[varying vec3 n;varying vec3 hide;varying float me;
#ifdef VERTEX
attribute vec3 Normal;attribute vec3 Hide;attribute float Met;
vec4 position(mat4 m,vec4 v){n=Normal;hide=Hide;me=Met;return m*v;}
#endif
#ifdef PIXEL
vec4 effect(vec4 c,Image t,vec2 a,vec2 b){vec3 N=normalize(n);vec3 L=normalize(vec3(-.58,-.63,.52));
float d=max(dot(N,L),0.);
float x=d*6.;float band=(floor(x)+smoothstep(.35,.65,fract(x)))/6.;d=mix(d,band,.75);
float s=pow(max(dot(N,normalize(L+vec3(0,0,1))),0.),14.);
vec3 sk=hide*(.22+.95*d)+hide*s*.12;vec3 st=hide*(.30+1.0*d*d)+vec3(.62,.66,.70)*s*.38;return vec4(mix(sk,st,me),1.);}
#endif]])
local st;for _,e in ipairs(game.entities) do if e.kind=='station' then st=e break end end
local x,y=st.body:getPosition();local W={x+500,y+5600};package.loaded.wh=W
local HUD=require('src.hud');HUD.draw=function() end;require('src.ui.comms').draw=function() end;HUD.drawToasts=function() end
local L=require('src.render_light');local C=require('src.render_common')
local Sky=require('src.sky');local old=Sky.draw
Sky.draw=function(cam,...) old(cam,...);lg.push('all');lg.origin();local a,b=cam:toScreen(W[1],W[2]);lg.translate(a,b);lg.scale(cam.zoom)
local px=1/cam.zoom;local o=C.outline(2)
lg.setShader(sh);lg.setColor(1,1,1);lg.draw(mesh);lg.setShader()
lg.setLineWidth(o);lg.setColor(.60,.54,.49);lg.polygon('line',D.outline)
lg.setLineWidth(o*.6);lg.setColor(.60,.54,.49,.45);for _,l in ipairs(D.lines) do lg.line(l) end
L.drawHull(torn,{.5,.5,.5},.55,o*.6,px)
local m={.56,.60,.64,secondary={.5,.5,.5}}
L.drawHull(metal,m,.75,o*.8,px)
L.drawHull(sleeve,{.5,.5,.5},.5,o*.5,px)
lg.pop() end
return {bad}""".replace("NAME",name)))
P="local W=package.loaded.wh;local p=game.player.body;p:setPosition(W[1]+(%g),W[2]+(%g));p:setLinearVelocity(0,0);p:setAngle(-.6);game.camera.zoom=%g"
E(P%(0,-1150,.06));shot("far",3)
E(P%(0,0,.115));shot("mid",2.5);E(P%(-1500,1250,.3));shot("head",2.5);E("local g=game.player.body;local W=package.loaded.wh;g:setPosition(W[1]-2230,W[2]+1720);game.camera.zoom=.6");shot("end",2.5)
s.close()
