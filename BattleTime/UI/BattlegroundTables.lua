-- Schlachtfeld-Tabellen (Partien und Bilanz je Schlachtfeld): Spalten, Datenlisten und Summenzeilen für beide
-- Betriebsarten. Mit Level Time registriert BattlegroundHistoryTables.lua sie in dessen Historie; allein zeigt
-- BattlegroundHistoryWindow.lua sie im eigenen Fenster. Daten aus Tracking/BattlegroundHistory.lua.
-- Ergebnis farbig mit Text (Sieg grün, Niederlage rot, Unentschieden grau), Endstand Allianz : Horde, Siegquote-Kacheln.
local _, ns = ...
local L = ns.L
local Format = ns.Format

local LEFT = "LEFT"

-- Schlachtfeld-Partien (BattlegroundHistory.lua): fehlende Werte als "-"
local function optionalColumn(header, field, width)
  return { header = header, width = width, value = function(r)
    return r[field] and Format.Number(r[field]) or "-"
  end, sort = function(r) return r[field] end }
end

local function matchResultText(result)
  if result == "win" then return ns.Theme.Hex("good") .. L.HISTORY_BG_WIN .. "|r" end
  if result == "loss" then return ns.Theme.Hex("bad") .. L.HISTORY_BG_LOSS .. "|r" end
  if result == "draw" then return ns.Theme.Hex("muted") .. L.HISTORY_BG_DRAW .. "|r" end
  return "-"
end

-- Zeitpunkt der Partie (Datum und Uhrzeit nach L.DATE_TIME_FORMAT)
local function whenColumn(width)
  return { header = "HISTORY_WHEN", width = width, value = function(r)
    return r.time and date(L.DATE_TIME_FORMAT, r.time) or ""
  end, sort = function(r) return r.time end }
end

local BATTLEGROUND_COLUMNS = {
  whenColumn(110),
  { header = "HISTORY_BG_MAP", width = 170, align = LEFT, value = function(r) return r.map or "-" end },
  { header = "HISTORY_FACTION", width = 70, value = function(r)
    return r.faction and (r.faction == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE) or "-"
  end },
  { header = "HISTORY_BG_RESULT", width = 100, value = function(r) return matchResultText(r.result) end,
    sort = function(r) return r.result end },
  -- Endstand Allianz : Horde (LT-620); ältere Partien haben ihn nicht
  { header = "HISTORY_BG_SCORE", width = 70, value = function(r)
    return r.scoreAlliance and r.scoreHorde and string.format("%d : %d", r.scoreAlliance, r.scoreHorde) or "-"
  end, sort = function(r) return r.scoreAlliance and r.scoreHorde and r.scoreAlliance - r.scoreHorde or nil end },
  { header = "HISTORY_BG_DURATION", width = 60, value = function(r)
    return r.duration and Format.Duration(r.duration) or "-"
  end, sort = function(r) return r.duration end },
  optionalColumn("BG_COL_KB", "kb", 40),
  optionalColumn("HISTORY_DEATHS", "deaths", 40),
  optionalColumn("HISTORY_BG_HK", "hk", 40),
  optionalColumn("HISTORY_HONOR", "honor", 55),
  optionalColumn("BG_COL_DAMAGE", "damage", 70),
  optionalColumn("BG_COL_HEALING", "healing", 70),
  optionalColumn("HISTORY_BG_MARKS", "marks", 50),
  optionalColumn("HISTORY_REPUTATION", "rep", 50),
}

-- Neueste Partie zuerst (Kopie: die gespeicherte Liste bleibt unverändert)
local function battlegroundRecords(characterKey)
  local list = ns.BattlegroundHistory.GetAll(characterKey)
  local records = {}
  for index = #list, 1, -1 do table.insert(records, list[index]) end
  return records
end

-- Siegquote-Kacheln: die meistgespielten Schlachtfelder, je { map, text "x von y gewonnen, z %" }; Unentschieden zählen
-- als gespielt, Partien ohne bekanntes Ergebnis nicht
local TILE_COUNT = 4
local function winRateTiles(characterKey)
  local tiles = {}
  for _, entry in ipairs(ns.BattlegroundHistory.Summaries(characterKey)) do
    if entry.decided > 0 and #tiles < TILE_COUNT then
      table.insert(tiles, { map = entry.map, text = string.format(L.HISTORY_BG_TILE, entry.wins, entry.decided,
        math.floor(entry.wins * 100 / entry.decided + 0.5)) })
    end
  end
  return tiles
end

-- Summenzeile: Partien, Siege und Siegquote der gefilterten Zeilen, in der Schlachtfeld-Spalte
local function battlegroundFooter(columns, records)
  local cells = {}
  for index = 1, #columns do cells[index] = "" end
  local wins, decided = 0, 0
  for _, record in ipairs(records) do
    if record.result ~= "unknown" then decided = decided + 1 end
    if record.result == "win" then wins = wins + 1 end
  end
  cells[2] = string.format(L.HISTORY_BG_FOOTER, #records, wins, decided > 0 and math.floor(wins * 100 / decided + 0.5) or 0)
  return cells
end

local BATTLEGROUND_SUMMARY_COLUMNS = {
  { header = "HISTORY_BG_MAP", width = 200, align = LEFT, value = function(r) return r.map end },
  { header = "HISTORY_BG_MATCHES", width = 80, value = function(r) return r.matches end },
  { header = "HISTORY_BG_WIN_RATE", width = 90, value = function(r)
    return r.winRate and string.format("%d%%", math.floor(r.winRate * 100 + 0.5)) or "-"
  end, sort = function(r) return r.winRate end },
  { header = "HISTORY_BG_STREAK", width = 80, value = function(r)
    if r.streak == 0 then return "-" end
    return (r.streak > 0 and ns.Theme.Hex("good") or ns.Theme.Hex("bad")) .. string.format("%+d", r.streak) .. "|r"
  end, sort = function(r) return r.streak end },
  { header = "HISTORY_BG_HONOR_PER_HOUR", width = 90, value = function(r)
    return r.honorPerHour and Format.Number(r.honorPerHour) or "-"
  end, sort = function(r) return r.honorPerHour end },
  { header = "HISTORY_REPUTATION", width = 70, value = function(r)
    return r.rep > 0 and Format.Number(r.rep) or "-"
  end, sort = function(r) return r.rep end },
}

-- Summenzeile der Bilanz: Zahl der Schlachtfelder in der ersten Spalte
local function summaryFooter(columns, records, count)
  local cells = {}
  for index = 1, #columns do cells[index] = "" end
  cells[1] = string.format(L.HISTORY_COUNT, count or #records)
  return cells
end

ns.BattlegroundTables = {
  COLUMNS = BATTLEGROUND_COLUMNS,
  SUMMARY_COLUMNS = BATTLEGROUND_SUMMARY_COLUMNS,
  Records = battlegroundRecords,
  WinRateTiles = winRateTiles,
  Summaries = function(characterKey) return ns.BattlegroundHistory.Summaries(characterKey) end,
  Footer = battlegroundFooter,
  SummaryFooter = summaryFooter,
}
