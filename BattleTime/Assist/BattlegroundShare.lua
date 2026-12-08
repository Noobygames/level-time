-- Eroberungszeiten teilen (Klick auf einen Eroberungsbalken im Schlachtfeld-Fenster oder in der Shift+Tab-Übersicht):
-- Klick sendet eine Zeile für das Ziel an die Gruppe (Instanzchat im Schlachtfeld, GroupChat.PartyChannel), Shift+Klick
-- alle laufenden Zeiten in einer Zeile. Nur aus dem Klick (Hardware-Ereignis), dasselbe Ziel höchstens alle
-- SHARE_COOLDOWN Sekunden. In Raidgruppen außerhalb von Instanzen geht die Zeile an den Schlachtzug statt an die eigene
-- Untergruppe. Sperrt Blizzard den Addon-Chat (C_ChatInfo.InChatMessagingLockdown, z.B. im Kampf oder in einer laufenden
-- PvP-Partie in WoW Forever) oder misslingt das Senden, steht die Zeile fertig im Chat-Eingabefeld: der Spieler schickt
-- sie mit Enter selbst ab. Ohne Gruppe steht sie nur im eigenen Chat.
-- Die geteilte Zeile ist immer englisch (Texte und Zielnamen), damit gemischte Gruppen sie lesen können.
local _, ns = ...
local L = ns.L
local GroupChat = ns.GroupChat
local Status = ns.BattlegroundStatus
local PoiNames = ns.BattlegroundPoiNames

local BattlegroundShare = {}
ns.BattlegroundShare = BattlegroundShare

local SHARE_COOLDOWN = 10
local SHARE_ALL_KEY = "all"
-- Absichtlich nicht lokalisiert: Chatzeilen an die Gruppe sind englisch
local SHARE_ONE = "%s: %s until captured"
local SHARE_ALL = "Captures: %s"

local lastShared = {}  -- Ziel-id oder SHARE_ALL_KEY -> GetTime() des letzten Sendens

local function minutes(seconds) return ns.BattlegroundDisplay.Minutes(seconds) end

-- "Name m:ss" (englischer Zielname)
local function timerText(entry) return string.format("%s %s", PoiNames.English(entry), minutes(entry.seconds)) end

-- Chatbefehl je Kanal für das Eingabefeld (Blizzards Globale, sonst die englischen Kürzel)
local SLASH_FOR_CHANNEL = {
  INSTANCE_CHAT = function() return SLASH_INSTANCE_CHAT1 or "/i" end,
  RAID = function() return SLASH_RAID1 or "/ra" end,
  PARTY = function() return SLASH_PARTY1 or "/p" end,
}

-- Kanal der ganzen Gruppe: Instanzchat (Schlachtfeld, Dungeonsuche), sonst Schlachtzug oder Gruppe; nil allein
local function groupChannel()
  local channel = GroupChat.PartyChannel()
  if channel == "PARTY" and IsInRaid and IsInRaid() then return "RAID" end
  return channel
end

-- Zeile ins Chat-Eingabefeld legen; true, wenn ein Eingabefeld aufging
local function openChat(text, channel)
  local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
  if not open then return false end
  open(SLASH_FOR_CHANNEL[channel]() .. " " .. GroupChat.Sanitize(text))
  return true
end

local function send(text)
  local channel = groupChannel()
  if not channel then
    ns.Print(string.format(L.BG_SHARE_LOCAL, text))
    return false
  end
  if not GroupChat.Locked() and pcall(GroupChat.Send, GroupChat.Sanitize(text), channel) then return true end
  ns.Debug("battleground", "share blocked (lockdown %s), chat box for %s", tostring(GroupChat.Locked()), channel)
  if not openChat(text, channel) then ns.Print(string.format(L.BG_SHARE_LOCAL, text)) end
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
    share(entry.id, string.format(SHARE_ONE, PoiNames.English(entry), minutes(entry.seconds)))
    return
  end
  local parts = {}
  for _, point in ipairs(Status.Objectives()) do table.insert(parts, timerText(point)) end
  if #parts > 0 then share(SHARE_ALL_KEY, string.format(SHARE_ALL, table.concat(parts, ", "))) end
end
