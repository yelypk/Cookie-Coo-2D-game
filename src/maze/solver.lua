local Solver = {}

local function shortest_path_length_from_grid(grid)
  local N = #grid
  if N == 0 then return nil, "empty grid" end

  local sx, sy = 2, N-1
  local mid = math.floor((N + 1) / 2)
  local gx, gy = mid, mid

  local function inb(x,y)
    return x >= 1 and x <= N and y >= 1 and y <= N
  end
  local function free(x,y)
    return inb(x,y) and not grid[y][x]
  end

  if not free(sx, sy) then return nil, string.format("start blocked at (%d,%d)", sx, sy) end
  if not free(gx, gy) then return nil, string.format("goal blocked at (%d,%d)", gx, gy) end

  local dist = {}
  for y=1,N do
    dist[y] = {}
    for x=1,N do dist[y][x] = -1 end
  end

  local qx, qy = {}, {}
  local qh, qt = 1, 1
  qx[qt], qy[qt] = sx, sy; qt = qt + 1
  dist[sy][sx] = 0

  local dirs = { {1,0}, {-1,0}, {0,1}, {0,-1} }

  while qh < qt do
    local x, y = qx[qh], qy[qh]; qh = qh + 1
    if x == gx and y == gy then
      return dist[y][x], nil 
    end
    for i=1,4 do
      local dx, dy = dirs[i][1], dirs[i][2]
      local nx, ny = x + dx, y + dy
      if free(nx, ny) and dist[ny][nx] == -1 then
        dist[ny][nx] = dist[y][x] + 1
        qx[qt], qy[qt] = nx, ny; qt = qt + 1
      end
    end
  end

  return nil, "no path"
end

function Solver.shortest_path_length_from_maze(maze)
  return shortest_path_length_from_grid(maze.grid)
end

function Solver.shortest_path_length(grid)
  return shortest_path_length_from_grid(grid)
end

function Solver.solve(opts)
  local Maze = require("src.maze.maze")
  local world = { grid = {}, width = 0, height = 0 } 
  local maze = Maze.new(world, opts or {})
  return shortest_path_length_from_grid(maze.grid), maze
end
return Solver
