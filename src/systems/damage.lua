local Damage = {}
Damage.__index = Damage

function Damage.tick(gs, balls)
  if gs.state ~= "playing" then return end
  for _, b in ipairs(balls) do
    local drop = (b.body and b.body.drop_accum) or 0
    if drop >= (b.health_max or 100) then
      gs:lose(b, b) 
      return
    end
  end
end
return Damage
