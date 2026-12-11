-- Schlachtfeld-Balken (LT-624, LT-647, LT-644, WoW Forever): Start-Countdown als Balken und Blizzards Zahl ausblenden,
-- Einlass dringend (rot, Symbol), Marken-Symbol, Balkenarten einzeln abschaltbar; Gilden-Schlange mit Ton, Filter, Fenster.
local L = addon.L
local Comm = addon.Comm
local Display = battleTime.BattlegroundDisplay
local state = wow.state

state.itemIcons[20558] = 777  -- Marke der Warsongschlucht
wow.login({ name = "Neu", level = 60 })
state.inGuild = true
local played = {}
function PlaySound(id) table.insert(played, id) end

local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
end

addon.Set("bgDisplay", true)
expect("Standard: Balken Einlass an", addon.db.bgBarReady, true)
expect("Standard: Balken Start an", addon.db.bgBarStart, true)
expect("Standard: Blizzards Countdown bleibt", addon.db.bgHideGameStart, false)
expect("Standard: Gilden-Ton aus", addon.db.bgGroupQueueSound, false)

-- Einlass: Marken-Symbol vor dem Namen, unter 10 s rote Zeit mit Warnsymbol
local queue = { status = "confirm", mapName = "Warsongschlucht", expiration = 40 }
state.battlefieldQueues = { queue }
tick(0)
local rows = Display.QueueRows()
expect("Einlass: Marken-Symbol", rows[1].name, "|T777:0|t " .. string.format(L.BG_QUEUE_READY, "Warsongschlucht"))
expect("Einlass: Zeit ohne Warnsymbol", rows[1].waited, "0:40")
queue.expiration = 9
tick(0)
expectTrue("Einlass dringend: Warnsymbol", Display.QueueRows()[1].waited:find("DialogAlertIcon", 1, true) ~= nil)
addon.Set("bgBarReady", false)
tick(0)
expect("Balken Einlass aus", #Display.QueueRows(), 0)
addon.Set("bgBarReady", true)

-- Gilden-Schlange: Ton nur bei Beitritt in meine Schlange
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 1000, estimated = 0 } }
addon.Set("bgGroupQueueSound", true)
tick(0)
played = {}
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~1~1~1;MAGE;q:alterac:65", "GUILD", "Gildi-Testrealm")
expect("anderes Schlachtfeld: kein Ton", #played, 0)
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~2~1~1~1;MAGE;q:alterac:65,q:warsong:5", "GUILD", "Gildi-Testrealm")
expect("meine Schlange: Ton", #played, 1)
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~3~1~1~1;MAGE;q:alterac:66,q:warsong:6", "GUILD", "Gildi-Testrealm")
expect("schon drin: kein zweiter Ton", #played, 1)

-- Filter und eigenes Fenster
tick(0)
expectTrue("alle Schlachtfelder sichtbar", Display.Text():find(L.BG_NAME_ALTERAC, 1, true) ~= nil)
addon.Set("bgGroupQueueOnlyMine", true)
tick(0)
expect("nur meine: Alterac weg", Display.Text():find(L.BG_NAME_ALTERAC, 1, true), nil)
expectTrue("nur meine: Warsong bleibt", Display.Text():find("Gildi", 1, true) ~= nil)
addon.Set("bgGroupQueueWindow", true)
tick(0)
expect("Fenster: nicht mehr im Hauptfenster", Display.Text():find("Gildi", 1, true), nil)
expectTrue("Fenster: Zeilen dort", battleTime.BattlegroundGroupQueueWindow.Text():find("Gildi", 1, true) ~= nil)
-- Fenster direkt mit der Maus verschiebbar, ohne Edit-Modus; "fixieren" sperrt, gespeichert wie im Edit-Modus
local moves = { count = 0 }
local function drag(id)
  local frame = addon.Frames.Get(id).frame
  frame.StartMoving = function() moves.count = moves.count + 1 end
  frame._scripts.OnDragStart(frame)
  frame._scripts.OnDragStop(frame)
  frame.StartMoving = nil
  return frame
end
for _, id in ipairs({ "battlegroundGroupQueue", "battlegroundmap", "battleground" }) do
  expectTrue("ziehbar: Maus an " .. id, addon.Frames.Get(id).frame:IsMouseEnabled())
  moves.count = 0
  drag(id)
  expect("ziehbar ohne Edit-Modus: " .. id, moves.count, 1)
  expectTrue("Ziehen speichert: " .. id, addon.db.frames[id].point ~= nil)
  wow.runTimers()
end
addon.Set("locked", true)  -- Sperre von Level Time gilt nicht für Battle Time
moves.count = 0
drag("battlegroundGroupQueue")
expect("Level Time fixiert: Battle Time bleibt ziehbar", moves.count, 1)
addon.Set("locked", false)
addon.Set("battleTimeLocked", true)
moves.count = 0
drag("battlegroundGroupQueue")
expect("Battle Time fixiert: nicht ziehbar", moves.count, 0)
addon.Set("battleTimeLocked", false)
-- Loslassen nach dem Ziehen zählt noch als Ziehen (Kopf-Klick der Schlachtfeld-Anzeige klappt dann nicht um)
drag("battleground")
expect("direkt nach dem Ziehen", addon.Frames.IsDragging("battleground"), true)
wow.runTimers()
expect("einen Frame später kein Ziehen mehr", addon.Frames.IsDragging("battleground"), false)
addon.Set("bgGroupQueueWindow", false)
state.battlefieldQueues = {}
tick(0)

-- Start-Countdown als Balken, Blizzards Zahl nur auf Wunsch ausgeblendet
state.instance = { name = "Arathibecken", type = "pvp" }
state.matchState = 2
wow.fire("START_TIMER", 0, 60, 120)
tick(0)
rows = Display.QueueRows()
expect("Startbalken: Name", rows[1].name, L.BG_STATE_PREPARING)
expect("Startbalken: Zeit", rows[1].waited, "1:00")
expectNear("Startbalken: Füllung", rows[1].fill, 1, 0.001)
local begin, pull = { type = 0 }, { type = 3 }
for _, timer in ipairs({ begin, pull }) do timer.SetAlpha = function(self, alpha) self.alpha = alpha end end
TimerTracker = { timerList = { begin, pull } }
battleTime.GameStartTimer.Apply()
expect("Option aus: Alpha unberührt", begin.alpha, nil)
addon.Set("bgHideGameStart", true)
battleTime.GameStartTimer.Apply()
expect("Blizzards Countdown ausgeblendet", begin.alpha, 0)
expect("anderer Zeitgeber unberührt", pull.alpha, nil)
addon.Set("bgHideGameStart", false)
expect("Option aus: wieder sichtbar", begin.alpha, 1)
addon.Set("bgBarStart", false)
tick(0)
expect("Startbalken aus", #Display.QueueRows(), 0)
