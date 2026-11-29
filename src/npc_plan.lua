--[[
	Itineraries: an NPC's plan of stops, kept on the record (r.plan) and
	followed between jobs, so a ship can do things that take more than one
	leg ("buy a base kit at a logistics station, then put the base up out at
	the belt") instead of deciding every leg afresh on arrival.

	  r.plan = { why = 'forward base', made = clock, stops = {
	    { id = node, purpose = name, ... }, ... } }

	A stop is a travelgraph node and a purpose. N.decide (through
	src/npc_assets.lua A.consider) follows the plan whenever the ship has no
	job: at the first stop's node it runs the purpose, which returns true
	(done: on to the next stop) or false and why (the plan is dropped);
	anywhere else it routes there. A plan older than T.npcPlanLife, or one
	whose next stop has no route, is dropped too. Jobs still come first: a
	ship that takes one carries its plan until the job is done.

	Purposes are registered with P.register(name, function(ctx, stop) ...).
	The same code runs online and offline (it is all record state).

	This is the first slice of the itinerary work: property errands. Agenda
	ordering, upkeep stops and the jobs themselves join it archetype by
	archetype.
]]
local L=require('src.locations')
local G=require('src.travelgraph')
local T=require('src.tuning')
local P={purposes={}}

function P.register(name,fn) P.purposes[name]=fn end

function P.set(r,why,stops,clock)
 r.plan={why=why,made=clock,stops=stops}
 return r.plan
end
function P.drop(r,reason,clock)
 if r.plan then r.lastPlan={why=r.plan.why,ended=reason,clock=clock} end
 r.plan=nil
end

-- Follow r's plan from ctx.node. Returns true when the ship was sent on
-- (or a stop was done here and the next one started).
function P.follow(ctx)
 local r,clock=ctx.r,ctx.clock
 local plan=r.plan
 if not plan or r.task then return false end
 if clock-(plan.made or clock)>T.npcPlanLife then P.drop(r,'too old',clock);return false end
 local node=ctx.node and L.canonical(ctx.node)
 for _=1,#plan.stops+1 do
  local stop=plan.stops[1]
  if not stop then P.drop(r,'done',clock);return false end
  if node and L.canonical(stop.id)==node then
   local fn=P.purposes[stop.purpose]
   local ok,why=false,'unknown purpose'
   if fn then ok,why=fn(ctx,stop) end
   if not ok then P.drop(r,why or stop.purpose..' failed',clock);return false end
   table.remove(plan.stops,1)
  else
   local from=node or r.node
   local route=from and G.live(from,stop.id,clock)
   if not route then P.drop(r,'no route to '..stop.id,clock);return false end
   r.taskStatus=plan.why..': to '..(L.byId[stop.id] and L.byId[stop.id].name or stop.id)
   return require('src.npc').go(r,route,clock,ctx)
  end
 end
 return false
end

-- For the inspector: "why: stop > stop".
function P.describe(r)
 local plan=r.plan;if not plan then return nil end
 local parts={}
 for _,s in ipairs(plan.stops) do
  parts[#parts+1]=('%s at %s'):format(s.purpose,L.byId[s.id] and L.byId[s.id].name or s.id)
 end
 return plan.why..': '..table.concat(parts,' > ')
end

return P
