local Tilt = {}
Tilt.__index = Tilt

local SPEED = math.rad(100)

local function apply(world)
  local a = world.angle or (math.pi/2)
  local g = world.g_mag or 900
  local gx = g * math.cos(a - math.pi/2)
  local gy = g * math.sin(a - math.pi/2)
  if world.setGravity then world:setGravity(gx, gy) else world.gx, world.gy = gx, gy end
end

function Tilt.update(world, dt)
  world.angle = world.angle or (math.pi/2)
  world.g_mag = world.g_mag or 900
  if love.keyboard.isDown("left") then world.angle = world.angle - SPEED * dt end
  if love.keyboard.isDown("right") then world.angle = world.angle + SPEED * dt end
  if love.keyboard.isDown("up") then world.g_mag = world.g_mag + 12*64*dt end 
  if love.keyboard.isDown("down") then world.g_mag = math.max(0, world.g_mag - 12*64*dt) end
  apply(world)
end

function Tilt.keypressed(world, key)
  world.angle = world.angle or (math.pi/2)
  world.g_mag = world.g_mag or 900
  if key == "r" then love.event.quit("restart") end
end

return Tilt
