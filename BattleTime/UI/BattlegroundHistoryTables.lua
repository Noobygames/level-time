-- Schlachtfeld-Tabellen in der Historie von Level Time (Partien und Bilanz je Schlachtfeld); Spalten und Daten stehen
-- in BattlegroundTables.lua. Registriert sich über HistoryTables.Register hinter Instanzen bzw. Zonen, damit die
-- Reihenfolge der Unterreiter gleich bleibt.
local _, ns = ...
if not ns.HOSTED then return end  -- hängt sich nur in Level Time ein
local HistoryTables = ns.HistoryTables
local Tables = ns.BattlegroundTables

-- Siegquote der meistgespielten Schlachtfelder als Hinweiszeile (die Level-Time-Historie hat keine Kachelleiste)
local function winRateLine(characterKey)
  local parts = {}
  for _, tile in ipairs(Tables.WinRateTiles(characterKey)) do table.insert(parts, tile.map .. ": " .. tile.text) end
  return table.concat(parts, "   |   ")
end

HistoryTables.Register("HISTORY_TAB_BATTLEGROUNDS", HistoryTables.JOURNAL, Tables.COLUMNS, Tables.Records, Tables.Footer,
  winRateLine, nil, nil, "HISTORY_TAB_INSTANCES")
HistoryTables.Register("HISTORY_TAB_BG_SUMMARY", HistoryTables.ANALYSIS, Tables.SUMMARY_COLUMNS,
  ns.BattlegroundHistory.Summaries, HistoryTables.CountCells, nil, nil, nil, "HISTORY_TAB_ZONES")
