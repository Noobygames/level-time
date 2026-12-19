-- Dungeon Guide trennt Flügel mit eigenen Daten: Untere und Obere Schwarzfelsspitze (Karte 229) sind eigene Einträge
-- mit nur ihren Bossen und ihrem Trash; drinnen mit bekanntem Flügel nur dieser, ohne Flügel alles.
local Guide, Window = addon.DungeonGuide, addon.DungeonGuideWindow
local LOWER, UPPER = 1, 2
local OMOKK, DRAKKISATH, SPIRESTONE_MAGUS, BLACKHAND_VETERAN = 9196, 10363, 9217, 9819

wow.login({ level = 58, xp = 0, xpMax = 10000 })

local function npcs(pages)
  local set = {}
  for _, page in ipairs(pages) do
    for _, unit in ipairs(page.units) do set[unit.npcID or 0] = true end
  end
  return set
end

local entries = {}
for _, dungeon in ipairs(Guide.Dungeons()) do
  if dungeon.mapID == 229 then entries[#entries + 1] = dungeon end
end
expect("zwei Einträge für die Schwarzfelsspitze", #entries, 2)
expect("Untere zuerst", entries[1].name, "Untere Schwarzfelsspitze")
expect("dann Obere", entries[2].name, "Obere Schwarzfelsspitze")
local scarlet = 0
for _, dungeon in ipairs(Guide.Dungeons()) do if dungeon.mapID == 189 then scarlet = scarlet + 1 end end
expect("Kloster: vier Flügel", scarlet, 4)

local lower = npcs(Guide.Pages({ mapID = 229, difficultyID = 1, wing = LOWER }))
expectTrue("Untere: Omokk", lower[OMOKK])
expectTrue("Untere: Trash der Unteren", lower[SPIRESTONE_MAGUS])
expect("Untere: kein Drakkisath", lower[DRAKKISATH], nil)
expect("Untere: kein Trash der Oberen", lower[BLACKHAND_VETERAN], nil)
local upper = npcs(Guide.Pages({ mapID = 229, difficultyID = 1, wing = UPPER }))
expectTrue("Obere: Drakkisath", upper[DRAKKISATH])
expectTrue("Obere: Trash der Oberen", upper[BLACKHAND_VETERAN])
expect("Obere: kein Omokk", upper[OMOKK], nil)
local all = npcs(Guide.Pages({ mapID = 229, difficultyID = 1 }))
expectTrue("ohne Flügel alles", all[OMOKK] and all[DRAKKISATH])

-- Auswahlliste: Schlüssel "229:2" öffnet die Obere mit ihrem Namen
expectTrue("Obere öffnen", Guide.ShowKey("229:2"))
local _, pages, name, mapID = Window.Current()
expect("Titel Obere", name, "Obere Schwarzfelsspitze")
expect("Karte", mapID, 229)
expectTrue("Seiten der Oberen", npcs(pages)[DRAKKISATH] and not npcs(pages)[OMOKK])
expect("keine Lua-Fehler", #wow.errors, 0)
