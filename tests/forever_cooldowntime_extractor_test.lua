-- Cooldown Time mit Data Extractor in WoW Forever: die Prüfungen LT663.auras.* sehen die Regeln und den Container.
local function hasLine(text)
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find(text, 1, true) then return line end
  end
end

wow.state.spellNames[324] = "Blitzschlagschild"
wow.login({ class = "SHAMAN" })
wow.advance(1)
wow.update(1)
SlashCmdList.LEVELTIMER("debug check")
local secrecy = hasLine('"name":"LT663.auras.alertSecrecy"')
expectTrue("Geheim-Prüfung geschrieben", secrecy ~= nil and secrecy:find("shamanShield", 1, true) ~= nil)
expect("Geheim-Prüfung ohne Fehler", secrecy:match('"error":"([^"]*)"'), nil)
local container = hasLine('"name":"LT663.auras.alertContainer"')
expectTrue("Container-Prüfung zeigt gebaute Container", container ~= nil and container:find('"container":true', 1, true) ~= nil)
expect("Container-Prüfung ohne Fehler", container:match('"error":"([^"]*)"'), nil)
expect("keine Lua-Fehler", #wow.errors, 0)
