-- Eroberungszeiten teilen (Klick auf einen Eroberungsbalken im Schlachtfeld-Fenster oder in der Shift+Tab-Übersicht):
-- Klick sendet eine Zeile für das Ziel an die Gruppe (Instanzchat im Schlachtfeld, GroupChat.PartyChannel), Shift+Klick
-- alle laufenden Zeiten (auf mehrere Zeilen verteilt, wenn sie nicht in eine Chatzeile passen).
-- Nur aus dem Klick (Hardware-Ereignis), dasselbe Ziel höchstens alle
-- SHARE_COOLDOWN Sekunden. In Raidgruppen außerhalb von Instanzen geht die Zeile an den Schlachtzug statt an die eigene
-- Untergruppe. Sperrt Blizzard den Addon-Chat (C_ChatInfo.InChatMessagingLockdown, z.B. im Kampf oder in einer laufenden
-- PvP-Partie in WoW Forever) oder misslingt das Senden, wandert nur der Text in ein schon offenes Chat-Eingabefeld
-- (BattlegroundShare: kein /i, das Eingabefeld bleibt unberührt) oder in das Kopierfeld (BattlegroundCopyField, Strg+C).
-- Ohne Gruppe steht sie nur im eigenen Chat.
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
local SHARE_ALL = "Captures: "
local PART_DELAY = 0.3  -- Sekunden zwischen mehreren Zeilen (Chat-Drossel)

local lastShared = {}  -- Ziel-id oder SHARE_ALL_KEY -> GetTime() des letzten Sendens

local function minutes(entry) return ns.BattlegroundDisplay.TimeText(entry) end

-- "Name m:ss" (englischer Zielname)
local function timerText(entry) return string.format("%s %s", PoiNames.English(entry), minutes(entry)) end

-- Kanal der ganzen Gruppe: Instanzchat (Schlachtfeld, Dungeonsuche), sonst Schlachtzug oder Gruppe; nil allein
local function groupChannel()
  local channel = GroupChat.PartyChannel()
  if channel == "PARTY" and IsInRaid and IsInRaid() then return "RAID" end
  return channel
end

-- Offenes Chat-Eingabefeld (der Spieler hat den Kanal selbst gewählt); nil, wenn keins offen ist
local function activeEditBox()
  local active = ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
  return active and active()
end

-- Zeilen, die nicht direkt gesendet werden: nur Text, kein Chatbefehl und kein Kanalwechsel (sonst schreibt unser
-- getainteter Code die Kanalfelder des Eingabefelds und Blizzard verwirft das spätere Senden); ein offenes Eingabefeld
-- bekommt eine einzelne Zeile, sonst (oder bei mehreren Teilen) zeigt das Kopierfeld sie nacheinander
local CHANNEL_SLASH = { INSTANCE_CHAT = "/i", RAID = "/raid", PARTY = "/p" }

local function handOver(parts, channel)
  local box = #parts == 1 and activeEditBox()
  if box then
    box:Insert(parts[1])
  elseif ns.BattlegroundCopyField then
    ns.BattlegroundCopyField.Show(parts, CHANNEL_SLASH[channel])
  else
    for _, part in ipairs(parts) do ns.Print(string.format(L.BG_SHARE_LOCAL, part)) end
  end
end

-- parts = Zeilen höchstens GroupChat.MAX_TEXT Bytes; true, wenn direkt gesendet
local function send(parts)
  local channel = groupChannel()
  if not channel then
    for _, part in ipairs(parts) do ns.Print(string.format(L.BG_SHARE_LOCAL, part)) end
    return false
  end
  if not GroupChat.Locked() and pcall(GroupChat.Send, parts[1], channel) then
    for index = 2, #parts do
      C_Timer.After((index - 1) * PART_DELAY, function() pcall(GroupChat.Send, parts[index], channel) end)
    end
    return true
  end
  ns.Debug("battleground", "share blocked (lockdown %s), hand over for %s", tostring(GroupChat.Locked()), channel)
  handOver(parts, channel)
  return false
end

-- Wiederholung desselben Ziels innerhalb SHARE_COOLDOWN unterdrücken; nur gesendete Zeilen zählen
local function share(key, parts)
  local now = GetTime()
  if lastShared[key] and now - lastShared[key] < SHARE_COOLDOWN then
    ns.Print(ns.Theme.Hex("muted") .. string.format(L.BG_SHARE_WAIT, math.ceil(SHARE_COOLDOWN - (now - lastShared[key]))) .. "|r")
    return
  end
  if send(parts) then lastShared[key] = now end
end

-- Alle Zeiten auf Zeilen von höchstens GroupChat.MAX_TEXT Bytes verteilen; ein Eintrag wird nie geteilt
local function allParts()
  local parts, current = {}, nil
  for _, point in ipairs(Status.Objectives()) do
    local text = timerText(point)
    if current and #current + 2 + #text <= GroupChat.MAX_TEXT then
      current = current .. ", " .. text
    else
      if current then table.insert(parts, current) end
      current = SHARE_ALL .. text
    end
  end
  if current then table.insert(parts, current) end
  return parts
end

-- entry = Ziel mit Zeit (BattlegroundStatus.Objectives()); ohne Zeit passiert nichts
function BattlegroundShare.Click(entry)
  if not entry or not entry.seconds then return end
  if not IsShiftKeyDown() then
    share(entry.id, { GroupChat.Sanitize(string.format(SHARE_ONE, PoiNames.English(entry), minutes(entry))) })
    return
  end
  local parts = allParts()
  if #parts > 0 then share(SHARE_ALL_KEY, parts) end
end
