-- Schlachtfeld-Marken (LT-600, Einstellung bgDisplayMarks, Standard an; Anzeige: UI/BattlegroundDisplay.lua): Zahl der
-- Ehrenmarken je Schlachtfeld (Gegenstände, Classic-IDs; ob Forever sie als Gegenstand oder Währung führt, prüft
-- LT600.bg.marks) samt den in dieser Sitzung dazugekommenen und der Rate je Stunde Schlachtfeldzeit.
-- "Dazugekommen" summiert nur Zuwächse zwischen zwei Messungen (Ausgeben senkt den Wert, zählt nicht negativ).
-- Ereignisse nur, solange die Schlachtfeld-Anzeige und diese Einstellung an sind (ns.NewEventGroup).
local _, ns = ...
local Status = ns.BattlegroundStatus

ns.RegisterDefaults({ settings = { bgDisplayMarks = true } })

local BattlegroundMarks = {}
ns.BattlegroundMarks = BattlegroundMarks

local SECONDS_PER_HOUR = 3600
local MIN_RATE_SECONDS = 300  -- darunter ist die Stundenrate zu ungenau
-- Reihenfolge der Anzeige; label = Schlüssel der Kurzform
BattlegroundMarks.MARKS = {
  { id = 20558, label = "BG_MARK_WSG", key = "warsong" },  -- Warsongschlucht
  { id = 20559, label = "BG_MARK_AB", key = "arathi" },    -- Arathibecken
  { id = 20560, label = "BG_MARK_AV", key = "alterac" },   -- Alteractal
}

local lastCount = {}   -- id -> Zahl bei der letzten Messung
local gained = {}      -- id -> Zuwachs seit Beginn der Sitzung
local battlegroundSeconds = 0  -- abgeschlossene Aufenthalte in Schlachtfeldern
local enteredAt        -- GetTime() beim Betreten des laufenden Schlachtfelds

-- Zahl oder nil (Gegenstandszahl samt Bank; geheime Werte zählen nicht)
local function itemCount(id)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  local count = fn and fn(id, true)
  if ns.IsSecret(count) or type(count) ~= "number" then return nil end
  return count
end

-- Summe aller Marken (Gegenstandszahlen), nil ohne lesbaren Wert; Match-Verlauf (Tracking/BattlegroundHistory.lua)
function BattlegroundMarks.TotalCount()
  local total
  for _, mark in ipairs(BattlegroundMarks.MARKS) do
    local count = itemCount(mark.id)
    if count then total = (total or 0) + count end
  end
  return total
end

local function scan()
  for _, mark in ipairs(BattlegroundMarks.MARKS) do
    local count = itemCount(mark.id)
    if count then
      if lastCount[mark.id] and count > lastCount[mark.id] then
        gained[mark.id] = (gained[mark.id] or 0) + count - lastCount[mark.id]
      end
      lastCount[mark.id] = count
    end
  end
end

local function trackBattleground()
  local now = GetTime()
  if Status.IsInBattleground() then
    enteredAt = enteredAt or now
  elseif enteredAt then
    battlegroundSeconds = battlegroundSeconds + now - enteredAt
    enteredAt = nil
  end
end

function BattlegroundMarks.IsEnabled()
  return Status.IsEnabled() and ns.BattlegroundSettings.Get("bgDisplayMarks") == true
end

-- Symbol (Datei-ID) der Marke, nil ohne API oder solange das Spiel das Item nicht kennt
local function itemIcon(id)
  local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  return fn and fn(id) or nil
end

-- Symbol der Marke zu einem Schlachtfeld-Schlüssel (Lib/QueueMessage.lua), nil ohne Marke (z. B. Darkspear-Inseln)
function BattlegroundMarks.IconFor(key)
  for _, mark in ipairs(BattlegroundMarks.MARKS) do
    if mark.key == key then return itemIcon(mark.id) end
  end
end

-- { { label, count, gained, icon } } je Marke; total = Zuwachs aller Marken; rate = Zuwachs je Stunde Schlachtfeldzeit (nil
-- bei zu kurzer Zeit oder ohne Zuwachs)
function BattlegroundMarks.Get()
  scan()
  trackBattleground()
  local list, total = {}, 0
  for _, mark in ipairs(BattlegroundMarks.MARKS) do
    local add = gained[mark.id] or 0
    total = total + add
    table.insert(list, { label = mark.label, count = lastCount[mark.id] or 0, gained = add, icon = itemIcon(mark.id) })
  end
  local seconds = battlegroundSeconds + (enteredAt and GetTime() - enteredAt or 0)
  local rate = total > 0 and seconds >= MIN_RATE_SECONDS and total * SECONDS_PER_HOUR / seconds or nil
  return list, total, rate
end

local events = ns.NewEventGroup()
events.Add("BAG_UPDATE_DELAYED", nil, scan)
events.Add("PLAYER_ENTERING_WORLD", nil, trackBattleground)

ns.RegisterApply(function()
  local enabled = BattlegroundMarks.IsEnabled()
  events.SetActive(enabled)
  -- kein scan() hier: beim Anmelden sind die Beutel evtl. noch leer, das würde als Zuwachs zählen
  if enabled then trackBattleground() end
end)
