local GameState = {}
GameState.__index = GameState

function GameState.new()
  local self = setmetatable({}, GameState)
  self.state = "menu"
  self.time = 0
  self.final_score = nil
  self.path_len = 1           
  return self
end

function GameState:setPathLen(len)
  self.path_len = tonumber(len) or 1
end

function GameState:start()
  self.state = "playing"
  self.time = 0
  self.final_score = nil
end

local function computeScore(time_s, player, target, path_len)
  local function hp_left(e)
    local maxv = (e.health_max or 100)
    local drop = (e.body and e.body.drop_accum) or 0
    local left = maxv - drop
    if left < 0 then left = 0 end
    return left
  end

  local health_sum = hp_left(player) + hp_left(target)
  local L = tonumber(path_len) or 1
  local t = (time_s and time_s > 0) and time_s or 0.001

  local raw = (health_sum * L) / t
  local score = math.max(0, math.floor(raw + 0.5))     
  return score, health_sum
end

function GameState:win(player, target)
  if self.state ~= "playing" then return end
  self.state = "won"
  local score, health_sum = computeScore(self.time, player, target, self.path_len)
  self.final_score = { score = score, time = self.time, health_sum = health_sum, path_len = self.path_len }
end

function GameState:lose(player, target)
  if self.state ~= "playing" then return end
  self.state = "lost"
  local _, health_sum = computeScore(self.time, player, target, self.path_len)
  self.final_score = { score = 0, time = self.time, health_sum = health_sum, path_len = self.path_len }
end

return GameState
