-- Zeitachse eines Dungeon-/Raid-Laufs (Lauf-Fenster und Dungeon-Recap, LT-797): zwei Spuren untereinander, "Dieser Lauf"
-- und der Vergleichslauf (Bestzeit oder letzter Lauf) auf einer gemeinsamen Skala (längere Spur = volle Breite), je
-- besiegtem Boss ein nummerierter Marker an der Split-Zeit. Marker des eigenen Laufs: blau = schneller, orange =
-- langsamer als der Vergleich (RunDelta), ohne Vergleichszeit neutral; Marker der Vergleichsspur gedämpft. Tooltip am
-- Marker: Bossname, Zeit und Abstand. Rechts neben jeder Spur die Gesamtzeit (laufender Lauf mit "läuft").
--   local timeline = RunTimeline.Create(parent, width)
--   local bottom = timeline:Set(record, reference, referenceLabel, order, x, y)   -- order = Boss-IDs in Reihenfolge
--   timeline:Hide()
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)
local Format = ns.Format
local InstanceBosses = ns.InstanceBosses
local InstanceRuns = ns.InstanceRuns
local RunDelta = ns.RunDelta

local RunTimeline = {}
ns.RunTimeline = RunTimeline

local GAP, LINE_GAP = Widgets.GROUP_GAP, Widgets.LINE_GAP
local TRACK_HEIGHT = 16  -- Spur mit Markern
local TRACK_BAR_HEIGHT = 6
local MARKER_SIZE = 16
local MAX_MARKERS = 24
local BORDER = 1
local HEIGHT = 2 * TRACK_HEIGHT + GAP
RunTimeline.HEIGHT = HEIGHT

local function newText(parent, role, justify, colorName)
  local text = parent:CreateFontString(nil, "OVERLAY", Theme.Font(role))
  text:SetJustifyH(justify)
  text:SetWordWrap(false)
  text:SetTextColor(Theme.RGB(colorName))
  return text
end

local function newMarker(track)
  local marker = CreateFrame("Frame", nil, track.area)
  marker:SetSize(MARKER_SIZE, MARKER_SIZE)
  marker:EnableMouse(true)
  marker.border = marker:CreateTexture(nil, "ARTWORK")
  marker.border:SetAllPoints()
  marker.inner = marker:CreateTexture(nil, "ARTWORK", nil, 1)
  marker.inner:SetPoint("TOPLEFT", BORDER, -BORDER)
  marker.inner:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
  marker.inner:SetColorTexture(Theme.RGB("surface"))
  marker.number = newText(marker, "small", "CENTER", "text")
  marker.number:SetPoint("CENTER")
  Widgets.AttachTooltip(marker, function() return marker.tipTitle end, function() return marker.tipText end)
  return marker
end

-- Marker der Spur: x in Pixeln ab links, colorName = Rahmen- und Zahlenfarbe
local function setMarker(track, position, number, x, colorName, tipTitle, tipText)
  local marker = track.markers[position]
  if not marker then
    marker = newMarker(track)
    track.markers[position] = marker
  end
  marker:ClearAllPoints()
  marker:SetPoint("LEFT", track.area, "LEFT", x - MARKER_SIZE / 2, 0)
  marker.border:SetColorTexture(Theme.RGB(colorName))
  marker.number:SetTextColor(Theme.RGB(colorName))
  marker.number:SetText(tostring(number))
  marker.tipTitle, marker.tipText = tipTitle, tipText
  marker:Show()
end

local function hideMarkers(track, from)
  for position = from, #track.markers do track.markers[position]:Hide() end
end

local function setTrackShown(track, shown)
  for _, part in ipairs({ track.label, track.ends, track.area }) do part:SetShown(shown) end
end

function RunTimeline.Create(parent, width)
  local timeline = { tracks = {}, width = width }
  for index = 1, 2 do
    local track = { label = newText(parent, "label", "LEFT", "labelText"), ends = newText(parent, "body", "RIGHT", "text"),
      area = CreateFrame("Frame", nil, parent), markers = {} }
    track.area:SetHeight(TRACK_HEIGHT)
    track.back = track.area:CreateTexture(nil, "BACKGROUND")
    track.back:SetColorTexture(Theme.RGB("divider"))
    track.back:SetHeight(TRACK_BAR_HEIGHT)
    track.back:SetPoint("LEFT")
    track.back:SetPoint("RIGHT")
    track.fill = track.area:CreateTexture(nil, "BORDER")
    track.fill:SetHeight(TRACK_BAR_HEIGHT)
    track.fill:SetPoint("LEFT")
    timeline.tracks[index] = track
  end

  function timeline:Hide()
    for _, track in ipairs(self.tracks) do
      setTrackShown(track, false)
      hideMarkers(track, 1)
    end
  end

  -- Spur 1 = dieser Lauf, Spur 2 = Vergleich (nil = ausgeblendet); ab (x, y) in parent; Rückgabe: y unter der Zeitachse
  function timeline:Set(record, reference, referenceLabel, order, x, y)
    local splits = InstanceRuns.Splits(record)
    local referenceSplits = reference and InstanceRuns.Splits(reference) or {}
    local ownEnd = InstanceRuns.Seconds(record)
    local referenceEnd = reference and InstanceRuns.Seconds(reference) or 0
    local scale = math.max(1, ownEnd, referenceEnd)
    local first, second = self.tracks[1], self.tracks[2]
    first.label:SetText(L.DUNGEON_RUNS_AXIS_THIS)
    first.ends:SetText(Format.Duration(ownEnd)
      .. (record.isCurrent and (" " .. Theme.Hex("accent") .. L.DUNGEON_RUNS_STATUS_RUNNING .. "|r") or ""))
    second.label:SetText(referenceLabel or "")
    second.ends:SetText(reference and Format.Duration(referenceEnd) or "")
    second.ends:SetTextColor(Theme.RGB("textSecondary"))
    local labelWidth = Widgets.WidestText({ first.label, second.label })
    local endWidth = Widgets.WidestText({ first.ends, second.ends })
    local areaWidth = math.max(1, self.width - labelWidth - endWidth - 2 * GAP)
    for index, track in ipairs(self.tracks) do
      local shown = index == 1 or reference ~= nil
      setTrackShown(track, shown)
      local top = y + (index - 1) * (TRACK_HEIGHT + GAP)
      track.label:ClearAllPoints()
      track.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -top - LINE_GAP / 2)
      track.ends:ClearAllPoints()
      track.ends:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + self.width, -top - LINE_GAP / 2)
      track.area:ClearAllPoints()
      track.area:SetPoint("TOPLEFT", parent, "TOPLEFT", x + labelWidth + GAP, -top)
      track.area:SetWidth(areaWidth)
      track.fill:SetWidth(math.max(1, areaWidth * (index == 1 and ownEnd or referenceEnd) / scale))
      track.fill:SetColorTexture(Theme.RGB(index == 1 and (record.isCurrent and "accent" or "note") or "border"))
      local position = 0
      for number, id in ipairs(order) do
        local split = (index == 1 and splits or referenceSplits)[id]
        if shown and split and position < MAX_MARKERS then
          position = position + 1
          local color, tip = index == 1 and "note" or "muted", Format.Duration(split)
          if index == 1 and referenceSplits[id] then
            local difference = split - referenceSplits[id]
            color = RunDelta.ColorName(difference)
            tip = tip .. " " .. RunDelta.Text(difference)
          end
          setMarker(track, position, number, areaWidth * split / scale, color, InstanceBosses.Name(id) or tostring(id), tip)
        end
      end
      hideMarkers(track, position + 1)
    end
    return y + HEIGHT
  end

  return timeline
end
