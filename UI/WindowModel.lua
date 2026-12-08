-- Daten des Hauptfensters ohne Frames (im Stub testbar): welche Zeilen in welcher Reihenfolge, ihre Texte im
-- gewählten Bereich, Reiter, Zeit und XP-Balken. Im Schlachtfeld (Reiter Instanz) kommen die Zeilen aus
-- eine von außen registrierte Ansicht (SetExternalView); Layouts mit secretSafe zeigen auch die geheimen Rangliste-Werte.
-- Die Layouts (UI/Layouts/) ordnen das nur an.
--   Zeilen: jede Zeile einer Stat aus ns.STAT_LINES, Schlüssel = Locale-Key ihrer Beschriftung ("ROW_XP_RATE").
--   Quelle "visible": eingeschaltete Stats in der Reihenfolge rowOrder (Stat-Einstellungen, Komma-getrennt; nicht
--   genannte folgen in der Reihenfolge von STAT_LINES). Quelle "chosen": die ersten MAX_CHOSEN_ROWS Zeilen
--   der Quelle "visible" (schmale Layouts: Kompakt, XP-Balken).
--   Zeilen mit detail = true (Einzelwerte mehrzeiliger Stats) erscheinen nur mit der Einstellung statDetails.
--   Kurzlabel: L["<Schlüssel>_SHORT"], wo es einen gibt, sonst die normale Beschriftung.
-- Die Liste der Zeilen (Struktur) entsteht nur nach Invalidate (Apply, Level-Up, XP an/aus); je Takt werden nur
-- Werte gelesen. model.structure zählt hoch, wenn sich die Liste geändert hat.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    rowOrder = "",
    statDetails = false,  -- Einzelwerte mehrzeiliger Stats (Einnahmen, Ausgaben, XP-Quellen) als eigene Zeilen
  },
})
local L = ns.L
local Stats = ns.Stats
local Format = ns.Format

local WindowModel = {
  MAX_CHOSEN_ROWS = 3,
  VISIBLE = "visible",
  CHOSEN = "chosen",
  SCOPES = { Stats.LEVEL, Stats.SESSION, Stats.INSTANCE },
}
ns.WindowModel = WindowModel

local NO_VALUE = Format.NO_VALUE  -- Zeilen ohne Bereich (Instanz-Reiter ohne Lauf)
local PENDING = Format.PENDING    -- Spielzeit, solange /played noch nicht geantwortet hat
local LIST_SEPARATOR = ","

---------------------------------------------------------------------------
-- Zeilen und Listen-Einstellungen
---------------------------------------------------------------------------
local allRows, rowsByKey, statsBySetting = {}, {}, {}
for _, stat in ipairs(ns.STAT_LINES) do
  statsBySetting[stat.setting] = stat
  for _, definition in ipairs(stat.rows) do
    local row = { key = definition.label, stat = stat, definition = definition, group = stat.group }
    table.insert(allRows, row)
    rowsByKey[row.key] = row
  end
end

-- Alle Zeilen in der Reihenfolge von STAT_LINES (nicht ändern)
function WindowModel.AllRows()
  return allRows
end

local function isAvailable(stat)
  return not stat.available or stat.available()
end

function WindowModel.IsRowAvailable(key)
  local row = rowsByKey[key]
  return row ~= nil and isAvailable(row.stat)
end

-- Locale-Key des Kurzlabels oder der normale Key
local function shortKey(key)
  local short = key .. "_SHORT"
  return ns.locales.enUS[short] and short or key
end

function WindowModel.ShortLabel(key)
  return L[shortKey(key)]
end

-- "a, b,c" -> { "a", "b", "c" }; leere Einträge entfallen. Ergebnis je Text gemerkt (nicht ändern)
local parsed = {}
function WindowModel.ParseList(text)
  text = type(text) == "string" and text or ""
  local list = parsed[text]
  if list then return list end
  list = {}
  for entry in text:gmatch("[^" .. LIST_SEPARATOR .. "]+") do
    entry = entry:match("^%s*(.-)%s*$")
    if entry ~= "" then table.insert(list, entry) end
  end
  parsed[text] = list
  return list
end

function WindowModel.JoinList(list)
  return table.concat(list, LIST_SEPARATOR)
end

-- Stats in der Reihenfolge von rowOrder, danach alle übrigen wie in STAT_LINES (gemerkt je rowOrder, nicht ändern)
local orderedFor, ordered
function WindowModel.OrderedStats(db)
  if ordered and orderedFor == db.rowOrder then return ordered end
  local list, seen = {}, {}
  for _, setting in ipairs(WindowModel.ParseList(db.rowOrder)) do
    local stat = statsBySetting[setting]
    if stat and not seen[stat] then
      table.insert(list, stat)
      seen[stat] = true
    end
  end
  for _, stat in ipairs(ns.STAT_LINES) do
    if not seen[stat] then table.insert(list, stat) end
  end
  ordered, orderedFor = list, db.rowOrder
  return list
