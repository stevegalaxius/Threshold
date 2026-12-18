-- Typed manufacturing destinations share the executor's input/time rules.
local O={}
-- (limit: the most batches the caller could use. A ship's room is a
-- parking plan that places each hull in turn, up to 64 at a factory; asked
-- only "room for one more?" it placed all 64, a fifth of the economy tick,
-- B-095. The plan places them in order, so the first `limit` are the same.)
function O.room(u,key,c,output,limit)
 if output.kind=='ship' then return math.floor(require('src.dealers').room(u,key,output.hull,limit and limit*output.n)/output.n) end
 local have=require('src.stockpile').count(u,key,output.item)
 return math.max(0,math.floor(((output.cap or c.cap)-have)/output.n))
end
function O.add(u,key,output,batches,c)
 if output.kind=='ship' then
  if c and batches>0 then require('src.industry').finished(u,key,c.id) end
  require('src.dealers').output(u,key,output.hull,batches*output.n)
  require('src.economy').stat(u,'madeShips',output.hull,batches*output.n)
 else
  require('src.stockpile').add(u,key,output.item,batches*output.n)
  -- what each station has actually made, for makers that size their run on
  -- their own sales (E.adjust's price-driven branch)
  local made=u.madeAt or {};u.madeAt=made
  local k=key..'|'..output.item;made[k]=(made[k] or 0)+batches*output.n
  require('src.economy').stat(u,'made',output.item,batches*output.n)
 end
end
return O
