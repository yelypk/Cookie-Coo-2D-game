local Ball = {}
Ball.__index = Ball

local function clamp(x, a, b)
  if x < a then return a end
  if x > b then return b end
  return x
end

local function safeLoadImage(path)
  local ok, img = pcall(function() return love.graphics.newImage(path) end)
  if ok and img then
    img:setFilter("nearest", "nearest")
    return img
  end
  return nil
end

function Ball.new(world, opts)
  opts = opts or {}
  local self = setmetatable({}, Ball)

  self.role = opts.role or "ball"
  self.r = opts.r or opts.radius or 16
  self.health_max  = opts.health_max or 100
  self.color = opts.color or {1,1,1,1}
  self.textures = nil
  self.texture = nil
  self.world = world                  
  self.keep_upright = (opts.keep_upright ~= false)  
  self.upright_offset = opts.upright_offset or 0 

  if opts.texture_set then
    self.textures = {}
    for i, path in ipairs(opts.texture_set) do
      self.textures[i] = safeLoadImage(path)
    end
  elseif opts.texture then
    self.texture = safeLoadImage(opts.texture)
  end

  self.body = world:addBall{
    x = opts.x or 100,
    y = opts.y or 100,
    r = self.r,
    vx = opts.vx or 0,
    vy = opts.vy or 0
  }


  self._portrait_cache = {}

  return self
end

function Ball:getX() return self.body.x end
function Ball:getY() return self.body.y end

function Ball:getDisplayedHealth()
  local drop = self.body.drop_accum or 0
  local hp = self.health_max - drop
  if hp < 0 then hp = 0 end
  return hp
end


local function pickTexture(self)
  if self.textures and self.health_max and self.health_max > 0 then
    local hp = self:getDisplayedHealth()
    local lost_frac = 1.0 - (hp / self.health_max)

    if self.textures[3] and lost_frac >= (2/3) then
      return self.textures[3]
    elseif self.textures[2] and lost_frac >= (1/3) then
      return self.textures[2]
    else
      return self.textures[1]
    end
  end
  return self.texture
end


function Ball:getCurrentTexture()
  return pickTexture(self)
end


function Ball:getPortraitImage(size_px)
  local img = pickTexture(self)
  if img then return img end


  local sz = math.max(16, math.floor((size_px or self.r*2) + 0.5))
  local cached = self._portrait_cache[sz]
  if cached and cached.typeOf and (cached:typeOf("Image") or cached:typeOf("Canvas")) then
    return cached
  end

  local canvas = love.graphics.newCanvas(sz, sz)
  love.graphics.push("all")
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0,0,0,0)
  local c = self.color or {1,1,1,1}
  love.graphics.setColor(0,0,0,0.2)
  love.graphics.circle("fill", sz/2+2, sz/2+2, sz/2, 32)
  love.graphics.setColor(c[1], c[2], c[3], 1)
  love.graphics.circle("fill", sz/2, sz/2, sz/2, 32)
  love.graphics.setColor(1,1,1,0.3)
  love.graphics.circle("line", sz/2, sz/2, sz/2, 32)
  love.graphics.pop()
  love.graphics.setCanvas()


  local imagedata = canvas:newImageData()
  local portrait = love.graphics.newImage(imagedata)
  portrait:setFilter("nearest", "nearest")

  self._portrait_cache[sz] = portrait
  return portrait
end

function Ball:draw()
  local x, y = self.body.x, self.body.y
  local img = pickTexture(self)

  if img then
    local w, h = img:getWidth(), img:getHeight()
    local s = (self.r * 2) / math.max(w, h)
    love.graphics.setColor(1,1,1,1)
    local draw_angle = 0
    if self.keep_upright then
      local a = tilt_angle or (self.world and self.world.angle) or 0
      draw_angle = a + (self.upright_offset or 0)
    end

    love.graphics.setColor(1,1,1,1)
    love.graphics.draw(img, x, y, draw_angle, s, s, w/2, h/2)
  else
    love.graphics.setColor(self.color)
    love.graphics.circle("fill", x, y, self.r)
    love.graphics.setColor(0,0,0,0.25)
    love.graphics.circle("line", x, y, self.r)
  end
end

return Ball
