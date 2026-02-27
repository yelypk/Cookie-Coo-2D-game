local HUD = {}

HUD._font_scale = 1.35
function HUD.setFontScale(scale)
  HUD._font_scale = math.max(0.5, tonumber(scale) or 1.0)
  HUD._fonts = nil
end

local function _ensureFonts()
  if not love or not love.graphics then return end
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()
  local ui = (math.min(W, H) / 720) * (HUD._font_scale or 1.0)

  local small = math.max(12, math.floor(16 * ui + 0.5))
  local medium = math.max(14, math.floor(24 * ui + 0.5))
  local large = math.max(24, math.floor(48 * ui + 0.5))

  local f = HUD._fonts or {}
  if f.small_size ~= small or f.medium_size ~= medium or f.large_size ~= large then
    HUD.fontSmall = love.graphics.newFont(small)
    HUD.fontMedium = love.graphics.newFont(medium)
    HUD.fontLarge = love.graphics.newFont(large)
    HUD._fonts = { small_size = small, medium_size = medium, large_size = large }
  end
end

local function _resolvePath(path)
  if not path or type(path) ~= "string" then return nil end
  if love.filesystem.getInfo(path) then return path end
  local alt = "src/" .. path
  if love.filesystem.getInfo(alt) then return alt end
  return nil
end

local function _safeNewImage(path)
  local p = _resolvePath(path)
  if not p then return nil end
  local ok, imgOrErr = pcall(love.graphics.newImage, p)
  if not ok then return nil end
  local img = imgOrErr
  img:setFilter("nearest", "nearest")
  return img
end

local function _isDrawable(obj)
  if type(obj) ~= "userdata" and type(obj) ~= "table" then return false end
  local ok, r1 = pcall(function() return obj.typeOf and obj:typeOf("Image") end)
  local ok2, r2 = pcall(function() return obj.typeOf and obj:typeOf("Canvas") end)
  return (ok and r1 == true) or (ok2 and r2 == true)
end


local function _getPortraitImageFromEntity(ent, desired_px)
  if ent and type(ent.getPortraitImage) == "function" then
    local img = ent:getPortraitImage(desired_px)
    if _isDrawable(img) then return img end
  end

  if not ent then return nil end
  if _isDrawable(ent.texture_img) then return ent.texture_img end
  if _isDrawable(ent.texture)     then return ent.texture end
  if type(ent.texture) == "string" then
    local img = _safeNewImage(ent.texture)
    if img then ent.texture_img = img; return img end
  end
  if type(ent.texture_set) == "table" then
    for _,v in pairs(ent.texture_set) do
      if _isDrawable(v) then return v end
      if type(v) == "string" then
        local img = _safeNewImage(v)
        if img then return img end
      end
    end
  end
  return nil
end

function HUD.setBackgroundTexture(path, tile_px)
  if not love or not love.graphics or not love.filesystem then
    print("[HUD] Love2D not available; background texture disabled")
    HUD._bg_img = nil
    return
  end

  local p = _resolvePath(path)
  if not p then
    print("[HUD] warn: background texture not found:", path)
    HUD._bg_img = nil
    return
  end

  local ok, imgOrErr = pcall(love.graphics.newImage, p)
  if not ok then
    print("[HUD] warn: failed to load background texture:", p, imgOrErr)
    HUD._bg_img = nil
    return
  end

  local img = imgOrErr
  img:setWrap("repeat", "repeat")
  img:setFilter("nearest", "nearest")

  HUD._bg_img = img
  HUD._bg_tile_px = math.max(1, tile_px or img:getWidth())

  local iw = img:getWidth()
  HUD._bg_scale = HUD._bg_tile_px / iw
  HUD._bg_offx, HUD._bg_offy = 0, 0
  HUD._bg_quad, HUD._bg_qw, HUD._bg_qh = nil, nil, nil
end

