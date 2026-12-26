-- Prüfungen und Proben der Oberflächen-Tasks (ChecksUI.lua): alle ohne Lua-Fehler mit Ergebnis, Hooks schreiben Zeilen.
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local hasLine = Checks.Line

local CHECKS = {
  "LT223.dropdown.state", "LT147.history.textFit", "LT165.window.hints",
  "LT129.tooltip.state", "LT149.tooltip.api",
  "LT219.screenBorders", "LT86.classicPlayerFrame", "LT87.dressUp",
}

wow.login()
Checks.Run(CHECKS)

-- Proben: schreiben nur bei laufendem Log
addon.Alerts.Raise("questComplete", "Testquest", "+10 XP")
expectTrue("Probe Einblendung", hasLine('"event":"ui.alert.raise"') ~= nil)
addon.ToggleOptionsPage("OPTIONS_PAGE_DUNGEON_RUNS")
expectTrue("Probe Rechtsklick-Seite", hasLine('"event":"ui.optionsPage"') ~= nil)
addon.OptionsWindow.ResetPage("OPTIONS_PAGE_ALERT_KINDS")
addon.OptionsWindow.UndoReset("OPTIONS_PAGE_ALERT_KINDS")
expectTrue("Probe Standard/Rückgängig", hasLine('"event":"ui.optionsReset"') ~= nil)
addon.ApplyStatPreset(addon.STAT_PRESETS[1])
expectTrue("Probe Voreinstellung", hasLine('"event":"ui.preset"') ~= nil)
addon.BlizzardHide.SetHidden(addon.BlizzardHide.ENTRIES[1].id, true)
expectTrue("Probe Blizzard ausblenden", hasLine('"event":"ui.blizzardHide"') ~= nil)
wow.fire("PLAYER_REGEN_ENABLED")
expectTrue("Probe nach dem Kampf", hasLine('"event":"ui.blizzardHide.afterCombat"') ~= nil)
addon.Tooltip.ApplyScale(1.5)
expectTrue("Probe Tooltip-Größe", hasLine('"event":"ui.tooltip.scale"') ~= nil)
addon.SetupWizard.Show()
expectTrue("Probe Willkommenskarte", hasLine('"event":"ui.welcome"') ~= nil)
addon.InfoCard.Show()
expectTrue("Probe Infokarte", hasLine('"event":"ui.infoCard"') ~= nil)
expect("keine Lua-Fehler in den Proben", #wow.errors, 0)
