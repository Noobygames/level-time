-- Debug-Log ist nach jedem Login an, auch mit altem Schalter "enabled = false" aus früheren Fassungen; es gibt keinen Ausschalter
LevelTimerDebugLog = { enabled = false, lines = {} }
wow.login()
expect("nach dem Login an", addon.DebugLog.IsEnabled(), true)
expect("alter Schalter entfernt", LevelTimerDebugLog.enabled, nil)
expectTrue("Login-Kopfzeile geschrieben", #LevelTimerDebugLog.lines > 0)
expect("kein SetEnabled mehr", addon.DebugLog.SetEnabled, nil)
SlashCmdList.LEVELTIMER("debug log off")  -- "off" ist kein Befehl mehr: nur der Status
expect("bleibt an", addon.DebugLog.IsEnabled(), true)
addon.Debug("test", "weiter geschrieben")
expectTrue("schreibt weiter", LevelTimerDebugLog.lines[#LevelTimerDebugLog.lines]:find("weiter geschrieben", 1, true))
expect("keine Lua-Fehler", #wow.errors, 0)
