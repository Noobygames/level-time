-- Cooldown Time allein in Classic Era (ohne Level Time, ohne Aura-Container): Regeln laufen ohne Sperre über Lua, es
-- entsteht kein Container, die Befehle antworten.
local alerts = cooldownTime.AuraAlerts
local state = wow.state

expectTrue("Level Time nicht geladen", LevelTimerAPI == nil)
state.spellNames[324] = "Blitzschlagschild"
state.knownSpells = { [324] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)
local rules = alerts.State().rules
expect("Schild fehlt: aktiv", rules[1].active, true)
expect("kein Container ohne Blizzard-Unterbau", rules[1].container, false)
expect("kein Container angelegt", #(state.auraContainers or {}), 0)

state.buffs = { { name = "Blitzschlagschild", spellId = 324, applications = 3 } }
wow.advance(1)
wow.update(1)
expect("Schild da: aus", alerts.State().rules[1].active, false)

SlashCmdList.COOLDOWNTIME("list")
SlashCmdList.COOLDOWNTIME("preview")
SlashCmdList.COOLDOWNTIME("help")
SlashCmdList.COOLDOWNTIME("")
expectTrue("Einstellungen öffnen auch in Era", cooldownTime.OptionsWindow.panel:IsShown())
expectTrue("Minimap-Knopf auch in Era", cooldownTime.MinimapButtonFrame:IsShown())
expectTrue("Vorschau läuft", alerts.State().previewing)
expect("keine Fehler", #wow.errors, 0)
