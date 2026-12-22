-- LT-661, WoW Forever: im Kampf ist CheckInteractDistance geschützt; die Anzeige nutzt dann die Reichweite des Zaubers
-- mit der größten Reichweite auf den Leisten (ACTION_RANGE_CHECK_UPDATE, sonst C_ActionBar.IsActionInRange).
local TargetRange = addon.TargetRange

for slot = 1, 5 do CreateFrame("CheckButton", "ActionButton" .. slot).action = slot end
wow.state.actions = { { "spell", 133 }, { "spell", 116 }, { "item", 929 }, { "spell", 2050 }, { "spell", 75 } }
wow.state.spellRanges = { [133] = 35, [116] = 30, [2050] = 40, [75] = 41 }
wow.state.helpfulSpells = { [2050] = true }  -- Heilung mit 40 m prüft gegen Gegner nichts: nicht wählen
-- Automatischer Schuss: im Nahkampf "außer Reichweite" (Mindestreichweite), nicht wählen
wow.state.spellMinRanges = { [75] = 8 }

wow.login({ level = 30 })
addon.Set("showTargetRange", true)
wow.state.units.target = { name = "Gegner", dead = false }
wow.state.targetInteractDistance = { [3] = true, [2] = true, [1] = true }
TargetRange.Update()
expect("außerhalb des Kampfs wie bisher", TargetRange.Text(), "0-10 m")
expect("größte Reichweite gewählt", TargetRange.RangeState().slot, 1)
expect("Reichweitenprüfung eingeschaltet", wow.state.rangeChecks[1], true)

wow.state.combatLockdown = true
wow.fire("ACTION_RANGE_CHECK_UPDATE", 1, true, true)
TargetRange.Update()
expectTrue("im Kampf sichtbar", TargetRange.Frame():IsShown())
expect("im Kampf in Reichweite", TargetRange.Text(), "0-35 m")
wow.fire("ACTION_RANGE_CHECK_UPDATE", 1, false, true)
TargetRange.Update()
expect("im Kampf außer Reichweite", TargetRange.Text(), "35+ m")
wow.fire("ACTION_RANGE_CHECK_UPDATE", 2, true, true)
TargetRange.Update()
expect("anderer Platz ändert nichts", TargetRange.Text(), "35+ m")

-- Geheimer Payload oder keine Prüfung: Rückfall auf IsActionInRange, ohne Wert ausgeblendet
wow.fire("ACTION_RANGE_CHECK_UPDATE", 1, wow.SECRET, wow.SECRET)
TargetRange.Update()
expect("geheim, ohne Rückfall: aus", TargetRange.Frame():IsShown(), false)
expectTrue("Debug: geheim gemerkt", TargetRange.RangeState().lastEvent.inRangeSecret)
wow.state.actionInRange = { [1] = true }
TargetRange.Update()
expect("IsActionInRange zuerst", TargetRange.Text(), "0-35 m")
wow.fire("ACTION_RANGE_CHECK_UPDATE", 1, false, true)
TargetRange.Update()
expect("lesbare Abfrage schlägt veraltetes Event", TargetRange.Text(), "0-35 m")
wow.state.actionInRange = { [1] = wow.SECRET }
TargetRange.Update()
expect("geheime Abfrage: Event-Stand", TargetRange.Text(), "35+ m")
wow.fire("PLAYER_TARGET_CHANGED")
expect("neues Ziel, nichts lesbar: aus", TargetRange.Frame():IsShown(), false)
wow.state.combatLockdown = false

-- Anzeige aus: das häufige Reichweiten-Event ist abgemeldet
local function rangeEventRegistered()
  return wow.findFrame(function(f) return f._events.ACTION_RANGE_CHECK_UPDATE ~= nil end) ~= nil
end
expectTrue("Anzeige an: Event angemeldet", rangeEventRegistered())
addon.Set("showTargetRange", false)
expect("Anzeige aus: Event abgemeldet", rangeEventRegistered(), false)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Ohne Ziel platzieren: die Vorschau bleibt stehen
wow.state.combatLockdown = false
wow.state.units.target = nil
expectTrue("Vorschau an", addon.Frames.Preview("targetRange"))
TargetRange.Update()  -- wie der Takt
expectTrue("Vorschau bleibt sichtbar", TargetRange.Frame():IsShown())
wow.runTimers()
expect("Vorschau vorbei: versteckt", TargetRange.Frame():IsShown(), false)
