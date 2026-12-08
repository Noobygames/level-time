-- Zeilen der Warteschlangen von Gilde und Freunden (Assist/BattlegroundGroupQueue.lua) für die Schlachtfeld-Anzeige
-- (UI/BattlegroundDisplay.lua), unter den eigenen Warteschlangen: Name in Klassenfarbe, Schlachtfeld, Wartezeit
-- (zählt lokal hoch) bzw. "Einlass bereit" mit Restzeit, "betreten" oder "abgelehnt". Nur draußen.
local _, ns = ...
local L = ns.L

local BattlegroundGroupQueueLines = {}
ns.BattlegroundGroupQueueLines = BattlegroundGroupQueueLines

-- Bekannte Schlachtfelder (Schlüssel aus Lib/QueueMessage.lua); unbekannte zeigen ihren Schlüssel
local NAME_LABELS = {
  alterac = "BG_NAME_ALTERAC", arathi = "BG_NAME_ARATHI", warsong = "BG_NAME_WARSONG", darkspear = "BG_NAME_DARKSPEAR",
}
local MAX_ROWS = 10  -- das Fenster ist klein; Einladungen stehen vorn (Sortierung in Others)
local MARK_LINES = { pop = "BG_GROUP_QUEUE_POP", ["in"] = "BG_GROUP_QUEUE_IN", out = "BG_GROUP_QUEUE_OUT" }

-- Name des Schlachtfelds, wie der Client es nennt (BattlegroundStatus.ClientName), sonst unser Text
local function battlegroundName(key)
  return ns.BattlegroundStatus.ClientName(key) or NAME_LABELS[key] and L[NAME_LABELS[key]] or key
end

local function playerName(row)
  local hex = ns.Theme.ClassHex(row.class)
  return hex and (hex .. row.name .. "|r") or row.name
end

local function line(row)
  local minutes = ns.BattlegroundDisplay.Minutes
  local name, battleground = playerName(row), battlegroundName(row.key)
  if row.state == "queued" then return string.format(L.BG_GROUP_QUEUE_LINE, name, battleground, minutes(row.seconds)) end
  local text = string.format(L[MARK_LINES[row.state]], name, battleground)
  if row.state == "pop" and row.seconds then text = text .. " " .. minutes(row.seconds) end
  return text
end

function BattlegroundGroupQueueLines.Lines()
  local lines = {}
  -- nur draußen und solange man selbst wartet (wie Fojji): sonst ginge das Fenster beim Questen auf
  if ns.BattlegroundStatus.IsInBattleground() or #ns.BattlegroundStatus.Queues() == 0 then return lines end
  local others = ns.BattlegroundGroupQueue.Others()
  for index, row in ipairs(others) do
    if index > MAX_ROWS then
      table.insert(lines, string.format(L.BG_GROUP_QUEUE_MORE, #others - MAX_ROWS))
      break
    end
    table.insert(lines, line(row))
  end
  return lines
end
