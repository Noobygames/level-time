-- Taschen-Hinweise, Regeln (nur mit ns.BagData, also Classic Era und Forever; Daten: Assist/InstanceData/bags.lua):
-- welche Quests mit Taschen-Belohnung (oder Schritte einer Questreihe dorthin, leadsTo) kann der Charakter jetzt
-- annehmen, welcher Gegner lässt eine Tasche fallen. Ruf-Händler mit Tasche (vendor) gelten bis zum Kauf als Angebot
-- (Level und Fraktion passen, Tasche nicht im Besitz); die Rufstufe nennt nur die Tooltipzeile.
-- Annehmbar = Mindestlevel erreicht, Fraktion passt, nicht abgegeben und nicht im Log, alle "pre" und eine aus "preAny"
-- abgegeben (Abgegeben = QuestItemTooltip.IsQuestDone). Ergebnisse gelten bis zur nächsten Änderung an Questlog,
-- Abgaben oder Level (Revision). Nur Daten und Text, keine Anzeige (BagQuestMarks.lua).
-- Taschenname aus dem Client (C_Item.GetItemNameByID, solange nicht im Cache: englischer Name aus den Daten).
local _, ns = ...

local L = ns.L

local BagQuests = {}
ns.BagQuests = BagQuests

local FACTION_CODES = { Alliance = "A", Horde = "H" }
local GIVER_NPC = "npc"

local revision = 0
local takeCache = {}  -- [questID] = true/false für die aktuelle Revision
local questsByMap     -- [uiMapID] = { questID, ... } mit Geber-Ort auf dieser Karte; nil = noch nicht aufgebaut
local mapIDs          -- sortierte Liste der Karten mit Gebern

local readable = ns.Readable

function BagQuests.IsAvailable()
  return ns.BagData ~= nil
end

function BagQuests.Revision()
  return revision
end

local function invalidate()
  revision = revision + 1
  takeCache = {}
end

local function allDone(questIDs)
  for _, questID in ipairs(questIDs or {}) do
    if not ns.QuestItemTooltip.IsQuestDone(questID) then return false end
  end
  return true
end

local function anyDone(questIDs)
  if not questIDs then return true end
  for _, questID in ipairs(questIDs) do
    if ns.QuestItemTooltip.IsQuestDone(questID) then return true end
  end
  return false
end

-- Tasche vom Ruf-Händler schon im Besitz (Taschen, Bank, angelegt; die Taschen sind einzigartig)
local function owns(itemID)
  local count = C_Item and C_Item.GetItemCount and readable(C_Item.GetItemCount(itemID, true))
  return (count or 0) > 0
end

local function computeCanTake(questID)
  local quest = ns.BagData.quests[questID]
  if not quest then return false end
  local faction = FACTION_CODES[readable(UnitFactionGroup("player"))]
  if quest.faction and quest.faction ~= faction then return false end
  if (UnitLevel("player") or 0) < quest.minLevel then return false end
  if quest.vendor then return not owns(quest.item) end
  local target = quest.leadsTo and ns.BagData.quests[quest.leadsTo]
  if target and target.vendor and owns(target.item) then return false end  -- Tasche schon gekauft: Reihe egal
  if ns.QuestItemTooltip.IsQuestDone(questID) or ns.QuestLog.Find(questID) then return false end
  return allDone(quest.pre) and anyDone(quest.preAny)
end

function BagQuests.CanTake(questID)
  if not ns.BagData then return false end
  local cached = takeCache[questID]
  if cached == nil then
    cached = computeCanTake(questID)
    takeCache[questID] = cached
  end
  return cached
end

-- Tooltipzeile für Daten { item, slots, name }: "Tasche: Name (N Plätze)"; Schritt einer Questreihe (leadsTo = Quest
-- mit der Tasche): "Questreihe zur Tasche: ..."; Tasche vom Ruf-Händler (vendor, auch als Ziel von leadsTo):
-- "Tasche über Ruf: Name (N Plätze, Rufstufe)" mit dem Stufennamen des Clients
function BagQuests.Line(bag)
  local target = bag.leadsTo and ns.BagData.quests[bag.leadsTo] or bag
  local name = C_Item and C_Item.GetItemNameByID and readable(C_Item.GetItemNameByID(target.item))
  name = name or target.name
  if target.vendor then
    local standing = _G["FACTION_STANDING_LABEL" .. target.standing] or tostring(target.standing)
    return string.format(L.BAG_HINT_REP_LINE, name, target.slots, standing)
  end
  return string.format(bag.leadsTo and L.BAG_HINT_CHAIN_LINE or L.BAG_HINT_LINE, name, target.slots)
