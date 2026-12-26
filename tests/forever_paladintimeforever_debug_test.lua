-- Prüfungen LT829.paladin.* laufen von selbst: Spell-IDs nach dem Login, eigene Buffs nach dem Kampf.
local function result(name)
  local found
  for _, line in ipairs(LevelTimerDebugLog.lines) do if line:find('"name":"' .. name .. '"', 1, true) then found = line end end
  expect(name .. " ohne Fehler", found and found:match('"error":"([^"]*)"'), nil)
  return found or ""
end
wow.state.knownSpells = { [20271] = true }
wow.login({ class = "PALADIN" })
wow.advance(11)
wow.runTimers()
expectTrue("Spell-IDs geschrieben", result("LT829.paladin.spells"):find("20271", 1, true) ~= nil)
wow.state.buffs = { { name = "Rache", spellId = 20050, icon = 3, applications = 3 } }
wow.fire("PLAYER_REGEN_ENABLED")
wow.runTimers()
expectTrue("Rache mit 3 Stapeln", result("LT829.paladin.auras"):find('"id":20050', 1, true) ~= nil
  and result("LT829.paladin.auras"):find('"stacks":3', 1, true) ~= nil)
expect("keine Fehler", #wow.errors, 0)
