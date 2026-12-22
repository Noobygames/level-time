-- Quest-Gegenstand im Tooltip (Roadmap 349, Einstellung questItemTooltip, aus): der Item-Tooltip nennt die offene
-- Quest, zu der ein Gegenstand gehört, mit Stand ("Für Quest: Wölfe jagen (3/8)"); gehört er nur zu erledigten
-- Quests, steht dort "Quest erledigt – verkaufbar".
-- Zuordnung: gelernte Daten (QuestMobs.ForItem / QuestsOfItem), sonst der Name als ganzes Wort im Text eines offenen
-- Sammelziels (QuestLog.Objectives, nicht bei Tötungszielen). Erledigt = C_QuestLog.IsQuestFlaggedCompleted (alle Clients laut
-- Doku, sonst globales IsQuestFlaggedCompleted) oder in dieser Session abgegeben (QUEST_TURNED_IN; das Flag kommt
-- verzögert).
-- Anschluss über Lib/ItemTooltip.lua; Gegenstand über tooltip:GetItem().
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    questItemTooltip = false,
  },
})
local L = ns.L
local QuestLog = ns.QuestLog

local QuestItemTooltip = {}
ns.QuestItemTooltip = QuestItemTooltip

local MIN_NAME_LENGTH = 4
local MONSTER_KIND = "monster"
local OPEN_COLOR = ns.Theme.COLORS.gold
local DONE_COLOR = ns.Theme.COLORS.muted

local turnedIn = {}       -- [questID] = true, in dieser Session abgegeben
local objectiveTexts      -- offene Sammelziele { name, title, objective }; nil = neu lesen

local readable = ns.Readable

local function progressText(title, objective)
  if objective.have and objective.need then
    return string.format("%s (%d/%d)", title or L.UNKNOWN_NAME, objective.have, objective.need)
  end
  return title or L.UNKNOWN_NAME
end

local function readObjectives()
  objectiveTexts = {}
  for _, entry in ipairs(QuestLog.Entries()) do
    for _, objective in ipairs(QuestLog.Objectives(entry.questID)) do
      if objective.kind ~= MONSTER_KIND and #objective.name >= MIN_NAME_LENGTH then
        table.insert(objectiveTexts, { name = objective.name, title = entry.title, objective = objective })
      end
    end
  end
end

-- Buchstabe, Ziffer oder Byte eines UTF-8-Mehrbytezeichens (ä, ü, é ...); fehlendes Zeichen = Wortgrenze
local function isWordByte(byte)
  return byte ~= nil and (byte >= 128 or string.char(byte):match("%w") ~= nil)
end

-- Steht name als ganzes Wort in text? ("salz" nicht in "salziger meeresfrüchteeintopf")
local function containsWord(text, name)
  local start = 1
  while true do
    local first, last = text:find(name, start, true)
    if not first then return false end
    if not isWordByte(text:byte(first - 1)) and not isWordByte(text:byte(last + 1)) then return true end
    start = first + 1
  end
end

-- Offenes (mit includeFinished auch erfülltes) Ziel, in dessen Text der Gegenstandsname als ganzes Wort steht
local function objectiveFor(itemName, includeFinished)
  if type(itemName) ~= "string" then return nil end
  local name = QuestLog.NormalizeObjective(itemName)
  if #name < MIN_NAME_LENGTH then return nil end
  if not objectiveTexts then readObjectives() end
  for _, entry in ipairs(objectiveTexts) do
    if (includeFinished or entry.objective.finished == false) and containsWord(entry.name, name) then return entry end
  end
end

function QuestItemTooltip.IsQuestDone(questID)
  if turnedIn[questID] then return true end
  return ns.QuestLog.IsFlaggedCompleted(questID)
end

-- Offenes Ziel (gelernt oder aus dem Zieltext), zu dem ein Gegenstand gehört: { title, objective }; nil ohne
local function openObjectiveOf(itemID, itemName)
  local hits = ns.QuestMobs.ForItem(itemID)
  return hits and hits[1] or objectiveFor(itemName)
end

-- Gehört der Gegenstand zu einem offenen Sammelziel? (Taschen-Markierung, Assist/BagItemMarks.lua)
function QuestItemTooltip.IsOpenQuestItem(itemID, itemName)
  return openObjectiveOf(itemID, itemName) ~= nil
end

-- Braucht eine Quest im Log den Gegenstand noch? Auch ein erfülltes Ziel zählt: bis zur Abgabe bleibt er nötig.
-- (Schutz vor Verkauf und Löschen)
function QuestItemTooltip.IsNeededByLogQuest(itemID, itemName)
  itemID = readable(itemID)
  if not itemID then return false end
  for _, questID in ipairs(ns.QuestMobs.QuestsOfItem(itemID)) do
    if QuestLog.Find(questID) then return true end
  end
  return ns.QuestMobs.ForItem(itemID) ~= nil
    or objectiveFor(readable(itemName) or ns.Items.GetName(itemID), true) ~= nil
end

-- Zeile und Farbe für einen Gegenstand; nil ohne Questbezug
function QuestItemTooltip.Line(itemID, itemName)
  local open = openObjectiveOf(itemID, itemName)
  if open then return string.format(L.QUEST_ITEM_FOR_QUEST, progressText(open.title, open.objective)), OPEN_COLOR end
  local quests = ns.QuestMobs.QuestsOfItem(itemID)
  if #quests == 0 then return nil end
  for _, questID in ipairs(quests) do
    if QuestLog.Find(questID) or not QuestItemTooltip.IsQuestDone(questID) then return nil end
  end
  return L.QUEST_ITEM_DONE, DONE_COLOR
end

local function onItemTooltip(tooltip)
  if not (ns.db and ns.db.questItemTooltip) or type(tooltip) ~= "table" or type(tooltip.GetItem) ~= "function" then
    return
  end
  local name, link = tooltip:GetItem()
  name, link = readable(name), readable(link)
  local itemID = type(link) == "string" and tonumber((link:match("item:(%d+)")))
  if not itemID then return end
  local text, color = QuestItemTooltip.Line(itemID, name)
  if text then tooltip:AddLine(text, color[1], color[2], color[3], true) end
end

local hooked = false
local function hook()
  if not hooked then hooked = ns.ItemTooltip.OnItem(onItemTooltip) end
end

ns.RegisterEvent("QUEST_LOG_UPDATE", function() objectiveTexts = nil end)
ns.RegisterEvent("QUEST_TURNED_IN", function(questID)
  questID = readable(questID)
  if type(questID) == "number" then turnedIn[questID] = true end
end)
ns.RegisterApply(function(db)
  if db.questItemTooltip then hook() end
end)
