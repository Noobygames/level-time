-- Shaman Time Forever (allein neben Level Time) in WoW Forever: fertiges Schamanen-Set (Schild und Waffen-Verzauberung
-- fehlen, Freizaubern, Mahlstrom-Stapel mit Kranz), /stf öffnet das eigene Fenster, eigene Datenbank, Schmuck standardmäßig an.
local alerts, rules, stack = shamanTime.AuraAlerts, shamanTime.AuraRules, shamanTime.StackAuras
local state = wow.state

state.spellNames[324], state.spellNames[408510] = "Blitzschlagschild", "Wasserschild"
state.spellNames[408505], state.spellNames[16246], state.spellNames[8232] = "Waffe des Mahlstroms", "Freizaubern", "Windzorn"
state.knownSpells = { [324] = true, [8232] = true }
wow.login({ class = "SHAMAN" })
local function tick() wow.advance(1) wow.update(1) end
tick()

local function entry(id)
  for _, e in ipairs(alerts.State().rules) do
    if e.id == id then return e end
  end
end

-- Satz: Schilde, Verzauberung, Procs, Mahlstrom
local ids = {}
for _, rule in ipairs(rules.ForPlayer()) do ids[#ids + 1] = rule.id end
expect("Regeln des Sets", table.concat(ids, ","),
  "shamanShield,maelstrom,clearcasting,shamanImbue,elementalMastery,naturesSwiftness,shamanisticRage,bloodlust,ankh")
expect("eigener Name", shamanTime.DISPLAY_NAME, "Shaman Time Forever")
expectTrue("Regelname aus eigenen Texten", shamanTime.L.STF_RULE_SHIELD ~= "STF_RULE_SHIELD")

-- ruhige Voreinstellung: nur Mahlstrom und Freizaubern leuchten, nur Mahlstrom spielt einen Ton, der Rest nur Symbol
local byId = {}
for _, rule in ipairs(rules.ForPlayer()) do byId[rule.id] = rule end
for _, id in ipairs({ "shamanShield", "shamanImbue", "elementalMastery", "naturesSwiftness", "shamanisticRage", "bloodlust" }) do
  expect("ruhig: " .. id .. " ohne Leuchten/Rand/Ton",
    rules.GlowOn(byId[id]) or rules.EdgeOn(byId[id]) or rules.SoundOn(byId[id]), false)
end
expect("Freizaubern leuchtet ohne Ton", rules.GlowOn(byId.clearcasting) and not rules.SoundOn(byId.clearcasting), true)
expect("Mahlstrom leuchtet mit Ton", rules.GlowOn(byId.maelstrom) and rules.SoundOn(byId.maelstrom), true)
expect("Abklingzeit-Leiste: feste Plätze (V2)", shamanTime.db.cdOnlyActive, false)

-- Schild fehlt: Alarm; Wasserschild (Forever) löst ihn
expect("Schild fehlt: aktiv", entry("shamanShield").active, true)
expectTrue("Schild fehlt: Symbol", entry("shamanShield").viewIconShown)
state.buffs = { { name = "Wasserschild", spellId = 408510, icon = 132315, applications = 3 } }
tick()
expect("Wasserschild da: nicht aktiv", entry("shamanShield").active, false)

-- Waffen-Verzauberung fehlt: Alarm, mit Verzauberung nicht
expectTrue("Imbue fehlt: Symbol", entry("shamanImbue").viewIconShown)
state.mainHandEnchant = true
tick()
expectTrue("Imbue da: kein Alarm", not entry("shamanImbue").viewIconShown)

-- Freizaubern (Proc) aktiv, Mahlstrom ab 5 Stapeln mit Kranz
state.buffs[2] = { name = "Freizaubern", spellId = 16246, icon = 3, applications = 1 }
state.buffs[3] = { name = "Waffe des Mahlstroms", spellId = 408505, icon = 1, applications = 4 }
tick()
expect("Freizaubern aktiv", entry("clearcasting").active, true)
expect("4 Stapel: nicht aktiv", entry("maelstrom").active, false)
state.buffs[3].applications = 5
wow.fire("UNIT_AURA", "player")
tick()
expect("5 Stapel: aktiv", entry("maelstrom").active, true)
expect("ein Kranz", #stack.State().auras, 1)
expect("Kranz: Ring", stack.State().auras[1].layout, "Ring")
expect("Kranz: fünf Stufen", stack.State().auras[1].luaLayers, 5)

-- Abklingzeit-Leiste: Schmuck standardmäßig an, Schocks zusammengefasst
expect("Schmuck an", shamanTime.db.cdTrinkets, true)
expect("Schocks zusammengefasst", shamanTime.db.cdGroups.SHAMAN[1][1], 8042)

-- Symbole: Forever kennt Kampfrausch/Heldentum (TBC) und hier das Feuernova-Totem nicht (kein Symbol)
local getSpellTexture = C_Spell.GetSpellTexture
local unknownInClient = { [2825] = true, [32182] = true, [1535] = true, [8498] = true, [8499] = true, [11314] = true,
  [11315] = true }
C_Spell.GetSpellTexture = function(spellId)
  if unknownInClient[spellId] then return nil end
  return getSpellTexture(spellId)
end
expect("Kampfrausch: feste Symbol-Datei statt Fragezeichen", rules.Icon(byId.bloodlust),
  "Interface\\Icons\\Spell_Nature_BloodLust")
expect("Symbol vom Zauber der Regel", rules.Icon(byId.clearcasting), getSpellTexture(16246))
local previewIds = {}
for _, spellId in ipairs(shamanTime.CooldownSpells.ForPlayer(true)) do previewIds[spellId] = true end
expectTrue("Vorschau-Leiste: ungelernter Schock mit Symbol", previewIds[8042])
expectTrue("Vorschau-Leiste: Zauber ohne Symbol im Client fällt weg", not previewIds[1535] and not previewIds[8498])

-- Edit-Modus: Beschriftung ohne Addon-Namen (der Titel nennt ihn), Vorschau ohne ungelernte Regeln
SlashCmdList.SHAMANTIMEFOREVER("edit")
expectTrue("Edit-Modus an", shamanTime.EditMode.IsActive())
local overlayText = shamanTime.EditMode.Overlay("alerts").label:GetText()
expectTrue("Beschriftung: Anzeige-Name", overlayText:find(shamanTime.L.CT_ALERTS_FRAME, 1, true) == 1)
expectTrue("Beschriftung ohne Addon-Namen", not overlayText:find(shamanTime.DISPLAY_NAME, 1, true))
expect("Vorschau: ungelernte Regel (Kampfrausch) bleibt aus", entry("bloodlust").viewIconShown, false)
expect("Vorschau: gelernte Regel sichtbar", entry("clearcasting").viewIconShown, true)
-- Standardlagen: keine Anzeige überlappt eine andere bei Größe 1 (senkrecht, alle mittig übereinander)
local spans = {}
for _, id in ipairs({ "alerts", "stackAuras", "auras", "cooldowns" }) do
  local point, _, x, y = shamanTime.Frames.GetPosition(id)
  local height = shamanTime.Frames.Get(id).frame:GetHeight()
  expect("Standardlage mittig: " .. id, point .. x, "CENTER0")
  expectTrue("Höhe gemessen: " .. id, height >= 32)
  spans[#spans + 1] = { id = id, top = y + height / 2, bottom = y - height / 2 }
end
for index = 2, #spans do
  expectTrue("kein Überlappen: " .. spans[index - 1].id .. " über " .. spans[index].id,
    spans[index - 1].bottom >= spans[index].top + 8)
end
SlashCmdList.SHAMANTIMEFOREVER("edit")
C_Spell.GetSpellTexture = getSpellTexture
-- verschobene Anzeigen behalten ihre Lage
shamanTime.Frames.SetPosition("cooldowns", "CENTER", "CENTER", 0, -120)
expect("gespeicherte Lage bleibt", select(4, shamanTime.Frames.GetPosition("cooldowns")), -120)
shamanTime.Frames.Reset("cooldowns")

-- /stf öffnet das eigene Fenster; Einstellungen in der eigenen Datenbank
SlashCmdList.SHAMANTIMEFOREVER("")
expectTrue("/stf öffnet die Einstellungen", shamanTime.OptionsWindow.panel:IsShown())
expectTrue("Rückfrage Alle zurücksetzen mit eigenem Schlüssel", StaticPopupDialogs[shamanTime.PopupKey("RESET_ALERTS")] ~= nil)
expect("kein fester Rückfrage-Name von Cooldown Time", StaticPopupDialogs.COOLDOWNTIME_RESET_ALERTS, nil)
expectTrue("eigene Datenbank", ShamanTimeForeverDB ~= nil and CooldownTimeDB == nil)
-- Alarm-Schalter eines ungelernten Talents (Schnelligkeit der Natur) ist ausgeblendet und erscheint nach dem Lernen ohne /reload
local function natureToggleHits()
  return #shamanTime.OptionsWindow.Search(shamanTime.L.STF_RULE_NATURES_SWIFTNESS)
end
expect("ungelerntes Talent: kein Schalter", natureToggleHits(), 0)
for spellId in pairs(rules.Ids(byId.naturesSwiftness)) do state.knownSpells[spellId] = true end
shamanTime.ApplySettings()
expect("gelerntes Talent: Schalter da", natureToggleHits(), 1)

expect("Befehl", shamanTime.CT_OPTS.slash[1], "/stf")
expectTrue("ShamanTimeForeverAPI", ShamanTimeForeverAPI == shamanTime)

expect("keine Fehler", #wow.errors, 0)
