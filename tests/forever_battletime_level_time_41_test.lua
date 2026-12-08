-- Battle Time 4.2 neben Level Time 4.0/4.1 (ohne Marke BATTLETIME_HOST): hängt sich trotzdem ein, keine Warnung.
wow.login()
wow.advance(6)
expect("eingehängt", battleTime.HOSTED, true)
local warned = false
for _, line in ipairs(wow.printed) do
  if tostring(line):find("too old", 1, true) then warned = true end
end
expect("keine Warnung", warned, false)
expect("keine Lua-Fehler", #wow.errors, 0)
