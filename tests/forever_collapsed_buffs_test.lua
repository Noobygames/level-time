-- LT-349, WoW Forever: Wasserschild hat dort die Spell-ID 408510 (24398/52127 kennt der Client nicht). Der Standard
-- enthält sie, und der alte gespeicherte Standard wird beim Login nachgezogen.
local CollapsedBuffs = addon.CollapsedBuffs
local FOREVER_WATER_SHIELD = 408510

wow.state.spellNames[FOREVER_WATER_SHIELD] = "Wasserschild"
local bar = { expanded = false }
BuffFrame = CreateFrame("Frame", "BuffFrame", UIParent)
BuffFrame.IsExpanded = function() return bar.expanded end
wow.state.buffs = {
  { name = "Wasserschild", spellId = FOREVER_WATER_SHIELD, icon = 132315, applications = 3, duration = 600,
    expirationTime = GetTime() + 540 },
}
LevelTimerDB = { collapsedBuffsList = "324, 24398, 52127, 974" }  -- alter Standard aus einer früheren Version
wow.login()
expect("alter Standard nachgezogen", LevelTimerDB.collapsedBuffsList, "324, 24398, 408510, 52127, 974")
wow.advance(1)
wow.update(1)
expect("Wasserschild eingeklappt sichtbar", CollapsedBuffs.ShownCount(), 1)
expect("Stapel", (CollapsedBuffs.IconTexts(1)), "3")
expect("keine Fehler", #wow.errors, 0)

-- LT-659: im Kampf (Auren gesperrt) zeigt Blizzards Aura-Container die gewählten Buffs; gebaut einmal ohne Sperre
local containers = wow.state.auraContainers or {}
expect("ein Container gebaut", #containers, 1)
local container = containers[1]
local group = container._groups.chosen
expect("Vorlage", container._template, "CustomAuraContainerTemplate")
expect("Einheit", container._unit, "player")
expect("Filter", group.filterString, "HELPFUL")
expectTrue("Forever-Wasserschild im Filter", group.options.candidateFilters.includeSpellIDs[FOREVER_WATER_SHIELD])
expect("höchstens so viele wie Symbole", group.options.maxFrameCount, CollapsedBuffs.MAX_ICONS)
local state = CollapsedBuffs.ContainerState()
expectTrue("ohne Sperre: Halter aus", state.built and not state.holderShown)

-- LT-712: der Halter bleibt gezeigt (Alpha 0), hängt nicht am Anzeigerahmen und wird im Kampf nie gezeigt/versteckt
local holder = container._parent
expectTrue("Halter gezeigt, Alpha 0", holder:IsShown() and holder:GetAlpha() == 0)
expectTrue("Halter nicht am Anzeigerahmen", holder._parent == UIParent)
local visibilityCalls = 0
for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
  holder[method] = function() visibilityCalls = visibilityCalls + 1 end
end
wow.state.aurasSecret = true
wow.state.combatLockdown = true
wow.update(1)
expectTrue("gesperrt: Halter sichtbar", CollapsedBuffs.ContainerState().holderShown)
expect("gesperrt: Alpha 1", holder:GetAlpha(), 1)
expectTrue("gesperrt: Halter weiter gezeigt", holder:IsShown())
expect("gesperrt: eigene Symbole aus", CollapsedBuffs.ShownCount(), 0)
expectTrue("gesperrt: Anzeige sichtbar", CollapsedBuffs.Frame():IsShown())
bar.expanded = true
wow.update(1)
expectTrue("ausgeklappt: Halter aus", not CollapsedBuffs.ContainerState().holderShown)
expect("im Kampf nie Show/Hide am Halter", visibilityCalls, 0)
bar.expanded = false
wow.state.combatLockdown = false

-- Liste geändert: erst nach der Sperre übernommen, kein zweiter Container
addon.Set("collapsedBuffsList", "974")
wow.update(1)
expectTrue("gesperrt: Filter unverändert", group.options.candidateFilters.includeSpellIDs[FOREVER_WATER_SHIELD])
wow.state.aurasSecret = false
wow.update(1)
expectTrue("danach: neuer Filter", group.options.candidateFilters.includeSpellIDs[974]
  and not group.options.candidateFilters.includeSpellIDs[FOREVER_WATER_SHIELD])
expect("weiter ein Container", #containers, 1)
expect("keine Fehler", #wow.errors, 0)

-- Höhere Ränge: der Container filtert nur exakte Spell-IDs. Ränge, die außerhalb des Kampfs über den Namen passen,
-- kommen in den Filter und bleiben gespeichert (auch bei ausgeklappter Leiste gelernt)
wow.state.spellNames[324] = "Blitzschlagschild"
addon.Set("collapsedBuffsList", "324")
bar.expanded = true
wow.state.buffs = { { name = "Blitzschlagschild", spellId = 905, icon = 136051, applications = 3, duration = 600,
  expirationTime = GetTime() + 540 } }
wow.fire("UNIT_AURA", "player")
wow.advance(1)
wow.update(1)
local function filtered(id) return group.options.candidateFilters.includeSpellIDs[id] == true end
expectTrue("Rang 1 im Filter", filtered(324))
expectTrue("gesehener Rang im Filter", filtered(905))
expect("Rang gespeichert", LevelTimerDB.collapsedBuffsLearned[905], "blitzschlagschild")
addon.Set("collapsedBuffsList", "974")
wow.update(1)
expectTrue("nicht mehr gewählt: Rang nicht im Filter", filtered(974) and not filtered(905))
