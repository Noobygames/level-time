-- Engine (Cooldown Time Core) um einen Stand zu alt, Basis aktuell: Paladin Time Forever bleibt still und nennt die Engine.
expectTrue("Paladin Time Forever still", rawget(paladinTime, "INERT"))
wow.login({ level = 20, class = "PALADIN" })
wow.runTimers()  -- die Verzögerung nach dem Login
expectTrue("nennt die Engine", table.concat(wow.printed, "\n"):find(
  "Paladin Time Forever:|r disabled: Cooldown Time Core is too old", 1, true))
expect("keine Lua-Fehler", #wow.errors, 0)
