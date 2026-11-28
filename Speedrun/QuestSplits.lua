-- Quest-Splits: jede Quest von der Annahme bis zur Abgabe in /played-Sekunden, Bestzeit je Quest-ID.
--   Annahme  QUEST_ACCEPTED (Classic: questIndex, questID; Retail/Forever: questID) merkt die /played-Zeit in
--            character.questStarts[questID]; ohne bekannte /played-Zeit fällt ein alter Start weg
--   Abbruch  QUEST_REMOVED vergisst den Start (kommt je nach Client auch bei der Abgabe, davor oder danach)
--   Abgabe   neuer Journal-Eintrag im questLog (QuestCounter.lua): bekommt duration (Sekunden) und delta
--            (Abweichung zur bisherigen Bestzeit, nil ohne); Level und XP stehen schon im Eintrag
--   Bestzeit accountweit LevelTimerStatsDB.questBest[questID] = Sekunden, über alle Charaktere
-- Einstellung questSplitNotice (aus): Chatzeile bei jeder Abgabe mit Dauer und Abweichung.
-- Quests, die vor der Installation oder im Questlog eines anderen Clients angenommen wurden, haben keine Dauer.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    questSplitNotice = false,
  },
})
local L = ns.L

local QuestSplits = {}
ns.QuestSplits = QuestSplits

local function bestTimes()
  LevelTimerStatsDB.questBest = LevelTimerStatsDB.questBest or {}
  return LevelTimerStatsDB.questBest
end

function QuestSplits.GetBest(questID)
  return bestTimes()[questID]
end

local function readable(value)
  if value == nil or ns.IsSecret(value) then return nil end
  return value
end

-- Starts eben aus dem Questlog entfernter Quests dieser Session: QUEST_REMOVED kann vor QUEST_TURNED_IN kommen,
-- die Abgabe findet ihren Start dann hier
local removedStarts = {}

-- Classic liefert (questIndex, questID), Retail und WoW Forever nur (questID). Ohne bekannte /played-Zeit gibt es
-- keinen Start: ein alter (abgebrochene Quest) darf nicht stehen bleiben
ns.RegisterEvent("QUEST_ACCEPTED", function(first, second)
  local questID = readable(second) or readable(first)
  local played = ns.PlayedTime.GetTotalSeconds()
  if type(questID) ~= "number" then return end
  ns.character.questStarts[questID], removedStarts[questID] = played, nil
  ns.Debug("quests", "accepted %s at %s", questID, played)
end)

ns.RegisterEvent("QUEST_REMOVED", function(questID)
  questID = readable(questID)
  if type(questID) ~= "number" then return end
  local starts = ns.character.questStarts
  removedStarts[questID], starts[questID] = starts[questID], nil
end)

ns.Journal.OnAdd(function(logName, entry)
  if logName ~= "questLog" or not entry.questID then return end
  local starts = ns.character.questStarts
  local started, played = starts[entry.questID] or removedStarts[entry.questID], ns.PlayedTime.GetTotalSeconds()
  starts[entry.questID], removedStarts[entry.questID] = nil, nil
  if not started or not played or played < started then return end

  local best = bestTimes()
  local duration = played - started
  entry.duration = duration
  entry.delta = best[entry.questID] and duration - best[entry.questID] or nil
  if not best[entry.questID] or duration < best[entry.questID] then best[entry.questID] = duration end
  ns.Debug("quests", "quest split %s: %s (delta %s)", entry.questID, duration, entry.delta)

  if ns.db.questSplitNotice then
    local Format = ns.Format
    ns.Print(string.format(L.QUEST_SPLIT, entry.name or L.UNKNOWN_NAME, Format.Duration(duration),
      Format.SplitDelta(entry.delta)))
  end
end)

-- Abgegebene Quests mit Dauer, älteste zuerst (Speedrun > Quest-Splits, TableView appendOnly). Je Quest-Journal-Liste
-- eine eigene Liste, die wie das Journal nur hinten wächst: neue Quests werden angehängt statt jede Sekunde alle zu
-- filtern. Die Dauer steht schon beim Anlegen im Eintrag (OnAdd oben). Ergebnis nicht verändern.
local splitLists = setmetatable({}, { __mode = "k" })  -- [Journal-Liste] = { count, records }

function QuestSplits.GetEntries(characterKey)
  local journal = ns.Journal.GetEntries(characterKey, "questLog")
  local cached = splitLists[journal]
  if not cached or #journal < cached.count then
    cached = { count = 0, records = {} }
    splitLists[journal] = cached
  end
  local records = cached.records
  for i = cached.count + 1, #journal do
    if journal[i].duration then records[#records + 1] = journal[i] end
  end
  cached.count = #journal
  return records
end

-- Dasselbe, neueste zuerst (neue Liste)
function QuestSplits.GetRecords(characterKey)
  local entries, records = QuestSplits.GetEntries(characterKey), {}
  for i = #entries, 1, -1 do records[#records + 1] = entries[i] end
  return records
end
