-- Basis (Level Time Core) um einen Stand zu alt: Paladin Time Forever bleibt still und nennt die Basis.
expectTrue("Paladin Time Forever still", rawget(paladinTime, "INERT"))
wow.login({ level = 20, class = "PALADIN" })
wow.runTimers()  -- die Verzögerung nach dem Login
expectTrue("nennt die Basis", table.concat(wow.printed, "\n"):find(
  "Paladin Time Forever:|r disabled: Level Time Core is too old", 1, true))
expect("keine Lua-Fehler", #wow.errors, 0)