local function _printfShadow(text, x, y, limit, align)
  love.graphics.setColor(0,0,0,0.9)
  love.graphics.printf(text, x+4, y+4, limit, align or "left")
  love.graphics.setColor(1,1,1,1)
  love.graphics.printf(text, x, y, limit, align or "left")
end

local function _drawCenteredImage(img, target_px)
  if not img then return end
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()
  local iw, ih = img:getWidth(), img:getHeight()

  local target = target_px or 640
  local s = math.min(target / iw, target / ih)
  s = math.min(s, 0.9 * W / iw, 0.9 * H / ih)
  s = math.floor(s * 100 + 0.5) / 100

  local dw, dh = iw * s, ih * s
  local x = (W - dw) / 2
  local y = (H - dh) / 2

  love.graphics.setColor(1,1,1,1)
  love.graphics.draw(img, x, y, 0, s, s)
end

function HUD.setEndscreenImages(win_path, lose_path)
  HUD._win_img  = _safeNewImage(win_path)
  HUD._lose_img = _safeNewImage(lose_path)
end

local function bar(x,y,w,h, value, maxv)
  local v = 0
  if maxv and maxv > 0 then v = math.max(0, math.min(1, value / maxv)) end
  love.graphics.setColor(0,0,0,0.35)
  love.graphics.rectangle("fill", x, y, w, h, 6,6)
  love.graphics.setColor(1,1,1,0.15)
  love.graphics.rectangle("line", x, y, w, h, 6,6)
  love.graphics.setColor(0.2,0.8,0.3)
  love.graphics.rectangle("fill", x+2, y+2, (w-4) * v, h-4, 6,6)
end

function HUD.drawBackground()
  if HUD._bg_img then
    local W, H = love.graphics.getWidth(), love.graphics.getHeight()
    local iw, ih = HUD._bg_img:getWidth(), HUD._bg_img:getHeight()
    local s = HUD._bg_scale or 1

    local qw, qh = W / s, H / s

    if not HUD._bg_quad or HUD._bg_qw ~= qw or HUD._bg_qh ~= qh then
      HUD._bg_quad = love.graphics.newQuad(HUD._bg_offx, HUD._bg_offy, qw, qh, iw, ih)
      HUD._bg_qw, HUD._bg_qh = qw, qh
    else
      HUD._bg_quad:setViewport(HUD._bg_offx, HUD._bg_offy, qw, qh, iw, ih)
    end

    love.graphics.setColor(1,1,1,1)
    love.graphics.draw(HUD._bg_img, HUD._bg_quad, 0, 0, 0, s, s)
  else
    love.graphics.clear(0.11, 0.12, 0.14)
  end
end

local function titleText(gs)
  if gs.state == "menu" then return "COOKIE-COO!", "Press Enter to start!" end
  if gs.state == "won"  then return "WIIIN-COOO!", "Player has been touched the target!" end
  if gs.state == "lost" then return "LOSE!", "Cookie is crashed..." end
  return "", ""
end


local function _drawPortraitForEntity(ent, x, y, size)
  local img = _getPortraitImageFromEntity(ent, size)
  if img then
    local iw, ih = img:getWidth(), img:getHeight()
    local s = math.min(size/iw, size/ih)
    local dw, dh = iw*s, ih*s
    love.graphics.setColor(0,0,0,0.2)
    love.graphics.rectangle("fill", x+2, y+2, dw, dh, 6, 6)
    love.graphics.setColor(1,1,1,1)
    love.graphics.draw(img, x, y, 0, s, s)
  else
    local c = (ent and ent.color) or {0.8,0.8,0.8}
    love.graphics.setColor(0,0,0,0.2)
    love.graphics.circle("fill", x + size/2 + 2, y + size/2 + 2, size/2, 32)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.circle("fill", x + size/2, y + size/2, size/2, 32)
    love.graphics.setColor(1,1,1,0.3)
    love.graphics.circle("line", x + size/2, y + size/2, size/2, 32)
  end
end

