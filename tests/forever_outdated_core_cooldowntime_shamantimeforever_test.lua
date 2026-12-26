-- Basis (Level Time Core) um einen Stand zu alt: Cooldown Time und Shaman Time Forever bleiben still und melden es. Die
-- Engine meldet dann selbst 0, damit auch schon veröffentlichte Addons still bleiben, die nur die Engine-Nummer prüfen.
expect("Engine ohne passende Basis", CooldownTimeCore.API, 0)
expectTrue("Cooldown Time still", rawget(cooldownTime, "INERT"))
expectTrue("Shaman Time Forever still", rawget(shamanTime, "INERT"))
wow.login({ level = 20, class = "SHAMAN" })
wow.runTimers()  -- die Verzögerung nach dem Login
local printed = table.concat(wow.printed, "\n")
for _, name in ipairs({ "Cooldown Time", "Shaman Time Forever" }) do
  expectTrue(name .. " nennt die Basis", printed:find(name .. ":|r disabled: Level Time Core is too old", 1, true))
end
expect("keine Lua-Fehler", #wow.errors, 0)
