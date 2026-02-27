local Phys = {}
local EPS = 1e-6
local INF = math.huge

local function vdot(ax,ay,bx,by) return ax*bx + ay*by end
local function vlen(ax,ay) return math.sqrt(ax*ax + ay*ay) end
local function vclamp(ax,ay,maxlen)
  local L = vlen(ax,ay)
  if L > maxlen and L > 0 then
    local s = maxlen / L
    return ax*s, ay*s
  end
  return ax, ay
end

function Phys.new(cfg)
  local self = {}
  self.tile_size = assert(cfg.tile_size, "tile_size required")
  self.grid = assert(cfg.grid, "grid[y][x] boolean required")
  self.width = assert(cfg.width, "map width (tiles) required")
  self.height = assert(cfg.height, "map height (tiles) required")
  self.gx = (cfg.gravity and cfg.gravity.x) or 0
  self.gy = (cfg.gravity and cfg.gravity.y) or 900
  self.drop_threshold = cfg.drop_threshold or 100
  self.max_speed = cfg.max_speed or 5000
  self.max_bumps = cfg.max_bumps or 4
  self.wall_friction = cfg.wall_friction or 0

  self.balls = {}

  function self:isSolid(tx, ty)
    if tx < 1 or ty < 1 or tx > self.width or ty > self.height then
      return true
    end
    local row = self.grid[ty]
    return row and row[tx] == true
  end

  function self:iterTilesInRect(x0,y0,x1,y1)
    local ts = self.tile_size
    local minx = math.floor(math.min(x0,x1) / ts) + 1
    local miny = math.floor(math.min(y0,y1) / ts) + 1
    local maxx = math.floor(math.max(x0,x1) / ts) + 1
    local maxy = math.floor(math.max(y0,y1) / ts) + 1
    return function(_, state)
      local tx, ty = state.tx, state.ty
      tx = tx + 1
      if tx > maxx then
        tx = minx
        ty = ty + 1
      end
      if ty > maxy then return nil end
      return {tx=tx,ty=ty}, {tx=tx,ty=ty}, {tx=tx,ty=ty, minx=minx,miny=miny,maxx=maxx,maxy=maxy}
    end, nil, {tx=minx-1, ty=miny}
  end

  function self:addBall(b)
    local ball = {
      x = assert(b.x), y = assert(b.y),
      vx = b.vx or 0,  vy = b.vy or 0,
      r = assert(b.r, "radius required"),
      drop_accum = 0,
      _contacts = {},  
    }
    table.insert(self.balls, ball)
    return ball
  end

  function self:setGravity(gx, gy)
    self.gx, self.gy = gx, gy
  end

  local function expandedAABBForTile(ts, tx, ty, r)
    local x0 = (tx-1) * ts
    local y0 = (ty-1) * ts
    local x1 = x0 + ts
    local y1 = y0 + ts
    return x0 - r, y0 - r, x1 + r, y1 + r
  end

  local function sweepPointAABB(x, y, dx, dy, ax0, ay0, ax1, ay1)
    local txEntry, txExit, tyEntry, tyExit

    if math.abs(dx) < EPS then
      if x <= ax0 or x >= ax1 then return nil end
      txEntry = -INF; txExit = INF
    else
      local inv = 1/dx
      local t1 = (ax0 - x) * inv
      local t2 = (ax1 - x) * inv
      txEntry = math.min(t1, t2)
      txExit = math.max(t1, t2)
    end

    if math.abs(dy) < EPS then
      if y <= ay0 or y >= ay1 then return nil end
      tyEntry = -INF; tyExit = INF
    else
      local inv = 1/dy
      local t1 = (ay0 - y) * inv
      local t2 = (ay1 - y) * inv
      tyEntry = math.min(t1, t2)
      tyExit = math.max(t1, t2)
    end

    local tEntry = math.max(txEntry or -INF, tyEntry or -INF)
    local tExit = math.min(txExit or INF, tyExit or INF)

    if tEntry > tExit or tEntry < 0 or tEntry > 1 then
      return nil
    end

    local nx, ny = 0.0, 0.0
    local corner = false

    if math.abs((txEntry or -INF) - (tyEntry or -INF)) < 1e-7 then
      corner = true
      nx, ny = 0, 0
    elseif (txEntry or -INF) > (tyEntry or -INF) then
      nx = (dx > 0) and -1.0 or 1.0
      ny = 0.0
    else
      nx = 0.0
      ny = (dy > 0) and -1.0 or 1.0
    end

    return tEntry, nx, ny, corner
  end

  local function findFirstHit(self, x, y, dx, dy, r)
    local x0 = math.min(x, x + dx) - r
    local y0 = math.min(y, y + dy) - r
    local x1 = math.max(x, x + dx) + r
    local y1 = math.max(y, y + dy) + r

    local best_t = 1.0
    local best_nx = 0.0
    local best_ny = 0.0
    local corner_hit = false

    local found = false

    for tile in self:iterTilesInRect(x0, y0, x1, y1) do
      if self:isSolid(tile.tx, tile.ty) then
        local ax0, ay0, ax1, ay1 = expandedAABBForTile(self.tile_size, tile.tx, tile.ty, r)
        local tEntry, nx, ny, is_corner = sweepPointAABB(x, y, dx, dy, ax0, ay0, ax1, ay1)
        if tEntry ~= nil then
          nx = nx or 0.0
          ny = ny or 0.0
          is_corner = not not is_corner

          if (not found) or (tEntry < best_t) then
            best_t = tEntry
            best_nx = nx
            best_ny = ny
            corner_hit = is_corner
            found = true
          elseif tEntry == best_t and is_corner then
            corner_hit = true
          end
        end
      end
    end

    if not found then
      return nil, 0.0, 0.0, false
    end
    return best_t, best_nx, best_ny, corner_hit
  end

  local function addContactNormal(ball, nx, ny)
    if not ball._contacts then ball._contacts = {} end
    if math.abs(nx) < 0.5 and math.abs(ny) < 0.5 then return end
    table.insert(ball._contacts, {nx=nx, ny=ny})
  end

  local function effectiveGravity(ball, gx, gy)
    if not ball._contacts or #ball._contacts == 0 then
      return gx, gy
    end
    local ex, ey = gx, gy
    for _, c in ipairs(ball._contacts) do
      local dot = vdot(ex,ey, c.nx,c.ny)
      if dot < 0 then
        ex = ex - dot * c.nx
        ey = ey - dot * c.ny
      end
    end
    return ex, ey
  end

  local function applyWallFriction(vx, vy, contacts, dt, k)
    if not contacts or k <= 0 then return vx, vy end
    local s = 1 - k * dt
    if s < 0 then s = 0 end
    for i = 1, #contacts do
      local nx, ny = contacts[i].nx, contacts[i].ny
      local dot = vx*nx + vy*ny
      local vnx, vny = dot*nx, dot*ny       
      local tx,  ty  = vx - vnx, vy - vny  
      tx, ty = tx * s, ty * s              
      vx, vy = vnx + tx, vny + ty
    end
    return vx, vy
  end

  function self:update(dt)
    for _, ball in ipairs(self.balls) do
      local agx, agy = effectiveGravity(ball, self.gx, self.gy)
      ball.vx = ball.vx + agx * dt
      ball.vy = ball.vy + agy * dt
      ball.vx, ball.vy = vclamp(ball.vx, ball.vy, self.max_speed)

      local prev_speed = vlen(ball.vx, ball.vy)

      local t_remain = 1.0
      local bumps = 0
      local px, py = ball.x, ball.y
      local vx, vy = ball.vx, ball.vy

      ball._contacts = {}

      while t_remain > 0 and bumps < self.max_bumps do
        bumps = bumps + 1

        local dx = vx * dt * t_remain
        local dy = vy * dt * t_remain

        if math.abs(dx) < EPS and math.abs(dy) < EPS then
          break
        end

        local tHit, nx, ny, corner = findFirstHit(self, px, py, dx, dy, ball.r)

        if not tHit then
          px = px + dx
          py = py + dy
          t_remain = 0
          break
        end

        local move_t = math.max(0, tHit - 1e-8)
        px = px + dx * move_t
        py = py + dy * move_t
        t_remain = t_remain * (1 - move_t)

        if corner then
          vx, vy = 0, 0
          addContactNormal(ball, 1, 0)
          addContactNormal(ball, 0, 1)
          t_remain = 0
          break
        else
          addContactNormal(ball, nx, ny)

          local dot = vdot(vx, vy, nx, ny)
          if dot < 0 then
            vx = vx - dot * nx
            vy = vy - dot * ny
          end

          if vlen(vx, vy) < 1e-4 then
            vx, vy = 0, 0
            t_remain = 0
            break
          end
        end
      end

      if ball._contacts and #ball._contacts >= 2 then
        for i=1,#ball._contacts do
          for j=i+1,#ball._contacts do
            local a, b = ball._contacts[i], ball._contacts[j]
            local d = math.abs(vdot(a.nx,a.ny,b.nx,b.ny))
            if d < 0.01 then
              vx, vy = 0, 0
            end
          end
        end
      end

      if self.wall_friction > 0 and ball._contacts and #ball._contacts > 0 then
        vx, vy = applyWallFriction(vx, vy, ball._contacts, dt, self.wall_friction)
      end

      ball.x, ball.y = px, py
      ball.vx, ball.vy = vx, vy

      local new_speed = vlen(ball.vx, ball.vy)
      local drop = math.max(0, prev_speed - new_speed)
      if drop > self.drop_threshold then
        ball.drop_accum = ball.drop_accum + drop
      end
    end
  end

  return self
end

return Phys

