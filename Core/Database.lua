-- Gespeicherte Daten:
--   LevelTimerDB       Account: Einstellungen
--   LevelTimerStatsDB  Account: Statistiken, je Charakter ("Name-Realm") getrennt
--   LevelTimerCharDB   veraltet (pro Charakter); wird beim Login in LevelTimerStatsDB übernommen
local _, ns = ...

local Database = {}
ns.Database = Database

local SETTINGS_DEFAULTS = ns.defaults.settings

ns.RegisterDefaults({ settings = {
  language = ns.AUTO_LANGUAGE,  -- folgt dem Client, bis bewusst gewählt
  minimap = { hide = false, angle = 225 },
  -- Einstellungsfenster: true = alle Bausteine, false = Modus "Einfach" (Roadmap 402). Neue Installationen starten
  -- einfach (UX S1); wer den Schlüssel noch nicht gespeichert hat, aber schon Einstellungen hat, behält "alle"
  -- (keepAllOptionsForExisting)
  optionsAdvanced = false,
  -- Größe, Position und letzte Seite je Einstellungsfenster (OptionsBuilder, LT-654); gehört zu keinem Profil
  optionsWindows = {},
} })

-- Zähler für Level und Session gleichermaßen. Schlüssel siehe Stats.lua; Module melden ihre Zähler selbst an
-- (Database.RegisterDefaults).
local COUNTER_DEFAULTS = ns.defaults.counters

local CHARACTER_DEFAULTS = {
  currentLevel = {
    level = 0,    -- Level, auf das sich die Zähler beziehen
    seconds = 0,  -- letzte bekannte Spielzeit auf dem Level (für die Anzeige anderer Charaktere)
    xp = 0,       -- letzte bekannte XP auf dem Level
    counters = COUNTER_DEFAULTS,
  },
  currentSession = {
    seconds = 0,  -- gespielte Zeit bis zum letzten Logout; startedAt fehlt, solange keine Session lief
    counters = COUNTER_DEFAULTS,
  },
  levelHistory = {},    -- abgeschlossene Level, Schlüssel = Level
  sessionHistory = {},  -- beendete Sessions, älteste zuerst
  killLog = {},         -- getötete Kreaturen und Spieler, älteste zuerst (siehe Journal.lua)
  deathLog = {},        -- eigene Tode mit Ursache, älteste zuerst (siehe Journal.lua)
  questLog = {},        -- abgegebene Quests, älteste zuerst (siehe Journal.lua)
  instanceLog = {},     -- beendete Instanz-Läufe, älteste zuerst (siehe Instances.lua)
  instanceVisits = {},  -- zuletzt betretene Instanz-Kopie je Name: { zoneUID, leftAt } (siehe InstanceCopy.lua)
  lootLog = {},         -- seltene und bessere Beute, älteste zuerst (siehe Loot.lua)
  nearDeathLog = {},    -- Beinahe-Tode, älteste zuerst (siehe NearDeath.lua)
  rollLog = {},         -- abgeschlossene Gruppen-Würfe um Beute, älteste zuerst (siehe RollLog.lua)
  critRecord = {},      -- Crit-Rekord: damage/heal = { amount, spell, time } (siehe CritCounter.lua)
  professionCooldowns = {},  -- Berufs-Cooldowns: Schlüssel -> Bereit-Zeit time() (siehe ProfessionCooldowns.lua)
  battlegrounds = {},   -- beendete Schlachtfeld-Partien, älteste zuerst (siehe BattlegroundHistory.lua)
  zoneStats = {},       -- Spielzeit, XP, Kills und Tode je Zone (siehe Zones.lua)
  questStarts = {},     -- /played bei Annahme je Quest-ID, bis zur Abgabe (QuestSplits.lua)
  customSplits = {},    -- eigene Splits { name, played, time, level }, älteste zuerst (CustomSplits.lua)
  ssfLogouts = 0,       -- echte Logouts seit Beginn der Aufzeichnung (SSF-Regelhelfer, SsfRules.lua)
  dailyStats = {},      -- Tageswerte, Schlüssel "JJJJ-MM-TT" (siehe Daily.lua)
  trackerCollapsed = {},  -- eingeklappte Teile der Zielverfolgung, Schlüssel = Rahmenname (TrackerCollapse.lua)
  hiddenDungeonQuestHints = {},  -- abgeschaltete Dungeonquest-Hinweise, Schlüssel = Instanz-Karten-ID (DungeonQuestHints.lua)
}

-- Migrationen für die Daten eines Charakters, Schlüssel = Zielversion.
-- Laufen auch für frische (leere) Daten und müssen daher fehlende Felder vertragen.
Database.CHARACTER_SCHEMA_VERSION = 5

-- Tageseintrag für die Migrationen v4/v5, ohne Fachmodul (Daily.lua lädt später und gehört zur Historie). Form und
-- Schlüssel wie Daily.Entry/Daily.DayKey zum Zeitpunkt der Migration; Daily ergänzt später fehlende Felder.
local MIGRATION_DAY_FIELDS = { seconds = 0, kills = 0, deaths = 0, xp = 0, moneyIn = 0, moneyOut = 0 }
local DAY_KEY_FORMAT = "%Y-%m-%d"

