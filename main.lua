local GameState = require("src.state.game_state")
local Maze = require("src.maze.maze")
local TiltControl = require("src.systems.tilt_control")
local phys = require("src.core.phys")
local Ball = require("src.entities.ball")
local BallCfg = require("src.config.balls")
local DamageSys = require("src.systems.damage")
local HUD = require("src.systems.hud")
local MenuScreen = require("src.screens.menu")
local DIFFS = require("src.config.difficulties")
local Scoreboard = require("src.screens.scoreboard")

local mode = "menu"
local menu, board
local gs, world, maze, player, target
local current_preset = nil

local function get_xy(ent)
  if not ent then return 0,0 end
  local ex = (ent.body and ent.body.x) or ent.x or 0
  local ey = (ent.body and ent.body.y) or ent.y or 0
  return ex, ey
end
local function get_r(ent, default_r)
  if not ent then return default_r or 8 end
  return ent.r or (ent.body and ent.body.r) or default_r or 8
end

local function start_game_with_preset(preset)
  mode = "game"
  current_preset = preset

  do
    local t = os.time()
    local micros = math.floor((love.timer and love.timer.getTime and love.timer.getTime()*1e6) or 0)
    love.math.setRandomSeed(t, micros % 2147483647)
  end

  local tile_size = 20
  local size = preset.maze_size or 33
  if size % 2 == 0 then size = size - 1 end
  if size < 9 then size = 9 end

  world = phys.new{
    tile_size = tile_size,
    grid = {},
    width = size, height = size,
    gravity = {x=0, y=200}
  }
  world.angle = math.pi/2
  world.g_mag = -200

  if HUD.setBackgroundTexture then HUD.setBackgroundTexture("src/assets/grass.png", 64) end
  if HUD.setEndscreenImages then HUD.setEndscreenImages("src/assets/win.jpg", "src/assets/lose.jpg") end

  maze = Maze.new(world, { tile_size = tile_size, size = size, wall_texture = "src/assets/wall.png" })

  local pr = maze.recommendedRadius and maze:recommendedRadius(0.35) or math.floor(tile_size * 0.35)
  local pc = BallCfg.player or {}
  local tc = BallCfg.target or {}

  local hp_mult = tonumber(preset.hp_mult or 1.0)
  local p_hp = math.floor((pc.health_max or 10000) * hp_mult + 0.5)
  local t_hp = math.floor((tc.health_max or 100)   * hp_mult + 0.5)

  local s = maze:getStartSpawn()
  local g = maze:getGoalSpawn()

  player = Ball.new(world, {
    role = "player",
    x = s.x, y = s.y,
    r = pc.radius or pr,
    color = pc.color or {0.1, 0.8, 0.3},
    texture = pc.texture,
    texture_set = pc.texture_set,
    health_max = p_hp
  })

  target = Ball.new(world, {
    role = "target",
    x = g.x, y = g.y,
    r = tc.radius or math.floor(pr * 0.9),
    color = tc.color,
    texture = tc.texture,
    texture_set = tc.texture_set,
    health_max = t_hp
  })

  gs = GameState.new()
  local path_len = (maze.shortest_path_len) or (maze.getShortestPathLen and maze:getShortestPathLen()) or 1
  gs:setPathLen(path_len)
  gs:start()
end

function love.load()
  menu = MenuScreen.new{
    items   = DIFFS,
    onStart = start_game_with_preset
  }
  mode = "menu"
end

function love.update(dt)
  if mode == "menu" then
    if menu and menu.update then menu:update(dt) end
    return
  elseif mode == "scoreboard" then
    if board and board.update then board:update(dt) end
    return
  end

  if gs and gs.state == "playing" then gs.time = gs.time + dt end
  TiltControl.update(world, dt)
  world:update(dt)
  DamageSys.tick(gs, { player, target })

  local p_drop = (player and player.body and player.body.drop_accum) or 0
  local t_drop = (target and target.body and target.body.drop_accum) or 0
  local p_max = (player and player.health_max) or 100
  local t_max = (target and target.health_max) or 100
  if p_drop >= p_max or t_drop >= t_max then
    gs:lose(player, target)
    return
  end

  local px, py = get_xy(player)
  local tx, ty = get_xy(target)
  local dx, dy = px - tx, py - ty
  local rr = get_r(player) + get_r(target)
  if dx*dx + dy*dy <= rr*rr then
    gs:win(player, target)
    if current_preset and gs.final_score and mode ~= "scoreboard" then
      board = Scoreboard.new{
        preset = current_preset,
        result = gs.final_score,
        onDone = function()
          mode = "menu"
          board = nil
        end
      }
      mode = "scoreboard"
      return
    end
  end
end

function love.draw()
  if mode == "menu" then
    if HUD.drawBackground then HUD.drawBackground() end
    menu:draw()
    return
  elseif mode == "scoreboard" then
    if HUD.drawBackground then HUD.drawBackground() end
    board:draw()
    return
  end

  if HUD.drawBackground then HUD.drawBackground() end

  local ts = maze.tile_size
  local mw, mh = maze.w * ts, maze.h * ts
  local ox = (love.graphics.getWidth()  - mw)/2
  local oy = (love.graphics.getHeight() - mh)/2

  love.graphics.push()
  love.graphics.translate(ox + mw/2, oy + mh/2)
  love.graphics.rotate(-(world.angle or math.pi/2))
  love.graphics.translate(-mw/2, -mh/2)

  maze:draw()
  player:draw()
  target:draw()

  love.graphics.pop()

  if HUD.drawHUD then HUD.drawHUD(gs, world, player, target) end
  if gs.state == "won"  and HUD.drawWin  then HUD.drawWin(gs,  player, target) end
  if gs.state == "lost" and HUD.drawLose then HUD.drawLose(gs, player, target) end
end

function love.keypressed(key)
  if mode == "menu" then
    menu:keypressed(key)
    return
  elseif mode == "scoreboard" then
    board:keypressed(key)
    return
  end

  if key == "escape" then
    mode = "menu"
    return
  end

  if key == "return" and (gs.state == "won" or gs.state == "lost") then
    mode = "menu"
    return
  end

  TiltControl.keypressed(world, key)
end

function love.textinput(t)
  if mode == "scoreboard" and board and board.textinput then
    board:textinput(t)
  end
end
