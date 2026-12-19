-- Cooldown Time mit Level Time (LT-696): Reiter "Cooldown Time" in dessen Einstellungen (dieselben Seiten wie das eigene
-- Fenster), /ct und der Minimap-Knopf öffnen ihn, der eigene Knopf ist zunächst aus; Einstellungen bleiben in CooldownTimeDB.
local LT = addon.L
local TAB = "OPTIONS_TAB_COOLDOWNTIME"

-- Fehlende Texte fallen sonst still auf den Schlüssel zurück
local missing = {}
local index = getmetatable(LT).__index
getmetatable(LT).__index = function(t, key)
  local text = index(t, key)
  if text == key then missing[key] = true end
  return text
end

wow.login()
wow.advance(1)
wow.update(1)

expectTrue("Cooldown Time kennt den Gastgeber", cooldownTime.hostApi == addon)

-- /ct edit: nur die Anzeigen von Cooldown Time, der Edit-Modus von Level Time bleibt aus
SlashCmdList.COOLDOWNTIME("edit")
expectTrue("/ct edit: eigener Edit-Modus", cooldownTime.EditMode.IsActive() and not addon.EditMode.IsActive())
expectTrue("/ct edit zeigt die Leiste", cooldownTime.EditMode.Overlay("cooldowns"):IsShown())
expectTrue("Level Time ohne Fläche", addon.EditMode.Overlay("main") == nil or not addon.EditMode.Overlay("main"):IsShown())
SlashCmdList.COOLDOWNTIME("edit")
expectTrue("/ct edit beendet ihn", not cooldownTime.EditMode.IsActive())

-- Fußknopf "Layout bearbeiten" von Level Time: auf dem Reiter Cooldown Time dessen Edit-Modus, sonst der von Level Time
local window = addon.OptionsWindow
local footerEdit = addon.OptionsCore.editModeButton
window.panel:Show()
window.ShowPage(TAB)
footerEdit._scripts.OnClick(footerEdit, "LeftButton")
expectTrue("Fußknopf auf dem Reiter: Cooldown Time", cooldownTime.EditMode.IsActive() and not addon.EditMode.IsActive())
expectTrue("Fußknopf schließt das Fenster", not window.panel:IsShown())
cooldownTime.EditMode.Leave()
window.panel:Show()
window.ShowPage(window.PageKeys()[1].tab)
footerEdit._scripts.OnClick(footerEdit, "LeftButton")
expectTrue("Fußknopf auf anderem Reiter: Level Time", addon.EditMode.IsActive() and not cooldownTime.EditMode.IsActive())
expectTrue("Level Time zeigt keine Fläche von Cooldown Time", cooldownTime.EditMode.Overlay("cooldowns") == nil
  or not cooldownTime.EditMode.Overlay("cooldowns"):IsShown())
addon.EditMode.Leave()

