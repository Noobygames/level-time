-- Debug-Proben (LevelTimer_DataExtractor/Debug/DebugProbes.lua) hängen nur bei eingeschaltetem Debug-Log an Events und Aufgaben;
-- ausgeschaltet kosten sie nichts. /lt debug check findet unbekannte Events auch bei ausgeschaltetem Log.
local PROBE_ONLY_EVENT = "UNIT_THREAT_SITUATION_UPDATE"  -- nur die Proben hören darauf

local function registered(event)
  return wow.findFrame(function(frame) return frame._events[event] == true end) ~= nil
end

local function probeTaskRan()
  for _, item in ipairs(addon.Profiler.Results()) do
    if item.key:find("^task DebugProbes%.lua") then return true end
  end
  return false
end

wow.login()
addon.DebugLog.SetEnabled(false)  -- nach Neuinstallation an; hier zuerst der ausgeschaltete Zustand
expect("Log aus: Proben-Event nicht angemeldet", registered(PROBE_ONLY_EVENT), false)
addon.Profiler.SetEnabled(true)
wow.update(61)
expect("Log aus: Proben-Aufgaben laufen nicht", probeTaskRan(), false)

addon.DebugLog.SetEnabled(true)
expect("Log an: angemeldet", registered(PROBE_ONLY_EVENT), true)
wow.update(61)
expect("Log an: Proben-Aufgaben laufen", probeTaskRan(), true)
local before = #addon.DebugLog.Lines()
wow.fire(PROBE_ONLY_EVENT, "player")
expectTrue("Log an: Probe schreibt", #addon.DebugLog.Lines() > before)
-- Roadmap 397: gleiche Bedrohung nur einmal, nur die Bedrohungslage (kein voller Kampf-Schnappschuss)
before = #addon.DebugLog.Lines()
for _ = 1, 5 do wow.fire(PROBE_ONLY_EVENT, "player") end
expect("gleiche Bedrohung: nicht noch einmal", #addon.DebugLog.Lines(), before)
-- CVar-Änderungen: dieselbe fremde Änderung kurz hintereinander nur einmal
before = #addon.DebugLog.Lines()
for _ = 1, 3 do wow.fire("CVAR_UPDATE", "cameraDistanceMaxZoomFactor", "2.6") end
expect("fremde CVar: eine Zeile", #addon.DebugLog.Lines(), before + 1)
expect("eigene Änderung läuft nicht", addon.CVars.IsWriting(), false)

-- LT-597: Systemmeldungen im Schlachtfeld, höchstens 200 je Sitzung, geheimer Text als "<secret>"
before = #addon.DebugLog.Lines()
wow.fire("CHAT_MSG_BG_SYSTEM_HORDE", "Die Allianz-Flagge wurde aufgenommen!")
wow.fire("CHAT_MSG_BG_SYSTEM_NEUTRAL", wow.SECRET)
expect("BG-Meldungen: zwei Zeilen", #addon.DebugLog.Lines(), before + 2)
expectTrue("BG-Meldung im Log", addon.DebugLog.Lines()[before + 1]:find("LT597.bg.messages", 1, true))
expectTrue("geheimer Text als <secret>", addon.DebugLog.Lines()[before + 2]:find("<secret>", 1, true))
for _ = 1, 250 do wow.fire("CHAT_MSG_BG_SYSTEM_ALLIANCE", "Flagge") end
expectTrue("BG-Meldungen gedeckelt", #addon.DebugLog.Lines() - before <= 200 + 1)

-- LT-626: NPC-Rufe nur im Schlachtfeld, mit Sprecher
wow.state.instance = nil
before = #addon.DebugLog.Lines()
wow.fire("CHAT_MSG_MONSTER_YELL", "Außerhalb", "Herold")
expect("Ruf außerhalb des Schlachtfelds: keine Zeile", #addon.DebugLog.Lines(), before)
wow.state.instance = { name = "Alteractal", type = "pvp" }
wow.fire("CHAT_MSG_MONSTER_YELL", "Ihr wagt es?", "Vanndar Sturmlanze")
expect("Ruf im Schlachtfeld: eine Zeile", #addon.DebugLog.Lines(), before + 1)
expectTrue("Sprecher im Log", addon.DebugLog.Lines()[before + 1]:find("Vanndar", 1, true)
  and addon.DebugLog.Lines()[before + 1]:find("LT626.bg.yells", 1, true))
wow.state.instance = nil

-- LT-594: Ziele im Schlachtfeld, nur bei geändertem Symbol oder geänderter Restzeit
C_Map = { GetBestMapForUnit = function() return 1459 end }
wow.state.instance = { name = "Alteractal", type = "pvp" }
wow.state.areaPois = { [1459] = {
  { id = 1, name = "Eisblut-Turm", timed = true, seconds = 0, textureIndex = 10 },
  { id = 2, name = "Stallungen", timed = true, textureIndex = 13 },
} }
before = #addon.DebugLog.Lines()
wow.fire("AREA_POIS_UPDATED")
expect("Ziele: eine Zeile je Ziel", #addon.DebugLog.Lines(), before + 2)
expectTrue("Ziele im Log", addon.DebugLog.Lines()[before + 1]:find("LT594.bg.pois", 1, true))
wow.fire("AREA_POIS_UPDATED")
expect("Ziele unverändert: nichts", #addon.DebugLog.Lines(), before + 2)
wow.state.areaPois[1459][1].textureIndex = 11
wow.fire("AREA_POIS_UPDATED")
expect("Symbol geändert: eine Zeile", #addon.DebugLog.Lines(), before + 3)
wow.state.instance, wow.state.areaPois = nil, nil

addon.DebugLog.SetEnabled(false)
expect("Log wieder aus: abgemeldet", registered(PROBE_ONLY_EVENT), false)
addon.Profiler.Reset()
wow.update(61)
expect("Log wieder aus: Aufgaben still", probeTaskRan(), false)
addon.Profiler.SetEnabled(false)

-- Prüfbefehl bei ausgeschaltetem Log: Kopfzeile mit Proben, danach bleibt alles abgemeldet
SlashCmdList.LEVELTIMER("debug check")
local probeLine
for _, line in ipairs(addon.DebugLog.Lines()) do
  if line:find('"area":"probe"', 1, true) and line:find('"apis"', 1, true) then probeLine = line end
end
expectTrue("Prüfung schreibt die Proben-Zeile", probeLine)
expect("nach der Prüfung abgemeldet", registered(PROBE_ONLY_EVENT), false)
