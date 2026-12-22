-- Paladin Time Forever (allein neben Level Time) in WoW Forever: Siegel nur im Kampf, Aura und Segen immer, Rache, Echos und
-- Abrechnung als Stapel-Auren, Zorn der Gerechtigkeit ab Werk aus, Symbol der Könige, /ptf und eigene Datenbank.
local alerts, rules, stack = paladinTime.AuraAlerts, paladinTime.AuraRules, paladinTime.StackAuras
local state = wow.state
state.spellNames[21084], state.spellNames[465] = "Siegel der Rechtschaffenheit", "Aura der Hingabe"
state.spellNames[19740] = "Segen der Macht"
state.spellNames[20050], state.spellNames[1311704], state.spellNames[1326084] = "Rache", "Echo der Rechtschaffenheit", "Abrechnung"
state.spellNames[20216], state.spellNames[437063], state.spellNames[25780] = "Göttliche Gunst", "Lichtinfusion", "Zorn der Gerechtigkeit"
state.knownSpells = { [21084] = true, [465] = true, [19740] = true, [25780] = true, [20271] = true }
wow.login({ class = "PALADIN" })
local function tick() wow.fire("UNIT_AURA", "player") wow.advance(1) wow.update(1) end
tick()

local byId, order = {}, {}
for _, rule in ipairs(rules.ForPlayer()) do byId[rule.id] = rule order[#order + 1] = rule.id end
local function entry(id)
  for _, e in ipairs(alerts.State().rules) do if e.id == id then return e end end
end
expect("Regeln des Sets", table.concat(order, ","), "seal,paladinAura,blessing,righteousFury,vengeance,sealEchoes,reckoning,"
  .. "divineFavor,infusionOfLight,holyShield,redoubt,templarsBulwark,divineShield,divineProtection,symbolOfKings")
expect("eigener Name", paladinTime.DISPLAY_NAME, "Paladin Time Forever")
for _, rule in ipairs(rules.ForPlayer()) do
  expectTrue("Text für " .. rule.id, paladinTime.L[rule.nameKey] ~= rule.nameKey)
end

-- ruhige Voreinstellung
local glowing = { vengeance = true, sealEchoes = true, divineFavor = true, infusionOfLight = true }
for id, rule in pairs(byId) do
  expect("Leuchten: " .. id, rules.GlowOn(rule), glowing[id] or false)
  expect("Ton: " .. id, rules.SoundOn(rule), id == "vengeance")
end
expect("Heiliges Licht leuchtet bei Lichtinfusion", paladinTime.RuleConfig.Get(byId.infusionOfLight, "glowSpell"), 635)

-- fehlt: Aura und Segen immer, Siegel nur im Kampf, Zorn der Gerechtigkeit aus
expectTrue("Aura fehlt", entry("paladinAura").viewIconShown)
expectTrue("Segen fehlt", entry("blessing").viewIconShown)
local function sealShown() return rules.Shown(byId.seal) end
expect("Siegel: außerhalb des Kampfs still", sealShown(), false)
wow.fire("PLAYER_REGEN_DISABLED")
expect("Siegel: im Kampf", sealShown(), true)
wow.fire("PLAYER_REGEN_ENABLED")
expect("Zorn der Gerechtigkeit ab Werk aus", rules.IsEnabled(byId.righteousFury), false)
-- Zurücksetzen stellt genau diese Vorgaben wieder her, die Wahl des Spielers überlebt den nächsten Login
paladinTime.db.disabled.righteousFury = nil
paladinTime.Conditions.Set("alert:seal", "combat", false)
paladinTime.db.showWhen["alert:seal"] = nil
wow.login({ class = "PALADIN" })
expect("eigene Wahl bleibt: Zorn an", rules.IsEnabled(byId.righteousFury), true)
expect("eigene Wahl bleibt: Siegel immer", sealShown(), true)
paladinTime.RuleConfig.ResetAll()
expect("zurückgesetzt: Zorn aus", rules.IsEnabled(byId.righteousFury), false)
expect("zurückgesetzt: Siegel nur im Kampf", sealShown(), false)

state.buffs = { { name = "Aura der Hingabe", spellId = 465, icon = 1, applications = 0 },
  { name = "Segen der Macht", spellId = 19740, icon = 2, applications = 0 } }
tick()
expect("Aura da", entry("paladinAura").active, false)
expect("Segen da", entry("blessing").active, false)

-- Stapel: Rache ab 5, Echos ab 3, Abrechnung ab 4; drei Kränze mit eigener Form
state.buffs[3] = { name = "Rache", spellId = 20050, icon = 3, applications = 4 }
state.buffs[4] = { name = "Echo der Rechtschaffenheit", spellId = 1311704, icon = 4, applications = 3 }
state.buffs[5] = { name = "Abrechnung", spellId = 1326084, icon = 5, applications = 2 }
tick()
expect("4 Rache: nicht aktiv", entry("vengeance").active, false)
expect("3 Echos: aktiv", entry("sealEchoes").active, true)
expect("2 Abrechnung: nicht aktiv", entry("reckoning").active, false)
state.buffs[3].applications = 5
tick()
expect("5 Rache: aktiv", entry("vengeance").active, true)
local layouts, layers = {}, {}
for i, aura in ipairs(stack.State().auras) do layouts[i], layers[i] = aura.layout, aura.luaLayers end
expect("Formen", table.concat(layouts, ","), "Ring,Sides,Top")
expect("gezeigte Stufen", table.concat(layers, ","), "5,3,2")

-- Procs
state.buffs[6] = { name = "Lichtinfusion", spellId = 437063, icon = 6, applications = 0 }
tick()
expect("Lichtinfusion aktiv", entry("infusionOfLight").active, true)

-- Abklingzeiten: Talente erst, wenn gelernt
local function offered(spellId)
  for _, preset in ipairs(paladinTime.CooldownSpells.PresetList()) do if preset.key == spellId then return true end end
  return false
end
expect("Richturteil", offered(20271), true)
expect("Heiliger Schock ungelernt", offered(1311606), false)
state.knownSpells[20929] = true
expect("Heiliger Schock gelernt (Rang 3)", offered(1311606), true)

-- Symbol der Könige nur mit großem Segen
expect("ohne großen Segen kein Hinweis", CooldownTimeCore.CoversItem(21177), false)
state.knownSpells[25898] = true
expect("mit großem Segen", CooldownTimeCore.CoversItem(21177), true)

SlashCmdList.PALADINTIMEFOREVER("")
expectTrue("/ptf öffnet die Einstellungen", paladinTime.OptionsWindow.panel:IsShown())
expectTrue("eigene Datenbank", PaladinTimeForeverDB ~= nil and CooldownTimeDB == nil and ShamanTimeForeverDB == nil)
expect("keine Fehler", #wow.errors, 0)
