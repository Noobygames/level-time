-- /lt debug check in WoW Forever: die Prüfungen und Proben für Läufe, Instanzen, Historie und Fenster (LT-73 bis LT-246)
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local hasLine = Checks.Line

local CHECKS = {
  "LT73.runs.imported", "LT145.lss.export", "LT161.history.tooltips",
  "LT171.history.tabs", "LT172.window.labels", "LT195.report.bossName", "LT200.instance.master", "LT203.loot.value",
  "LT226.runs.live", "LT227.questCheck", "LT230.bossLoot.tooltip",
}

wow.login()
Checks.Run(CHECKS)

-- Proben schreiben nur bei laufendem Log
addon.Runs.Import("kein Lauf")
expectTrue("Import-Probe", hasLine('"event":"runs.import"') ~= nil and hasLine('"length":9') ~= nil)
addon.ShowRunImport()
expectTrue("Import-Fenster-Probe", hasLine('"event":"runs.importOpen"') ~= nil)
wow.levelUp(wow.state.level + 1, 2000)
expectTrue("Prognose beim Levelstart", hasLine('"event":"forecast.levelStart"') ~= nil)
wow.fire("PLAYER_ENTERING_WORLD", false, false)
wow.runTimers()
expect("keine Lua-Fehler bei den Proben", #wow.errors, 0)
