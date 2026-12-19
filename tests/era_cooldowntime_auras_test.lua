-- Cooldown Time in Classic Era: Aura-Leiste nur im lesbaren Pfad (kein Aura-Container, keine Sperre).
local auraBar = cooldownTime.AuraBar
local state = wow.state

state.knownSpells = { [10432] = true, [10448] = true }
wow.login({ class = "SHAMAN" })
cooldownTime.Set("abShowMissing", true)  -- Standard aus: fehlende Buffs nur auf Wunsch abgedunkelt
wow.advance(1)
wow.update(1)

expectTrue("kein Aura-Container in Era", CustomAuraContainerGroupDefaultOptions == nil)
local rows = auraBar.State().rows
expect("Schild fehlt: abgedunkeltes Symbol", (rows.buffs.buttons[1].icon:GetVertexColor()) < 1, true)
state.buffs = { { name = "Blitzschlagschild", spellId = 10432, icon = 136048, applications = 1,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
expect("Schild da: Swipe", rows.buffs.buttons[1].cooldown._cdDuration, 600)
state.units.target = { name = "Wolf" }
state.targetDebuffs = { { spellId = 10448, duration = 12, expirationTime = GetTime() + 8, applications = 1 } }
wow.fire("PLAYER_TARGET_CHANGED")
expect("DoT am Ziel", rows.debuffs.buttons[1]:IsShown(), true)
expect("keine Lua-Fehler", #wow.errors, 0)
