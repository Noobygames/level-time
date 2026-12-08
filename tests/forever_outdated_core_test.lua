-- Veraltete Basis (Level Time Core mit zu kleiner API-Nummer): Level Time und Battle Time melden das einmal im Chat
-- und bleiben still, statt bei jeder folgenden Datei mit Lua-Fehlern abzubrechen.
expect("keine Lua-Fehler beim Laden", #wow.errors, 0)
wow.login({ level = 20 })
expect("keine Lua-Fehler beim Login", #wow.errors, 0)