function HUD.drawHUD(gs, world, player, target)
  _ensureFonts()

  local W, H = love.graphics.getWidth(), love.graphics.getHeight()
  local ui = (math.min(W, H) / 720) * (HUD._font_scale or 1.0)
  local t1, t2 = titleText(gs)

  if t1 ~= "" then
    love.graphics.setFont(HUD.fontLarge)
    love.graphics.setColor(1,1,1,0.92)
    love.graphics.printf(t1, 0, H*0.2, W, "center")

    love.graphics.setFont(HUD.fontMedium)
    love.graphics.setColor(1,1,1,0.75)
    love.graphics.printf(t2, 0, H*0.2+42, W, "center")
  end

  if gs.state == "playing" then
    love.graphics.setColor(1,1,1,0.9)
    love.graphics.setFont(HUD.fontMedium)
    love.graphics.print(string.format("Time: %.2fs", gs.time), 16, 12)


    local barW, barH = 260, 18
    local barY = 64
    local p_drop = (player.body.drop_accum or 0)
    local p_disp = (player.health_max or 100) - p_drop
    bar(16, barY, barW, barH, p_disp, player.health_max or 100)

    love.graphics.setFont(HUD.fontSmall)
    love.graphics.setColor(1,1,1,0.9)
    love.graphics.print("Player HP", 16 + barW + 8, barY - 2)

    local t_drop = (target.body.drop_accum or 0)
    local t_disp = (target.health_max or 100) - t_drop
    bar(W - barW - 16, barY, barW, barH, t_disp, target.health_max or 100)

    love.graphics.setFont(HUD.fontSmall)
    love.graphics.setColor(1,1,1,0.9)
    love.graphics.printf("Target HP", W - barW - 16 - 170, barY - 2, 160, "right")

    local iconSize = math.max(40, math.floor(64 * ui + 0.5))
    local iconY = barY + barH + 10
    _drawPortraitForEntity(player, 16, iconY, iconSize)
    _drawPortraitForEntity(target, W - 16 - iconSize, iconY, iconSize)
  end
end

function HUD.drawWin(gs, player, target)
  _ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()

  love.graphics.setColor(0,0,0,0.35)
  love.graphics.rectangle("fill", 0, 0, W, H)

  _drawCenteredImage(HUD._win_img, 640)

  local title = "YOU DID IT!"
  love.graphics.setFont(HUD.fontLarge)
  _printfShadow(title, 0, H*0.08, W, "center")

  local fs = gs and gs.final_score or nil
  local score = fs and fs.score or 0
  local stats = string.format("Score: %d", score)

  love.graphics.setFont(HUD.fontMedium)
  _printfShadow(stats, 0, H*0.80, W, "center")

  local hint = "Press R to try again"
  love.graphics.setFont(HUD.fontSmall)
  _printfShadow(hint, 0, H*0.90, W, "center")
end

function HUD.drawLose(gs, player, target)
  _ensureFonts()
  local W, H = love.graphics.getWidth(), love.graphics.getHeight()

  love.graphics.setColor(0,0,0,0.45)
  love.graphics.rectangle("fill", 0, 0, W, H)

  _drawCenteredImage(HUD._lose_img, 640)

  local title = "Oh no... "
  love.graphics.setFont(HUD.fontLarge)
  love.graphics.setColor(0,0,0,0.9); love.graphics.printf(title, 2, H*0.08+2, W, "center")
  love.graphics.setColor(1,0.85,0.85,1); love.graphics.printf(title, 0, H*0.08, W, "center")

  local hint = "Press R to try again"
  love.graphics.setFont(HUD.fontSmall)
  love.graphics.setColor(0,0,0,0.8); love.graphics.printf(hint, 2, H*0.90+2, W, "center")
  love.graphics.setColor(1,1,1,0.95); love.graphics.printf(hint, 0, H*0.90,   W, "center")
end

function HUD.drawMenu() end

return HUD
