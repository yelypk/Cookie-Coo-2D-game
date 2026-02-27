local Menu = {}
Menu.__index = Menu

local function newFont(px)
  local f = love.graphics.newFont(px)
  f:setFilter("nearest", "nearest")
  return f
end

function Menu.new(opts)
  local self = setmetatable({}, Menu)
  self.onStart = (opts and opts.onStart) or function(_) end
  self.items = (opts and opts.items) or {}
  self.index = 1
  for i, it in ipairs(self.items) do
    if it.default then self.index = i; break end
  end
  self._fonts = nil
  return self
end

function Menu:_ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()
  local ui = math.min(W, H) / 720
  self._fonts = self._fonts or {}
  local need = {
    title = math.floor(56 * ui + 0.5),
    item = math.floor(28 * ui + 0.5),
    hint = math.floor(18 * ui + 0.5),
  }
  for k,px in pairs(need) do
    if not self._fonts[k] or self._fonts[k]:getHeight() ~= px then
      self._fonts[k] = newFont(px)
    end
  end
end

function Menu:update(dt) end

function Menu:draw()
  self:_ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()

  love.graphics.clear(0.10, 0.11, 0.13)
  love.graphics.setColor(1,1,1,0.95)
  love.graphics.setFont(self._fonts.title)
  love.graphics.printf("COOKIE-COO!", 0, H*0.15, W, "center")

  love.graphics.setFont(self._fonts.item)
  local y = H*0.35
  local lh = self._fonts.item:getHeight() * 1.6

  for i, it in ipairs(self.items) do
    local line = string.format("%s     HP ×%.2f     Maze %dx%d",
      it.name, it.hp_mult or 1.0, it.maze_size, it.maze_size)
    if i == self.index then
      love.graphics.setColor(1,1,1,1)
      love.graphics.printf(">  "..line.."  <", 0, y, W, "center")
    else
      love.graphics.setColor(1,1,1,0.55)
      love.graphics.printf(line, 0, y, W, "center")
    end
    y = y + lh
  end

  love.graphics.setFont(self._fonts.hint)
  love.graphics.setColor(1,1,1,0.85)
  love.graphics.printf("Up|Down select   ENTER — start   ESC — escape", 0, H*0.75, W, "center")
  love.graphics.printf("How to play: rotate maze with arrows and don't harm the Humster!", 0, H*0.95, W, "center")
end

function Menu:keypressed(key)
  if key == "up" then
    self.index = (self.index - 2) % #self.items + 1
  elseif key == "down" then
    self.index = (self.index) % #self.items + 1
  elseif key == "return" or key == "kpenter" then
    local preset = self.items[self.index]
    if preset then self.onStart(preset) end
  elseif key == "escape" then
    if love.event then love.event.quit() end
  end
end

return Menu