end

-- Eingeschaltete Stat um eine Stelle unter den eingeschalteten verschieben (delta -1 = nach oben, 1 = nach unten);
-- gespeichert wird die ganze Reihenfolge. false, wenn es nicht weitergeht.
function WindowModel.MoveStat(db, setting, delta)
  local list = {}
  for _, stat in ipairs(WindowModel.OrderedStats(db)) do table.insert(list, stat) end
  local from
  for index, stat in ipairs(list) do
    if stat.setting == setting then from = index end
  end
  if not from then return false end
  local to = from + delta
  while list[to] and not ns.IsStatShown(list[to], db) do to = to + delta end
  if not list[to] then return false end
  table.remove(list, from)
  table.insert(list, to, statsBySetting[setting])
  local settings = {}
  for index, stat in ipairs(list) do settings[index] = stat.setting end
  ns.Set("rowOrder", WindowModel.JoinList(settings))
  return true
end

-- Eingeschaltete und verfügbare Stats in der eingestellten Reihenfolge (für die Auswahl in den Einstellungen)
function WindowModel.ShownStats(db)
  local list = {}
  for _, stat in ipairs(WindowModel.OrderedStats(db)) do
    if ns.IsStatShown(stat, db) then table.insert(list, stat) end
  end
  return list
end

-- PvE-Instanzen, in denen PvP-Werte (StatLines pvp) wegfallen
local PVE_INSTANCE_TYPES = { party = true, raid = true, scenario = true }

local function inPveInstance()
  local _, instanceType = IsInInstance()
  return PVE_INSTANCE_TYPES[instanceType] == true
end

local function visibleRows(db)
  local list = {}
  local hidePvp = inPveInstance()
  for _, stat in ipairs(WindowModel.OrderedStats(db)) do
    if ns.IsStatShown(stat, db) and not (hidePvp and stat.pvp) then
      for _, definition in ipairs(stat.rows) do
        if not definition.detail or db.statDetails then table.insert(list, rowsByKey[definition.label]) end
      end
    end
  end
  return list
end

---------------------------------------------------------------------------
-- Modell
---------------------------------------------------------------------------
-- Ein Modell je Anzeige (WindowModel.New), Felder werden an Ort und Stelle aktualisiert:
--   structure, source, scope, open, leveling, level
--   tabs = { { scope, text, active } x3 }, scopeText (Beschriftung des gewählten Bereichs)
--   time = { seconds, text }
--   xpBar = { shown, xp, max, rested, quests (nil ohne questXpOnBar) }
--   rows = { { key, label, shortLabel, group, stat, definition, value } }
local Model = {}
Model.__index = Model

function WindowModel.New()
  local tabs = {}
  for index, scope in ipairs(WindowModel.SCOPES) do tabs[index] = { scope = scope, text = "", active = false } end
  return setmetatable({
    structure = 0, dirty = true, rows = {}, tabs = tabs, time = { text = "" }, xpBar = { shown = false },
  }, Model)
end

-- Zeilenliste beim nächsten Build neu bilden (Einstellungen, Sprache, Level-Up, XP an/aus)
function Model:Invalidate()
  self.dirty = true
end

-- Externe Ansicht (z.B. Schlachtfeld im Reiter Instanz), von einem anderen Modul registriert:
-- view = { IsActive = fn() -> bool, Seconds = fn() -> Sekunden|nil, rows = { { label, value(), secretField, sample } } }.
-- Ein Platz; ohne Ansicht ist sie nie aktiv.
local externalView
function WindowModel.SetExternalView(view)
  externalView = view
end

-- Reiter Instanz als Schlachtfeld-Reiter: im Schlachtfeld und eine Ansicht ist angemeldet (Battle Time geladen)
function WindowModel.ShowsBattleground()
  return externalView ~= nil and ns.Client.IsInBattleground()
end

local function externalActive()
  return externalView ~= nil and externalView.IsActive()
end

-- Zeilen der externen Ansicht; Layouts, die Texte aus den
-- Werten zusammensetzen oder messen (secretSafe == false: Info-Leiste, XP-Balken), lassen die geheimen Zeilen weg
local function externalRows(model, chosen, secretSafe)
  local rows = {}
  for _, definition in ipairs(externalView.rows) do
    if chosen and #rows >= WindowModel.MAX_CHOSEN_ROWS then break end
    if secretSafe or not definition.secretField then
      rows[#rows + 1] = { key = definition.label, label = L[definition.label],
        shortLabel = WindowModel.ShortLabel(definition.label), definition = definition, value = "",
        secret = definition.secretField ~= nil }
    end
  end
  model.rows = rows
