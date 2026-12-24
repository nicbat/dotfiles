-- Now Playing: cover on the left, song and progress in the middle, controls on the right.
-- The card's background, padding and corners are the widget's own background settings.

local WIDTH = 778
local ART = 88
local BUTTONS = 136
local GAP = 16
local TEXT = WIDTH - ART - BUTTONS - GAP * 2

local artUrl, artPath

local function clock(ms: number): string
  local s = math.max(0, math.floor(ms / 1000))
  if s >= 3600 then
    return string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
  end
  return string.format("%d:%02d", s // 60, s % 60)
end

-- Covers arrive as a web address or a file:// path. Web ones are saved, keeping only the latest.
local function loadArt(url: string)
  if url == artUrl then
    return
  end
  artUrl, artPath = url, nil

  local file = url:match("^file://(/.*)$")
  if file then
    artPath = file:gsub("%%(%x%x)", function(hex)
      return string.char(tonumber(hex, 16) :: number)
    end)
    return
  end
  if not url:match("^https?://") then
    return
  end

  local dir = noctalia.pluginDataDir()
  if not dir then
    return
  end
  local name = "cover-" .. url:gsub("[^%w]", ""):sub(-60)
  local path = dir .. "/" .. name
  if noctalia.fileExists(path) then
    artPath = path
    return
  end
  noctalia.download(url, path, function(ok)
    if not ok or artUrl ~= url then
      return
    end
    artPath = path
    for _, old in noctalia.listDir(dir) or {} do
      if old:match("^cover%-") and old ~= name then
        noctalia.removeFile(dir .. "/" .. old)
      end
    end
    update()
  end)
end

local function control(action: string)
  return function()
    noctalia.runAsync("noctalia msg media " .. action, function()
      update()
    end)
  end
end

local function cover()
  if artPath then
    return ui.image({ key = "art", path = artPath, width = ART, height = ART, radius = 8, fit = "cover" })
  end
  return ui.column({
    key = "no-art", width = ART, height = ART, radius = 8, fill = "outline_variant",
    align = "center", justify = "center",
  }, { ui.glyph({ name = "music", size = 32, color = "on_surface_variant" }) })
end

local function progress(player)
  if player.lengthMs <= 0 then
    return ui.spacer({ key = "no-progress", height = 14 })
  end
  local position = math.clamp(player.positionMs, 0, player.lengthMs)
  return ui.row({ key = "progress", width = TEXT, gap = 10, align = "center" }, {
    ui.label({ text = clock(position), fontSize = 12, color = "on_surface_variant" }),
    ui.progress({
      flexGrow = 1, height = 4, radius = 2,
      progress = position / player.lengthMs, fill = "primary", track = "outline_variant",
    }),
    ui.label({ text = clock(player.lengthMs), fontSize = 12, color = "on_surface_variant" }),
  })
end

function update()
  noctalia.setUpdateInterval(1000)
  local player = noctalia.mediaPlayer()
  if not player or player.status == "Stopped" or player.title == "" then
    desktopWidget.setVisible(false)
    return
  end
  loadArt(player.artUrl)

  local playing = player.status == "Playing"
  local by = table.concat(player.artists, ", ")
  desktopWidget.setVisible(true)
  desktopWidget.render(ui.row({ width = WIDTH, height = ART, gap = GAP, align = "center" }, {
    cover(),
    ui.column({ width = TEXT, gap = 4 }, {
      ui.label({ text = player.title, fontSize = 17, fontWeight = "bold", maxWidth = TEXT, maxLines = 1, color = "on_surface" }),
      ui.label({ text = by ~= "" and by or player.identity, fontSize = 14, maxWidth = TEXT, maxLines = 1, color = "on_surface_variant" }),
      ui.spacer({ height = 4 }),
      progress(player),
    }),
    ui.row({ width = BUTTONS, gap = 6, align = "center", justify = "end" }, {
      ui.button({ glyph = "media-prev", variant = "ghost", width = 38, height = 38, glyphSize = 18, onClick = control("previous") }),
      ui.button({ glyph = playing and "media-pause" or "media-play", variant = "primary", width = 46, height = 46, glyphSize = 21, onClick = control("toggle") }),
      ui.button({ glyph = "media-next", variant = "ghost", width = 38, height = 38, glyphSize = 18, onClick = control("next") }),
    }),
  }))
end
