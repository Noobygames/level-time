-- Schlachtfeld-Anzeige (Daten: Assist/BattlegroundStatus.lua, Einstellung bgDisplay): kleines Fenster im Theme-Stil
-- (Frame LevelTimerBattleground, Edit-Modus-ID "battleground"). Von oben: Kopfzeile (Titel links, Spielstand bzw.
-- Start-Countdown rechtsbündig), Warteschlangen, im Alteractal die Stände von Türmen und Friedhöfen je Fraktion,
-- Ziele als Eroberungsbalken (UI/CaptureBar.lua, kürzeste Zeit zuerst, Klick teilt die Zeit) und Marken (gedimmt).
-- Ohne Inhalt bleibt es verborgen. Aktualisierung im Ein-Sekunden-Takt
-- (ns.Every, nur solange die Anzeige an ist), Texte nur bei Änderung gesetzt.
local _, ns = ...
local L = ns.L
local Status = ns.BattlegroundStatus

local BattlegroundDisplay = {}
ns.BattlegroundDisplay = BattlegroundDisplay

local UPDATE_SECONDS = 1
local MIN_LABEL_WIDTH = 140
local MAX_LABEL_WIDTH = 360  -- breitere Zeilen brechen um
local PADDING = 8
local GROUP_GAP = 4  -- zwischen Kopfzeile, Textblöcken, Balken und Marken
local BATTLEGROUND_WIDTH = 240  -- im Schlachtfeld feste Breite (wie die Spalte "Ziele" der Übersicht); Namen kürzen im Balken
local TITLE_STATE_GAP = 12  -- Mindestabstand zwischen Titel und Spielstand
local PANEL_ALPHA = 0.8
local SECONDS_PER_MINUTE = 60
local BAR_HEIGHT = 16
local BAR_GAP = 2
local PREVIEW_DURATION = 449
local FACTION_TINT = { Horde = "bad", Alliance = "info" }  -- wie die Übersicht (DESIGN.md)
-- Vorschau im Edit-Modus (Texte erst beim Aufruf, damit die Sprache stimmt)
local function previewQueue()
  return { string.format(L.BG_QUEUE_LINE_ESTIMATE, L.BG_PREVIEW_MAP, "1:05", "3:00") }
end
local function previewObjectives()
  return {
    { name = L.BG_PREVIEW_STABLES, seconds = 12, total = 60, attacker = "Alliance" },
    { name = L.BG_PREVIEW_FORGE, seconds = 41, total = 60, attacker = "Horde" },
  }
end

local frame = CreateFrame("Frame", ns.GlobalName("Battleground"), UIParent, "BackdropTemplate")
frame:SetSize(MIN_LABEL_WIDTH + 2 * PADDING, 40)
frame:Hide()
ns.Theme.RegisterPanel(frame, PANEL_ALPHA)
local function newText(justify, colorName)
  local fontString = frame:CreateFontString(nil, "OVERLAY", ns.Theme.Font("body"))
  fontString:SetJustifyH(justify)
  if colorName then fontString:SetTextColor(ns.Theme.RGB(colorName)) end
  return fontString
end
local title = newText("LEFT", "accent")
local state = newText("RIGHT")        -- Spielstand bzw. Countdown, rechtsbündig in der Kopfzeile
local queueText = newText("LEFT")
local standingText = newText("LEFT")
local tail = newText("LEFT", "muted")  -- Marken, gedimmt
local bars = {}
local shownText = ""

local previewing = false

-- "m:ss"
local function minutes(seconds)
  seconds = math.max(0, math.floor(seconds + 0.5))
  return string.format("%d:%02d", math.floor(seconds / SECONDS_PER_MINUTE), seconds % SECONDS_PER_MINUTE)
end
BattlegroundDisplay.Minutes = minutes

local function queueLines()
  local lines = {}
  for _, queue in ipairs(Status.Queues()) do
    if queue.estimated then
      table.insert(lines, string.format(L.BG_QUEUE_LINE_ESTIMATE, queue.name, minutes(queue.waited), minutes(queue.estimated)))
    else
      table.insert(lines, string.format(L.BG_QUEUE_LINE, queue.name, minutes(queue.waited)))
    end
  end
  return lines
end

