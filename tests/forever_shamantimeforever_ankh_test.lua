-- Shaman Time Forever: Ankh-Alarm (LT-753). Warnt bei höchstens 2 Ankh (17030) in den Taschen, Zahl im Symbol, nur mit
-- gelernter Reinkarnation (20608); Bestand neu bei BAG_UPDATE_DELAYED, auch im Kampf; Tooltip nur außerhalb des Kampfs.
local alerts, rules = shamanTime.AuraAlerts, shamanTime.AuraRules
local state = wow.state
local ANKH, REINCARNATION = 17030, 20608

state.spellNames[REINCARNATION] = "Reinkarnation"
state.knownSpells = { [REINCARNATION] = true }
state.itemCounts = { [ANKH] = 5 }
wow.login({ class = "SHAMAN" })
local function tick() wow.advance(1) wow.update(1) end
local function bags(count)
  state.itemCounts[ANKH] = count
  wow.fire("BAG_UPDATE_DELAYED")
  tick()
end
local function entry()
  for _, e in ipairs(alerts.State().rules) do
    if e.id == "ankh" then return e end
  end
end
tick()

local rule = rules.FindForPlayer("ankh")
expectTrue("Regel da", rule ~= nil)
expect("Symbol: Ankh statt Reinkarnation", rules.Icon(rule), 133439)
expect("Name: eigener Regelname", rules.DisplayName(rule), shamanTime.L.STF_RULE_ANKH)
expect("ruhig: ohne Leuchten/Rand/Ton", rules.GlowOn(rule) or rules.EdgeOn(rule) or rules.SoundOn(rule), false)

expect("5 Ankh: kein Alarm", entry().active, false)
bags(2)
expect("2 Ankh: Alarm", entry().active, true)
expectTrue("2 Ankh: Symbol", entry().viewIconShown)
expect("2 Ankh: Zahl im Symbol", entry().viewText, "2")
expect("Maus außerhalb des Kampfs an (Tooltip)", entry().mouse, true)
bags(1)
expect("1 Ankh: Zahl", entry().viewText, "1")
bags(0)
expect("0 Ankh: Alarm", entry().active, true)
expect("0 Ankh: Zahl 0", entry().viewText, "0")

-- im Kampf (Auren gesperrt) bleibt der Bestand lesbar, die Maus aus
state.combatLockdown, state.aurasSecret = true, true
bags(3)
expect("Kampf: 3 Ankh kein Alarm", entry().active, false)
bags(1)
expect("Kampf: 1 Ankh Alarm", entry().active, true)
expect("Kampf: Maus aus", entry().mouse, false)
state.combatLockdown, state.aurasSecret = false, false
tick()
expect("nach dem Kampf: Maus an", entry().mouse, true)

-- Schwelle im Editor: 0 = nur ohne Ankh
shamanTime.RuleConfig.Set(rule, "count", 0)
tick()
expect("Schwelle 0: 1 Ankh kein Alarm", entry().active, false)
bags(0)
expect("Schwelle 0: 0 Ankh Alarm", entry().active, true)
expect("Vorschau-Beispiel = Schwelle", shamanTime.AlertConditions.Sample(rule).stacks, 0)
shamanTime.RuleConfig.Reset(rule)

-- Editor: Regler "Warnen ab höchstens" nur beim Ankh-Alarm
SlashCmdList.SHAMANTIMEFOREVER("")
local window, editor = shamanTime.OptionsWindow, shamanTime.AlertEditor
local function visibleHits(label)
  local hits = 0
  for _, candidate in ipairs(window.Search(shamanTime.L[label])) do
    if candidate.tipKey == label .. "_TIP" then hits = hits + 1 end
  end
  return hits
end
editor.Select("ankh")
window.ShowPage("CT_PAGE_EDITOR")
shamanTime.ApplySettings()
expect("Ankh: Regler da", visibleHits("CT_EDITOR_ITEM_COUNT"), 1)
expect("Ankh: keine Restzeit", visibleHits("CT_EDITOR_REMAINING"), 0)
expect("Vorschau: Beispiel-Bestand", editor.PreviewKit().text:GetText(), "2")
editor.Select("shamanShield")
shamanTime.ApplySettings()
expect("Schild: kein Ankh-Regler", visibleHits("CT_EDITOR_ITEM_COUNT"), 0)

-- Layout-Modus: Ankh-Symbol mit Beispiel-Bestand (Schwelle), Maus aus (Anker ziehen)
SlashCmdList.SHAMANTIMEFOREVER("edit")
expectTrue("Edit-Modus: Ankh-Symbol", entry().viewIconShown)
expect("Edit-Modus: Beispiel-Bestand", entry().viewText, "2")
expect("Edit-Modus: Maus aus", entry().mouse, false)
SlashCmdList.SHAMANTIMEFOREVER("edit")

-- ohne Reinkarnation: Regel nicht verfügbar, kein Alarm, nicht im Editor
state.knownSpells = {}
tick()
expect("ohne Reinkarnation: nicht verfügbar", rules.Available(rule), false)
expect("ohne Reinkarnation: kein Alarm", entry().active, false)

-- Level Times Reagenzien-Hinweis: schweigt zum Ankh, solange die STF-Regel warnt (an und verfügbar)
local function ltTracksAnkh()
  for _, reagent in ipairs(addon.Reagents.Tracked()) do
    if reagent.item == ANKH then return true end
  end
  return false
end
expect("ohne Reinkarnation: Level Time kennt kein Ankh", ltTracksAnkh(), false)
state.knownSpells[REINCARNATION] = true
expect("STF-Regel warnt: Level Time schweigt", ltTracksAnkh(), false)
shamanTime.db.disabled.ankh = true
expect("STF-Regel aus: Level Time erinnert", ltTracksAnkh(), true)
shamanTime.db.disabled.ankh = nil

expect("keine Fehler", #wow.errors, 0)
