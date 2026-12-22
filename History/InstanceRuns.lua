-- Dungeon- und Raid-Runs (Roadmap 493): Auswertung der Instanz-Läufe für den Live-Tracker (UI/InstanceRunTracker.lua)
-- und das Run-Fenster (UI/InstanceRunWindow.lua). Läufe kommen aus History.GetInstanceLog (neueste zuerst, der offene
-- Lauf vorne), Felder siehe Instances.lua.
-- Splits: record.splits = Laufzeit je Boss-Kill parallel zu record.bosses (InstanceBosses.lua); passt die Zahl nicht
-- (Lauf aus einer älteren Version), gibt es keine Splits.
-- Laufzeit (Roadmap 322, LT-768): Splits, Bestzeit und Anzeige zählen ab dem ersten Kampf in der Instanz (record.moveAt,
-- Instances.lua; ältere Läufe: erste Bewegung); der offene Lauf steht vor dem ersten Kampf auf 0, abgeschlossene Läufe
-- ohne moveAt zählen ab dem Betreten. Ein abgeschlossener Lauf endet mit
-- dem Kill des Endbosses (sein Split), nicht erst beim Verlassen: so nennen Chatzeile, Bestzeit und Liste dieselbe Zeit.
-- Gleiche Instanz: Karte, Schwierigkeit und Flügel (Route, InstanceBosses.Wing), ohne Karten-ID (Läufe vor
-- Roadmap 460) der Name.
-- Vergleich: BEST = schnellster abgeschlossener anderer Lauf derselben Instanz, LAST = der vorige Lauf derselben
-- Instanz. Abgeschlossen = Endboss der Bossliste besiegt (ohne Bossliste nie; Rar-Bosse sind nie Endboss).
-- XP je Boss: erster Kill-Eintrag mit dem Bossnamen im Zeitfenster des Laufs (Start bis Beginn des nächsten Laufs);
-- shortcut: Bossname = Gegnername gilt für Classic-Dungeons, Retail-Bosse mit anderem Gegnernamen bleiben ohne XP.
-- Beute: Würfe mit runStart = Start des Laufs und eigene Beute ab "selten" in der Zone mit dem Instanznamen im
-- Zeitfenster; shortcut: weicht der Zonenname vom Instanznamen ab, fehlt die eigene Beute (Würfe bleiben).
local _, ns = ...
local InstanceBosses = ns.InstanceBosses
local Journal = ns.Journal

local InstanceRuns = {}
ns.InstanceRuns = InstanceRuns

InstanceRuns.BEST = "best"
InstanceRuns.LAST = "last"
InstanceRuns.DUNGEON = "party"
InstanceRuns.RAID = "raid"
local LOOT_MIN_QUALITY = 2  -- ab "selten" (grün)