-- Spielstand: voller Text (Zeilen, Tests) und kurzer Text für die Kopfzeile (läuft: nur die Dauer)
local function matchLine()
  if Status.IsPreparing() then
    local left = Status.StartSecondsLeft()
    local text = left and string.format(L.BG_STATE_PREPARING_TIME, minutes(left)) or L.BG_STATE_PREPARING
    return text, text
  end
  if Status.IsEngaged() then
    local duration = Status.Duration()
    return duration and string.format(L.BG_STATE_RUNNING, minutes(duration)) or nil, duration and minutes(duration) or nil
  end
  if Status.IsEnded() then
    local winner = Status.Winner()
    local text = winner and string.format(L.BG_STATE_ENDED_WINNER, winner == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE)
      or L.BG_STATE_ENDED
    return text, text
  end
  return nil
end

BattlegroundDisplay.MatchLine = matchLine  -- Spielstandtext (auch von der Übersicht genutzt)

-- Türme und Friedhöfe je Fraktion (nur Alteractal) als zwei Zeilen, Fraktionsnamen farbig; leer ohne Stand.
-- Auch von der Shift+Tab-Übersicht genutzt.
function BattlegroundDisplay.StandingLines()
  local standing = Status.Standing()
  if not standing then return {} end
  local function name(faction)
    local text = faction == "Horde" and L.THEME_HORDE or L.THEME_ALLIANCE
    return ns.Theme.Hex(FACTION_TINT[faction]) .. text .. "|r"
  end
  local horde, alliance = standing.towers.Horde, standing.towers.Alliance
  return {
    string.format(L.BG_OVERVIEW_TOWERS, name("Horde"), horde.standing, horde.total, name("Alliance"),
      alliance.standing, alliance.total),
    string.format(L.BG_OVERVIEW_GRAVEYARDS, name("Horde"), standing.graveyards.Horde, name("Alliance"),
      standing.graveyards.Alliance),
  }
end

local function objectiveLine(objective)
  return string.format(L.BG_OBJECTIVE_LINE, objective.name, minutes(objective.seconds))
end

-- Inhalt: { queue, state, stateShort, standing, objectives, foot }; Listen leer, state/stateShort nil ohne Spielstand
local function sections()
  local content = { queue = {}, standing = {}, objectives = {}, foot = {} }
  if ns.db.bgDisplayQueue then content.queue = queueLines() end
  if Status.IsInBattleground() then
    content.state, content.stateShort = matchLine()
    if ns.db.bgDisplayObjectives then
      content.objectives = Status.Objectives()
      content.standing = BattlegroundDisplay.StandingLines()
    end
  end
  -- Marken im Schlachtfeld oder solange eine Warteschlange läuft; sonst wäre das Fenster mit Marken im Beutel nie weg
  local active = #content.queue + #content.objectives + (content.state and 1 or 0) > 0
  if ns.BattlegroundMarks.IsEnabled() and (active or Status.IsInBattleground()) then
    local marks, total, rate = ns.BattlegroundMarks.Get()
    local parts = {}
    for _, mark in ipairs(marks) do
      if mark.count > 0 or mark.gained > 0 then table.insert(parts, L[mark.label] .. " " .. mark.count) end
    end
    if #parts > 0 then
      table.insert(content.foot, string.format(L.BG_MARKS_LINE, table.concat(parts, " · ")))
      if total > 0 then
        local single = total == 1  -- "+1 Marke" statt "+1 Marken"
        table.insert(content.foot, rate and string.format(single and L.BG_MARKS_GAINED_RATE_ONE or L.BG_MARKS_GAINED_RATE, total, rate)
          or string.format(single and L.BG_MARKS_GAINED_ONE or L.BG_MARKS_GAINED, total))
      end
    end
  end
  return content
end

