-- Dungeon Guide: beim Betreten einer neuen Instanzkopie (InstanceCopy.OnEnter mit isNew) ein Fenster mit einer Seite
-- für den Trash und je einer Seite pro Boss (UI/DungeonGuideWindow.lua). Einstellung dungeonGuideAuto (Standard an,
-- "Nicht mehr anzeigen" im Fenster schaltet sie aus); von Hand jederzeit über /lt guide [Name], Strg+Linksklick auf den
-- Minimap-Knopf, den Knopf im Laufübersicht-Fenster und im Reiter Komfort > Dungeons; im Fenster wählt eine Auswahlliste
-- jeden Dungeon (nach Level sortiert). Nur mit Mechanik-Daten (ns.Mechanics, Classic Era und Forever).
-- Seiten aus den Guide-Daten (Assist/InstanceData/mechanics.lua):
--   Trash: Gegner aus ns.MechanicGuide[Karten-ID].trash (auch Rare) mit Mechaniken, Reihenfolge der Recherche.
--   Bosse: Bossliste des Laufs (InstanceBosses.RunList: mit bekanntem Flügel nur dessen Bosse, übersetzte Namen, Level,
--   besiegt), Mechaniken über die NPC-ID (InstanceBosses.NpcID); danach Bosse der Recherche ohne Encounter der Karte
--   (englischer Name). Bosse ohne Mechaniken bekommen trotzdem eine Seite ("keine Infos").
-- Flügel (ns.InstanceGuide.wings): Karten, deren Recherche aus mehreren Dateien kommt (MechanicGuide.parts: Untere/Obere
-- Schwarzfelsspitze, die vier Klosterflügel), zeigen nur Bosse und Trash des Flügels; ohne bekannten Flügel alles. In der
-- Auswahlliste ist jeder dieser Flügel ein eigener Eintrag (Name DUNGEON_WING_<Karte>_<Flügel>). Karten mit Flügeln aus
-- nur einer Datei (Stratholme, Düsterbruch) bleiben ein Eintrag mit dem Trash aller Flügel.
local _, ns = ...
local L = ns.L

ns.RegisterDefaults({
  settings = {
    dungeonGuideAuto = true,
    dungeonGuideRole = "auto",  -- gewählte Rollen-Filterung im Guide: auto (eigene Rolle), all, tank, healer, damage
  },
})

local DungeonGuide = {}
ns.DungeonGuide = DungeonGuide

local NPC_ID, NAME = 1, 2

function DungeonGuide.IsAvailable()
  return ns.Mechanics ~= nil
end

-- Lauf der aktuellen Instanz (offener Lauf, sonst Karte und Schwierigkeit aus GetInstanceInfo); nil draußen
local function currentRecord()
  local inInstance = IsInInstance()
  if ns.IsSecret(inInstance) or not inInstance then return nil end
  local run = ns.Instances.IsRunning() and ns.Instances.GetCurrentRun()
  if run and run.mapID then return run end
  local name, _, difficultyID, _, _, _, _, mapID = GetInstanceInfo()
  if ns.IsSecret(mapID) or not mapID then return nil end
  return { name = not ns.IsSecret(name) and name or nil, mapID = mapID,
    difficultyID = not ns.IsSecret(difficultyID) and difficultyID or nil }
end

-- NPC-IDs ({ [NPC-ID] = true }) des Datenteils zum Flügel wing einer Karte: der Teil mit den meisten Bossen des
-- Flügels; nil ohne Teile oder ohne Treffer (dann gilt alles)
local function wingNpcs(guide, mapID, wing)
  local wings = ns.InstanceGuide and ns.InstanceGuide.wings and ns.InstanceGuide.wings[mapID]
  if not (guide and guide.parts and wing and wings and wings[wing]) then return nil end
  local bosses = {}
  for _, encounterID in ipairs(wings[wing]) do bosses[ns.InstanceBosses.NpcID(encounterID) or 0] = true end
  local best, bestCount = nil, 0
  for _, part in ipairs(guide.parts) do
    local count = 0
    for _, npcID in ipairs(part[2]) do
      if bosses[npcID] then count = count + 1 end
    end
    if count > bestCount then best, bestCount = part, count end
  end
  if not best then return nil end
  local set = {}
  for _, npcID in ipairs(best[2]) do set[npcID] = true end
  return set
end

