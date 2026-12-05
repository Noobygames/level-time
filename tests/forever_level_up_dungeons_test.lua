-- WoW Forever: Level-Up-Fenster nennt Dungeons, deren Level-Bereich mit dem neuen Level beginnt
local Info = addon.InstanceInfo

local starting = Info.StartingAt(15)
expectTrue("Level 15: Dungeon beginnt", #starting > 0)
for _, entry in ipairs(starting) do expect("Beginn genau Level 15", entry.minLevel, 15) end
expect("Level 16: kein Dungeon beginnt", #Info.StartingAt(16), 0)

wow.login({ level = 14 })
local gains = { health = 90, strength = 3 }
wow.levelUp(15, nil, gains)
wow.runTimers()
expect("Fenster mit Dungeon-Zeile", LevelTimerLevelUp:IsShown(), true)

-- LT-586: Klick auf die Dungeon-Zeile öffnet den Dungeon Guide und schließt das Fenster
local guideMaps = {}
local showMap = addon.DungeonGuide.ShowMap
addon.DungeonGuide.ShowMap = function(mapID) guideMaps[#guideMaps + 1] = mapID return true end
-- Klickbare Kinder des Fensters in Anlegereihenfolge: Dungeon-Zeile, Haken "automatisch schließen", Schließen-Knopf
local function clickables()
  local list = {}
  wow.findFrame(function(frame)
    if rawget(frame, "_parent") == LevelTimerLevelUp and rawget(frame, "_scripts") and frame._scripts.OnClick then
      list[#list + 1] = frame
    end
    return false
  end)
  return list
end
local dungeonLine = clickables()[1]
expectTrue("Dungeon-Zeile klickbar", dungeonLine ~= nil)
dungeonLine._scripts.OnClick(dungeonLine, "LeftButton")
if addon.Dropdown.IsOpen() then
  expectTrue("mehrere Dungeons: Auswahl", #addon.Dropdown.State().rows > 1)
  addon.Dropdown.Close()
else
  expect("ein Dungeon: Guide geöffnet", #guideMaps, 1)
  expect("Fenster schließt", LevelTimerLevelUp:IsShown(), false)
end
addon.DungeonGuide.ShowMap = showMap

-- Sichtbarer Schließen-Knopf
wow.levelUp(16, nil, gains)
wow.runTimers()
expect("Fenster wieder offen", LevelTimerLevelUp:IsShown(), true)
local close = clickables()[3]
expectTrue("Schließen-Knopf", close ~= nil)
close._scripts.OnClick(close, "LeftButton")
expect("Knopf schließt das Fenster", LevelTimerLevelUp:IsShown(), false)
