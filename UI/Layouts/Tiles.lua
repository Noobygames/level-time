-- Layout "tiles" (Kacheln): Aufbau der Tabelle (Reiter, Kopfblock mit Zeit und "Level-Up in", XP-Balken), darunter ein
-- Raster mit tileColumns Spalten: jede Kachel zeigt einen Wert groß und darunter klein die Beschriftung (Kurzform) der
-- eingeschalteten Zeilen. Alle Kacheln sind gleich breit und füllen die Fensterbreite.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    tileColumns = 3,
  },
  ranges = {
    tileColumns = { 1, 6 },
  },
})
local Layouts = ns.WindowLayouts
local WindowModel = ns.WindowModel
local Theme = ns.Theme
local Elements = ns.WindowElements
local Widgets = ns.Widgets
local Parts = Layouts.Parts

local Tiles = {
  MIN_COLUMNS = 1,
  MAX_COLUMNS = 6,
}
Layouts.Tiles = Tiles

local GAP = 8
local MIN_TILE_WIDTH = 64
local WIDTH = 340  -- Fenster klein (DESIGN.md)
local LABEL_GAP = 4
local setText = Elements.SetText
local fontSize = Layouts.FontSize

local layout = { label = "LAYOUT_TILES", source = WindowModel.VISIBLE, secretSafe = true }

local function columnsOf(db, count)
  local columns = math.max(Tiles.MIN_COLUMNS, math.min(Tiles.MAX_COLUMNS, math.floor(db.tileColumns or 1)))
  return math.max(1, math.min(columns, count))
end

-- Zeilenplätze mit Kachel (el.tileRows[k] = Zeilenplatz der Kachel k); "Level-Up in" steht im Kopfblock
local function tileRows(model)
  local hero = Parts.HeroIndex(model)
  local list = {}
  for index in ipairs(model.rows) do
    if index ~= hero then table.insert(list, index) end
  end
  return list
end

-- Kacheln an ihre Stelle im Raster (bei neuer Struktur und wenn die Kachelbreite wächst)
local function placeTiles(el, db)
  local count = #el.tileRows
  local columns = columnsOf(db, count)
  for index = 1, count do
    local tile = el:Tile(index)
    local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
    tile.frame:ClearAllPoints()
    tile.frame:SetPoint("TOPLEFT", el.window, "TOPLEFT", Layouts.PADDING_X + column * (el.tileWidth + GAP),
      -(el.tilesTop + line * (el.tileHeight + GAP)))
    tile.frame:SetSize(el.tileWidth, el.tileHeight)
  end
end

function layout.Build(el, model, db)
  local hero = Parts.HeroIndex(model)
  el.tileRows = tileRows(model)
  local count = #el.tileRows
  el:SetRowFonts(Theme.Font("label"), Theme.Font("small"))
  local first = el:Tile(1)
  el.tileWidth = MIN_TILE_WIDTH
  el.tileHeight = fontSize(first.value) + fontSize(first.label) + 2 * Elements.TILE_PADDING + LABEL_GAP
  el.sub:Hide()
  el:HideScopeButton()
  el.big:SetShown(false)
  el:HideRowsFrom(1)  -- Zeilen gehören den anderen Layouts; nur "Level-Up in" liegt im Kopfblock
  local y = Parts.PlaceTabs(el, Layouts.PADDING_Y)
  Parts.StyleTime(el, el.time)
  y = y + Parts.PlaceHero(el, model, el.time, hero, y)
  y = Parts.PlaceXpBlock(el, model, y)
  el.tilesTop = y + Widgets.SECTION_GAP
  for index = 1, count do
    local tile = el:Tile(index)
    Theme.ApplyCard(tile.frame)  -- Fläche im Stil des Themes, auch nach einem Wechsel
    tile.label:SetTextColor(Theme.RGB("labelText"))
    tile.data = model.rows[el.tileRows[index]]  -- Tooltip der Zeile
    Layouts.ReserveWidth(tile.value, tile.data)
    tile.frame:Show()
  end
  el:HideTilesFrom(count + 1)
  placeTiles(el, db)
  local lines = math.ceil(count / columnsOf(db, count))
  return el.tilesTop + lines * el.tileHeight + math.max(0, lines - 1) * GAP + Layouts.PADDING_Y
end

function layout.Render(el, model)
  local changed = el:RenderTabs(model)
  changed = setText(el.time, model.time.text) or changed
  for index, rowIndex in ipairs(el.tileRows) do
    local tile, data = el.tiles[index], model.rows[rowIndex]
    changed = setText(tile.value, data.value, data.secret) or changed
    changed = setText(tile.label, data.shortLabel) or changed
  end
  local hero = Parts.HeroIndex(model)
  if hero then
    local row, data = el.rows[hero], model.rows[hero]
    changed = setText(row.label, data.label) or changed
    changed = setText(row.value, data.value, data.secret) or changed
  end
  return Parts.RenderXpText(el, model) or changed
end

-- Breite: mindestens das kleine Fenster; die Kacheln teilen sich die Breite zu gleichen Teilen
function layout.Measure(el, model, db)
  local hero = Parts.HeroIndex(model)
  local widest = MIN_TILE_WIDTH
  for index = 1, #el.tileRows do
    local tile = el.tiles[index]
    widest = math.max(widest, Layouts.ValueWidth(tile.value) + 2 * Elements.TILE_PADDING,
      tile.label:GetStringWidth() + 2 * Elements.TILE_PADDING)
  end
  local columns = columnsOf(db, #el.tileRows)
  local padding = 2 * Layouts.PADDING_X
  local width = math.max(WIDTH, Parts.TabsWidth(el) + padding, Parts.HeroWidth(el, el.time, hero) + padding,
    padding + columns * widest + (columns - 1) * GAP)
  local tileWidth = math.floor((width - padding - (columns - 1) * GAP) / columns)
  if tileWidth ~= el.tileWidth then
    el.tileWidth = tileWidth
    placeTiles(el, db)
  end
  return width
end

Layouts.Register("tiles", layout)