-- { [encounterID] = Sekunden ab dem ersten Kampf } eines Laufs (leer ohne passende Splits)
function InstanceRuns.Splits(record)
  local ids, seconds, splits = {}, {}, {}
  for id in string.gmatch(record.bosses or "", "%d+") do ids[#ids + 1] = tonumber(id) end
  for value in string.gmatch(record.splits or "", "%d+") do seconds[#seconds + 1] = tonumber(value) end
  if #ids ~= #seconds then return splits end
  local offset = record.moveAt or 0
  for index, id in ipairs(ids) do splits[id] = math.max(0, seconds[index] - offset) end
  return splits
end

-- Zeit bis zum Endboss-Kill ab dem ersten Kampf; nil, solange kein Endboss gefallen ist oder Splits fehlen.
-- Gemerkt je Lauf, bis sich seine Splits ändern (Vergleiche fragen jeden Lauf viele Male)
local endBossSeconds = setmetatable({}, { __mode = "k" })  -- record -> { Splits-Text, Sekunden oder false }

local function endBossSplit(record)
  local cached = endBossSeconds[record]
  if cached and cached[1] == record.splits then return cached[2] or nil end
  local found = false
  for id, seconds in pairs(InstanceRuns.Splits(record)) do
    if InstanceBosses.CompletesRun(record, id) and (not found or seconds < found) then found = seconds end
  end
  endBossSeconds[record] = { record.splits, found }
  return found or nil
end

-- Laufzeit ab dem ersten Kampf: bis zum Endboss-Kill, sonst (nicht abgeschlossen) bis zum Verlassen bzw. bis jetzt
function InstanceRuns.Seconds(record)
  if record.isCurrent and not record.moveAt then return 0 end  -- Uhr wartet auf den ersten Kampf
  return endBossSplit(record) or math.max(0, (record.seconds or 0) - (record.moveAt or 0))
end

-- Flügel und "abgeschlossen" je Lauf gemerkt, bis sich Bosse, Karte, Schwierigkeit oder Flügel ändern (die Vergleiche
-- fragen jeden Lauf je Zeile und Sekunde viele Male)
local derivedCache = setmetatable({}, { __mode = "k" })  -- record -> { Schlüssel..., wing, completed }

local function derived(record)
  local cached = derivedCache[record]
  if cached and cached.bosses == record.bosses and cached.mapID == record.mapID
    and cached.difficultyID == record.difficultyID and cached.recordWing == record.wing then
    return cached
  end
  cached = { bosses = record.bosses, mapID = record.mapID, difficultyID = record.difficultyID,
    recordWing = record.wing, wing = InstanceBosses.Wing(record), completed = false }
  for id in pairs(InstanceBosses.Killed(record)) do
    if InstanceBosses.IsEndBoss(record, id) then cached.completed = true break end
  end
  derivedCache[record] = cached
  return cached
end

function InstanceRuns.IsCompleted(record)
  return derived(record).completed
end

function InstanceRuns.SameInstance(a, b)
  if a.mapID and b.mapID then
    return a.mapID == b.mapID and a.difficultyID == b.difficultyID and derived(a).wing == derived(b).wing
  end
  return a.name == b.name
end

-- Vergleichslauf zu records[index] (records neueste zuerst) oder nil
function InstanceRuns.Reference(records, index, mode)
  local record = records[index]
  if mode == InstanceRuns.LAST then
    for i = index + 1, #records do
      if InstanceRuns.SameInstance(records[i], record) then return records[i] end
    end
    return nil
  end
  local best
  for i, other in ipairs(records) do
    if i ~= index and InstanceRuns.SameInstance(other, record)
      and (not best or InstanceRuns.Seconds(other) < InstanceRuns.Seconds(best)) and InstanceRuns.IsCompleted(other) then
      best = other
    end
  end
  return best
end

-- Funktion index -> Bestzeit? (abgeschlossen und mindestens so schnell wie jeder andere abgeschlossene Lauf derselben
-- Instanz). Die Bestzeit wird je Instanz nur einmal gesucht: die Liste fragt jede Zeile jede Sekunde
function InstanceRuns.BestMarker(records)
  local bestSeconds = {}  -- Instanz (alles, was SameInstance vergleicht) -> Sekunden
  return function(index)
    local record = records[index]
    if not InstanceRuns.IsCompleted(record) then return false end
    local key = table.concat({ tostring(record.name), tostring(record.mapID), tostring(record.difficultyID),
      tostring(derived(record).wing) }, "#")
    local best = bestSeconds[key]
    if not best then
      best = InstanceRuns.Seconds(record)
      for _, other in ipairs(records) do
        if InstanceRuns.SameInstance(other, record) and InstanceRuns.IsCompleted(other) then
          best = math.min(best, InstanceRuns.Seconds(other))
        end
      end
      bestSeconds[key] = best
    end
    return InstanceRuns.Seconds(record) <= best
  end
end

function InstanceRuns.IsBest(records, index)
  return InstanceRuns.BestMarker(records)(index)
end

-- Abstand des Laufs zum Vergleich: abgeschlossen = Gesamtzeit, läuft = beim letzten Boss mit Vergleichszeit, nicht
-- beendet = keiner (nil)
function InstanceRuns.Difference(record, reference)
  if not reference then return nil end
  if InstanceRuns.IsCompleted(record) then
    return InstanceRuns.Seconds(record) - InstanceRuns.Seconds(reference)
  elseif record.isCurrent then
    local referenceSplits, lastSplit, difference = InstanceRuns.Splits(reference), nil, nil
    for id, split in pairs(InstanceRuns.Splits(record)) do
      if referenceSplits[id] and (not lastSplit or split > lastSplit) then
        lastSplit, difference = split, split - referenceSplits[id]
      end
    end
    return difference
  end
end

-- Offener Lauf schneller als der beste frühere abgeschlossene derselben Instanz (Chat beim Endboss)
function InstanceRuns.IsNewBest()
  local records = ns.History.GetInstanceLog(ns.characterKey)
  local best = records[1] and records[1].isCurrent and InstanceRuns.Reference(records, 1, InstanceRuns.BEST)
  return best and InstanceRuns.Seconds(records[1]) < InstanceRuns.Seconds(best) or false
end

-- Zeilen-Tooltip der Instanz-Ansicht im Verlauf: Bossliste mit der Zeit bis zu jedem Kill
function InstanceRuns.TooltipLines(record)
  return InstanceBosses.TooltipLines(record, InstanceRuns.Splits(record))
end

-- Ende des Zeitfensters von records[index]: Start des nächsten (neueren) Laufs oder jetzt
function InstanceRuns.WindowEnd(records, index)
  local newer = records[index - 1]
  return newer and newer.time or time()
end

-- Erster Eintrag einer Journal-Liste (älteste zuerst) mit time >= since
local function firstIndexSince(list, since)
  local low, high = 1, #list + 1
  while low < high do
    local middle = math.floor((low + high) / 2)
    if (list[middle].time or 0) < since then low = middle + 1 else high = middle end
  end
  return low
end

-- Einträge eines Logs im Zeitfenster [since, untilTime] an visit(entry) geben; untilTime nil = ohne obere Grenze
-- (Aufrufer ohne Fensterende, sonst Vergleich nil mit Zahl)
local function eachInWindow(characterKey, logName, since, untilTime, visit)
  local list = Journal.GetEntries(characterKey, logName)
  for i = firstIndexSince(list, since), #list do
    local entry = list[i]
    if untilTime and (entry.time or 0) > untilTime then return end
    visit(entry)
  end
end

-- { [encounterID] = XP } der besiegten Bosse eines Laufs
function InstanceRuns.BossXp(characterKey, record, windowEnd)
  local byName, xp = {}, {}
  for id in pairs(InstanceBosses.Killed(record)) do
    local name = InstanceBosses.Name(id)
    if name then byName[name] = id end
  end
  eachInWindow(characterKey, "killLog", record.time, windowEnd, function(kill)
    local id = kill.name and byName[kill.name]
    if id and not xp[id] then xp[id] = kill.xp end
  end)
  return xp
end

-- Beute eines Laufs: { { link, roll = Wurf-Eintrag oder nil, quantity }, ... }, Würfe zuerst
function InstanceRuns.Loot(characterKey, record, windowEnd)
  local items, rolled = {}, {}
  eachInWindow(characterKey, "rollLog", record.time, windowEnd, function(roll)
    if roll.runStart ~= record.time then return end
    local link = roll.link or roll.name or "?"
    items[#items + 1] = { link = link, roll = roll }
    rolled[link] = true
  end)
  eachInWindow(characterKey, "lootLog", record.time, windowEnd, function(entry)
    local link = entry.link or entry.name
    if link and entry.zone == record.name and (entry.quality or 0) >= LOOT_MIN_QUALITY and not rolled[link] then
      items[#items + 1] = { link = link, quantity = entry.quantity }
    end
  end)
  return items
end