end

-- Annehmbare Quests eines NPC-Gebers: Liste von Quest-Daten, nach Mindestlevel
function BagQuests.NpcOffers(npcID)
  local offers = {}
  if not ns.BagData then return offers end
  for questID, quest in pairs(ns.BagData.quests) do
    for _, giver in ipairs(quest.givers) do
      if giver.kind == GIVER_NPC and giver.id == npcID and BagQuests.CanTake(questID) then
        table.insert(offers, quest)
        break
      end
    end
  end
  table.sort(offers, function(a, b) return a.minLevel < b.minLevel end)
  return offers
end

-- Angebote der Einheit (nur NPCs); leer ohne Angebot
function BagQuests.UnitOffers(unit)
  local npcID = ns.BagData and ns.QuestBlocklist.NpcId(UnitGUID(unit))
  if not npcID then return {} end
  return BagQuests.NpcOffers(npcID)
end

-- Taschen-Daten des Gegners (lässt eine Tasche fallen), sonst nil
function BagQuests.UnitMobBag(unit)
  local npcID = ns.BagData and ns.QuestBlocklist.NpcId(UnitGUID(unit))
  return npcID and ns.BagData.mobs[npcID] or nil
end

local function buildQuestsByMap()
  questsByMap, mapIDs = {}, {}
  for questID, quest in pairs(ns.BagData.quests) do
    for _, giver in ipairs(quest.givers) do
      if giver.uiMapID and not questsByMap[giver.uiMapID] then
        questsByMap[giver.uiMapID] = {}
        table.insert(mapIDs, giver.uiMapID)
      end
      if giver.uiMapID then table.insert(questsByMap[giver.uiMapID], questID) end
    end
  end
  table.sort(mapIDs)
end

-- Zonenkarten mit Gebern (nicht verändern)
function BagQuests.GiverMapIDs()
  if not ns.BagData then return {} end
  if not mapIDs then buildQuestsByMap() end
  return mapIDs
end

-- Annehmbare Quests, deren Geber auf der Zonenkarte steht: { { x, y, offers = { Quest-Daten, ... } }, ... }
-- (Geber am selben Ort zusammengefasst)
function BagQuests.OffersOnMap(uiMapID)
  local points, byPlace = {}, {}
  if not ns.BagData then return points end
  if not mapIDs then buildQuestsByMap() end
  for _, questID in ipairs(questsByMap[uiMapID] or {}) do
    local quest = ns.BagData.quests[questID]
    if BagQuests.CanTake(questID) then
      for _, giver in ipairs(quest.givers) do
        if giver.uiMapID == uiMapID then
          local place = giver.x .. ":" .. giver.y
          if not byPlace[place] then
            byPlace[place] = { x = giver.x, y = giver.y, offers = {} }
            table.insert(points, byPlace[place])
          end
          local offers = byPlace[place].offers
          if offers[#offers] ~= quest then table.insert(offers, quest) end  -- zwei Geber am selben Ort: einmal
        end
      end
    end
  end
  return points
end

-- Kauf beim Ruf-Händler: nur neu bewerten, wenn sich der Besitz einer Händler-Tasche ändert (nicht bei jeder Taschenänderung)
local ownedKey
ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
  if not ns.BagData then return end
  local parts = {}
  for _, quest in pairs(ns.BagData.quests) do
    if quest.vendor and owns(quest.item) then parts[#parts + 1] = quest.item end
  end
  table.sort(parts)
  local key = table.concat(parts, ",")
  if key ~= ownedKey then
    ownedKey = key
    invalidate()
  end
end)
ns.RegisterEvent("QUEST_LOG_UPDATE", invalidate)
ns.RegisterEvent("QUEST_TURNED_IN", invalidate)
ns.OnLevelStarted(invalidate)
ns.OnLogin(invalidate)
