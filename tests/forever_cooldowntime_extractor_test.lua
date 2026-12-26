-- Cooldown Time mit Data Extractor in WoW Forever: die Prüfungen LT663.auras.* sehen die Regeln und den Container.
local hasLine = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua").Line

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

-- LT798.auras.containerStyle: lesbarer Knopf mit Zuschnitt (links/rechts/oben/unten), gesperrter Knopf als "denied"
wow.state.knownSpells = { [10432] = true, [8050] = true }  -- Blitzschlagschild und Flammenschock: je Zeile ein Container
cooldownTime.ApplySettings()
local function barIcon(kind)
  local _, group = next(cooldownTime.AuraBar.State().rows[kind].container._groups)
  return group.button._icon
end
-- Ecken wie im Client: oben links, unten links, oben rechts, unten rechts
barIcon("buffs").GetTexCoord = function() return 0.08, 0.1, 0.08, 0.92, 0.9, 0.1, 0.9, 0.92 end
barIcon("debuffs").GetTexCoord = function() error("denied while tainted and auras are secret") end
LevelTimerDebugLog.lines = {}
SlashCmdList.LEVELTIMER("debug check")
local style = hasLine('"name":"LT798.auras.containerStyle"')
expect("Zuschnitt-Prüfung ohne Fehler", style and style:match('"error":"([^"]*)"'), nil)
expectTrue("Zuschnitt lesbar", style ~= nil and style:find('"crop":"0.08/0.9/0.1/0.92"', 1, true) ~= nil)
expectTrue("gesperrter Knopf gemeldet", style ~= nil and style:find('"denied":true', 1, true) ~= nil)
