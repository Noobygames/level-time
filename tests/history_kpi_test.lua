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

-- XP-Quellen (LT-820): sortiert nach dem gezeigten Anteil, nicht nach den absoluten XP
addon.character.levelHistory[10] = { level = 10, seconds = 3600, xp = 7000, counters = { xpKills = 5000 } }
addon.character.levelHistory[20] = { level = 20, xp = 20000, counters = { xpKills = 8000 } }
wow.update(2)
levels:SortBy(22)
local shares = {}
for _, record in ipairs(levels:GetVisibleRecords()) do
  local xpKills = record.counters and record.counters[addon.Stats.XP_KILLS]
  if xpKills and xpKills > 0 then shares[#shares + 1] = xpKills / record.xp end
end
expect("zwei Level mit Kill-XP", #shares, 2)
expectNear("größter Anteil zuerst", shares[1], 5000 / 7000, 0.001)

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

-- LT-820: Durchschnitt der Kills gerundet; Level ohne bekannte Spielzeit zählen nicht in den Durchschnitt
local function chart(tab, label)
  expectTrue("Diagramm " .. label, wow.click(label))
  for _, entry in ipairs(HistoryWindow.Entries()) do
    for _, member in ipairs(entry.members) do
      if member.tab == tab then return member.frame:Kpis() end
    end
  end
end

local DAILY = addon.Daily.GetStats(addon.characterKey)
DAILY[addon.Daily.DayKey(addon.Daily.StartOfDay(time()))] = { kills = 112, seconds = 60 }
wow.update(2)
expect("Durchschnitt Kills je Tag", chart("CHART_KILLS_PER_DAY", "Kills je Tag")[2].value, "4")

addon.character.levelHistory = {
  [18] = { level = 18, seconds = 7200, xp = 20000, counters = {} },
  [19] = { level = 19, xp = 1000, counters = {} },
}
wow.update(2)
local times = chart("CHART_LEVEL_TIME", addon.L.CHART_LEVEL_TIME)
local items = addon.Analysis.TimePerLevel(addon.characterKey)
expect("drei Level", #items, 3)
expect("Durchschnitt ohne unbekannte Level", times[2].value,
  addon.Format.Duration((items[1].value + items[3].value) / 2))
