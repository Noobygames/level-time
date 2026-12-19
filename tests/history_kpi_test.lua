-- Verlauf V2 (LT-799): Kennzahlen-Leiste, Export im Fensterkopf, Spaltenwahl in der Werkzeugzeile, Säulendiagramm mit Titel.
-- Neue Texte (HISTORY_KPI_*) kommen mit docs/redesign/lt799.locale.json; bis dahin zeigen die Tests den Key.
local Journal = addon.Journal

wow.login({ level = 20, playedSeconds = 600 })
for i = 1, 5 do Journal.AddKill(Journal.PVE, "Gegner " .. i) end
wow.advance(60)
wow.levelUp(21)
wow.advance(90)

SlashCmdList.LEVELTIMER("history")
local HistoryWindow = addon.HistoryWindow

-- Tabelle: Kennzahlen kommen aus der Summenzeile, die erste ist die Hauptzahl
expectTrue("Reiter Kills", wow.click("Kills"))
local kills = wow.shownTable()
local kpis = kills:Kpis()
expect("Kill-Tabelle: eine Kennzahl (Anzahl)", #kpis, 1)
expectTrue("Anzahl steht in der Kennzahl", kpis[1].value:find("5", 1, true) ~= nil)

expectTrue("Reiter Level", wow.click("Level"))
local levels = wow.shownTable()
expectTrue("Level-Tabelle: mehrere Kennzahlen, höchstens fünf", #levels:Kpis() > 1 and #levels:Kpis() <= 5)
expectTrue("Gesamt-Beschriftung ist keine Kennzahl", levels:Kpis()[1].value ~= addon.L.HISTORY_TOTAL)

-- Export im Fensterkopf, unten rechts gibt es ihn in der Historie nicht mehr
LevelTimerExport:Hide()
expectTrue("Export-Knopf im Kopf", wow.click("Export"))
expect("Export-Fenster offen", LevelTimerExport:IsShown(), true)
LevelTimerExport:Hide()

-- Diagramm: Titel, Kennzahlen aus den Säulen (hervorgehobener Wert zuerst, dann Durchschnitt, Höchstwert, Anzahl)
expectTrue("Reiter Graphen", wow.click("Graphen"))
expectTrue("Diagramm", wow.click("Kills je Tag"))
local view
for _, entry in ipairs(HistoryWindow.Entries()) do
  for _, member in ipairs(entry.members) do
    if member.tab == "CHART_KILLS_PER_DAY" then view = member end
  end
end
local chartKpis = view.frame:Kpis()
expectTrue("Diagramm: vier Kennzahlen", #chartKpis == 4)
expect("Diagramm: Hauptzahl ist der aktuelle Wert", chartKpis[1].label, addon.L.HISTORY_KPI_CURRENT)
