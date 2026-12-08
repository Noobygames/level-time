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
expectTrue("/bt öffnet den Verlauf von Level Time", history:IsShown())
history:Hide()
SlashCmdList.BATTLETIME("history")
expectTrue("/bt history öffnet ihn ebenso", history:IsShown())

SlashCmdList.BATTLETIME("settings")
expectTrue("/bt settings öffnet die Einstellungen von Level Time", addon.OptionsWindow.panel:IsShown())
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit schaltet den Edit-Modus ein", addon.EditMode.IsActive())
SlashCmdList.BATTLETIME("edit")
expectTrue("/bt edit beendet ihn", not addon.EditMode.IsActive())
SlashCmdList.BATTLETIME("help")
expect("keine Lua-Fehler", #wow.errors, 0)
