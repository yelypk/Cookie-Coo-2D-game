local HS = require("src.state.highscores")

local function utf8_len(s)
  local u = rawget(_G, "utf8")
  if u and type(u.len) == "function" then
    local ok, n = pcall(u.len, s)
    if ok and n then return n end
  end
  return #s  
end

local function utf8_backspace(s)
  local u = rawget(_G, "utf8")
  if u and type(u.offset) == "function" then
    local byteoffset = u.offset(s, -1)
    if byteoffset then return s:sub(1, byteoffset - 1) end
    return s
  end
  return (s ~= "" and s:sub(1, #s - 1) or s) 
end

local Board = {}
Board.__index = Board

local function newFont(px)
  local f = love.graphics.newFont(px)
  f:setFilter("nearest", "nearest")
  return f
end

function Board.new(opts)
  local self = setmetatable({}, Board)
  self.preset = assert(opts and opts.preset, "scoreboard: preset required")
  self.result = assert(opts and opts.result, "scoreboard: result required")
  self.onDone = (opts and opts.onDone) or function() end

  self.name = ""
  self.saved = false
  self.blink = 0

  self.list = HS.load(self.preset.id)  
  self._fonts = nil
  return self
end

function Board:_ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()
  local ui = math.min(W, H) / 720
  self._fonts = self._fonts or {}
  local need = {
    title = math.floor(48 * ui + 0.5),
    big = math.floor(28 * ui + 0.5),
    item = math.floor(22 * ui + 0.5),
    hint = math.floor(16 * ui + 0.5),
  }
  for k,px in pairs(need) do
    if not self._fonts[k] or self._fonts[k]:getHeight() ~= px then
      self._fonts[k] = newFont(px)
    end
  end
end

function Board:update(dt)
  self.blink = (self.blink + dt) % 1.0
end

local function _drawRow(y, cols, widths, align)
  local x = 0
  align = align or {}
  for i, txt in ipairs(cols) do
    local w = widths[i]
    local a = align[i] or "left"
    love.graphics.printf(txt, x, y, w, a)
    x = x + w
  end
end

local function _fmt_time(t) return string.format("%.2fs", t or 0) end

local function _preview_with_entry(list, entry)
  local tmp = {}
  for i, e in ipairs(list) do tmp[i] = e end
  table.insert(tmp, entry)
  table.sort(tmp, function(a,b)
    if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
    if (a.time or 1e9) ~= (b.time or 1e9) then return (a.time or 1e9) < (b.time or 1e9) end
    if (a.health_sum or 0) ~= (b.health_sum or 0) then return (a.health_sum or 0) > (b.health_sum or 0) end
    return (a.name or "") < (b.name or "")
  end)
  while #tmp > 10 do tmp[#tmp] = nil end
  return tmp
end

function Board:draw()
  self:_ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()

  love.graphics.clear(0.09, 0.10, 0.12)
  love.graphics.setColor(1,1,1,0.95)
  love.graphics.setFont(self._fonts.title)
  love.graphics.printf("LEADERBOARD — "..(self.preset.name or self.preset.id), 0, H*0.08, W, "center")


  love.graphics.setFont(self._fonts.big)
  local line = ("Your score: %d")
               :format(self.result.score or 0)
  love.graphics.setColor(1,1,1,0.9)
  love.graphics.printf(line, 0, H*0.18, W, "center")


  local name_y = H*0.26
  love.graphics.setFont(self._fonts.item)
  love.graphics.setColor(1,1,1,0.85)
  local caret = (self.blink < 0.5 and not self.saved) and "|" or " "
  love.graphics.printf("Name:  " .. self.name .. caret, 0, name_y, W, "center")


  local list_show
  if self.saved then
    list_show = self.list
  else
    list_show = _preview_with_entry(self.list, {
      name = (self.name == "" and "Player" or self.name),
      score = self.result.score,
      time = self.result.time,
      health_sum = self.result.health_sum,
      path_len = self.result.path_len,
      maze_size = self.preset.maze_size,
      hp_mult = self.preset.hp_mult,
      difficulty_id = self.preset.id,
      difficulty_name = self.preset.name,
      date = os.date("%Y-%m-%d"),
    })
  end

  local table_y = H*0.36
  local table_w = math.floor(W*0.86)
  local table_x = (W - table_w)/2

  love.graphics.push()
  love.graphics.translate(table_x, table_y)
  love.graphics.setFont(self._fonts.item)
  love.graphics.setColor(1,1,1,0.15)
  love.graphics.rectangle("fill", -8, -8, table_w+16, H*0.42, 8, 8)

  love.graphics.setColor(1,1,1,0.85)
  local widths = { 70, table_w-70-220-160-160, 220 }
  local align  = { "center", "left", "center", "center", "center" }
  _drawRow(0, { "Rank", "Name", "Score"}, widths, align)
  love.graphics.setColor(1,1,1,0.6)
  love.graphics.line(0, 28, table_w, 28)

  local y = 36
  for i, e in ipairs(list_show) do
    if i > 10 then break end
    local isNew = (not self.saved) and (e.name == (self.name=="" and "Player" or self.name))
                and (e.score == self.result.score) and (math.abs((e.time or 0)-(self.result.time or 0))<1e-6)
    if isNew then love.graphics.setColor(1,1,1,1) else love.graphics.setColor(1,1,1,0.75) end
    _drawRow(y, { tostring(i), tostring(e.name or "?"), tostring(e.score or 0)}, widths, align)
    y = y + 28
  end
  love.graphics.pop()


  love.graphics.setFont(self._fonts.hint)
  love.graphics.setColor(1,1,1,0.85)
  if self.saved then
    love.graphics.printf("Saved!  ENTER — menu   ESC — menu", 0, H*0.86, W, "center")
  else
    love.graphics.printf("ENTER — save   ESC — skip   BACKSPACE — delete   (A-Z, a-z, 0-9, space, _ , -)", 0, H*0.86, W, "center")
  end
end

local function _ok_char(ch)
  if ch:match("[A-Za-z0-9_%-%s]") then return true end
  return false
end

function Board:textinput(t)
  if self.saved then return end
  if #self.name >= 16 then return end
  if _ok_char(t) then self.name = self.name .. t end
end

function Board:keypressed(key)
  if key == "backspace" then
    if not self.saved then
      self.name = utf8_backspace(self.name or "")
    end
  elseif key == "return" or key == "kpenter" then
    if self.saved then
      self.onDone()
    else
      local entry = {
        name = (self.name == "" and "Player" or self.name),
        score = self.result.score,
        time = self.result.time,
        health_sum = self.result.health_sum,
        path_len = self.result.path_len,
        maze_size = self.preset.maze_size,
        hp_mult = self.preset.hp_mult,
        difficulty_id = self.preset.id,
        difficulty_name = self.preset.name,
        date = os.date("%Y-%m-%d"),
      }
      self.list, self.rank = HS.add(self.preset.id, entry)
      self.saved = true
    end
  elseif key == "escape" then
    self.onDone()
  end
end

return Board
