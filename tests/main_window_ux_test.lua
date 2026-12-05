-- LT-585: Hauptfenster-Überarbeitung. Alte Einstellungen (Layout "Uhr", gewählte Werte, "nur beim Leveln") ziehen um,
-- Shift+Rechtsklick auf den Reitern setzt den Bereich zurück (mit Rückfrage), die Leiste bricht um, mehrzeilige Stats
-- zeigen standardmäßig nur ihre Summe, der Datentext nennt den Bereich.
LevelTimerDB = {
  schemaVersion = 9,
  windowLayout = "clock",
  compactRows = "ROW_DEATHS,KAPUTT,ROW_XP_RATE",
  showDeaths = false,
  showXpRate = false,
  windowVisibility = "hideAtMaxLevel",
  splitListVisibility = "hideAtMaxLevel",
  profiles = { Schmal = { windowLayout = "xpbar", compactRows = "ROW_GOAL" }, Tabelle = { compactRows = "ROW_GOAL" } },
}
wow.login({ level = 20, playedSeconds = 3600 })
local db = LevelTimerDB
local L = addon.L
local window = LevelTimerFrame
local elements = addon.TimerWindow.Elements()

expect("Schema", db.schemaVersion, 10)
expect("Uhr wird Kompakt", db.windowLayout, "compact")
expect("Uhr: große Zeit", db.bigTime, true)
expect("compactRows entfällt", db.compactRows, nil)
expect("gewählte Stat eingeschaltet", db.showDeaths, true)
expect("Reihenfolge: gewählte zuerst", db.rowOrder, "showDeaths,showXpRate")
expect("Fenster: erste Zeile", addon.TimerWindow.Model().rows[1].key, "ROW_DEATHS")
-- Schmale Layouts zeigen je Stat nur ihre erste Zeile: eine mehrzeilige Stat (Krits) verdrängt die übrigen nicht
addon.Set("showCrits", true)
addon.Set("rowOrder", "showCrits,showDeaths,showXpRate")
addon.ApplySettings()
wow.update(1)
local chosenRows = addon.TimerWindow.Model().rows
expect("schmal: drei Werte", #chosenRows, 3)
expect("schmal: Krits eine Zeile", chosenRows[1].key, "ROW_CRITS")
expect("schmal: dann Tode", chosenRows[2].key, "ROW_DEATHS")
expect("schmal: dann XP/h", chosenRows[3].key, "ROW_XP_RATE")
addon.Set("rowOrder", "showDeaths,showXpRate")
addon.Set("showCrits", false)
addon.ApplySettings()
wow.update(1)
expect("nur beim Leveln wird Höchststufe ausgeblendet", db.windowVisibility, "always")
expect("Höchststufe ausgeblendet", db.windowVisibilityMaxLevel, "hidden")
expect("Split-Liste: wieder immer", db.splitListVisibility, "always")
expect("Split-Liste: auf Höchststufe ausgeblendet", db.splitListVisibilityMaxLevel, "hidden")
expect("Profil schmal: Stat an", db.profiles.Schmal.showGoal, true)
expect("Profil schmal: Reihenfolge", db.profiles.Schmal.rowOrder, "showGoal")
expect("Profil schmal: compactRows weg", db.profiles.Schmal.compactRows, nil)
expect("Profil Tabelle: Zeilen unverändert", db.profiles.Tabelle.showGoal, nil)
expect("Profil Tabelle: compactRows weg", db.profiles.Tabelle.compactRows, nil)
-- Import eines alten Profils zieht ebenfalls um
local imported = addon.Database.SanitizeSettings({ windowLayout = "clock", windowVisibility = "hideAtMaxLevel" })
expect("Import: Uhr", imported.windowLayout, "compact")
expect("Import: Höchststufe", imported.windowVisibilityMaxLevel, "hidden")

-- Reiter: Shift+Rechtsklick setzt den Bereich des Reiters zurück, immer nach Rückfrage
addon.Set("windowLayout", "table")
local levelTab, sessionTab, instanceTab = elements.tabs[1], elements.tabs[2], elements.tabs[3]
local function shiftRightClick(tab)
  wow.state.shiftDown = true
  tab._scripts.OnClick(tab, "RightButton")
  wow.state.shiftDown = false
end
local startedAt = addon.character.currentSession.startedAt
wow.advance(5)
wow.popup = nil
shiftRightClick(sessionTab)
expectTrue("Session-Reiter: Rückfrage", wow.popup ~= nil and wow.popup.name:find("SESSION_RESET", 1, true) ~= nil)
expect("Session-Reiter: noch nichts passiert", addon.character.currentSession.startedAt, startedAt)
StaticPopupDialogs[wow.popup.name].OnAccept(nil, wow.popup.data)
expectTrue("bestätigt: neue Session", addon.character.currentSession.startedAt ~= startedAt)
wow.popup = nil
shiftRightClick(instanceTab)
expect("Instanz-Reiter ohne Lauf: keine Rückfrage", wow.popup, nil)
shiftRightClick(levelTab)
expect("Level-Reiter: Einstellungen", LevelTimerOptions:IsShown(), true)
LevelTimerOptions:Hide()

-- Level-Tooltip nennt nur noch das laufende und zwei abgeschlossene Level
local lines = 0
for _ in addon.TimerWindow.RecentLevelsText():gmatch("\n") do lines = lines + 1 end
expectTrue("Level-Tooltip kurz", lines <= 6)

-- Einzelwerte mehrzeiliger Stats nur mit statDetails; sonst die Summe, Aufteilung im Tooltip
addon.Set("showIncome", true)
addon.Set("showSpending", true)
local function rowKeys()
  addon.TimerWindow.Model():Invalidate()
  wow.update(1.1)
  local keys = {}
  for _, row in ipairs(addon.TimerWindow.Model().rows) do keys[row.key] = true end
  return keys
end
local keys = rowKeys()
expectTrue("Einnahmen: Summe", keys.ROW_INCOME_TOTAL)
expectTrue("Einnahmen: Gold/h bleibt", keys.ROW_GOLD_PER_HOUR)
expect("Einnahmen: keine Einzelzeile", keys.ROW_INCOME_LOOT, nil)
expectTrue("Ausgaben: Summe", keys.ROW_SPENT_TOTAL)
expect("Ausgaben: keine Einzelzeile", keys.ROW_SPENT_REPAIR, nil)
local total
for _, row in ipairs(addon.TimerWindow.Model().rows) do
  if row.key == "ROW_INCOME_TOTAL" then total = row end
end
expectTrue("Tooltip der Summe nennt die Herkunft", addon.WindowElements.RowTip(total):find(L.ROW_INCOME_LOOT, 1, true) ~= nil)
addon.Set("statDetails", true)
keys = rowKeys()
expectTrue("mit Details: Einzelzeile Einnahmen", keys.ROW_INCOME_LOOT)
expectTrue("mit Details: Einzelzeile Ausgaben", keys.ROW_SPENT_REPAIR)
addon.Set("statDetails", false)
addon.Set("showIncome", false)
addon.Set("showSpending", false)

-- Leiste: höchstens 60 % der Bildschirmbreite, der Rest steht in einer weiteren Zeile
addon.Set("windowLayout", "bar")
UIParent:SetWidth(1000000)
addon.ApplySettings()
wow.update(0.3)
local oneLine, oneLineHeight = window:GetWidth(), window:GetHeight()
UIParent:SetWidth(oneLine)  -- 60 % davon: die Leiste muss umbrechen
addon.ApplySettings()
wow.update(0.3)
expectTrue("Leiste: schmaler als ohne Umbruch", window:GetWidth() < oneLine)
expectTrue("Leiste: höher durch den Umbruch", window:GetHeight() > oneLineHeight)
expectTrue("Leiste: höchstens 60 % der Bildschirmbreite", window:GetWidth() <= 0.6 * oneLine + 1)
UIParent:SetWidth(1000000)
addon.Set("windowLayout", "table")

expect("Fehlerfrei", #wow.errors, 0)
