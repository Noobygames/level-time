-- Zeilen der Warteschlangen von Gilde und Freunden (Assist/BattlegroundGroupQueue.lua) für die Schlachtfeld-Anzeige
-- (UI/BattlegroundDisplay.lua), unter den eigenen Warteschlangen: je Schlachtfeld eine Gruppe mit Kopfzeile (Anzahl,
-- bei eigener Schlange deine Wartezeit); die eigene Gruppe oben, danach die größte. Darunter Name in Klassenfarbe und
-- Zustand als Text in Farbe (Farbe nie allein): wartet (Zeit zählt lokal hoch), bereit, beigetreten, abgelehnt.
-- Eine eigene offene Einladung steht als "Du: Schlange offen m:ss" in ihrer Gruppe. Nur draußen. Mit bgGroupQueueOnlyMine
-- nur Schlachtfelder, für die man selbst wartet (LT-644); mit bgGroupQueueWindow zeigt sie das eigene Fenster
-- (UI/BattlegroundGroupQueueWindow.lua) statt der Schlachtfeld-Anzeige.
local _, ns = ...
local L = ns.L

local BattlegroundGroupQueueLines = {}
ns.BattlegroundGroupQueueLines = BattlegroundGroupQueueLines

-- Bekannte Schlachtfelder (Schlüssel aus Lib/QueueMessage.lua); unbekannte zeigen ihren Schlüssel
local NAME_LABELS = {
  alterac = "BG_NAME_ALTERAC", arathi = "BG_NAME_ARATHI", warsong = "BG_NAME_WARSONG", darkspear = "BG_NAME_DARKSPEAR",
}
local MARK_ICON = "|T%s:0|t "  -- Markensymbol in Zeilenhöhe vor dem Schlachtfeldnamen
local MAX_ROWS = 10  -- das Fenster ist klein; Einladungen stehen vorn, dann die längste Wartezeit (Sortierung in Others)
local ROW_TEXTS = { queued = "BG_GROUP_ROW_QUEUED", pop = "BG_GROUP_ROW_POP", ["in"] = "BG_GROUP_ROW_IN", out = "BG_GROUP_ROW_OUT" }
local ROW_COLORS = { pop = "good", ["in"] = "accent", out = "bad" }  -- wartend bleibt neutral
local INDENT = "  "

-- Name des Schlachtfelds, wie der Client es nennt (BattlegroundStatus.ClientName), sonst unser Text
local function battlegroundName(key)
  return ns.BattlegroundStatus.ClientName(key) or NAME_LABELS[key] and L[NAME_LABELS[key]] or key
end

local function playerName(row)
  local hex = ns.Theme.ClassHex(row.class)
  return hex and (hex .. row.name .. "|r") or row.name
end

-- Text des Zustands in seiner Farbe; die Farbe trägt nie allein die Bedeutung
local function row(entry)
  local minutes = ns.BattlegroundDisplay.Minutes
  local text = string.format(L[ROW_TEXTS[entry.state]], playerName(entry), minutes(entry.seconds or 0))
  local color = ROW_COLORS[entry.state] and ns.Theme.Hex(ROW_COLORS[entry.state])
  return INDENT .. (color and (color .. text .. "|r") or text)
end

-- Eigene Schlangen je Schlachtfeld-Schlüssel: { [key] = { waited = Sekunden, pop = Restzeit } }
local function ownQueues()
  local own = {}
  for _, queue in ipairs(ns.BattlegroundStatus.Queues()) do
    local key = ns.QueueMessage.KeyFor(queue.name)
    if key then
      own[key] = own[key] or {}
      if queue.ready then own[key].pop = queue.seconds else own[key].waited = queue.waited end
    end
  end
  return own
end

-- Gruppen: eigene zuerst, dann die mit den meisten Einträgen, dann nach Schlüssel
local function groups(others, own)
  local byKey, list = {}, {}
  local function group(key)
    if not byKey[key] then
      byKey[key] = { key = key, rows = {}, own = own[key] }
      table.insert(list, byKey[key])
    end
    return byKey[key]
  end
  for _, entry in ipairs(others) do table.insert(group(entry.key).rows, entry) end
  for key, mine in pairs(own) do
    if mine.pop then group(key) end  -- die eigene Einladung bleibt sichtbar, auch ohne andere
  end
  table.sort(list, function(a, b)
    if (a.own ~= nil) ~= (b.own ~= nil) then return a.own ~= nil end
    if #a.rows ~= #b.rows then return #a.rows > #b.rows end
    return a.key < b.key
  end)
  return list
end

local function header(group)
  local minutes = ns.BattlegroundDisplay.Minutes
  local icon = ns.BattlegroundMarks.IconFor(group.key)
  local name = (icon and string.format(MARK_ICON, icon) or "") .. battlegroundName(group.key)
  if group.own and group.own.waited and #group.rows > 0 then
    return string.format(L.BG_GROUP_HEAD_OWN, name, #group.rows, minutes(group.own.waited))
  end
  return string.format(L.BG_GROUP_HEAD, name, #group.rows)
end

function BattlegroundGroupQueueLines.Lines()
  local lines = {}
  -- nur draußen und solange man selbst wartet (wie Fojji): sonst ginge das Fenster beim Questen auf
  if not ns.db.bgShowGroupQueue or ns.BattlegroundStatus.IsInBattleground() or #ns.BattlegroundStatus.Queues() == 0 then
    return lines
  end
  local others = ns.BattlegroundGroupQueue.Others()
  local own = ownQueues()
  if ns.db.bgGroupQueueOnlyMine then  -- nur Schlachtfelder, für die man selbst wartet (LT-644)
    local mine = {}
    for _, entry in ipairs(others) do
      if own[entry.key] then table.insert(mine, entry) end
    end
    others = mine
  end
  local list = groups(others, own)
  -- ohne Einträge bleibt das kleine Fenster frei (keine "Niemand"-Zeile)
  if #list == 0 then return lines end
  -- Überschrift trennt fremde Schlangen von den eigenen Balken darüber
  table.insert(lines, (ns.Theme.Hex("accent") or "") .. L.SECTION_BG_GROUP_QUEUE .. "|r")
  local shown = 0
  for _, group in ipairs(list) do
    if shown >= MAX_ROWS then break end
    table.insert(lines, header(group))
    if group.own and group.own.pop then
      local text = string.format(L.BG_GROUP_OWN_POP, ns.BattlegroundDisplay.Minutes(group.own.pop))
      table.insert(lines, INDENT .. (ns.Theme.Hex("good") or "") .. text .. "|r")
    end
    for _, entry in ipairs(group.rows) do
      if shown >= MAX_ROWS then break end
      table.insert(lines, row(entry))
      shown = shown + 1
    end
  end
  if #others > shown then table.insert(lines, INDENT .. string.format(L.BG_GROUP_REST, #others - shown)) end
  return lines
end
