local HS = {}

local function _fname(diff_id)
  diff_id = tostring(diff_id or "default")
  return ("scores_%s.lua"):gsub("[^%w_%-%.]", "_")
end

function HS.load(diff_id)
  local fn = _fname(diff_id)
  local info = love.filesystem.getInfo(fn)
  if not info then return {} end
  local ok, chunk = pcall(love.filesystem.load, fn)
  if not ok or type(chunk) ~= "function" then return {} end
  local ok2, data = pcall(chunk)
  if not ok2 or type(data) ~= "table" then return {} end
  return data
end

local function _ser_str(s) return string.format("%q", tostring(s or "")) end
local function _ser_num(n) return tostring(tonumber(n) or 0) end

local function _serialize_list(list)
  local out = { "return {\n" }
  for _, e in ipairs(list) do
    table.insert(out, "  {")
    table.insert(out, "name=" .. _ser_str(e.name) .. ",")
    table.insert(out, "score=" .. _ser_num(e.score) .. ",")
    table.insert(out, "time=" .. _ser_num(e.time) .. ",")
    table.insert(out, "health_sum=" .. _ser_num(e.health_sum) .. ",")
    table.insert(out, "path_len=" .. _ser_num(e.path_len) .. ",")
    table.insert(out, "maze_size=" .. _ser_num(e.maze_size) .. ",")
    table.insert(out, "hp_mult=" .. _ser_num(e.hp_mult) .. ",")
    table.insert(out, "difficulty_id=" .. _ser_str(e.difficulty_id) .. ",")
    table.insert(out, "difficulty_name=" .. _ser_str(e.difficulty_name) .. ",")
    table.insert(out, "date=" .. _ser_str(e.date) .. ",")
    table.insert(out, "},\n")
  end
  table.insert(out, "}\n")
  return table.concat(out)
end

function HS.save(diff_id, list)
  local fn = _fname(diff_id)
  local txt = _serialize_list(list or {})
  return love.filesystem.write(fn, txt) ~= nil
end


local function _better(a, b)
  if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
  if (a.time or 1e9) ~= (b.time or 1e9) then return (a.time or 1e9) < (b.time or 1e9) end
  if (a.health_sum or 0) ~= (b.health_sum or 0) then return (a.health_sum or 0) > (b.health_sum or 0) end
  return (a.name or "") < (b.name or "")
end


function HS.add(diff_id, entry)
  local list = HS.load(diff_id)
  table.insert(list, entry)
  table.sort(list, _better)

  local rank = 1
  for i, e in ipairs(list) do
    if  e.name == entry.name
    and e.score == entry.score
    and math.abs((e.time or 0) - (entry.time or 0)) < 1e-6
    and e.health_sum == entry.health_sum
    and e.path_len == entry.path_len
    and e.maze_size == entry.maze_size
    and (e.hp_mult or 0) == (entry.hp_mult or 0) then
      rank = i; break
    end
  end

  while #list > 10 do list[#list] = nil end
  HS.save(diff_id, list)
  return list, rank
end

return HS
