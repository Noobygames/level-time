-- Battle Time neben einem Level Time ohne Einhänge-Marke (Version 3.x, meldet die Battleground-Einstellungen selbst an):
-- bleibt still (kein Lua-Fehler beim Laden) und meldet einmal nach dem Login, dass Level Time zu alt ist.
expect("keine Lua-Fehler beim Laden", #wow.errors, 0)
expectTrue("Battle Time stillgelegt", battleTime.INERT == true and not rawget(battleTime, "HOSTED"))
wow.login({ level = 20 })
wow.runTimers()
local found = 0
for _, line in ipairs(wow.printed) do
  if line:find("Battle Time:", 1, true) and line:find("too old", 1, true) then found = found + 1 end
end
expect("eine Meldung", found, 1)
expect("keine Lua-Fehler beim Login", #wow.errors, 0)
