-- Cooldown Time: Minimap-Knopf und Einstellungsfenster (/ct, Schalter je Alarm, Symbolgröße, Ton, Test, Sprache).
local alerts = cooldownTime.AuraAlerts
local state = wow.state

-- Fehlende Texte fallen sonst still auf den Schlüssel zurück
local missing = {}
local index = getmetatable(cooldownTime.L).__index
getmetatable(cooldownTime.L).__index = function(t, key)
  local text = index(t, key)
  if text == key then missing[key] = true end
  return text
end

state.spellNames[324] = "Blitzschlagschild"
state.knownSpells = { [324] = true }
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)

-- Level Time sieht Cooldown Time hier als nicht ladbar: kein Reiter, Cooldown Time öffnet sein eigenes Fenster
for _, entry in ipairs(addon.OptionsWindow.PageKeys()) do
  expect("kein Reiter Cooldown Time in Level Time", entry.tab ~= "OPTIONS_TAB_COOLDOWNTIME", true)
end
expect("nicht gehostet", cooldownTime.hostApi, nil)

local button = cooldownTime.MinimapButtonFrame
expectTrue("Minimap-Knopf da", button ~= nil)
expect("Minimap-Knopf sichtbar", button:IsShown(), true)
expect("Minimap-Winkel Standard", CooldownTimeDB.settings.minimap.angle, 225)

-- /ct ohne Angabe und Klick auf den Knopf öffnen die Einstellungen
SlashCmdList.COOLDOWNTIME("")
local panel = cooldownTime.OptionsWindow.panel
expectTrue("/ct öffnet die Einstellungen", panel:IsShown())
SlashCmdList.COOLDOWNTIME("")
expectTrue("/ct schließt sie wieder", not panel:IsShown())
button._scripts.OnClick(button, "LeftButton")
expectTrue("Klick auf den Knopf öffnet sie", panel:IsShown())

-- Schalter ändern die Datenbank und das Verhalten
local function toggle(label, sectionKey, checked)
  local section = cooldownTime.OptionsWindow.Search(cooldownTime.L[sectionKey])[1]
  for _, entry in ipairs(cooldownTime.OptionsWindow.Search(cooldownTime.L[label])) do
    if entry.y < section.y then  -- erster Schalter unter dem Abschnitt
      entry.left:SetChecked(checked)
      entry.left._scripts.OnClick(entry.left, "LeftButton")
      return true
    end
  end
end
local function rule(id)
  for _, entry in ipairs(alerts.State().rules) do
    if entry.id == id then return entry end
  end
end
expectTrue("Regel Schild aktiv", rule("shamanShield").active)

expectTrue("Schalter Aktiv gefunden", toggle("CT_OPT_ENABLE", "CT_RULE_SHIELD", false))
expectTrue("Regel in disabled", cooldownTime.db.disabled.shamanShield)
wow.advance(1)
wow.update(1)
expect("abgeschaltete Regel meldet nicht", rule("shamanShield").active, false)
toggle("CT_OPT_ENABLE", "CT_RULE_SHIELD", true)
expect("wieder eingeschaltet", cooldownTime.db.disabled.shamanShield, nil)

-- Ton je Regel: aus = kein Ton beim Wechsel auf aktiv
cooldownTime.db.disabled.maelstrom = nil
toggle("CT_OPT_SOUND", "CT_RULE_MAELSTROM", false)
expectTrue("Ton aus gespeichert", cooldownTime.db.noSound.maelstrom)
expect("Ton aus: Regel meldet keinen Ton", cooldownTime.AuraRules.SoundOn(cooldownTime.AuraRules.ForPlayer()[2]), false)
toggle("CT_OPT_SOUND", "CT_RULE_MAELSTROM", true)
expect("Ton wieder an", cooldownTime.AuraRules.SoundOn(cooldownTime.AuraRules.ForPlayer()[2]), true)

-- Leuchten je Regel
toggle("CT_OPT_GLOW", "CT_RULE_MAELSTROM", false)
expectTrue("Leuchten aus gespeichert", cooldownTime.db.noGlow.maelstrom)
expect("Leuchten aus", cooldownTime.AuraRules.GlowOn(cooldownTime.AuraRules.ForPlayer()[2]), false)

-- Symbolgröße und Ton-Wahl (Wahl spielt zur Probe)
cooldownTime.Set("iconSize", 80)
expect("Symbolgröße übernommen", cooldownTime.AlertEffects.IconSize(), 80)
local before = #state.soundFiles
cooldownTime.Set("soundFile", cooldownTime.AlertEffects.SOUNDS[2].file)
expect("Ton-Wahl spielt Probe", #state.soundFiles, before + 1)
expect("Ton-Wahl gespeichert", cooldownTime.AlertEffects.SoundFile(), cooldownTime.AlertEffects.SOUNDS[2].file)

-- Test-Knopf zeigt die Alarme
local function clickPreview()
  for _, entry in ipairs(cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_PREVIEW)) do
    if entry.tipKey == "CT_PREVIEW_TIP" then entry.left._scripts.OnClick(entry.left, "LeftButton") return true end
  end
end
expectTrue("Test-Knopf geklickt", clickPreview())
expectTrue("Test läuft", alerts.IsPreviewing())
clickPreview()
expectTrue("Test beendet", not alerts.IsPreviewing())

-- Minimap-Knopf ausblenden über den Schalter
local entries = cooldownTime.OptionsWindow.Search(cooldownTime.L.CT_SHOW_MINIMAP)
expectTrue("Minimap-Schalter gefunden", #entries > 0)
entries[1].left:SetChecked(false)
entries[1].left._scripts.OnClick(entries[1].left, "LeftButton")
expect("Minimap-Knopf ausgeblendet", button:IsShown(), false)
expect("hide gespeichert", cooldownTime.db.minimap.hide, true)
cooldownTime.SetMinimapHidden(false)
expect("Minimap-Knopf wieder da", button:IsShown(), true)

-- Sprache live
cooldownTime.Set("language", "deDE")
expect("Sprache live", cooldownTime.L.SETTINGS, "Einstellungen")
cooldownTime.Set("language", cooldownTime.AUTO_LANGUAGE)

local names = {}
for key in pairs(missing) do names[#names + 1] = key end
table.sort(names)
expect("keine fehlenden Texte", table.concat(names, ","), "")
expect("keine Fehler", #wow.errors, 0)
