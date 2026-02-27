local Maze = {}
Maze.__index = Maze

local Solver = require("src.maze.solver")

local function clamp(v, a, b) if v < a then return a elseif v > b then return b else return v end end

local function rng(a, b)
  if love and love.math and love.math.random then return love.math.random(a, b) end
  return math.random(a, b)
end

local function reseed(attempt)
  if love and love.math and love.timer and love.timer.getTime then
    love.math.setRandomSeed(os.time() + math.floor(love.timer.getTime()*1000) + attempt)
  else
    math.randomseed(os.time() + attempt*1337)
  end
end

local function buildGrid(N)
  if N % 2 == 0 then N = N - 1 end
  if N < 9 then N = 9 end 

  local grid = {}
  for y = 1, N do
    grid[y] = {}
    for x = 1, N do grid[y][x] = false end
  end

  local function drawRing(k)
    local minc = 1 + k
    local maxc = N - k
    for x = minc, maxc do grid[minc][x] = true; grid[maxc][x] = true end
    for y = minc, maxc do grid[y][minc] = true; grid[y][maxc] = true end
  end

  drawRing(0)

  local rings = {}
  local k = 3
  while (1 + k) < (N - k) do
    drawRing(k)
    table.insert(rings, k)
    k = k + 3
  end

  local mid = math.floor((N + 1) / 2)
  for y = mid - 1, mid + 1 do
    for x = mid - 1, mid + 1 do
      grid[y][x] = false
    end
  end

  for _, rk in ipairs(rings) do
    local minc = 1 + rk
    local maxc = N - rk
    local sides = {1,2,3,4}
    local i = rng(1,4); local j = rng(1,3); if j >= i then j = j + 1 end
    local s1 = sides[i]; local s2 = sides[j]
    local function hole_on(side)
      if side == 1 then 
        local hx = rng(minc+1, maxc-1)
        grid[minc][hx] = false
      elseif side == 3 then 
        local hx = rng(minc+1, maxc-1)
        grid[maxc][hx] = false
      elseif side == 2 then 
        local hy = rng(minc+1, maxc-1)
        grid[hy][maxc] = false
      else 
        local hy = rng(minc+1, maxc-1)
        grid[hy][minc] = false
      end
    end
    hole_on(s1); hole_on(s2)
  end

  local function maybe_place(y,x) 
    if rng(1, 2) == 1 then grid[y][x] = true end
  end

  local function post_positions_on_layer(layer_k)

    return function(base_k)
      local minc = 1 + base_k
      local maxc = N - base_k
      local y_top = minc + layer_k
      local y_bot = maxc - layer_k
      local x_left = minc + layer_k
      local x_right = maxc - layer_k
      local side_len = (maxc - minc + 1)

      local mid = math.floor((minc + maxc) / 2)
      local q = math.floor((side_len / 4))
      local choice = rng(0,1) == 0 and -q or q

      local px1 = clamp(mid + choice, minc+1, maxc-1) 
      local py1 = clamp(mid + choice, minc+1, maxc-1) 

      return {
        { y_top, px1 }, 
        { y_bot, px1 }, 
        { py1, x_left }, 
        { py1, x_right }, 
      }
    end
  end

  k = 0
  while (1 + k + 3) <= (N - (k + 3)) do
    local outer_layer = post_positions_on_layer(1)
    local inner_layer = post_positions_on_layer(2)
    for _, pos in ipairs(outer_layer(k)) do maybe_place(pos[1], pos[2]) end
    for _, pos in ipairs(inner_layer(k)) do maybe_place(pos[1], pos[2]) end
    k = k + 3
  end

  for y = mid - 1, mid + 1 do
    for x = mid - 1, mid + 1 do
      grid[y][x] = false
    end
  end

  return grid, N
end

function Maze.new(world, opts)
  local self = setmetatable({}, Maze)
  opts = opts or {}
  self.tile_size = opts.tile_size or 32
  local requested = opts.w or opts.h or opts.size or 27
  local N = requested

  if opts and opts.wall_texture then
    self:setWallTexture(opts.wall_texture)
  end

  if N % 2 == 0 then N = N - 1 end
  if N < 9 then N = 9 end
  self.w, self.h = N, N

  local attempts, max_attempts = 0, 10
  local len = nil
  repeat
    if attempts > 0 then reseed(attempts) end
    self.grid, self.N = buildGrid(N)

    world.grid = self.grid
    world.width = self.w
    world.height = self.h

    len = Solver.shortest_path_length(self.grid)
    attempts = attempts + 1
  until len or attempts >= max_attempts

  self.shortest_path_len = len 

  return self
end

local function tileCenter(self, tx, ty)
  local ts = self.tile_size
  return (tx - 0.5) * ts, (ty - 0.5) * ts
end

function Maze:getStartSpawn()
  local tx, ty = 2, self.h - 1
  local x, y = tileCenter(self, tx, ty)
  return { x = x, y = y }
end

function Maze:getGoalSpawn()
  local mid = math.floor((self.w + 1) / 2)
  local x, y = tileCenter(self, mid, mid)
  return { x = x, y = y }
end

function Maze:setWallTexture(path)
  if not love or not love.graphics or not love.filesystem then
    print("[maze] Love2D context not available; texture disabled")
    self._wall_img = nil
    return
  end

  if not love.filesystem.getInfo(path) then
    local alt = "src/" .. path
    if not love.filesystem.getInfo(alt) then
      print("[maze] warn: wall texture not found:", path, "or", alt)
      self._wall_img = nil
      return
    else
      path = alt
    end
  end

  local ok, imgOrErr = pcall(love.graphics.newImage, path)
  if not ok then
    print("[maze] warn: failed to load wall texture:", path, imgOrErr)
    self._wall_img = nil
    return
  end

  local img = imgOrErr
  img:setFilter("nearest", "nearest") 

  self._wall_img = img
  local ts = self.tile_size
  self._wall_sx = ts / img:getWidth()
  self._wall_sy = ts / img:getHeight()
end

function Maze:recommendedRadius(f)
  return math.floor((self.tile_size * (f or 0.35)))
end

function Maze:draw()
  local ts = self.tile_size

  if self._wall_img then
    love.graphics.setColor(1,1,1,1)
    local img, sx, sy = self._wall_img, self._wall_sx, self._wall_sy
    for ty=1,self.h do
      for tx=1,self.w do
        if self.grid[ty][tx] then
          local x = (tx-1)*ts
          local y = (ty-1)*ts
          love.graphics.draw(img, x, y, 0, sx, sy)
        end
      end
    end
  else
    
    love.graphics.setColor(0.2,0.2,0.25)
    for ty=1,self.h do
      for tx=1,self.w do
        if self.grid[ty][tx] then
          love.graphics.rectangle("fill", (tx-1)*ts, (ty-1)*ts, ts, ts)
        end
      end
    end
  end

  love.graphics.setColor(1,1,1,0.1)
  for ty=0,self.h do love.graphics.line(0, ty*ts, self.w*ts, ty*ts) end
  for tx=0,self.w do love.graphics.line(tx*ts, 0, tx*ts, self.h*ts) end
end


return Maze
