-- Schlachtfeld-Tabellen in der Historie von Level Time (Partien und Bilanz je Schlachtfeld); Spalten und Daten stehen
-- in BattlegroundTables.lua. Registriert sich über HistoryTables.Register hinter Instanzen bzw. Zonen, damit die
-- Reihenfolge der Unterreiter gleich bleibt.
local _, ns = ...
if not ns.HOSTED then return end  -- hängt sich nur in Level Time ein
local HistoryTables = ns.HistoryTables
local Tables = ns.BattlegroundTables

HistoryTables.Register("HISTORY_TAB_BATTLEGROUNDS", HistoryTables.JOURNAL, Tables.COLUMNS, Tables.Records, Tables.Footer,
  nil, nil, nil, "HISTORY_TAB_INSTANCES")
HistoryTables.Register("HISTORY_TAB_BG_SUMMARY", HistoryTables.ANALYSIS, Tables.SUMMARY_COLUMNS,
  ns.BattlegroundHistory.Summaries, HistoryTables.CountCells, nil, nil, nil, "HISTORY_TAB_ZONES")
