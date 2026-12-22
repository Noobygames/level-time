-- Audit-Funde Battle Time (LT-812): Einladungston ohne Balken, ausgeschaltete Gildenschlangen, gemerkter
-- Eroberungsbeginn nur über /reload, Söldner, Ruf über einen Verbindungsabbruch, spät gemeldeter Sieger, Schalter je
-- Schlachtfeld beim Karten-Fenster, Tooltip des Alarms.
local state = wow.state
local L = addon.L
local Status, History = battleTime.BattlegroundStatus, battleTime.BattlegroundHistory
local HORDE, ALLIANCE = 0, 1
local played = 0
PlaySound = function() played = played + 1 end
C_Map = { GetBestMapForUnit = function() return 1459 end }
wow.login({ level = 60 })
addon.Set("bgDisplay", true)
local function tick(s)
  wow.advance(s or 1)
  wow.update(s or 1)
end

-- Einladungston auch ohne Balken
local invite = { status = "confirm", mapName = "Alteractal", expiration = 8 }
addon.Set("bgBarReady", false)
state.battlefieldQueues = { invite }
tick()
expect("Ton ohne Einladungsbalken", played, 1)
state.battlefieldQueues = {}
tick()
addon.Set("bgBarReady", true)

-- Gilde & Freunde aus: keine Zeilen, auch nicht bei eigener Einladung
addon.Set("bgShowGroupQueue", false)
invite.expiration = 60
state.battlefieldQueues = { invite }
tick()
expect("keine Gruppen-Zeilen", #battleTime.BattlegroundGroupQueueLines.Lines(), 0)
state.battlefieldQueues = {}
addon.Set("bgShowGroupQueue", true)
tick()

-- gemerkter Beginn: gilt nach /reload, nicht in der nächsten Partie
local av = { name = "Alteractal", type = "pvp", instanceID = 30 }
local function enter(reload)
  wow.fire("PLAYER_ENTERING_WORLD", false, reload == true)
  tick()
end
state.instance = av
state.matchState = 3
state.areaPois = { [1459] = { { id = 1252, name = "Eisblut-Turm", textureIndex = 10 }, { id = 2, name = "X", textureIndex = 15 } } }
enter()
state.areaPois = { [1459] = { { id = 1377, name = "Eisblut-Turm", textureIndex = 9 }, { id = 2, name = "X", textureIndex = 15 } } }
wow.fire("CHAT_MSG_MONSTER_YELL", "Der Eisblut-Turm wird angegriffen! Allianz")
tick()
tick(30)
enter(true)
expect("nach /reload exakt", Status.Objectives()[1].estimated, nil)
state.instance = nil
enter()
tick(120)
state.instance = av
enter()
expect("neue Partie: nur geschätzt", Status.Objectives()[1].estimated, true)

-- Sieger erst nach dem Ende bekannt
state.areaPois = {}
state.matchState, state.battlefieldWinner = 5, nil
tick(3)
state.battlefieldWinner = ALLIANCE
tick(3)
local list = History.GetAll()
expect("Ergebnis nachgetragen", list[#list].result, "win")

-- Verbindungsabbruch: Ruf und Marken seit dem ersten Betreten
state.reputation, state.itemCounts = { [730] = 1000 }, { [20560] = 10 }
state.matchState, state.battlefieldWinner = 3, nil
enter()
state.reputation, state.itemCounts = { [730] = 1200 }, { [20560] = 12 }
tick(400)
wow.fire("PLAYER_ENTERING_WORLD", true, false)
tick()
state.reputation = { [730] = 1250 }
state.matchState, state.battlefieldWinner = 5, ALLIANCE
tick(3)
list = History.GetAll()
expect("Ruf trotz Abbruch", list[#list].rep, 250)

-- Söldner: Allianz-Spieler kämpft für die Horde
local mercenary = false
UnitIsMercenary = function(unit) return mercenary and unit == "player" end
mercenary = true
state.matchState, state.battlefieldWinner = 3, nil
enter()
state.matchState, state.battlefieldWinner = 5, HORDE
tick(3)
list = History.GetAll()
expect("Söldner: Seite der Partie", list[#list].faction, "Horde")
expect("Söldner: Sieg", list[#list].result, "win")
state.matchState, state.battlefieldWinner = 3, nil
addon.Set("bgAlarm", true)
enter()
state.areaPois = { [1459] = { { id = 5, name = "Hof", textureIndex = 35 } } }  -- Horde hält
tick()
expectTrue("Söldner: Alarm am eigenen Ziel", battleTime.BattlegroundAlarm.Assault("hof", "Alliance"))
mercenary = false

-- Generäle je Schlachtfeld: bedienbar, wenn das Karten-Fenster nur dort an ist
addon.Set("bgDisplay", false)
addon.Set("bgDisplayMap", false)
addon.db.bgPerSelected = "av"
addon.BattlegroundSettings.Set("av", "bgDisplayMap", true)
local toggles
local function noop() end
addon.BattlegroundSettings.AddOptions({ AddSection = noop, AddHint = noop, AddChooser = noop,
  AddToggles = function(built) toggles = built end })
for _, toggle in ipairs(toggles) do
  if toggle.label == "BG_BOSSES_TOGGLE" then expect("Generäle bedienbar", toggle.enabled(addon.db), true) end
end

expect("Tooltip ohne Chatzeile", L.BG_ALARM_TOGGLE_TIP:find("Chatzeile", 1, true), nil)
expect("keine Lua-Fehler", #wow.errors, 0)
