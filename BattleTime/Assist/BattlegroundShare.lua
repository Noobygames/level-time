-- Eroberungszeiten teilen (Klick auf einen Eroberungsbalken im Schlachtfeld-Fenster oder in der Shift+Tab-Übersicht):
-- Klick sendet eine Zeile für das Ziel an die Gruppe (Instanzchat im Schlachtfeld, GroupChat.PartyChannel), Shift+Klick
-- alle laufenden Zeiten in einer Zeile. Nur aus dem Klick (Hardware-Ereignis), dasselbe Ziel höchstens alle
-- SHARE_COOLDOWN Sekunden. Misslingt das Senden (keine Gruppe, Chat gesperrt), steht die Zeile im eigenen Chat.
local _, ns = ...
local L = ns.L
local GroupChat = ns.GroupChat
local Status = ns.BattlegroundStatus

local BattlegroundShare = {}
ns.BattlegroundShare = BattlegroundShare

local SHARE_COOLDOWN = 10
local SHARE_ALL_KEY = "all"

local lastShared = {}  -- Ziel-id oder SHARE_ALL_KEY -> GetTime() des letzten Sendens

local function minutes(seconds) return ns.BattlegroundDisplay.Minutes(seconds) end

-- "Name m:ss"
local function timerText(entry) return string.format("%s %s", entry.name, minutes(entry.seconds)) end

local function send(text)
  local channel = GroupChat.PartyChannel()
  if channel and not GroupChat.Locked() and pcall(GroupChat.Send, GroupChat.Sanitize(text), channel) then return true end
  ns.Print(string.format(L.BG_SHARE_LOCAL, text))
  return false
end

-- Wiederholung desselben Ziels innerhalb SHARE_COOLDOWN unterdrücken; nur gesendete Zeilen zählen
local function share(key, text)
  local now = GetTime()
  if lastShared[key] and now - lastShared[key] < SHARE_COOLDOWN then return end
  if send(text) then lastShared[key] = now end
end

-- entry = Ziel mit Zeit (BattlegroundStatus.Objectives()); ohne Zeit passiert nichts
function BattlegroundShare.Click(entry)
  if not entry or not entry.seconds then return end
  if not IsShiftKeyDown() then
    share(entry.id, string.format(L.BG_SHARE, entry.name, minutes(entry.seconds)))
    return
  end
  local parts = {}
  for _, point in ipairs(Status.Objectives()) do table.insert(parts, timerText(point)) end
  if #parts > 0 then share(SHARE_ALL_KEY, string.format(L.BG_SHARE_ALL, table.concat(parts, ", "))) end
end
