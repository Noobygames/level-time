-- Engine (Cooldown Time Core) um einen Stand zu alt, Basis aktuell: beide Addons bleiben still und nennen die Engine.
expectTrue("Cooldown Time still", rawget(cooldownTime, "INERT"))
expectTrue("Shaman Time Forever still", rawget(shamanTime, "INERT"))
wow.login({ level = 20, class = "SHAMAN" })
wow.runTimers()  -- die Verzögerung nach dem Login
local printed = table.concat(wow.printed, "\n")
for _, name in ipairs({ "Cooldown Time", "Shaman Time Forever" }) do
  expectTrue(name .. " nennt die Engine", printed:find(name .. ":|r disabled: Cooldown Time Core is too old", 1, true))
end
expect("keine Lua-Fehler", #wow.errors, 0)
