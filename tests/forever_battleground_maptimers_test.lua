-- Eroberungsbalken auf der Karte (LT-599, WoW Forever): Balken neben umkämpften Zielen auf Weltkarte und Schlachtfeldkarte,
-- nur für die gezeigte Karte des Schlachtfelds, Position aus der normierten Kartenposition, Einstellung bgMapTimers.
local Timers = battleTime.BattlegroundMapTimers
local state = wow.state

local MAP = 1459
C_Map = { GetBestMapForUnit = function() return MAP end }
wow.login({ level = 20 })

local function fakeMap(mapID)
  local map = CreateFrame("Frame")
  local canvas = CreateFrame("Frame")
  canvas:SetSize(1000, 500)
  map.shownMapID = mapID
  map.GetMapID = function(self) return self.shownMapID end
  map.GetCanvas = function() return canvas end
  map:Hide()
  return map
end
WorldMapFrame = fakeMap(MAP)
local function tick() wow.advance(1) wow.update(1) end

state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
state.areaPois = { [MAP] = {
  { id = 1, name = "Turm", textureIndex = 10, x = 0.5, y = 0.25 },
  { id = 2, name = "Bunker", textureIndex = 12, x = 0.2, y = 0.8 },
} }
wow.fire("PLAYER_ENTERING_WORLD")
tick()
table.insert(state.areaPois[MAP], { id = 3, name = "Frostwolf-Turm", textureIndex = 9, x = 0.5, y = 0.25 })
tick()

expect("Karte zu: keine Balken", #Timers.Pins("WorldMapFrame"), 0)
WorldMapFrame:Show()
tick()
local pins = Timers.Pins("WorldMapFrame")
expect("ein Balken je umkämpftem Ziel", #pins, 1)
expect("Name und Zeit", pins[1].text, "Frostwolf-Turm 4:59")
expect("Allianz greift an: blau", pins[1].colorName, "info")
expectNear("x aus normierter Position (+ Symbolabstand)", pins[1].x, 500 + 14, 0.001)
expectNear("y von oben", pins[1].y, -125, 0.001)
-- gezoomt (Kartenbild 2-fach): Balken halb so groß skaliert, Versatz in Balken-Einheiten verdoppelt -> gleicher Punkt
WorldMapFrame.GetCanvasScale = function() return 2 end
tick()
pins = Timers.Pins("WorldMapFrame")
expectNear("gezoomt: x in Balken-Einheiten", pins[1].x, 500 * 2 + 14, 0.001)
expectNear("gezoomt: y in Balken-Einheiten", pins[1].y, -125 * 2, 0.001)
WorldMapFrame.GetCanvasScale = nil

-- andere Karte (z.B. Zone) angezeigt: nichts
WorldMapFrame.shownMapID = 9999
tick()
expect("fremde Karte: keine Balken", #Timers.Pins("WorldMapFrame"), 0)
WorldMapFrame.shownMapID = MAP

-- Schlachtfeldkarte (Blizzard_BattlefieldMap) erst nach dem Laden vorhanden
expect("ohne Schlachtfeldkarte: leer", #Timers.Pins("BattlefieldMapFrame"), 0)
BattlefieldMapFrame = fakeMap(MAP)
BattlefieldMapFrame:Show()
tick()
expect("Schlachtfeldkarte: Balken", #Timers.Pins("BattlefieldMapFrame"), 1)

-- Einstellung aus, Schlachtfeld verlassen
addon.Set("bgMapTimers", false)
expect("aus: Weltkarte leer", #Timers.Pins("WorldMapFrame"), 0)
expect("aus: Schlachtfeldkarte leer", #Timers.Pins("BattlefieldMapFrame"), 0)
addon.Set("bgMapTimers", true)
tick()
expect("an: wieder da", #Timers.Pins("WorldMapFrame"), 1)
state.instance = nil
tick()
expect("verlassen: leer", #Timers.Pins("WorldMapFrame"), 0)
expect("keine Fehler", #wow.errors, 0)

-- Beginn eines Angriffs wird auch ohne Fenster und offene Karte gemerkt (Takt im Schlachtfeld): später zeigt die Karte
-- die Restzeit statt der vollen Zeit
state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
state.areaPois[MAP] = {}
wow.fire("PLAYER_ENTERING_WORLD")
tick()
table.insert(state.areaPois[MAP], { id = 7, name = "Dun-Baldar-Nordbunker", textureIndex = 9, x = 0.4, y = 0.4 })
for _ = 1, 20 do tick() end
local late = battleTime.BattlegroundStatus.Points()
expectNear("Restzeit statt voller Zeit", late[#late].seconds, 300 - 20, 2)