local function trashPage(guide, allowed)
  local units = {}
  for _, unit in ipairs(guide and guide.trash or {}) do
    local mechanics = ns.Mechanics[unit[NPC_ID]]
    if mechanics and (not allowed or allowed[unit[NPC_ID]]) then
      units[#units + 1] = { npcID = unit[NPC_ID], name = unit[NAME], mechanics = mechanics }
    end
  end
  return { trash = true, title = L.DUNGEON_GUIDE_TRASH, units = units }
end

local function bossPage(name, npcID, level, killed)
  return { title = name, units = { { npcID = npcID, name = name, level = level, killed = killed,
    mechanics = npcID and ns.Mechanics[npcID] or nil } } }
end

-- Seiten einer Instanz (record = Lauf oder { mapID, difficultyID, wing }); nil, wenn es weder Bosse noch Mechaniken gibt
function DungeonGuide.Pages(record)
  if not (DungeonGuide.IsAvailable() and record and record.mapID) then return nil end
  local guide = ns.MechanicGuide and ns.MechanicGuide[record.mapID]
  local allowed = wingNpcs(guide, record.mapID, ns.InstanceBosses.Wing(record))
  local pages = { trashPage(guide, allowed) }
  local killed = ns.InstanceBosses.Killed(record) or {}
  local mapNpcs = {}
  for _, encounterID in ipairs(ns.InstanceBosses.List(record.mapID, record.difficultyID) or {}) do
    mapNpcs[ns.InstanceBosses.NpcID(encounterID) or 0] = true
  end
  for _, encounterID in ipairs(ns.InstanceBosses.RunList(record) or {}) do
    local npcID = ns.InstanceBosses.NpcID(encounterID)
    pages[#pages + 1] = bossPage(ns.InstanceBosses.Name(encounterID) or tostring(encounterID), npcID,
      ns.InstanceBosses.Level(encounterID), killed[encounterID] == true)
  end
  -- Bosse der Recherche ohne eigenen Encounter (z.B. Sneeds Schredder) kommen auf die Seite des nächsten Encounter-Bosses
  -- der Recherche (ist der in einem anderen Flügel, fallen sie weg); übrig gebliebene am Ende bekommen eigene Seiten
  local pageOf, pending = {}, {}
  for _, page in ipairs(pages) do
    local first = page.units[1]  -- Trash-Seite ohne Daten hat keine Einheit
    if first and first.npcID then pageOf[first.npcID] = page end
  end
  for _, unit in ipairs(guide and guide.bosses or {}) do
    local npcID = unit[NPC_ID]
    if allowed and not allowed[npcID] then  -- anderer Flügel
      pending = {}
    elseif mapNpcs[npcID] then
      for offset, extra in ipairs(pending) do table.insert(pageOf[npcID] and pageOf[npcID].units or {}, offset, extra) end
      pending = {}
    elseif ns.Mechanics[npcID] then
      pending[#pending + 1] = { npcID = npcID, name = unit[NAME], mechanics = ns.Mechanics[npcID] }
    end
  end
  for _, extra in ipairs(pending) do pages[#pages + 1] = { title = extra.name, units = { extra } } end
  local hasInfo = false
  for _, page in ipairs(pages) do
    for _, unit in ipairs(page.units) do hasInfo = hasInfo or unit.mechanics ~= nil end
  end
  if not hasInfo then return nil end
  return pages
end

-- Name einer Karte oder eines Flügels (wing nil = ganze Karte)
local function dungeonName(mapID, wing)
  return wing and L["DUNGEON_WING_" .. mapID .. "_" .. wing] or ns.InstanceInfo.MapName(mapID)
end

-- Schlüssel eines Eintrags der Auswahlliste: Karten-ID, bei getrennten Flügeln "Karte:Flügel"
local function dungeonKey(mapID, wing)
  return wing and (mapID .. ":" .. wing) or mapID
end

-- Flügel der Karte mit eigenen Daten (MechanicGuide.parts), sonst leer
local function splitWings(mapID)
  local guide = ns.MechanicGuide and ns.MechanicGuide[mapID]
  local wings = ns.InstanceGuide and ns.InstanceGuide.wings and ns.InstanceGuide.wings[mapID]
  local list = {}
  for wing in ipairs(guide and guide.parts and wings or {}) do
    if wingNpcs(guide, mapID, wing) then list[#list + 1] = wing end
  end
  return list
end

-- Alle Dungeons mit Guide, nach Levelbereich sortiert: { { key, mapID, wing, name, minLevel, maxLevel }, ... }; Flügel
-- mit eigenen Daten (Untere/Obere Schwarzfelsspitze, Klosterflügel) sind eigene Einträge, andere Karten mit Flügeln
-- (Stratholme, Düsterbruch) ein Eintrag. Dungeons ohne bekannten Bereich stehen am Ende.
function DungeonGuide.Dungeons()
  local list = {}
  for mapID in pairs(ns.MechanicGuide or {}) do
    local info = ns.InstanceInfo.Get(mapID)
    local wings = splitWings(mapID)
    if #wings == 0 then wings = { false } end
    for _, wing in ipairs(wings) do
      wing = wing or nil
      list[#list + 1] = { key = dungeonKey(mapID, wing), mapID = mapID, wing = wing, name = dungeonName(mapID, wing),
        minLevel = info and info.minLevel or math.huge, maxLevel = info and info.maxLevel or math.huge }
    end
  end
  table.sort(list, function(a, b)
    if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
    if a.maxLevel ~= b.maxLevel then return a.maxLevel < b.maxLevel end
    if a.mapID == b.mapID then return (a.wing or 0) < (b.wing or 0) end
    return a.name < b.name
  end)
  return list
end

-- Vorauswahl ohne Instanz: der passende Dungeon mit dem höchsten Mindestlevel, sonst der nächste höhere, sonst der letzte;
-- Rückgabe Karten-ID und Flügel (nil = ganze Karte)
function DungeonGuide.SuggestedMapID()
  local list = DungeonGuide.Dungeons()
  local level, fitting, nextHigher = UnitLevel("player"), nil, nil
  for _, dungeon in ipairs(list) do
    if dungeon.minLevel <= level and level <= dungeon.maxLevel then fitting = dungeon end
    nextHigher = nextHigher or (dungeon.minLevel > level and dungeon or nil)
  end
  local pick = fitting or nextHigher or list[#list]
  if pick then return pick.mapID, pick.wing end
end

-- Guide eines Dungeons (wing = Flügel, optional) öffnen (ohne Instanz, Bosse alle ohne "besiegt"); false ohne Seiten
function DungeonGuide.ShowMap(mapID, wing)
  local pages = DungeonGuide.Pages({ mapID = mapID, difficultyID = 1, wing = wing })
  if not pages then return false end
  ns.DungeonGuideWindow.Show(dungeonName(mapID, wing), pages, mapID, dungeonKey(mapID, wing))
  return true
end

-- Eintrag der Auswahlliste öffnen (key aus DungeonGuide.Dungeons)
function DungeonGuide.ShowKey(key)
  for _, dungeon in ipairs(DungeonGuide.Dungeons()) do
    if dungeon.key == key then return DungeonGuide.ShowMap(dungeon.mapID, dungeon.wing) end
  end
  return false
end

-- Guide der aktuellen Instanz öffnen; false (mit Chatmeldung, wenn manual), wenn es dort keinen gibt
function DungeonGuide.Show(manual)
  local record = currentRecord()
  local pages = DungeonGuide.Pages(record)
  ns.Debug("instances", "dungeon guide %s: %s pages", record and record.mapID, pages and #pages or 0)
  if not pages then
    if manual then ns.Print(L.DUNGEON_GUIDE_NONE) end
    return false
  end
  local wing = #splitWings(record.mapID) > 0 and ns.InstanceBosses.Wing(record) or nil
  ns.DungeonGuideWindow.Show(wing and dungeonName(record.mapID, wing) or record.name or "", pages, record.mapID,
    dungeonKey(record.mapID, wing))
  return true
end

-- Von Hand öffnen (/lt guide [Name], Knöpfe): mit Namensteil dieser Dungeon, sonst die aktuelle Instanz, draußen die
-- Vorauswahl nach Level; ohne Name schließt es ein offenes Fenster
function DungeonGuide.Open(name)
  name = name and strtrim(name):lower() or ""
  if name == "" then
    if ns.DungeonGuideWindow.IsShown() then return ns.DungeonGuideWindow.Hide() end
    if DungeonGuide.Show(false) then return end
    return DungeonGuide.ShowMap(DungeonGuide.SuggestedMapID())
  end
  for _, dungeon in ipairs(DungeonGuide.Dungeons()) do
    if dungeon.name:lower():find(name, 1, true) and DungeonGuide.ShowMap(dungeon.mapID, dungeon.wing) then return end
  end
  ns.Print(L.DUNGEON_GUIDE_NONE)
end

ns.InstanceCopy.OnEnter(function(_, _, isNew)
  if isNew and ns.db.dungeonGuideAuto then DungeonGuide.Show(false) end
end)
