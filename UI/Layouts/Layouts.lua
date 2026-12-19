-- Layouts des Hauptfensters (Einstellung windowLayout). Ein Layout ordnet die Elemente (UI/WindowElements.lua) für
-- ein Modell (UI/WindowModel.lua) an:
--   Layouts.Register(id, {
--     label = Locale-Key für die Auswahl,
--     source = WindowModel.VISIBLE (eingeschaltete Zeilen) oder WindowModel.CHOSEN (die ersten Zeilen davon),
--     alwaysXpBar = true: Balken auch ohne showXpBar (Layout "xpbar"),
--     background = false: ohne Grund und Rand (Chroma-Farbe bleibt),
--     secretSafe = true: kann geheime Werte (Rangliste im Schlachtfeld) nur anzeigen; ohne das Flag fehlen diese Zeilen,
--       weil das Layout Texte misst oder aneinanderhängt,
--     Build(el, model, db) -> Höhe: Anker, Schriften, Sichtbarkeit; nur bei geänderter Struktur (Apply, andere
--       Zeilen, Level-Up), nie je Takt,
--     Render(el, model, db) -> true, wenn sich ein Text geändert hat (über Elements.SetText),
--     Measure(el, model, db) -> benötigte Breite; Werte zählen mindestens mit ihrem Beispiel (Layouts.ValueWidth), damit
--       die Breite nicht vom aktuellen Wert abhängt; längere Werte lassen das Fenster bis zur nächsten Struktur wachsen,
--   })
-- Alle Maße gelten bei Skalierung 1. Diese Datei enthält die Bausteine der Layouts; die Zeilen-Layouts
-- kompakt und nur Text stehen in Rows.lua, gemeinsame Bausteine des 5.0-Aufbaus in Parts.lua.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    windowLayout = "table",
    bigTime = false,  -- Layout "compact": Spielzeit groß
    textLabels = true,
  },
})
local Elements = ns.WindowElements

local Layouts = {
  DEFAULT = "table",
  ORDER = {},
  PADDING_X = ns.Widgets.WINDOW_PAD_X,
  PADDING_Y = ns.Widgets.WINDOW_PAD_Y,
  LINE_GAP = 4,
  TABLE_GAP = 4,     -- Abstand zwischen Zeit, Balken und Zeilen
  TAB_GAP = 8,
  COLUMN_GAP = 16,   -- Mindestabstand zwischen Bezeichnung und Wert
  TAB_EXTRA_HEIGHT = 4,
}
ns.WindowLayouts = Layouts

local registry = {}

-- position (optional): Stelle in der Auswahl, sonst am Ende
function Layouts.Register(id, layout, position)
  layout.id = id
  registry[id] = layout
  table.insert(Layouts.ORDER, position or (#Layouts.ORDER + 1), id)
end

-- Layout zur Einstellung; unbekannte Werte (z.B. aus einem Import) fallen auf die Tabelle zurück
function Layouts.Get(id)
  return registry[id] or registry[Layouts.DEFAULT]
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
local fontSize = Elements.FontSize
Layouts.FontSize = fontSize

-- Feste Breite der Zeit, damit nichts springt, wenn sich Ziffern ändern; dayDigits wächst ab 100 Tagen
local WIDEST_TIME_SUFFIX = "d 00h 00m 00s"
local TIME_WIDTH_SLACK = 2

function Layouts.FixTimeWidth(fontString, dayDigits)
  fontString:SetText(string.rep("0", dayDigits) .. WIDEST_TIME_SUFFIX)
  fontString:SetWidth(math.ceil(fontString:GetStringWidth()) + TIME_WIDTH_SLACK)
  ns.Widgets.ForgetText(fontString)  -- der nächste Render setzt die Zeit wieder
end

-- Platz für den breitesten üblichen Wert der Zeile (row.sample aus StatLines.lua) in der Schrift des Werts; nur im Build.
-- Gibt die Breite zurück (0 ohne Beispiel).
local reservedWidths = setmetatable({}, { __mode = "k" })  -- FontString -> Breite

local secretCells = setmetatable({}, { __mode = "k" })  -- FontString -> true: zeigt geheime Werte (nie messen)

function Layouts.ReserveWidth(fontString, data)
  secretCells[fontString] = data and data.secret or nil
  local sample = data and data.definition and data.definition.sample
  local width = 0
  if sample then
    fontString:SetText(sample())
    width = math.ceil(fontString:GetStringWidth())
    ns.Widgets.ForgetText(fontString)  -- der nächste Render setzt den Wert wieder
  end
  reservedWidths[fontString] = width
  return width
end

-- Breite eines Werts: mindestens der reservierte Platz, längere Texte zählen voll
function Layouts.ValueWidth(fontString)
  if secretCells[fontString] then return reservedWidths[fontString] or 0 end  -- geheimer Text: Breite nicht lesbar
  return math.max(reservedWidths[fontString] or 0, fontString:GetStringWidth())
end

-- Drei Reiter um die Mitte (Session), Level links und Instanz rechts davon; gibt die Höhe der Zeile zurück
function Layouts.PlaceTabsCentered(el, y)
  local level, session, instance = el.tabs[1], el.tabs[2], el.tabs[3]
  session:ClearAllPoints()
  session:SetPoint("TOP", el.window, "TOP", 0, -y)
  level:ClearAllPoints()
  level:SetPoint("TOPRIGHT", session, "TOPLEFT", -Layouts.TAB_GAP, 0)
  instance:ClearAllPoints()
  instance:SetPoint("TOPLEFT", session, "TOPRIGHT", Layouts.TAB_GAP, 0)
  for _, tab in ipairs(el.tabs) do tab:Show() end
  return fontSize(level.label) + Layouts.TAB_EXTRA_HEIGHT + Layouts.LINE_GAP
end

function Layouts.CenteredTabsWidth(el)
  local side = math.max(el.tabs[1]:GetWidth(), el.tabs[3]:GetWidth())
  return el.tabs[2]:GetWidth() + 2 * (side + Layouts.TAB_GAP) + 2 * Layouts.PADDING_X
end

-- XP-Balken bei Höhe y über die Breite (inset links und rechts); gibt die Höhe darunter zurück
function Layouts.PlaceXpBar(el, model, y, inset)
  local bar = el.xpBar
  if not model.xpBar.shown then
    bar:SetShown(false)
    return y
  end
  bar:SetHeight(Elements.XP_BAR_HEIGHT)
  bar:Place(y, inset)
  bar:SetShown(true, model.xpBar.quests ~= nil)
  return y + Elements.XP_BAR_HEIGHT + Layouts.TABLE_GAP
end

-- "XP/h 42k   ETA 18m": gewählte Zeilen mit Kurzlabel in einer Zeile (Uhr, schmaler Balken)
local ROW_JOIN = "   "
function Layouts.JoinRows(model)
  local parts = {}
  for index, row in ipairs(model.rows) do parts[index] = row.shortLabel .. " " .. row.value end
  return table.concat(parts, ROW_JOIN)
end
