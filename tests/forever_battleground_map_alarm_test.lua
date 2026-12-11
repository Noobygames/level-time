-- Schlachtfeld-Karte (LT-630, LT-599) und Alarm bei Angriff auf eigene Ziele (LT-602, WoW Forever): Karten-Fenster mit
-- Zielen und Flaggen aus der Kartenpunkt-Schnittstelle, Karte in der Übersicht, Alarm nur bei Angriff des Feindes auf
-- einen Punkt der eigenen Seite, ein Alarm je Angriff (Ansage und Kartensymbol), Einstellungen.
local Map = battleTime.BattlegroundMap
local Hud = battleTime.BattlegroundMapHud
local state = wow.state

local MAP = 1366
C_Map = { GetBestMapForUnit = function() return MAP end }
local played = {}
function PlaySound(id) table.insert(played, id) end
local flags = { { 0.3, 0.6, 132483 }, {} }
function GetNumBattlefieldFlagPositions() return #flags end
C_PvP = C_PvP or {}
C_PvP.GetBattlefieldFlagPosition = function(index) return unpack(flags[index]) end

wow.loadExtractor()  -- Prüfungen LT599/LT630 unten
wow.login({ level = 20 })
state.faction = "Alliance"
state.instance = { name = "Arathibecken", type = "pvp", mapID = 529 }
state.areaPois = { [MAP] = {
  { id = 1, name = "Schmiede", textureIndex = 28, x = 0.5, y = 0.25 },
  { id = 2, name = "Hof", textureIndex = 35, x = 0.2, y = 0.8 },
} }
local function tick(seconds) wow.advance(seconds or 1) wow.update(1) end
wow.fire("PLAYER_ENTERING_WORLD")
tick()

-- Karte als Fenster (aus, solange bgDisplayMap fehlt)
expect("Karte aus: verborgen", Hud.State().shown, false)
addon.Set("bgDisplayMap", true)
tick()
local shown = Hud.State()
expect("Karte an: sichtbar", shown.shown, true)
expect("zwei Ziele gezeichnet", #shown.map.pins, 2)
expectNear("x aus normierter Position", shown.map.pins[1].x, 0.5 * 220, 0.6)
expect("Flagge mit Position gezeichnet, ohne Position nicht (LT-599)", #shown.map.flags, 1)
expectNear("Flagge x", shown.map.flags[1].x, 0.3 * 220, 0.6)
expect("kein Alarm: kein Blinken", shown.map.pins[1].flashing, false)

-- Prüfungen LT599.bg.flag / LT630.bg.map mit echten Frames: die geben gesetzte Anker nicht als Feld zurück (_points
-- führt nur der Stub)
for _, pin in ipairs(Hud.Map().pins) do pin._points = nil end
for _, flag in ipairs(Hud.Map().flags) do flag._points = nil end
SlashCmdList.LEVELTIMER("debug check")
local function checkLine(name)
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find('"name":"' .. name .. '"', 1, true) then return line end
  end
  return ""
end
for _, name in ipairs({ "LT599.bg.flag", "LT630.bg.map" }) do
  expect("Prüfung " .. name .. " ohne Fehler", checkLine(name):match('"error":"([^"]*)"'), nil)
end
expectTrue("LT599: gezeichnete Flagge mit Position", checkLine("LT599.bg.flag"):find('"drawn":[{"x":', 1, true) ~= nil)
expectTrue("LT630: gezeichnete Ziele", checkLine("LT630.bg.map"):find('"name":"Schmiede"', 1, true) ~= nil)

-- Alarm: Ansage "Die Horde hat die Schmiede angegriffen" (Schmiede = Punkt der Allianz)
tick()
wow.fire("CHAT_MSG_BG_SYSTEM_HORDE", "Die Horde hat die Schmiede angegriffen!")
expect("Ansage: ein Alarmton", #played, 1)
-- dasselbe Ereignis als umkämpftes Symbol (Horde greift an: Symbol 29): derselbe Angriff, kein zweiter Alarm
state.areaPois[MAP][1] = { id = 11, name = "Schmiede", textureIndex = 29, x = 0.5, y = 0.25 }
tick()
expect("Kartensymbol: derselbe Angriff, kein zweiter Ton", #played, 1)
local flashing = false
for _, pin in ipairs(Hud.State().map.pins) do
  if pin.name == "Schmiede" and pin.flashing then flashing = true end
end
expect("Symbol blinkt", flashing, true)

-- Forever schreibt manche Namen mit doppeltem Leerzeichen: vereinheitlicht, damit Blinken und Lernen den Punkt finden
state.areaPois[MAP][1] = { id = 11, name = "Die  Schmiede", textureIndex = 29, x = 0.5, y = 0.25 }
tick()
local normalized = false
for _, pin in ipairs(Hud.State().map.pins) do
  if pin.name == "Die Schmiede" then normalized = true end
end
expect("doppeltes Leerzeichen vereinheitlicht", normalized, true)
state.areaPois[MAP][1] = { id = 11, name = "Schmiede", textureIndex = 29, x = 0.5, y = 0.25 }
tick()

-- Angriff auf einen Punkt der Horde (Hof) durch die eigene Seite: kein Alarm
state.areaPois[MAP][2] = { id = 12, name = "Hof", textureIndex = 32, x = 0.2, y = 0.8 }
tick()
expect("eigener Angriff: kein Alarm", #played, 1)

-- Ton aus: Alarm nur noch ohne Ton (nach Ablauf der Entprellung, neuer Angriff auf dieselbe Basis)
addon.Set("bgAlarmSound", false)
tick(20)
state.areaPois[MAP][1] = { id = 13, name = "Schmiede", textureIndex = 28, x = 0.5, y = 0.25 }
tick()
state.areaPois[MAP][1] = { id = 14, name = "Schmiede", textureIndex = 29, x = 0.5, y = 0.25 }
tick()
expect("Ton aus: kein neuer Ton", #played, 1)

-- Alarm aus: nichts
addon.Set("bgAlarm", false)
addon.Set("bgAlarmSound", true)
tick(20)
wow.fire("CHAT_MSG_BG_SYSTEM_HORDE", "Die Horde hat die Schmiede angegriffen!")
expect("Alarm aus: kein Ton", #played, 1)

-- Übersicht: Karte in der Spalte rechts
battleTime.BattlegroundOverview.Show()
expect("Übersicht zeigt die Karte", battleTime.BattlegroundOverview.Map() ~= nil, true)
expect("Übersicht: Ziele auf der Karte", #Map.Shown(battleTime.BattlegroundOverview.Map()).pins, 2)
battleTime.BattlegroundOverview.Hide()

-- Verlassen: Fenster weg
state.instance = nil
tick()
expect("verlassen: Karte verborgen", Hud.State().shown, false)
expect("keine Fehler", #wow.errors, 0)