local function migrationDayEntry(dailyStats, timestamp)
  local key = date(DAY_KEY_FORMAT, timestamp)
  local entry = dailyStats[key] or {}
  for field, default in pairs(MIGRATION_DAY_FIELDS) do
    entry[field] = entry[field] or default
  end
  dailyStats[key] = entry
  return entry
end

local characterMigrations = {
  [2] = function(data)  -- kills (nur PvE) -> counters.pveKills
    data.counters = data.counters or {}
    data.counters.pveKills = data.kills
    data.kills = nil
  end,
  [3] = function(data)  -- flache Level-Daten -> currentLevel + levelHistory (Sessions sind neu)
    data.currentLevel = { level = data.level, counters = data.counters }
    data.levelHistory = data.history
    data.level, data.counters, data.history = nil, nil, nil
  end,
  [4] = function(data)  -- Tageswerte neu: Spielzeit bisheriger Sessions ihrem Starttag zuordnen
    data.dailyStats = data.dailyStats or {}
    for _, session in ipairs(data.sessionHistory or {}) do
      if session.startedAt and session.seconds then
        local entry = migrationDayEntry(data.dailyStats, session.startedAt)
        entry.seconds = entry.seconds + session.seconds
      end
    end
  end,
  [5] = function(data)  -- Tageswerte zählen Kills und Tode: aus dem vorhandenen Journal übernehmen
    data.dailyStats = data.dailyStats or {}
    for _, kill in ipairs(data.killLog or {}) do
      local entry = migrationDayEntry(data.dailyStats, kill.time)
      entry.kills = entry.kills + 1
    end
    for _, death in ipairs(data.deathLog or {}) do
      local entry = migrationDayEntry(data.dailyStats, death.time)
      entry.deaths = entry.deaths + 1
    end
  end,
}

-- Migrationen für die Einstellungen, Schlüssel = Zielversion
local SETTINGS_SCHEMA_VERSION = 10
local OLD_DEFAULT_FONT_SIZE = 16

-- Wendet fn auf die Einstellungen und alle darin gespeicherten Kopien an (Profile, Stream-Sicherung)
local function forEachSettingsCopy(settings, fn)
  fn(settings)
  for _, profile in pairs(settings.profiles or {}) do
    if type(profile) == "table" then fn(profile) end
  end
  if type(settings.streamBackup) == "table" then fn(settings.streamBackup) end
end

local settingsMigrations = {
  [2] = function(settings)  -- feste Schriftgröße der Zeitanzeige -> Skalierung des ganzen Fensters
    forEachSettingsCopy(settings, function(values)
      if values.fontSize then
        values.scale = values.fontSize / OLD_DEFAULT_FONT_SIZE
      end
      values.fontSize = nil
    end)
  end,
  -- Zeilen mit mehreren Werten wurden aufgeteilt; neue Schalter übernehmen den alten Zustand:
  -- Kills -> PvE + PvP, XP/h -> + Zeit bis Level-Up, Tode -> + Kills pro Tod
  [3] = function(settings)
    forEachSettingsCopy(settings, function(values)
      if values.showKills ~= nil then
        values.showPveKills = values.showKills
        values.showPvpKills = values.showKills
      end
      if values.showXpRate ~= nil then
        values.showLevelEta = values.showXpRate
      end
      if values.showDeaths ~= nil then
        values.showKillsPerDeath = values.showDeaths
      end
      values.showKills = nil
    end)
  end,
  -- Level-Up-Ansage in /sagen entfernt (kam außerhalb von Instanzen nicht an): aus, auch in Profilen
  [4] = function(settings)
    forEachSettingsCopy(settings, function(values)
      if values.levelUpAnnounce == "say" then values.levelUpAnnounce = "off" end
    end)
  end,
  -- "Kills/Quests bis Level-Up" aufgeteilt (wer keine Quests macht, will die Zeile nicht sehen): beide übernehmen den alten Zustand
  [5] = function(settings)
    forEachSettingsCopy(settings, function(values)
      if values.showCountToLevel ~= nil then
        values.showKillsToLevel = values.showCountToLevel
        values.showQuestsToLevel = values.showCountToLevel
      end
      values.showCountToLevel = nil
    end)
  end,
  -- Ein Positionssystem (Lib/Frames.lua): xxxPos/xxxScale je Anzeige -> frames[id]. Die Stream-Sicherung verliert
  -- sie nur (ältere Versionen sicherten dort die Größe; zurückgespielt würde frames sonst alle Positionen ersetzen)
  [6] = function(settings)
    forEachSettingsCopy(settings, function(values)
      Database.MoveLegacyFrameKeys(values)
      if values == settings.streamBackup then values.frames = nil end
    end)
  end,
  -- Eine Anordnung statt zweier Schalter (windowLayout): horizontalLayout -> "bar", compactMode -> "compact"
  [7] = function(settings)
    forEachSettingsCopy(settings, function(values) Database.MoveLegacyLayoutKeys(values) end)
  end,
  -- Neuer Standard-Glitzerstil "finder" (Zielsucher): bisher wurde der alte Standard "aura" mit abgespeichert, eine
  -- ausdrückliche Wahl ist davon nicht zu unterscheiden. "aura" wird deshalb einmalig auf den neuen Standard gesetzt;
  -- jede andere Wahl bleibt, und "aura" bleibt danach unter "Klassisch" wählbar.
  [8] = function(settings)
    forEachSettingsCopy(settings, function(values)
      if values.lootSparkleStyle == "aura" then values.lootSparkleStyle = "finder" end
    end)
  end,
  -- Schiffs- und Zeppelinzeiten teilen ist jetzt Standard: einmalig für alle eingeschaltet, auch in Profilen
  -- (der alte Standard "aus" war von einer bewussten Wahl nicht zu unterscheiden)
  [9] = function(settings)
    forEachSettingsCopy(settings, function(values) values.transportShare = true end)
  end,
  -- Hauptfenster vereinfacht (LT-585): Layout "Uhr" -> Kompakt mit großer Zeit, die drei gewählten Werte (compactRows)
  -- stehen vorn in der Zeilenreihenfolge, "Nur beim Leveln" -> Höchststufe ausgeblendet
  [10] = function(settings)
    forEachSettingsCopy(settings, function(values) Database.MoveLegacyWindowKeys(values) end)
  end,
}

