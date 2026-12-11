-- Battle Time zusammen mit Level Time (Alles-in-einem): kein zweiter Minimap-Knopf, keine eigenen Fenster; /bt öffnet
-- den Verlauf bzw. die Einstellungen von Level Time.
wow.login({ level = 20 })
expectTrue("Alles-in-einem", battleTime.HOSTED)
expectTrue("kein Minimap-Knopf von Battle Time", battleTime.MinimapButtonFrame == nil and _G.BattleTimeMinimapButton == nil)
expectTrue("keine eigenen Fenster", battleTime.BattlegroundHistoryWindow == nil and _G.BattleTimeHistory == nil
  and _G.BattleTimeOptions == nil)
expectTrue("Befehl /bt", SLASH_BATTLETIME2 == "/bt" and SlashCmdList.BATTLETIME ~= nil)

local history = _G.LevelTimerHistory
expectTrue("Verlauf zu", not history:IsShown())
SlashCmdList.BATTLETIME("")
expectTrue("/bt öffnet die Einstellungen von Level Time", addon.OptionsWindow.panel:IsShown() and not history:IsShown())
addon.OptionsWindow.panel:Hide()
-- Reiter Battle Time: Verlauf-Knopf oben, dann die Abschnitte Fenster, Karte, Rangliste
addon.OptionsWindow.SetSearchText(addon.L.BT_OPEN_HISTORY)
local hit = addon.OptionsWindow.SearchResultRows()[1]
expect("Verlauf-Knopf im Reiter Battle Time", hit.where, addon.L.OPTIONS_TAB_BATTLETIME)
hit.click()
hit.entry.left:GetScript("OnClick")(hit.entry.left)
expectTrue("Knopf öffnet den Verlauf", history:IsShown())
history:Hide()
for _, key in ipairs({ "BT_SECTION_WINDOW", "BT_SECTION_MAP", "BT_SECTION_SCOREBOARD" }) do
  addon.OptionsWindow.SetSearchText(addon.L[key])
  expectTrue("Abschnitt " .. key, #addon.OptionsWindow.SearchResultRows() >= 1)
end
addon.OptionsWindow.SetSearchText("")
SlashCmdList.BATTLETIME("history")
expectTrue("/bt history öffnet ihn ebenso", history:IsShown())

SlashCmdList.BATTLETIME("settings")
expectTrue("/bt settings öffnet die Einstellungen von Level Time", addon.OptionsWindow.panel:IsShown())
local function overlayShown(id)
  local overlay = addon.EditMode.Overlay(id)
  return overlay ~= nil and overlay:IsShown()
end
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit schaltet den Edit-Modus ein", addon.EditMode.IsActive())
expectTrue("/bt edit zeigt Battle Time", overlayShown("battleground"))
expectTrue("/bt edit zeigt nichts von Level Time", not overlayShown("main"))
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit beendet ihn", not addon.EditMode.IsActive())
SlashCmdList.LEVELTIMER("edit")
expectTrue("/lt edit zeigt Level Time", overlayShown("main"))
expectTrue("/lt edit zeigt nichts von Battle Time", not overlayShown("battleground"))
SlashCmdList.BATTLETIME("edit")  -- anderer Besitzer: wechselt
expectTrue("/bt edit wechselt von Level Time", overlayShown("battleground") and not overlayShown("main"))
addon.EditMode.Leave()

-- Sperre je Addon: nur Battle Time gesperrt, Level Time frei (und umgekehrt)
local ltReg
for _, reg in ipairs(addon.Frames.All()) do
  if reg.owner.id == "LevelTimer" and reg.dragWhenUnlocked then ltReg = ltReg or reg end
end
local btReg = addon.Frames.Get("battleground")
expectTrue("Level-Time-Anzeige mit Ziehen gefunden", ltReg ~= nil)
addon.Set("battleTimeLocked", true)
expect("Battle Time gesperrt: Battle Time", addon.Frames.CanDrag(btReg), false)
expect("Battle Time gesperrt: Level Time frei", addon.Frames.CanDrag(ltReg), true)
addon.Set("battleTimeLocked", false)
addon.Set("locked", true)
expect("Level Time gesperrt: Level Time", addon.Frames.CanDrag(ltReg), false)
expect("Level Time gesperrt: Battle Time frei", addon.Frames.CanDrag(btReg), true)
addon.Set("locked", false)
SlashCmdList.BATTLETIME("help")
expect("keine Lua-Fehler", #wow.errors, 0)