end

local function rebuildRows(model, db, source)
  local rows = {}
  local chosen = source == WindowModel.CHOSEN
  local statShown = {}
  if model.bg then
    externalRows(model, chosen, model.secretSafe)
    model.source = source
    model.dirty = false
    model.structure = model.structure + 1
    return
  end
  for _, row in ipairs(visibleRows(db)) do
    -- Schmale Layouts: je Stat nur ihre erste Zeile, höchstens MAX_CHOSEN_ROWS verschiedene Werte
    if chosen and #rows >= WindowModel.MAX_CHOSEN_ROWS then break end
    if not (chosen and statShown[row.stat]) then
      statShown[row.stat] = true
      rows[#rows + 1] = { key = row.key, label = L[row.key], shortLabel = WindowModel.ShortLabel(row.key),
        group = row.group, stat = row.stat, definition = row.definition, value = "" }
    end
  end
  model.rows = rows
  model.source = source
  model.dirty = false
  model.structure = model.structure + 1
end

local function tabText(scope)
  if scope == Stats.LEVEL then return string.format(L.TAB_LEVEL, ns.level) end
  if scope == Stats.SESSION then return L.TAB_SESSION end
  if WindowModel.ShowsBattleground() then return L.TAB_BATTLEGROUND end
  return L.TAB_INSTANCE
end
WindowModel.ScopeText = tabText  -- Beschriftung eines Bereichs (auch Gold-Tooltip der Taschen)

-- Nächster Bereich in der Reihenfolge Level, Session, Instanz (Klick auf die Bereichszeile in Layouts ohne Reiter)
function WindowModel.NextScope(scope)
  for index, candidate in ipairs(WindowModel.SCOPES) do
    if candidate == scope then return WindowModel.SCOPES[index % #WindowModel.SCOPES + 1] end
  end
  return WindowModel.SCOPES[1]
end

local function readXpBar(bar, db, leveling, always)
  bar.shown = (always or db.showXpBar) and leveling or false
  if not bar.shown then return end
  local xpMax = UnitXPMax("player")
  local xp = UnitXP("player")
  bar.xp, bar.max = xp, xpMax
  bar.rested = math.min(xpMax, xp + (GetXPExhaustion() or 0))
  bar.quests = db.questXpOnBar and math.min(xpMax, xp + ns.QuestLogXp.Get()) or nil
end

-- Werte für den Takt lesen; source = WindowModel.VISIBLE oder CHOSEN (vom Layout), alwaysXpBar = Balken auch ohne
-- showXpBar (Layout "xpbar"). Gibt das Modell zurück.
-- Spielzeit des Bereichs: ohne Bereich (Instanz ohne Lauf) ein Hinweis, vor der ersten /played-Antwort ein Platzhalter
local function scopeTimeText(open, seconds)
  if not open then return L.INSTANCE_NONE end
  if not seconds then return PENDING end
  return Format.Clock(seconds)
end

function Model:Build(db, source, alwaysXpBar, secretSafe)
  local leveling, pve = ns.Experience.IsLeveling(), inPveInstance()
  local bg = externalActive()
  secretSafe = secretSafe == true
  if self.dirty or source ~= self.source or leveling ~= self.leveling or ns.level ~= self.level or pve ~= self.pve
    or bg ~= self.bg or secretSafe ~= self.secretSafe then
    self.leveling, self.level, self.pve, self.bg, self.secretSafe = leveling, ns.level, pve, bg, secretSafe
    rebuildRows(self, db, source)
  end

  local scope = db.windowScope
  local open = bg or Stats.IsOpen(scope)
  self.scope, self.open = scope, open
  for _, tab in ipairs(self.tabs) do
    tab.text = tabText(tab.scope)
    tab.active = tab.scope == scope
    if tab.active then self.scopeText = tab.text end
  end

  local seconds
  if bg then
    seconds = externalView.Seconds()
  else
    seconds = Stats.GetSeconds(scope)
  end
  self.time.seconds = seconds
  self.time.text = scopeTimeText(open, seconds)

  for _, row in ipairs(self.rows) do
    -- Ohne offenen Bereich (Instanz ohne Lauf) "-", außer bei Zeilen, die vom Bereich nicht abhängen (StatLines globalRow)
    if bg then
      row.value = row.definition.value()  -- geheime Werte nur durchreichen (Zeilen der externen Ansicht)
    else
      row.value = (open or row.definition.global) and row.definition.value(scope) or NO_VALUE
    end
  end
  readXpBar(self.xpBar, db, leveling, alwaysXpBar)
  return self
end
