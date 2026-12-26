-- Level Time Goals: Debug-Checks für offene Fragen und Goals-Prüfungen laufen mit /lt debug check ohne Lua-Fehler, ohne
-- Ziel und mit einem aktiven Ziel.
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local CHECKS = {
  "300.goals.potionSpells", "297.goals.skills", "307.goals.formats", "303.goals.reputation",
  "432.goals.wheel", "439.goals.escape", "439.goals.moments",
  "LT114.goals.active", "LT97.goals.achievement", "LT117.goals.packs", "LT158.goals.minimapButton",
  "LT166.goals.wheelState", "LT169.goals.firstRun", "LT148.recap.state",
}

wow.login()
Checks.Run(CHECKS)

SlashCmdList.LEVELTIMER("debug log clear")
expect("Log leer vor dem zweiten Durchgang", Checks.Line('"name":"LT114.goals.active"'), nil)
streamGoal.Goals.Create("custom", { text = "Test" }, nil, { points = 5 })
Checks.Run(CHECKS)
