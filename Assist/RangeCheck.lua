-- Abstandsanzeige (/lt range [Yards]): listet Gruppenmitglieder, die näher als die gewählte Entfernung stehen
-- (z.B. 10 Yards bei Onyxias Feuerball und Furcht). Quelle ist UnitDistanceSquared: laut Doku (forever, live) ohne
-- Secret-Flags und ohne Schutz (Blizzards CompactUnitFrame vergleicht den Wert im Kampf selbst), liefert die Yards
-- stufenlos. CheckInteractDistance (geschützt in der Kampfsperre, LT-661) und UnitInRange (SecretReturns, nur ~40 yd)
-- taugen dafür nicht. Gedrosselt über ns.Every, nur solange die Anzeige an ist; der Zustand wird nicht gespeichert.
-- Offen im Spiel: ob UnitDistanceSquared in Schlachtzug-Instanzen lesbare Werte liefert (Debug-Check LT713.range.sources).
local _, ns = ...
local L = ns.L

local RangeCheck = {}
ns.RangeCheck = RangeCheck

local DEFAULT_YARDS, MIN_YARDS, MAX_YARDS = 10, 1, 100
local MAX_LINES = 10
local UPDATE_SECONDS = 0.2

local active = false
local yards = DEFAULT_YARDS

local frame = CreateFrame("Frame", ns.GlobalName("RangeCheck"), UIParent)
frame:SetSize(130, 40)
frame:SetClampedToScreen(true)
frame:Hide()

local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", frame, "TOP", 0, 0)
local list = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
list:SetPoint("TOP", title, "BOTTOM", 0, -2)

RangeCheck.frame = frame

local function distanceText(value)
  return string.format(L.TARGET_RANGE_DISTANCE, value)
end

-- Entfernung in Yards oder nil (nicht prüfbar, geheim, Fehler)
local function distanceTo(unit)
  if not UnitDistanceSquared then return nil end
  local ok, squared, checked = pcall(UnitDistanceSquared, unit)
  if not ok or ns.IsSecret(squared) or ns.IsSecret(checked) or not checked or type(squared) ~= "number" then
    return nil
  end
  return math.sqrt(squared)
end

local function groupUnits()
  local raid = IsInRaid()
  local prefix, count = raid and "raid" or "party", GetNumGroupMembers()
  if not raid then count = count - 1 end
  local units = {}
  for index = 1, count do units[#units + 1] = prefix .. index end
  return units
end

-- Gruppenmitglieder (ohne dich) innerhalb der Entfernung, nächste zuerst: { { name, yards }, ... }
function RangeCheck.Nearby()
  local result = {}
  for _, unit in ipairs(groupUnits()) do
    if UnitExists(unit) and not UnitIsUnit(unit, "player") then
      local distance = distanceTo(unit)
      local dead = UnitIsDeadOrGhost(unit)
      if distance and distance < yards and not (not ns.IsSecret(dead) and dead) then
        result[#result + 1] = { name = UnitName(unit) or unit, yards = distance }
      end
    end
  end
  table.sort(result, function(a, b) return a.yards < b.yards end)
  return result
end

function RangeCheck.Update()
  if not active then
    frame:Hide()
    return
  end
  ns.Widgets.SetTextIfChanged(title, string.format(L.RANGE_TITLE, distanceText(yards)))
  local lines = {}
  for index, entry in ipairs(RangeCheck.Nearby()) do
    if index > MAX_LINES then break end
    lines[#lines + 1] = string.format("%s (%s)", entry.name, distanceText(string.format("%.0f", entry.yards)))
  end
  ns.Widgets.SetTextIfChanged(list, #lines > 0 and table.concat(lines, "\n") or L.RANGE_NONE)
  frame:SetSize(math.max(130, list:GetStringWidth() + 10, title:GetStringWidth() + 10),
    title:GetStringHeight() + list:GetStringHeight() + 4)
  frame:Show()
end

function RangeCheck.Text()
  return list:GetText()
end

local function setActive(on)
  active = on
  ns.RefreshTasks()
  RangeCheck.Update()
end

-- /lt range: aus/an; /lt range <Yards>: an mit dieser Entfernung
ns.AddCommand("range", function(argument)
  local value = tonumber(argument)
  if argument ~= "" and (not value or value < MIN_YARDS or value > MAX_YARDS) then
    ns.Print(L.RANGE_BAD)
    return
  end
  if value then
    yards = value
    setActive(true)
  else
    setActive(not active)
  end
  ns.Print(active and string.format(L.RANGE_ON, distanceText(yards)) or L.RANGE_OFF)
end)

ns.Every(UPDATE_SECONDS, RangeCheck.Update, function() return active end)

local function preview(editing)
  if editing then
    ns.Widgets.SetTextIfChanged(title, string.format(L.RANGE_TITLE, distanceText(yards)))
    ns.Widgets.SetTextIfChanged(list, L.RANGE_NONE)
    frame:Show()
  else
    RangeCheck.Update()
  end
end

ns.Frames.Register({
  id = "rangeCheck",
  frame = frame,
  label = "RANGE_TITLE_LABEL",
  labelKey = "RANGE_TITLE_LABEL",
  default = { "CENTER", "CENTER", 250, 0 },
  defaultScale = 1,
  dragWhenUnlocked = true,
  preview = preview,
  hide = function() setActive(false) end,
})
