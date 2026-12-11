-- Dungeon Guide teilen: der Knopf an einem Boss oder Trash-Gegner (UI/DungeonGuideWindow.lua) postet dessen Mechaniken
-- in den Gruppenchat (GroupChat.PartyChannel: Gruppe oder Instanz-Chat). Erste Nachricht = Name, danach je Mechanik
-- eine Zeile "Typ: Text" (MechanicTips.ChatText, Zaubername als Link); die Folgenachrichten gehen über eine
-- Warteschlange im Abstand von SEND_INTERVAL, damit der Server sie nicht drosselt. Allein oder bei gesperrtem Chat
-- (GroupChat.Locked, z.B. im Bosskampf) gibt es nur eine Zeile im eigenen Chat.
--   GuideShare.Messages(unit)  Nachrichten für einen Gegner aus DungeonGuide.Pages (nil ohne Mechaniken)
--   GuideShare.Share(unit)     senden (bzw. Hinweis im eigenen Chat)
--   GuideShare.SharePage(units) alle Gegner einer Seite nacheinander senden (PageMessages liefert die Zeilen)
local _, ns = ...
local L = ns.L
local GroupChat = ns.GroupChat

local GuideShare = {}
ns.GuideShare = GuideShare

local SEND_INTERVAL = 1  -- Sekunden zwischen zwei Folgenachrichten

local queue = {}  -- noch zu sendende Nachrichten, älteste zuerst

function GuideShare.Messages(unit)
  if not unit.mechanics or #unit.mechanics == 0 then return nil end
  local messages = { string.format(L.GUIDE_SHARE_HEADER, unit.name or "?") }
  for _, mechanic in ipairs(unit.mechanics) do
    messages[#messages + 1] = ns.MechanicTips.ChatText(mechanic)
  end
  return messages
end

-- Nachrichten aller Gegner einer Seite hintereinander (nil, wenn keiner Mechaniken hat)
function GuideShare.PageMessages(units)
  local all
  for _, unit in ipairs(units) do
    local messages = GuideShare.Messages(unit)
    if messages then
      all = all or {}
      for _, message in ipairs(messages) do all[#all + 1] = message end
    end
  end
  return all
end

-- Gemeinsame Warteschlange (auch InstanceReport): die erste Zeile geht nur sofort raus, wenn nichts mehr wartet,
-- sonst käme sie zwischen die Zeilen einer früheren Ausgabe
function GuideShare.Enqueue(messages, chatType)
  local first = 1
  if #queue == 0 then
    GroupChat.SendWithLinks(messages[1], chatType)
    first = 2
  end
  for index = first, #messages do queue[#queue + 1] = messages[index] end
  ns.RefreshTasks()
end

local function send(messages, label)
  if not messages then return end
  local chatType = GroupChat.PartyChannel()
  if not chatType then
    ns.Print(L.GUIDE_SHARE_NO_GROUP)
    return
  end
  if GroupChat.Locked() then
    ns.Print(L.GUIDE_SHARE_LOCKED)
    return
  end
  ns.Debug("guide", "share %s: %s lines", label, #messages)
  GuideShare.Enqueue(messages, chatType)
end

function GuideShare.Share(unit)
  send(GuideShare.Messages(unit), unit.name)
end

-- Alle Gegner einer Seite (units wie DungeonGuide.Pages)
function GuideShare.SharePage(units)
  send(GuideShare.PageMessages(units), "page")
end

ns.Every(SEND_INTERVAL, function()
  if #queue == 0 then
    ns.RefreshTasks()  -- leer: Aufgabe ruht, bis wieder etwas ansteht
    return
  end
  if GroupChat.Locked() then return end
  local chatType = GroupChat.PartyChannel()
  if not chatType then
    queue = {}
    return
  end
  GroupChat.SendWithLinks(table.remove(queue, 1), chatType)
end, function() return #queue > 0 end)
