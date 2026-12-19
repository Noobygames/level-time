-- Cooldown Time in WoW Forever: Alarm-Editor (Auswahl, Einstellungen je Alarm, Bedingungen, Schwellen, Klassen-Reset),
-- zusätzliche Schamanen-Alarme und die Waffen-Verzauberung.
local alerts, config, rules = cooldownTime.AuraAlerts, cooldownTime.RuleConfig, cooldownTime.AuraRules
local editor = cooldownTime.AlertEditor
local state = wow.state

local MAELSTROM, BLOODLUST, WINDFURY_WEAPON = 408505, 2825, 8232
state.spellNames[MAELSTROM], state.spellNames[BLOODLUST] = "Waffe des Mahlstroms", "Kampfrausch"
state.knownSpells = { [324] = true, [WINDFURY_WEAPON] = true, [BLOODLUST] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

local function rule(id)
  for _, r in ipairs(rules.ForPlayer()) do
    if r.id == id then return r end
  end
end
local function entry(id)
  for _, e in ipairs(alerts.State().rules) do
    if e.id == id then return e end
  end
end
local function tick() wow.advance(1) wow.update(1) end

-- Auswahl: erster Alarm der Klasse, danach die gewählte Id
expect("Auswahl: erster Alarm", editor.Selected().id, "shamanShield")
editor.Select("maelstrom")
expect("Auswahl: Waffe des Mahlstroms", editor.Selected().id, "maelstrom")
editor.Select("gibtsnicht")
expect("Auswahl unbekannt: erster Alarm", editor.Selected().id, "shamanShield")

-- neue Schamanen-Alarme sind da; Buff-Alarme starten ohne Ton, mit Restzeit-Text
for _, id in ipairs({ "shamanImbue", "elementalMastery", "naturesSwiftness", "shamanisticRage", "bloodlust" }) do
  expectTrue("Alarm " .. id, rule(id) ~= nil)
end
expectTrue("Buff-Alarm ohne Ton", cooldownTime.db.noSound.bloodlust)
expect("Buff-Alarm: Restzeit-Text", config.Get(rule("bloodlust"), "text"), "time")

-- Waffen-Verzauberung: Waffe ohne Verzauberung warnt, mit Verzauberung nicht, ohne Waffe nicht
expectTrue("Imbue fehlt: Symbol", entry("shamanImbue").viewIconShown)
state.mainHandEnchant = true
tick()
expectTrue("Imbue da: kein Alarm", not entry("shamanImbue").viewIconShown)
state.mainHandEnchant = false
state.equippedIds = {}
tick()
expectTrue("keine Waffe: kein Alarm", not entry("shamanImbue").viewIconShown)
state.equippedIds = nil
tick()
expectTrue("wieder Waffe ohne Verzauberung: Alarm", entry("shamanImbue").viewIconShown)
-- Imbue-Alarm gehorcht den Bedingungen
config.Set(rule("shamanImbue"), "cond", "nocombat")
state.inCombat = true
tick()
expectTrue("nocombat: im Kampf kein Imbue-Alarm", not entry("shamanImbue").viewIconShown)
state.inCombat = false
tick()
expectTrue("nocombat: danach wieder", entry("shamanImbue").viewIconShown)
config.Set(rule("shamanImbue"), "cond", "any")

-- Schwelle: Waffe des Mahlstroms ab 3 statt 5 Stapeln
local maelstrom = rule("maelstrom")
state.buffs = { { name = "Waffe des Mahlstroms", spellId = MAELSTROM, icon = 1, applications = 3,
  duration = 30, expirationTime = GetTime() + 20 } }
wow.fire("UNIT_AURA", "player")
tick()
expectTrue("3 Stapel: unter der Schwelle 5", not entry("maelstrom").viewIconShown)
config.Set(maelstrom, "stacks", 3)
tick()
expectTrue("Schwelle 3: Alarm", entry("maelstrom").viewIconShown)
expect("Schwelle gespeichert", cooldownTime.db.ruleCfg.maelstrom.stacks, 3)
config.Set(maelstrom, "stacks", 5)
expect("Standardwert löscht den Eintrag", cooldownTime.db.ruleCfg.maelstrom, nil)

-- Restzeit unter N Sekunden (nur lesbar): 20 s übrig
config.Set(maelstrom, "stacks", 1)
config.Set(maelstrom, "remaining", 10)
tick()
expectTrue("20 s übrig, Schwelle 10 s: kein Alarm", not entry("maelstrom").viewIconShown)
config.Set(maelstrom, "remaining", 30)
tick()
expectTrue("20 s übrig, Schwelle 30 s: Alarm", entry("maelstrom").viewIconShown)

-- Bedingungen: Ziel, Gruppe
config.Set(maelstrom, "remaining", 0)
config.Set(maelstrom, "cond", "target")
tick()
expectTrue("nur mit Ziel: ohne Ziel kein Alarm", not entry("maelstrom").viewIconShown)
state.units.target = { name = "Wolf" }
tick()
expectTrue("nur mit Ziel: mit Ziel Alarm", entry("maelstrom").viewIconShown)
config.Set(maelstrom, "cond", "group")
state.inGroup = false
tick()
expectTrue("nur in Gruppe: allein kein Alarm", not entry("maelstrom").viewIconShown)
state.inGroup = true
tick()
expectTrue("nur in Gruppe: in Gruppe Alarm", entry("maelstrom").viewIconShown)
config.Set(maelstrom, "cond", "combat")
tick()
expectTrue("nur im Kampf: außerhalb kein Alarm", not entry("maelstrom").viewIconShown)
state.inCombat = true
tick()
expectTrue("nur im Kampf: im Kampf Alarm", entry("maelstrom").viewIconShown)
state.inCombat, state.inGroup, state.units.target = false, false, nil
config.Set(maelstrom, "cond", "any")

-- Leuchtart und Farbe: kein Rand, andere Farbe
config.Set(maelstrom, "glow", "pulse")
tick()
expectTrue("Leuchtart Pulsieren: Symbol da, Rand aus", entry("maelstrom").viewIconShown and not entry("maelstrom").viewEdgeShown)
expectTrue("Pulsieren aktiv", rules.GlowOn(maelstrom))
config.Set(maelstrom, "glow", "none")
expectTrue("Leuchtart keins: kein Pulsieren", not rules.GlowOn(maelstrom))
config.Set(maelstrom, "color", "blue")
expect("Farbe Blau", config.Color(maelstrom)[3], 1)
config.Set(maelstrom, "color", nil)
expect("Farbe zurück auf die der Regel", config.Color(maelstrom), maelstrom.color)

-- Text: Restzeit und Stapel
expect("Text: Standard Stapel", config.Get(maelstrom, "text"), "stacks")
expect("Text Zeit 75 s", cooldownTime.AlertConditions.FormatTime(75), "1:15")
expect("Text Zeit 4,5 s", cooldownTime.AlertConditions.FormatTime(4.5), "4.5")
expect("Text Zeit 30 s", cooldownTime.AlertConditions.FormatTime(30), "30")

-- Ton je Alarm: eigene Datei, aus, zurück auf allgemein
config.Set(maelstrom, "sound", 567478)
expect("Ton je Alarm", config.SoundFile(maelstrom), 567478)
config.Set(maelstrom, "sound", nil)
expect("Ton allgemein", config.SoundFile(maelstrom), cooldownTime.AlertEffects.SoundFile())

-- Sperre (Kampf, Forever): Blizzards Knopf folgt der Bedingung; mit Restzeit-Schwelle bleibt er im Kampf aus
local bloodlust = rule("bloodlust")
local function holder() return entry("bloodlust").holderShown end
expectTrue("Container gebaut", entry("bloodlust").container)
state.aurasSecret, state.combatLockdown, state.inCombat = true, true, true
tick()
expectTrue("gesperrt: Knopf da", holder())
config.Set(bloodlust, "cond", "nocombat")
tick()
expectTrue("gesperrt, nur außerhalb: Knopf aus", not holder())
config.Set(bloodlust, "cond", "combat")
tick()
expectTrue("gesperrt, nur im Kampf: Knopf da", holder())
config.Set(bloodlust, "remaining", 10)
tick()
expectTrue("gesperrt mit Restzeit-Schwelle: Knopf aus", not holder())
state.aurasSecret, state.combatLockdown, state.inCombat = false, false, false
config.Reset(bloodlust)
tick()

-- Zurücksetzen: einzeln und alle Alarme der Klasse
config.Set(maelstrom, "stacks", 2)
cooldownTime.db.disabled.maelstrom = true
cooldownTime.db.noSound.bloodlust = nil
config.Reset(maelstrom)
expect("Reset: Schwelle", cooldownTime.db.ruleCfg.maelstrom, nil)
expect("Reset: wieder aktiv", cooldownTime.db.disabled.maelstrom, nil)
config.Set(rule("shamanShield"), "cond", "combat")
config.ResetAll()
expect("ResetAll: Einstellungen leer", next(cooldownTime.db.ruleCfg), nil)
expectTrue("ResetAll: Buff-Alarm wieder ohne Ton", cooldownTime.db.noSound.bloodlust)

-- Alle dynamisch gebauten Texte der Auswahlen gibt es in allen vier Sprachen (Schlüssel als Text = fehlt)
for _, group in ipairs({ { "CT_COND_", config.CONDITIONS }, { "CT_GLOWTYPE_", config.GLOW_TYPES },
  { "CT_TEXTCHOICE_", config.TEXTS }, { "CT_COLOR_", config.COLOR_ORDER } }) do
  for _, value in ipairs(group[2]) do
    expectTrue("Text " .. group[1] .. value:upper(), cooldownTime.L[group[1] .. value:upper()] ~= group[1] .. value:upper())
  end
end
expectTrue("Text Standardfarbe", cooldownTime.L.CT_COLOR_DEFAULT ~= "CT_COLOR_DEFAULT")

-- nicht gelernte Zauber: Alarme gibt es nicht (Schamanistische Wut, Elementarbeherrschung), im Editor auch nicht
expectTrue("ungelernt: nicht verfügbar", not rules.Available(rule("shamanisticRage")))
expectTrue("gelernt: verfügbar", rules.Available(rule("bloodlust")))
editor.Select("shamanisticRage")
expect("ungelernt nicht wählbar", editor.Selected().id, "shamanShield")
state.buffs = { { name = "Schamanistische Wut", spellId = 30823, icon = 1, applications = 1 } }
wow.fire("UNIT_AURA", "player")
tick()
expectTrue("ungelernt: kein Alarm", not entry("shamanisticRage").viewIconShown)
state.buffs = {}
-- Forever-Variante 425336 macht den Alarm verfügbar
state.knownSpells[425336] = true
state.spellNames[425336] = "Zorn des Scharfsehers"  -- 30823 kennt Forever nicht (kein Name, kein Symbol)
expectTrue("Forever-ID 425336: verfügbar", rules.Available(rule("shamanisticRage")))
expect("Forever-ID: Symbol vom bekannten Zauber", rules.DisplaySpell(rule("shamanisticRage")), 425336)
expect("Forever-ID: Name aus dem Client", rules.DisplayName(rule("shamanisticRage")), "Zorn des Scharfsehers")
state.knownSpells[425336] = nil
expect("unbekannt: Symbol vom ersten Zauber, den der Client kennt", rules.DisplaySpell(rule("shamanisticRage")), 425336)
state.spellNames[425336] = nil
expect("Regel ohne Fähigkeit behält den Regelnamen", rules.DisplayName(rule("maelstrom")), cooldownTime.L.CT_RULE_MAELSTROM)

-- Seite bedienen wie ein Spieler: Auswahl "Nur wenn" über die Liste, Ton über die Liste
SlashCmdList.COOLDOWNTIME("")
local window = cooldownTime.OptionsWindow
local shown
local realOpen = cooldownTime.Dropdown.Open
cooldownTime.Dropdown.Open = function(_, options) shown = options end
window.ShowPage("CT_PAGE_EDITOR")  -- Bausteine sind nur auf ihrer gezeigten Seite sichtbar
local function pick(label, key)
  shown = nil
  local found
  for _, candidate in ipairs(window.Search(cooldownTime.L[label])) do
    if candidate.tipKey == label .. "_TIP" and candidate.left:IsVisible() then found = candidate end
  end
  expectTrue("Eintrag " .. label, found ~= nil)
  found.right._scripts.OnClick(found.right, "LeftButton")
  expectTrue("Liste " .. label .. " geöffnet", shown ~= nil)
  shown.onPick(key)
end
editor.Select("maelstrom")
pick("CT_EDITOR_CONDITION", "combat")
expect("Dropdown Bedingung gespeichert", cooldownTime.db.ruleCfg.maelstrom.cond, "combat")
pick("CT_EDITOR_SOUND", 567478)
expect("Dropdown Ton gespeichert", cooldownTime.db.ruleCfg.maelstrom.sound, 567478)
pick("CT_EDITOR_SOUND", "off")
expectTrue("Dropdown Ton aus", cooldownTime.db.noSound.maelstrom)
expect("Dropdown Ton aus: Datei verworfen", cooldownTime.db.ruleCfg.maelstrom.sound, nil)
pick("CT_EDITOR_ALERT", "bloodlust")
expect("Dropdown Alarmwahl", editor.Selected().id, "bloodlust")
cooldownTime.Dropdown.Open = realOpen

-- Seite im Fenster: Alarm-Editor mit Tooltips, Auswahl zeigt den Alarm
expectTrue("Editor-Seite im Fenster", #cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_EDITOR_REMAINING) > 0)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Vorschau im Editor und Ton-Knopf (Seite offen: Refresh läuft bei jeder Änderung)
-- drückt den sichtbaren Treffer: mehrere Seiten haben einen gleichnamigen Ton-Knopf
local function press(label)
  local found
  for _, candidate in ipairs(window.Search(cooldownTime.L[label])) do
    if candidate.tipKey == label .. "_TIP" and candidate.left:IsVisible() then found = candidate end
  end
  if found then found.left._scripts.OnClick(found.left, "LeftButton") end
  return found ~= nil
end
editor.Select("maelstrom")
window.ShowPage("CT_PAGE_EDITOR")
config.Set(rule("maelstrom"), "stacks", 3)
config.Set(rule("maelstrom"), "color", "red")
config.Set(rule("maelstrom"), "glow", "both")
cooldownTime.ApplySettings()
local kit = editor.PreviewKit()
expectTrue("Vorschau gebaut", kit ~= nil and kit.icon ~= nil)
expectTrue("Vorschau: Symbol sichtbar", kit.icon:IsShown())
expectTrue("Vorschau: Leuchten an", kit.glow:IsShown())
expectTrue("Vorschau: Randprobe", kit.edge ~= nil and kit.edge:IsShown())
expect("Vorschau: Stapel-Text = Schwelle", kit.text:GetText(), "3")
config.Set(rule("maelstrom"), "glow", "none")
cooldownTime.ApplySettings()
expectTrue("Vorschau: Leuchten aus", not kit.glow:IsShown())
expectTrue("Vorschau: Rand aus", not kit.edge:IsShown())
cooldownTime.Dropdown.Open = function(_, options) shown = options end
pick("CT_EDITOR_SOUND", 567478)
cooldownTime.Dropdown.Open = realOpen
local before = #state.soundFiles
expectTrue("Ton-Knopf geklickt", press("CT_SOUND_PLAY"))
expect("Ton-Knopf spielt", #state.soundFiles, before + 1)
expect("Ton-Knopf: gewählte Datei", state.soundFiles[#state.soundFiles], 567478)
expect("keine Lua-Fehler (Vorschau)", #wow.errors, 0)

-- Vorschau: festes Feld rechts, nicht im Scrollinhalt; jede Änderung zeichnet sofort neu (ohne verzögertes Anwenden)
local side = kit.icon:GetParent():GetParent()
expect("Vorschau-Feld: am Fenster, nicht im Scrollinhalt", side:GetParent(), window.panel)
expect("Vorschau-Feld: rechts verankert", side:GetPoint(1), "TOPRIGHT")
expectTrue("Vorschau-Feld sichtbar auf der Editor-Seite", side:IsVisible())
window.ShowPage("CT_PAGE_ALERTS")
expectTrue("Vorschau-Feld verborgen auf anderer Seite", not side:IsVisible())
window.ShowPage("CT_PAGE_EDITOR")
expectTrue("Vorschau-Feld wieder sichtbar", side:IsVisible())
-- Fenster bei geschlossenem Fenster auf die Editor-Seite stellen, dann öffnen: Vorschau-Feld ohne Seitenwechsel da
window.ShowPage("CT_PAGE_ALERTS")
window.panel:Hide()
window.ShowPage("CT_PAGE_EDITOR")
expectTrue("Vorschau-Feld bei geschlossenem Fenster verborgen", not side:IsShown())
window.panel:Show()
expectTrue("Vorschau-Feld nach dem ersten Öffnen sichtbar", side:IsVisible())

local function control(label)
  for _, candidate in ipairs(window.Search(cooldownTime.L[label])) do
    if candidate.tipKey == label .. "_TIP" then return candidate end
  end
end
editor.Select("maelstrom")
config.Reset(rule("maelstrom"))
cooldownTime.ApplySettings()
kit = editor.PreviewKit()
-- Regler: Wert ziehen, ohne dass das verzögerte Anwenden lief
local remaining = control("CT_EDITOR_REMAINING")
remaining.left.slider._scripts.OnValueChanged(remaining.left.slider, 10)
expect("Regler: Wert sofort in der Datenbank", cooldownTime.db.ruleCfg.maelstrom.remaining, 10)
config.Set(rule("maelstrom"), "text", "time", true)
local stacks = control("CT_EDITOR_STACKS")
stacks.left.slider._scripts.OnValueChanged(stacks.left.slider, 4)
expect("Stapel-Regler: Wert sofort", cooldownTime.db.ruleCfg.maelstrom.stacks, 4)
expect("Stapel-Alarm: Stapel-Regler sichtbar", stacks.left:IsVisible(), true)
expectTrue("Stapel-Regler: Vorschau neu gezeichnet", editor.PreviewKit().icon:IsShown())
shown = nil
cooldownTime.Dropdown.Open = function(_, options) shown = options end
-- Aussehen ist eingeklappt (Ton bleibt sichtbar); zum Bedienen aufklappen
local look = window.SectionOf("CT_SECTION_EDITOR_LOOK")
expectTrue("Aussehen eingeklappt", look ~= nil and window.IsCollapsed(look))
expect("Aussehen eingeklappt: Text verborgen", control("CT_EDITOR_TEXT").left:IsVisible(), false)
expect("Ton sichtbar", control("CT_EDITOR_SOUND").left:IsVisible(), true)
window.SetCollapsed(look, false)
pick("CT_EDITOR_TEXT", "stacks")
expect("Stapel-Alarm: alle Texte zur Wahl", #shown.entries, #config.TEXTS)
expect("Text-Wahl: Vorschau sofort", kit.text:GetText(), "4")
pick("CT_EDITOR_TEXT", "time")
expect("Text-Wahl Restzeit: Vorschau sofort", kit.text:GetText(), "12")
pick("CT_EDITOR_GLOW", "pulse")
expectTrue("Leuchtart Pulsieren: Rand aus, Leuchten an", kit.glow:IsShown() and not kit.edge:IsShown())
pick("CT_EDITOR_GLOW", "both")
expectTrue("Leuchtart beides: Rand an", kit.edge:IsShown())
-- Pulsieren endet nach drei Durchgängen (REPEAT: ein OnLoop je Durchgang), jedes Play beginnt neu
local pulse = kit.glow._animationGroups[1]
local function playPulse() pulse:GetScript("OnPlay")(pulse) pulse:Play() end
local function loops(count) for _ = 1, count do pulse:GetScript("OnLoop")(pulse) end end
playPulse()
loops(2)
expectTrue("Pulsieren läuft noch", pulse:IsPlaying())
loops(1)
expectTrue("Pulsieren endet nach drei Durchgängen", not pulse:IsPlaying())
playPulse()
loops(2)
expectTrue("neues Play zählt von vorn", pulse:IsPlaying())
pick("CT_EDITOR_COLOR", "blue")
expect("Farbwahl blau gespeichert", cooldownTime.db.ruleCfg.maelstrom.color, "blue")
pick("CT_EDITOR_ALERT", "bloodlust")
local other = editor.PreviewKit()
expectTrue("Alarmwechsel: eigener Bausatz sichtbar", other ~= kit and other.icon:IsShown())
expectTrue("Alarmwechsel: alter Bausatz verborgen", not kit.icon:IsShown())
expect("ohne Stapel: Stapel-Regler ausgeblendet", stacks.left:IsVisible(), false)
pick("CT_EDITOR_TEXT", "time")
for _, choice in ipairs(shown.entries) do
  expectTrue("ohne Stapel: keine Stapel-Texte", choice.key ~= "stacks" and choice.key ~= "both")
end
-- Ausgeblendeter Regler (Alarm ohne Stapel) ist kein Suchtreffer; zurück beim Stapel-Alarm wieder da
expect("ausgeblendeter Regler: kein Suchtreffer", control("CT_EDITOR_STACKS"), nil)
pick("CT_EDITOR_ALERT", "maelstrom")
expect("Mahlstrom: Stapel-Regler wieder sichtbar", stacks.left:IsVisible(), true)
cooldownTime.Dropdown.Open = realOpen
expect("keine Lua-Fehler (Vorschau-Feld)", #wow.errors, 0)