-- Reiter nach Battle Time mit den vier Seiten als Unterseiten
local tabs, subs = {}, {}
for _, entry in ipairs(addon.OptionsWindow.PageKeys()) do
  if tabs[#tabs] ~= entry.tab then tabs[#tabs + 1] = entry.tab end
  if entry.tab == TAB and entry.sub then subs[#subs + 1] = entry.sub end
end
local after
for i, tab in ipairs(tabs) do
  if tab == "OPTIONS_TAB_BATTLETIME" then after = tabs[i + 1] end
end
expect("Reiter nach Battle Time", after, TAB)
expect("Unterseiten", table.concat(subs, ","), "CT_PAGE_ALERTS,CT_PAGE_EDITOR,CT_PAGE_BARS,CT_PAGE_AURAS,CT_PAGE_SOUNDS")
expect("Name des Reiters", LT[TAB], "Cooldown Time")
expect("kein eigenes Fenster gebaut", cooldownTime.OptionsWindow, nil)

-- /ct öffnet den Reiter in Level Time, ein zweites /ct schließt ihn
SlashCmdList.COOLDOWNTIME("")
expectTrue("/ct öffnet die Einstellungen von Level Time", addon.OptionsWindow.panel:IsShown())
expect("... auf dem Reiter", (addon.OptionsWindow.CurrentPage()), TAB)
SlashCmdList.COOLDOWNTIME("")
expectTrue("/ct schließt sie wieder", not addon.OptionsWindow.panel:IsShown())
SlashCmdList.COOLDOWNTIME("settings")
expectTrue("/ct settings öffnet sie", addon.OptionsWindow.panel:IsShown())
addon.OptionsWindow.ShowPage("OPTIONS_TAB_MAIN")
SlashCmdList.COOLDOWNTIME("")
expect("/ct springt von einem anderen Reiter hierher", (addon.OptionsWindow.CurrentPage()), TAB)
addon.OptionsWindow.panel:Hide()

-- Minimap-Knopf: gehostet zunächst aus, einschaltbar im Reiter; er öffnet ebenfalls den Reiter
local button = cooldownTime.MinimapButtonFrame
expect("Minimap-Knopf gehostet zunächst aus", button:IsShown(), false)
local entries = addon.OptionsWindow.Search(LT.CT_SHOW_MINIMAP)
expectTrue("Minimap-Schalter im Reiter", #entries > 0)
expect("Schalter steht auf aus", entries[1].left:GetChecked(), false)
entries[1].left:SetChecked(true)
entries[1].left._scripts.OnClick(entries[1].left, "LeftButton")
expect("Knopf erscheint", button:IsShown(), true)
expect("gehostet gemerkt", CooldownTimeDB.settings.minimap.showHosted, true)
expect("hide bleibt unberührt", CooldownTimeDB.settings.minimap.hide, false)
button._scripts.OnClick(button, "LeftButton")
expectTrue("Klick auf den Knopf öffnet den Reiter", addon.OptionsWindow.panel:IsShown())
expect("... und zeigt ihn", (addon.OptionsWindow.CurrentPage()), TAB)
addon.OptionsWindow.panel:Hide()
cooldownTime.SetMinimapHidden(true)
expect("wieder ausgeblendet", button:IsShown(), false)

-- Schalter im Reiter schreiben in CooldownTimeDB, nicht in LevelTimerDB
expectTrue("Leiste an", cooldownTime.db.cdBarShow)
local bar = addon.OptionsWindow.Search(LT.CT_BAR_SHOW)
expectTrue("Schalter der Leiste gefunden", #bar > 0)
expect("Schalter liest die Einstellung von Cooldown Time", bar[1].left:GetChecked(), true)
bar[1].left:SetChecked(false)
bar[1].left._scripts.OnClick(bar[1].left, "LeftButton")
expect("in CooldownTimeDB gespeichert", CooldownTimeDB.settings.cdBarShow, false)
expect("nicht in LevelTimerDB", addon.db.cdBarShow, nil)

-- Regler: Wert aus Cooldown Time, "Standard" aus deren Standardwerten
local slider = wow.findFrame(function(f)
  local label = rawget(f, "label")
  return label and label._text == LT.CT_BAR_SPACING and rawget(f, "slider") ~= nil
end)
expectTrue("Regler gefunden", slider ~= nil)
cooldownTime.db.cdSpacing = 6
addon.OptionsWindow.Refresh(addon.db)
expect("Regler zeigt den Wert von Cooldown Time", slider.valueText._text, "6 px")

-- Auswahl (Wachstumsrichtung) setzt die Einstellung von Cooldown Time
cooldownTime.Set("cdGrow", "left")
addon.OptionsWindow.Refresh(addon.db)
expect("Auswahl übernommen", cooldownTime.db.cdGrow, "left")

-- Zurücksetzen der Seite betrifft die Einstellungen von Cooldown Time
addon.OptionsWindow.ShowPage("CT_PAGE_BARS")
expectTrue("Seite hat Änderungen", addon.OptionsWindow.ResetCount("CT_PAGE_BARS") > 0)
addon.OptionsWindow.ResetPage("CT_PAGE_BARS")
expect("Seite zurückgesetzt: Leiste an", cooldownTime.db.cdBarShow, true)
expect("Seite zurückgesetzt: Richtung", cooldownTime.db.cdGrow, "right")
expect("Seite zurückgesetzt: Abstand", cooldownTime.db.cdSpacing, cooldownTime.SettingDefault("cdSpacing"))

-- Zurücksetzen wendet die Einstellung im Addon an, dem sie gehört (nicht nur im Fenster-Gastgeber Level Time)
local appliedByCooldownTime = 0
local realApply = cooldownTime.ApplySettings
cooldownTime.ApplySettings = function(...) appliedByCooldownTime = appliedByCooldownTime + 1 return realApply(...) end
cooldownTime.Set("cdSpacing", cooldownTime.SettingDefault("cdSpacing") + 5)
appliedByCooldownTime = 0
addon.OptionsWindow.ResetPage("CT_PAGE_BARS")
expectTrue("Zurücksetzen wendet Cooldown Time an", appliedByCooldownTime >= 1)
cooldownTime.ApplySettings = realApply

-- Sprache folgt Level Time
addon.Set("language", "deDE")
expect("Texte von Cooldown Time in der Sprache von Level Time", cooldownTime.L.CT_PAGE_ALERTS, "Alarme")
addon.Set("language", addon.AUTO_LANGUAGE)

local names = {}
for key in pairs(missing) do names[#names + 1] = key end
table.sort(names)
expect("keine fehlenden Texte", table.concat(names, ","), "")
expect("keine Fehler", #wow.errors, 0)

-- Gehostet: eine Einstellung von Cooldown Time frischt Level Times Fenster auf (Auswahlfelder zeigen sonst den alten Wert)
local hostBuilder = addon.OptionsCore.builder
local hostRefreshes = { n = 0 }
local realRefresh = hostBuilder.RefreshIfShown
hostBuilder.RefreshIfShown = function(db) hostRefreshes.n = hostRefreshes.n + 1; return realRefresh(db) end
cooldownTime.Set("cdGrow", cooldownTime.db.cdGrow == "left" and "right" or "left")
expectTrue("Änderung in Cooldown Time frischt Level Times Fenster auf", hostRefreshes.n > 0)
hostBuilder.RefreshIfShown = realRefresh
