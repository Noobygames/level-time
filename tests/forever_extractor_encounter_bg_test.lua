-- Level Time Data Extractor (LT-708), Schlachtfeld: Rahmenversuch bg, Systemmeldungen, Punkte-Widgets und Ziele nur bei Änderung.
local BossLog = extractor.BossLog
local function count(kind)
  local total = 0
  for _, line in ipairs(LevelTimerBossLog.lines) do
    if line:find('"k":"' .. kind .. '"', 1, true) then total = total + 1 end
  end
  return total
end

wow.login()
wow.state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Rahmenversuch bg", BossLog.Status().ambient, "bg")
wow.fire("CHAT_MSG_BG_SYSTEM_ALLIANCE", "Die Allianz hat den Friedhof erobert!")
expect("Systemmeldung", count("bg_msg"), 1)

wow.state.uiWidgets = { { id = 1, type = 3, left = 500, right = 480 }, { id = 2, type = 0, text = "Zeit 10:00" } }
wow.fire("UPDATE_UI_WIDGET")
wow.fire("UPDATE_UI_WIDGET")
expect("Widgets unverändert nur einmal", count("bg_widgets"), 1)
wow.advance(6)
wow.state.uiWidgets[1].left = 490
wow.fire("UPDATE_UI_WIDGET")
expect("Widgets geändert", count("bg_widgets"), 2)

wow.fire("PVP_MATCH_COMPLETE", 1, 600)
expect("Spielende", count("bg_state"), 1)

-- Kein Pull-Versuch im Schlachtfeld
wow.fire("PLAYER_REGEN_DISABLED")
expect("kein Pull im Schlachtfeld", BossLog.Status().fight, nil)

-- Verlassen beendet den Versuch
wow.state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("Rahmen beendet", BossLog.Status().ambient, nil)
expect("keine Lua-Fehler", #wow.errors, 0)
