-- /lt debug check in Classic Era (Interface 11509): wie debug_checks, alle Prüfungen ohne Lua-Fehler mit Ergebnis.
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")

wow.login()
Checks.Run(Checks.ALL_CLIENTS)
Checks.CheckLiveLog()
