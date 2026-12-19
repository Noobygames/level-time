-- Schamanen-Prüfungen laufen von selbst bei ihrem Auslöser (AutoShaman.lua)
local extractor = wow.loadExtractor()
wow.state.class = "SHAMAN"
wow.login()
expectTrue("AutoShaman geladen", extractor.CheckReminders ~= nil)

local function autoLines(name, trigger)
  local found = 0
  for _, line in ipairs(addon.DebugLog.Lines()) do
    if line:find('"name":"' .. name .. '"', 1, true) and line:find('"trigger":"' .. trigger .. '"', 1, true) then
      found = found + 1
    end
  end
  return found
end
local function settle() for _ = 1, 20 do wow.advance(1); wow.runTimers() end end

wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8042)
settle()
expect("Schock -> Gruppen", autoLines("LT725.cooldowns.groups", "shamanShock"), 1)

wow.fire("UNIT_AURA", "player")
settle()
expect("Aura -> Slots", autoLines("LT720.sprites.slots", "shamanAura"), 1)

wow.fire("PLAYER_REGEN_DISABLED")
settle()
expect("Kampfbeginn -> Container", autoLines("LT663.auras.alertContainer", "shamanCombatStart"), 1)

wow.state.combatLockdown = true
wow.fire("ACTIONBAR_PAGE_CHANGED")
wow.state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
settle()
expect("Leiste im Kampf -> Reanker", autoLines("LT754.glow.combatReanchor", "shamanBarPage"), 1)

-- Nicht-Schamane: nichts
wow.state.class = "WARRIOR"
wow.advance(301)
wow.fire("UNIT_AURA", "player")
settle()
expect("Krieger keine Prüfung", autoLines("LT720.sprites.slots", "shamanAura"), 1)
expect("keine Lua-Fehler", #wow.errors, 0)
