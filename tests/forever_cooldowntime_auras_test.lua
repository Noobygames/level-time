-- Cooldown Time in WoW Forever: Aura-Leiste. Lesbarer Pfad (eigene Buffs mit Swipe und Stapeln, "fehlt"-Symbol, DoTs am Ziel
-- ohne Lücken) und Sperre (Blizzard-Container statt Lua-Symbolen, nichts gelesen), Einstellungen ändern das Layout.
local auraBar = cooldownTime.AuraBar
local state = wow.state

local LIGHTNING_SHIELD, FLAME_SHOCK = 10432, 10448
state.knownSpells = { [LIGHTNING_SHIELD] = true, [FLAME_SHOCK] = true, [8050] = true }
wow.login({ class = "SHAMAN" })
expect("Standard: kein fehlt-Symbol", cooldownTime.db.abShowMissing, false)
cooldownTime.db.abShowMissing = true
cooldownTime.ApplySettings()
wow.advance(1)
wow.update(1)

local function row(kind) return auraBar.State().rows[kind] end
local function container(kind)
  for _, frame in ipairs(state.auraContainers or {}) do
    if frame._groups[kind == "buffs" and "abShowBuffs" or "abShowDebuffs"] then return frame end
  end
end

-- ohne Aura: der Schild fehlt (abgedunkelt), Wasserschild nicht gelernt: ein Symbol; keine Debuffs ohne Ziel
expect("Leiste gezeigt", auraBar.State().shown, true)
expect("ein gelernter Buff", #row("buffs").presets, 1)
expect("fehlt-Symbol sichtbar", row("buffs").buttons[1]:IsShown(), true)
expect("fehlt-Symbol abgedunkelt", (row("buffs").buttons[1].icon:GetVertexColor()) < 1, true)
expect("fehlt-Symbol: roter Rand", row("buffs").buttons[1].ring:IsShown(), true)
expect("ohne Ziel kein Debuff-Symbol", row("debuffs").buttons[1]:IsShown(), false)
expectTrue("Registrierung für den Edit-Modus", cooldownTime.Frames.Get("auras") ~= nil)

-- Schild da: Swipe aus Dauer und Ablauf, Stapel
state.buffs = { { name = "Blitzschlagschild", spellId = LIGHTNING_SHIELD, icon = 136048, applications = 3,
  duration = 600, expirationTime = GetTime() + 300 } }
wow.fire("UNIT_AURA", "player")
local shield = row("buffs").buttons[1]
expect("Schild: volle Deckkraft", shield:GetAlpha(), 1)
expect("Swipe aus Aura", shield.cooldown._cdDuration, 600)
expect("Stapel", shield.stacks._text, "3")

-- fehlt-Symbol abschaltbar
state.buffs = {}
cooldownTime.db.abShowMissing = false
cooldownTime.ApplySettings()
expect("ohne Schalter kein fehlt-Symbol", row("buffs").buttons[1]:IsShown(), false)
cooldownTime.db.abShowMissing = true
cooldownTime.ApplySettings()

-- Ziel mit eigenem DoT: nur der Voreingestellte, ohne Lücke
state.units.target = { name = "Wolf" }
state.targetDebuffs = {
  { spellId = 999999, duration = 10, expirationTime = GetTime() + 5, applications = 1 },
  { spellId = FLAME_SHOCK, duration = 12, expirationTime = GetTime() + 8, applications = 1, icon = 135813 },
}
wow.fire("PLAYER_TARGET_CHANGED")
local dot = row("debuffs").buttons[1]
expect("DoT gezeigt", dot:IsShown(), true)
expect("DoT-Swipe", dot.cooldown._cdDuration, 12)
expect("Debuffs liegen rechts neben den Buffs (V2)", dot._points[1][4] > row("buffs").buttons[1]._points[1][4], true)

-- Abschalten der Debuffs
cooldownTime.db.abShowDebuffs = false
cooldownTime.ApplySettings()
expect("Debuffs aus: Symbol weg", dot:IsShown(), false)
cooldownTime.db.abShowDebuffs = true
cooldownTime.ApplySettings()

-- Sperre: Container wurde ohne Sperre gebaut, Lua liest nichts, Blizzard zeichnet
expectTrue("Container für Buffs", container("buffs") ~= nil)
expectTrue("Container für Debuffs", container("debuffs") ~= nil)
expect("Buff-Container auf dem Spieler", container("buffs")._unit, "player")
expect("Debuff-Container auf dem Ziel", container("debuffs")._unit, "target")
expect("Debuff-Filter nur eigene", container("debuffs")._groups.abShowDebuffs.filterString, "HARMFUL|PLAYER")
expectTrue("Filter auf Rang-IDs", container("buffs")._groups.abShowBuffs.options.candidateFilters.includeSpellIDs[324])
expect("ohne Sperre durchsichtig", container("buffs")._parent:GetAlpha(), 0)
expect("Halter bleibt gezeigt (Container hört UNIT_AURA)", container("buffs")._parent:IsShown(), true)
local containerCount = #state.auraContainers
state.combatLockdown, state.aurasSecret = true, true
wow.fire("PLAYER_REGEN_DISABLED")
expect("Sperre: Lua-Symbol verborgen", row("buffs").buttons[1]:IsShown(), false)
expect("Sperre: Debuff-Symbol verborgen", row("debuffs").buttons[1]:IsShown(), false)
expect("Sperre: Buff-Container sichtbar", container("buffs")._parent:GetAlpha(), 1)
expect("Sperre: Debuff-Container sichtbar", container("debuffs")._parent:GetAlpha(), 1)
cooldownTime.ApplySettings()  -- Einstellung im Kampf: kein neuer Container
expect("kein neuer Container im Kampf", #state.auraContainers, containerCount)
-- Buff ändert sich im Kampf (Ladung verbraucht): Container baut neu auf, einmal je Frame
local rebuildsBefore = rawget(container("buffs"), "_rebuilds") or 0
wow.fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 7 } })
wow.fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 7 } })
wow.runTimers()
expect("Kampf: ein Neuaufbau je Frame", (rawget(container("buffs"), "_rebuilds") or 0) - rebuildsBefore, 1)
-- Zielwechsel im Kampf: nur der Container der Debuff-Zeile (Ziel) baut neu auf
local targetBefore = rawget(container("debuffs"), "_rebuilds") or 0
wow.fire("PLAYER_TARGET_CHANGED")
expect("Zielwechsel im Kampf: Debuff-Container baut neu auf", (rawget(container("debuffs"), "_rebuilds") or 0) - targetBefore, 1)
state.combatLockdown, state.aurasSecret = false, false
wow.fire("PLAYER_REGEN_ENABLED")
expect("nach der Sperre wieder Lua-Symbole", row("debuffs").buttons[1]:IsShown(), true)
expect("nach der Sperre Container durchsichtig", container("buffs")._parent:GetAlpha(), 0)

-- Layout: Größe, Abstand, Richtung
cooldownTime.db.abIconSize, cooldownTime.db.abSpacing = 40, 6
cooldownTime.db.abGrow = "down"
cooldownTime.ApplySettings()
expect("Symbolgröße", row("buffs").buttons[1]._width, 40)
expect("senkrecht: eine Spalte", auraBar.State().anchor._width, 40)

-- Vorschau im Edit-Modus: Symbole ohne Zeit, auch ohne Ziel
state.units.target = nil
cooldownTime.Frames.Get("auras").preview(true)
expect("Vorschau: Debuff-Symbol", row("debuffs").buttons[1]:IsShown(), true)
cooldownTime.Frames.Get("auras").preview(false)
expect("keine Lua-Fehler", #wow.errors, 0)