-- Migrationen und Defaults allgemein in Lib/Migrate.lua
local migrate = ns.Migrate.Run
local applyDefaults = ns.Migrate.ApplyDefaults

local function isFiniteNumber(value)
  return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Gültige Ankerpunkte (FramePoint): SetPoint mit etwas anderem wirft bei jedem Anwenden einen Fehler
local FRAME_POINTS = {
  TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
  BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

-- Einstellungen ohne Default, mit Prüfung ihrer Form
local function isPosition(value)
  return type(value) == "table" and FRAME_POINTS[value[1]] == true and FRAME_POINTS[value[2]] == true
    and isFiniteNumber(value[3]) and isFiniteNumber(value[4])
end

local function isLevelTimes(value)
  if type(value) ~= "table" then return false end
  for level, seconds in pairs(value) do
    if type(level) ~= "number" or not isFiniteNumber(seconds) or seconds < 0 then return false end
  end
  return true
end

-- Erlaubte Bereiche von Zahlen-Einstellungen (wie die Regler und Fenster sie vorgeben); Importe werden begrenzt.
-- Module melden ihre Bereiche selbst an (Database.RegisterDefaults).
local SETTING_RANGES = ns.defaults.ranges

local OPTIONAL_SETTINGS = {
  frames = function(value)  -- Position und Größe je Anzeige (Lib/Frames.lua), Id -> Eintrag
    if type(value) ~= "table" then return false end
    for id, entry in pairs(value) do  -- ungültige Einträge einzeln entfernen, gültige behalten
      value[id] = type(id) == "string" and Database.SanitizeFrameEntry(entry) or nil
    end
    return true
  end,
  hiddenBlizzardFrames = function(value)  -- ausgeblendete Blizzard-Elemente (BlizzardHide.lua), Id -> true
    if type(value) ~= "table" then return false end
    local BlizzardHide = ns.BlizzardHide  -- lädt später; beim Laden der Daten genügt die Form
    for id, hidden in pairs(value) do  -- unbekannte Ids und andere Werte einzeln entfernen
      if type(id) ~= "string" or hidden ~= true or (BlizzardHide and not BlizzardHide.IsOwnId(id)) then
        value[id] = nil
      end
    end
    return true
  end,
  movedFrames = function(value)  -- gemerkte Fensterpositionen (MoveFrames.lua), Name -> Position
    if type(value) ~= "table" then return false end
    for name, pos in pairs(value) do  -- ungültige Einträge einzeln entfernen, gültige behalten
      if type(name) ~= "string" or not isPosition(pos) then value[name] = nil end
    end
    return true
  end,
  movedFrameScales = function(value)  -- gemerkte Fenstergrößen (MoveFrames.lua), Name -> Faktor
    if type(value) ~= "table" then return false end
    for name, scale in pairs(value) do
      if type(name) ~= "string" or not isFiniteNumber(scale) or scale <= 0 then value[name] = nil end
    end
    return true
  end,
  presetBackup = function(value)  -- Zeilen vor der letzten Voreinstellung (StatLines.lua), Einstellung -> an/aus
    if type(value) ~= "table" then return false end
    for key, on in pairs(value) do
      if type(key) ~= "string" or type(on) ~= "boolean" then value[key] = nil end
    end
    return true
  end,
  splitReference = function(value)  -- fester Vergleichslauf (Splits.lua)
    return type(value) == "table" and type(value.name) == "string" and isLevelTimes(value.times)
  end,
}

local sanitizeSettings

-- Ein Eintrag von db.frames: { point, relPoint, x, y, scale }; Position nur vollständig und gültig, Größe begrenzt.
-- nil, wenn nichts Gültiges bleibt
local FRAME_SCALE_RANGE = { 0.5, 2 }  -- wie Frames.MIN_SCALE/MAX_SCALE (Lib/Frames.lua lädt später)

function Database.SanitizeFrameEntry(entry)
  if type(entry) ~= "table" then return nil end
  local clean = {}
  if FRAME_POINTS[entry.point] and FRAME_POINTS[entry.relPoint] and isFiniteNumber(entry.x) and isFiniteNumber(entry.y) then
    clean.point, clean.relPoint, clean.x, clean.y = entry.point, entry.relPoint, entry.x, entry.y
  end
  if isFiniteNumber(entry.scale) then
    clean.scale = math.max(FRAME_SCALE_RANGE[1], math.min(FRAME_SCALE_RANGE[2], entry.scale))
  end
  return next(clean) and clean or nil
end

-- Frühere Schlüssel je Anzeige (Position als { Punkt, Bezugspunkt, x, y } und eigene Größe) -> frames[id]
local LEGACY_FRAME_KEYS = {
  { id = "main", pos = "pos", scale = "scale" },
  { id = "splitList", pos = "splitListPos", scale = "splitListScale" },
  { id = "alert", pos = "alertPos", scale = "alertScale" },
  { id = "levelUp", pos = "levelUpPos", scale = "levelUpScale" },
  { id = "camp", pos = "campPos", scale = "campScale" },
  { id = "food", pos = "foodPos", scale = "foodScale" },
  { id = "flight", pos = "flightPos", scale = "flightScale" },
  { id = "questItem", pos = "questItemPos" },
}

-- Alte Schlüssel einmal lesen und löschen; ein schon vorhandener Eintrag in frames gewinnt. Läuft in der Migration
-- (auch für Profile und die Stream-Sicherung), beim Import und beim Laden eines Profils.
function Database.MoveLegacyFrameKeys(values)
  for _, legacy in ipairs(LEGACY_FRAME_KEYS) do
    local pos, scale = values[legacy.pos], legacy.scale and values[legacy.scale]
    if pos ~= nil or scale ~= nil then
      local frames = type(values.frames) == "table" and values.frames or {}
      local existing = frames[legacy.id]
      local entry = type(existing) == "table" and existing or {}
      if isPosition(pos) and entry.point == nil then
        entry.point, entry.relPoint, entry.x, entry.y = pos[1], pos[2], pos[3], pos[4]
      end
      if entry.scale == nil then entry.scale = scale end
      frames[legacy.id] = Database.SanitizeFrameEntry(entry)
      if next(frames) then values.frames = frames end
    end
    values[legacy.pos] = nil
    if legacy.scale then values[legacy.scale] = nil end
  end
end

-- Frühere Schalter der Anordnung (bis Settings-Schema 6) -> windowLayout; ein schon gesetztes windowLayout gewinnt.
-- Läuft in der Migration, beim Import und beim Laden eines Profils (wie MoveLegacyFrameKeys).
function Database.MoveLegacyLayoutKeys(values)
  if values.windowLayout == nil then
    if values.horizontalLayout == true then
      values.windowLayout = "bar"
    elseif values.compactMode == true then
      values.windowLayout = "compact"
    end
  end
  values.horizontalLayout = nil
  values.compactMode = nil
end

-- Layouts, die bisher die gewählten Werte (compactRows) zeigten: Kompakt, Uhr, XP-Balken
local CHOSEN_ROW_LAYOUTS = { compact = true, clock = true, xpbar = true }
local MAX_CHOSEN_ROWS = 3

-- Die ersten Zeilen der schmalen Layouts sind jetzt die ersten eingeschalteten Zeilen: die bisher gewählten Stats
-- einschalten und in rowOrder nach vorn setzen, damit dieselben Werte zu sehen bleiben
local function moveChosenRows(values)
  local rows = values.compactRows
  values.compactRows = nil
  if type(rows) ~= "string" or not CHOSEN_ROW_LAYOUTS[values.windowLayout] or not ns.WindowModel then return end
  local statOfRow = {}
  for _, row in ipairs(ns.WindowModel.AllRows()) do statOfRow[row.key] = row.stat.setting end
  local first, isFirst = {}, {}
  for index, key in ipairs(ns.WindowModel.ParseList(rows)) do
    if index > MAX_CHOSEN_ROWS then break end
    local setting = statOfRow[key]
    if setting and not isFirst[setting] then
      table.insert(first, setting)
      isFirst[setting] = true
      values[setting] = true
    end
  end
  for _, setting in ipairs(ns.WindowModel.ParseList(values.rowOrder)) do
    if not isFirst[setting] then table.insert(first, setting) end
  end
  values.rowOrder = ns.WindowModel.JoinList(first)
end

-- Frühere Schlüssel des Hauptfensters (bis Settings-Schema 9); läuft in der Migration, beim Import und beim Laden
-- eines Profils (wie MoveLegacyFrameKeys)
function Database.MoveLegacyWindowKeys(values)
  if values.windowLayout == "clock" then
    values.windowLayout = "compact"
    values.bigTime = true
  end
  moveChosenRows(values)
  -- Regel "nur beim Leveln" war die Höchststufen-Regel "ausgeblendet" (Hauptfenster und Split-Liste)
  for setting, maxSetting in pairs({ windowVisibility = "windowVisibilityMaxLevel",
                                     splitListVisibility = "splitListVisibilityMaxLevel" }) do
    if values[setting] == "hideAtMaxLevel" then
      values[setting] = "always"
      local maxMode = values[maxSetting]
      if maxMode == nil or maxMode == "sameAsLeveling" then values[maxSetting] = "hidden" end
    end
  end
end

-- Alle Umzüge alter Schlüssel (Positionen, Anordnung, Hauptfenster)
function Database.MoveLegacyKeys(values)
  Database.MoveLegacyFrameKeys(values)
  Database.MoveLegacyLayoutKeys(values)
  Database.MoveLegacyWindowKeys(values)
end

-- Einstellungen von Battle Time (bg*) melden ihre Defaults erst an, wenn Battle Time geladen ist; ohne Battle Time
-- bleiben einfache Werte beim Profil-Import erhalten statt verworfen zu werden
local SISTER_SETTING_PATTERN = "^bg%u"
local SIMPLE_TYPES = { boolean = true, string = true, number = true }

local function keepSisterSetting(key, value)
  if not (type(key) == "string" and key:match(SISTER_SETTING_PATTERN) and SIMPLE_TYPES[type(value)]) then return nil end
  if type(value) == "number" and not isFiniteNumber(value) then return nil end
  return value
end

-- Ein Wert passt, wenn er den Typ des Defaults hat (verschachtelt geprüft) bzw. die Form einer
-- optionalen Einstellung
local function sanitizeValue(key, value)
  local default = SETTINGS_DEFAULTS[key]
  if default == nil then
    local sister = keepSisterSetting(key, value)
    if sister ~= nil then return sister end
    if key == "streamBackup" then  -- frühere Werte der Stream-Einstellungen (StreamMode.lua), nie Positionen
      if type(value) ~= "table" then return nil end
      local backup = sanitizeSettings(value)
      backup.frames = nil
      return backup
    end
    local check = OPTIONAL_SETTINGS[key]
    if not (check and check(value)) then return nil end
    local range = SETTING_RANGES[key]
    if range and type(value) == "number" then return math.max(range[1], math.min(range[2], value)) end
    return value
  end
  if type(value) ~= type(default) then return nil end
  if type(value) == "number" then
    if not isFiniteNumber(value) then return nil end
    local range = SETTING_RANGES[key]
    if range then return math.max(range[1], math.min(range[2], value)) end
  end
  if key == "bgPer" then  -- Schlachtfeld -> Einstellung -> an/aus (BattlegroundSettings), alles andere verwerfen
    local BG = ns.BattlegroundSettings
    local copy = {}
    if type(value) ~= "table" or not BG then return copy end
    for _, battleground in ipairs(BG.BATTLEGROUNDS) do
      local own = value[battleground]
      if type(own) == "table" then
        copy[battleground] = {}
        for settingKey, on in pairs(own) do
          if BG.IsOverridable(settingKey) and type(on) == "boolean" then copy[battleground][settingKey] = on end
        end
      end
    end
    return copy
  end
  if key == "tableColumns" then  -- Tab -> Spaltenkopf -> an/aus (TableView.lua), alles andere verwerfen
    local copy = {}
    for tab, flags in pairs(value) do
      if type(tab) == "string" and type(flags) == "table" then
        copy[tab] = {}
        for header, on in pairs(flags) do
          if type(header) == "string" and type(on) == "boolean" then copy[tab][header] = on end
        end
      end
    end
    return copy
  end
  if type(default) == "table" and next(default) ~= nil then
    local copy = {}
    for innerKey, innerDefault in pairs(default) do
      local inner = value[innerKey]
      -- Zahlen nur endlich (inf/nan aus einem Import brächen z. B. die Position des Minimap-Knopfs)
      if type(inner) == type(innerDefault) and (type(inner) ~= "number" or isFiniteNumber(inner)) then
        copy[innerKey] = inner
      end
    end
    return copy
  end
  return value
end

-- Nur bekannte Einstellungen mit passendem Typ, z.B. aus einem importierten Profil
function sanitizeSettings(settings)
  local source = {}  -- Kopie: alte Positions-Schlüssel (Profile älterer Versionen) ziehen nach frames um
  for key, value in pairs(settings) do source[key] = value end
  Database.MoveLegacyKeys(source)
  local clean = {}
  for key, value in pairs(source) do
    if type(key) == "string" then clean[key] = sanitizeValue(key, value) end
  end
  return clean
end
Database.SanitizeSettings = sanitizeSettings

-- Ohne Battle Time ungeprüft behaltene bg*-Werte (keepSisterSetting): sind die Defaults jetzt bekannt, wie jede
-- Einstellung prüfen (falscher Typ fällt weg und wird vom Default ersetzt, Zahlen in ihren Bereich)
function Database.CheckSisterSettings(settings)
  for key, value in pairs(settings) do
    if type(key) == "string" and key:match(SISTER_SETTING_PATTERN) and SIMPLE_TYPES[type(value)]
        and SETTINGS_DEFAULTS[key] ~= nil then
      settings[key] = sanitizeValue(key, value)
    end
  end
end

-- Kopie- und Standardwert-Helfer liegen in der Basis (Defaults.lua), hier nur unter dem gewohnten Namen
Database.CopyValue = ns.CopyValue
Database.SettingDefault = ns.SettingDefault

-- Fehlende Einstellungen mit Defaults füllen (z.B. nach dem Laden eines Profils)
function Database.ApplySettingDefaults(settings)
  return applyDefaults(settings, SETTINGS_DEFAULTS)
end

function Database.NewCounters()
  return applyDefaults({}, COUNTER_DEFAULTS)
end

-- Alias: Module und Schwester-Addons melden Standardwerte über ns.Database (Lib/Defaults.lua)
Database.RegisterDefaults = ns.RegisterDefaults

-- Erster Start des Addons auf diesem Account (LevelTimerStatsDB.introShown noch nicht gesetzt)?
function Database.IsFirstStart()
  return not LevelTimerStatsDB.introShown
end

-- Wie IsFirstStart, merkt sich den Start aber: true genau einmal
function Database.TakeFirstStart()
  if not Database.IsFirstStart() then return false end
  LevelTimerStatsDB.introShown = true
  return true
end

-- Flache Kopie eines Zählersatzes (Stats.Snapshot, Stand eines Instanz-Laufs)
function Database.CopyCounters(counters)
  local copy = {}
  for counter, value in pairs(counters) do
    copy[counter] = value
  end
  return copy
end

Database.CharacterKey = ns.Client.CharacterKey

-- Neu erstellter Charakter mit dem Namen eines gelöschten: andere GUID als gespeichert; ältere Daten ohne GUID:
-- gespeichertes Level höher als das aktuelle (unsicher bei einem Level-Squish, daher die GUID). Zuhörer
-- (Runs.lua, JournalArchive.lua) bekommen Daten und Schlüssel: sichern den alten Versuch bzw. löschen sein Archiv,
-- dann beginnen die Daten neu.
local replacedListeners = {}

function Database.OnCharacterReplaced(listener)
  table.insert(replacedListeners, listener)
end

-- Umbenannter Charakter (gleiche GUID, neuer Name, z. B. bezahlte Umbenennung): der Eintrag zieht unter den neuen
-- Schlüssel um, statt als zweiter Charakter liegen zu bleiben. Zuhörer (JournalArchive.lua, Profiles.lua) ziehen um,
-- was sie unter dem alten Schlüssel speichern: listener(oldKey, newKey)
local renamedListeners = {}
local renamedFrom

function Database.OnCharacterRenamed(listener)
  table.insert(renamedListeners, listener)
end

-- Alter Schlüssel, wenn der eingeloggte Charakter bei diesem Login umgezogen ist (für Addons mit eigenen Daten je
-- Charakter); sonst nil
function Database.RenamedFrom()
  return renamedFrom
end

-- Schlüssel des einzigen Eintrags mit dieser GUID; nil, wenn keiner oder mehrere passen
local function keyOfGuid(stats, guid)
  local found, count = nil, 0
  for key, data in pairs(stats.characters) do
    if type(data) == "table" and data.guid == guid then found, count = key, count + 1 end
  end
  return count == 1 and found or nil
end

-- GUID des Spielers; nil, wenn unbekannt oder geheim
local function playerGuid()
  local guid = UnitGUID("player")
  if ns.IsSecret(guid) then return nil end
  return guid
end

local function isReplacedCharacter(data, guid)
  if data.guid and guid then return data.guid ~= guid end
  local savedLevel = data.currentLevel and data.currentLevel.level
  return savedLevel ~= nil and savedLevel > UnitLevel("player")
end

-- Neue Daten erben die gemerkten CVar-Originale (Lib/CVars.lua), sonst bleiben unsere Werte für immer gesetzt
local function freshCharacterData(old)
  local originals = old and old.cvarOriginals
  return { cvarOriginals = type(originals) == "table" and originals or nil }
end

-- Migration und Defaults eines Eintrags: gibt den aktuellen Eintrag zurück, nil, wenn er defekt ist (Fehler geht an
-- den Fehler-Handler). Migriert wird auf einer Kopie: bricht eine Migration ab, bleibt data unverändert und nichts
-- läuft beim nächsten Login halb ein zweites Mal (z. B. doppelt gezählte Tageswerte)
local function upgradeCharacter(data)
  local upgraded = data
  local ok = xpcall(function()
    if (data.schemaVersion or 1) < Database.CHARACTER_SCHEMA_VERSION then
      upgraded = Database.CopyValue(data)
      migrate(upgraded, characterMigrations, Database.CHARACTER_SCHEMA_VERSION)
    end
    applyDefaults(upgraded, CHARACTER_DEFAULTS)
  end, geterrorhandler())
  return ok and upgraded or nil
end

-- Gespeicherter Realm: Eintrag mit derselben GUID und demselben Namen; sonst (ältere Einträge ohne GUID) der einzige
-- Eintrag dieses Namens ohne GUID. nil, wenn keiner oder mehrere passen
local function storedRealm(stats, name, guid)
  local withoutGuid, count = nil, 0
  for _, data in pairs(stats.characters) do
    if type(data) == "table" and data.name == name and type(data.realm) == "string" and data.realm ~= "" then
      if guid and data.guid == guid then return data.realm end
      if data.guid == nil then withoutGuid, count = data.realm, count + 1 end
    end
  end
  return count == 1 and withoutGuid or nil
end

-- Realm des eingeloggten Charakters: aus dem Client, sonst der gespeicherte. WoW Forever liefert seit Build 71037
-- einen leeren Realmnamen (GetRealmName und GetNormalizedRealmName, auch Minuten nach dem Login); ohne Rückfall
-- entstünde ein neuer Eintrag "Name-" und die Statistik des Charakters wäre aufgespalten.
local function loginRealm(stats, name, guid)
  local realm = GetRealmName()
  if type(realm) == "string" and realm ~= "" then return realm end
  return storedRealm(stats, name, guid) or ""
end

-- Doppel-Eintrag "Name-" desselben Charakters (gleiche GUID; entstand, bevor es den Realm-Rückfall gab): aus der
-- Charakterliste nehmen, damit History und Alts ihn nur einmal zeigen. Nichts wird gelöscht: die Daten liegen unter
-- LevelTimerStatsDB.splitCharacters[GUID] (LT-414).
local function setAsideSplitEntry(stats, name, key, guid)
  local splitKey = Database.CharacterKey(name, "")
  local split = stats.characters[splitKey]
  if key == splitKey or not guid or type(split) ~= "table" or split.guid ~= guid then return end
  stats.splitCharacters = stats.splitCharacters or {}
  if stats.splitCharacters[guid] == nil then stats.splitCharacters[guid] = split end
  stats.characters[splitKey] = nil
  ns.Debug("core", "split entry %s set aside", splitKey)
end

-- Realm für andere Module (Schlüssel je Realm, eigene Absender), siehe Client.RealmName
Database.RealmName = ns.Client.RealmName

-- Daten des eingeloggten Charakters holen oder anlegen. Alte Daten aus
-- LevelTimerCharDB werden dabei einmalig übernommen und durchlaufen dieselben Migrationen.
local function loadCharacter(stats)
  local guid = playerGuid()
  local name = UnitName("player")
  local realm = loginRealm(stats, name, guid)
  ns.Debug("core", "realm client %s, used %s", GetRealmName(), realm)
  -- WoW Forever: zweiter Rückgabewert von UnitName ist der Nachname (Blizzard NameUtil, Camelot)
  local surname = ns.Client.IsForever() and select(2, UnitName("player")) or nil
  local key = Database.CharacterKey(name, realm)
  -- Ohne Realm teilen sich gleichnamige Charaktere den Schlüssel "Name-": ein anderer (andere GUID) bekommt einen
  -- eigenen, statt den vorhandenen Eintrag als ersetzten Charakter zu überschreiben
  local existing = stats.characters[key]
  if realm == "" and guid and type(existing) == "table" and existing.guid and existing.guid ~= guid then
    key = Database.CharacterKey(name, guid)
  end

  setAsideSplitEntry(stats, name, key, guid)

  -- Kein Eintrag unter dem Schlüssel, aber genau einer mit derselben GUID: umbenannt. Ohne Realm vom Client
  -- (WoW Forever) behält der Eintrag seinen gespeicherten Realm
  renamedFrom = nil
  local oldKey = stats.characters[key] == nil and guid and keyOfGuid(stats, guid) or nil
  if oldKey then
    local moved = stats.characters[oldKey]
    local movedRealm = realm == "" and type(moved.realm) == "string" and moved.realm or realm
    local newKey = Database.CharacterKey(name, movedRealm)
    if stats.characters[newKey] == nil then
      key, realm, renamedFrom = newKey, movedRealm, oldKey
      stats.characters[oldKey], stats.characters[key] = nil, moved
      ns.Debug("core", "character renamed: %s moved to %s", oldKey, key)
      for _, listener in ipairs(renamedListeners) do
        ns.SafeCall(listener, oldKey, key)
      end
    end
  end

  local data = stats.characters[key]
  local inherited
  if data and isReplacedCharacter(data, guid) then
    for _, listener in ipairs(replacedListeners) do
      ns.SafeCall(listener, data, key)
    end
    inherited = freshCharacterData(data)
    data = nil
  end
  if not data then
    data = LevelTimerCharDB or inherited or {}
    stats.characters[key] = data
  end
  LevelTimerCharDB = nil

  -- Defekter Eintrag darf den Login nicht abbrechen: der Charakter beginnt neu, die alten Daten bleiben unter
  -- LevelTimerStatsDB.brokenCharacters[key] liegen (der erste defekte Stand gewinnt, wie bei splitCharacters)
  local upgraded = upgradeCharacter(data)
  if not upgraded then
    stats.brokenCharacters = stats.brokenCharacters or {}
    if stats.brokenCharacters[key] == nil then stats.brokenCharacters[key] = data end
    upgraded = upgradeCharacter(freshCharacterData(data))
  end
  data = upgraded
  stats.characters[key] = data

  data.guid = guid or data.guid
  data.name, data.realm = name, realm
  data.surname = surname ~= "" and surname or nil
  data.class = select(2, UnitClass("player"))
  return key, data
end

-- Bestehende Einstellungen ohne optionsAdvanced stammen aus der Zeit, als "alle Optionen" der Standard war:
-- dabei bleiben (auch in gespeicherten Profilen), nur neue Installationen starten im Modus "Einfach". Die
-- Stream-Sicherung bleibt außen vor: sie enthält nur Stream-Werte und spielt beim Ausschalten alles zurück
local function keepAllOptionsForExisting(settings)
  if next(settings) == nil then return end
  local function keep(values)
    if values.optionsAdvanced == nil then values.optionsAdvanced = true end
  end
  keep(settings)
  for _, profile in pairs(type(settings.profiles) == "table" and settings.profiles or {}) do
    if type(profile) == "table" then keep(profile) end
  end
end

-- Erst ab PLAYER_LOGIN aufrufen, vorher hat der Client die SavedVariables nicht geladen.
-- Rückgabe: Einstellungen, Schlüssel und Daten des eingeloggten Charakters.
function Database.Load()
  LevelTimerDB = LevelTimerDB or {}
  keepAllOptionsForExisting(LevelTimerDB)
  migrate(LevelTimerDB, settingsMigrations, SETTINGS_SCHEMA_VERSION)
  Database.CheckSisterSettings(LevelTimerDB)  -- aktiver Stand: ohne Battle Time übernommene bg*-Werte
  applyDefaults(LevelTimerDB, SETTINGS_DEFAULTS)
  LevelTimerStatsDB = applyDefaults(LevelTimerStatsDB or {}, { characters = {} })
  -- Auch andere Charaktere auf den aktuellen Stand bringen: die Historie zeigt sie, und Daten aus
  -- älteren Versionen haben sonst Lücken (z.B. fehlende Journale)
  -- Ein defekter Eintrag darf nicht alle Module lahmlegen: Fehler melden, Charakter überspringen
  local characters = LevelTimerStatsDB.characters
  for key, data in pairs(characters) do
    characters[key] = upgradeCharacter(data) or data
  end
  local characterKey, character = loadCharacter(LevelTimerStatsDB)
  return LevelTimerDB, characterKey, character
end

function Database.GetCharacters()
  return LevelTimerStatsDB.characters
end

-- Entfernt alle Statistiken eines Charakters (Einstellungen bleiben unberührt)
-- Zuhörer (JournalArchive.lua) löschen, was sie zu dem Charakter außerhalb von LevelTimerStatsDB speichern
local deletedListeners = {}

function Database.OnCharacterDeleted(listener)
  table.insert(deletedListeners, listener)
end

function Database.DeleteCharacter(characterKey)
  local characters = LevelTimerStatsDB.characters
  -- Aufgehobener Doppel-Eintrag "Name-" derselben GUID (LT-414) gehört dazu: sonst käme das Angebot zum
  -- Zusammenführen mit den gelöschten Daten wieder. Sein Archiv räumen die Zuhörer unter seinem alten Schlüssel ab.
  local guid = type(characters[characterKey]) == "table" and characters[characterKey].guid
  local splits = LevelTimerStatsDB.splitCharacters
  local split = guid and splits and splits[guid]
  if split then
    splits[guid] = nil
    local splitKey = Database.CharacterKey(type(split) == "table" and split.name or "?", "")
    if splitKey ~= characterKey and characters[splitKey] == nil then Database.DeleteCharacter(splitKey) end
  end
  -- Eingeloggter Charakter beginnt sofort neu (ns.DeleteCharacter) und behält CVar-Originale und Identität: ohne
  -- Realm vom Client (WoW Forever) findet loginRealm den Schlüssel nur über GUID, Name und gespeicherten Realm
  local old, fresh = characters[characterKey], nil
  if characterKey == ns.characterKey then
    fresh = freshCharacterData(old)
    for _, field in ipairs({ "guid", "name", "realm", "surname" }) do
      fresh[field] = type(old) == "table" and old[field] or nil
    end
  end
  characters[characterKey] = fresh
  if LevelTimerStatsDB.brokenCharacters then LevelTimerStatsDB.brokenCharacters[characterKey] = nil end
  for _, listener in ipairs(deletedListeners) do
    ns.SafeCall(listener, characterKey)
  end
end