-- Alle Zeilen der Anzeige als Text in der Reihenfolge des Fensters (ohne Kopfzeilentitel und Farbcodes)
local function textLines(content)
  local lines = {}
  for _, line in ipairs(content.queue) do table.insert(lines, line) end
  if content.state then table.insert(lines, content.state) end
  for _, line in ipairs(content.standing) do
    table.insert(lines, (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
  end
  for _, objective in ipairs(content.objectives) do table.insert(lines, objectiveLine(objective)) end
  for _, line in ipairs(content.foot) do table.insert(lines, line) end
  return lines
end

-- Alle Zeilen der Anzeige als Text (Liste von Strings, leer = nichts zu zeigen)
function BattlegroundDisplay.Lines()
  return textLines(sections())
end

local function barAt(index)
  if not bars[index] then bars[index] = ns.CaptureBar.Create(frame, { height = BAR_HEIGHT, share = true }) end
  return bars[index]
end

-- Textblock setzen und natürliche Breite messen
local function measure(fontString, lines)
  fontString:SetWidth(0)
  ns.Widgets.SetTextIfChanged(fontString, table.concat(lines, "\n"))
  fontString:SetShown(#lines > 0)
  return #lines > 0 and (fontString:GetStringWidth() or 0) or 0
end

-- Textblock unter y (Abstand vom oberen Rand) setzen; liefert das neue y
local function place(fontString, width, y)
  if not fontString:IsShown() then return y end
  fontString:SetWidth(width)
  fontString:ClearAllPoints()
  fontString:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
  return y + (fontString:GetStringHeight() or 0) + GROUP_GAP
end

local function refresh()
  local content = { queue = {}, standing = {}, objectives = {}, foot = {} }
  if previewing then
    content.queue, content.objectives = previewQueue(), previewObjectives()
    content.state = string.format(L.BG_STATE_RUNNING, minutes(PREVIEW_DURATION))
    content.stateShort = minutes(PREVIEW_DURATION)
  elseif Status.IsEnabled() then
    content = sections()
  end
  local lines = textLines(content)
  if #lines == 0 then
    shownText = ""
    frame:Hide()
    return
  end
  shownText = table.concat(lines, "\n")

  -- Breite folgt dem Inhalt (natürliche Breite von Text und Balken messen, dann begrenzen)
  title:SetWidth(0)
  ns.Widgets.SetTextIfChanged(title, L.EDIT_FRAME_BATTLEGROUND)
  state:SetWidth(0)
  ns.Widgets.SetTextIfChanged(state, content.stateShort or "")
  local headerWidth = (title:GetStringWidth() or 0) + (content.stateShort and TITLE_STATE_GAP + (state:GetStringWidth() or 0) or 0)
  local labelWidth = math.max(MIN_LABEL_WIDTH, headerWidth, measure(queueText, content.queue),
    measure(standingText, content.standing), measure(tail, content.foot))
  if Status.IsInBattleground() then
    -- Namen der Ziele ändern die Breite nicht (sonst springt der linke Rand); breiterer Text darf sie vergrößern
    labelWidth = math.max(BATTLEGROUND_WIDTH, labelWidth)
  end
  for index, objective in ipairs(content.objectives) do
    local bar = barAt(index)
    if not Status.IsInBattleground() then
      bar:SetEntry(objective)
      labelWidth = math.max(labelWidth, bar:GetWidth() or 0)
    end
  end
  labelWidth = math.min(MAX_LABEL_WIDTH, labelWidth)

  title:ClearAllPoints()
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -PADDING)
  state:SetShown(content.stateShort ~= nil)
  state:ClearAllPoints()
  state:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -PADDING)
  local y = PADDING + (title:GetStringHeight() or 0) + GROUP_GAP
  y = place(queueText, labelWidth, y)
  y = place(standingText, labelWidth, y)
  for index, bar in ipairs(bars) do
    local objective = content.objectives[index]
    bar:SetShown(objective ~= nil)
    if objective then
      bar:EnableMouse(not previewing)  -- in der Vorschau bleibt das Fenster im Edit-Modus greifbar
      bar:SetEntry(objective, labelWidth)
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -y)
      y = y + BAR_HEIGHT + BAR_GAP
    end
  end
  if #content.objectives > 0 then y = y - BAR_GAP + GROUP_GAP end
  y = place(tail, labelWidth, y)
  frame:SetWidth(labelWidth + 2 * PADDING)
  frame:SetHeight(y - GROUP_GAP + PADDING)
  frame:Show()
end

function BattlegroundDisplay.Shown() return frame:IsShown() end
-- Angezeigter Inhalt als Text (Ziele als "Name: m:ss"-Zeilen)
function BattlegroundDisplay.Text() return shownText end
function BattlegroundDisplay.Bars()
  local shown = {}
  for _, bar in ipairs(bars) do
    if bar:IsShown() then table.insert(shown, bar) end
  end
  return shown
end

ns.Frames.Register({
  id = "battleground", frame = frame, label = "EDIT_FRAME_BATTLEGROUND",
  default = { "TOPRIGHT", "TOPRIGHT", -20, -330 },
  settingsPage = "OPTIONS_TAB_TIME_DISPLAYS", clickable = true,
  preview = function(on)
    previewing = on and true or false
    refresh()
  end,
  hide = function()
    ns.SetBatch(function(db) db.bgDisplay = false end)
  end,
})

ns.Every(UPDATE_SECONDS, refresh, function() return Status.IsEnabled() or frame:IsShown() end)
ns.RegisterApply(refresh)
