-- Texte passen in ihre Fenster: Einstellungen wachsen mit der Sprache, Unterreiter der Historie brechen um.
local L = addon.L

wow.login()

-- Klickbares Element (Schalter, Reiter) mit dieser Beschriftung; Überschriften zählen nicht
local function findByLabel(text)
  return wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    return label and label._text == text and frame._points[1] ~= nil and frame._scripts.OnClick ~= nil
  end)
end

-- x-Abstand eines Ankers "TOPLEFT", x, y zum Elternfenster
local function anchorX(frame)
  local point = frame._points[1]
  return point[#point - 1]
end

---------------------------------------------------------------------------
-- Einstellungen: Schalter in einer Zeile überlappen nicht, Sprachwahl passt ins Fenster
---------------------------------------------------------------------------
local options = LevelTimerOptions

local function checkOptions(language)
  addon.Set("language", language)
  SlashCmdList.LEVELTIMER("config")

  -- Schalterpaare in einer Zeile, je Reiter eins: links und rechts überlappen nicht. Schalter auf Unterseiten stehen
  -- rechts neben der Seitenleiste (Versatz der Unterseite)
  local function subPageOffset(frame)
    local parent = frame:GetParent()
    return parent and parent._points[1] and anchorX(parent) or 0
  end
  for _, pair in ipairs({
    { "SHOW_XP_BAR", "AUTO_INSTANCE_TAB" },
    { "STAT_XP_RATE", "STAT_RECENT_XP_RATE" },
    { "ALERT_TOGGLE_RARE", "ALERT_TOGGLE_ELITE" },
    { "WARN_BAGS_FULL_TOGGLE", "WARN_DURABILITY_TOGGLE" },
    { "AUTO_ACCEPT_QUESTS", "AUTO_ACCEPT_SHARED" },
  }) do
    local left, right = findByLabel(L[pair[1]]), findByLabel(L[pair[2]])
    local leftEnd = anchorX(left) + left:GetWidth() + addon.Widgets.CHECKBOX_LABEL_GAP + left.label:GetStringWidth()
    expectTrue(language .. ": " .. pair[2] .. " beginnt hinter " .. pair[1], anchorX(right) > leftEnd)
    expectTrue(language .. ": " .. pair[2] .. " passt ins Fenster",
      subPageOffset(right) + anchorX(right) + right:GetWidth() + right.label:GetStringWidth() <= options:GetWidth())
  end

  -- Seitenleisten: jede Unterseite beginnt rechts neben dem breitesten Eintrag aller Leisten
  local offset = subPageOffset(findByLabel(L.SHOW_XP_BAR))
  expectTrue(language .. ": Fenster-Schalter auf einer Unterseite", offset > 0)
  for _, page in ipairs(addon.OptionsWindow.PageKeys()) do
    if page.sub then
      local entry = findByLabel(L[page.sub])
      expectTrue(language .. ": Leiste " .. page.sub, entry and entry:GetWidth() < offset)
    end
  end

  -- Suchfeld links und Titel in der Mitte überlappen nicht
  local search = LevelTimerOptionsSearch
  local titleWidth = (addon.DISPLAY_NAME .. " - " .. L.SETTINGS):len() * 6
  expectTrue(language .. ": Suchfeld neben dem Titel",
    16 + search:GetWidth() + 6 <= (options:GetWidth() - titleWidth) / 2)

  -- Sprachwahl (Automatisch + vier Sprachen = Auswahlliste): Beschriftung und Knopf mit der gewählten Sprache
  addon.OptionsWindow.ShowPage("SECTION_LANGUAGE")  -- verborgene Seiten beschriften sich erst beim Zeigen
  local current
  for _, entry in ipairs(addon.languages) do
    if entry.code == language then current = entry.name end
  end
  local button = findByLabel(current)
  expectTrue(language .. ": Sprachknopf vorhanden", button ~= nil)
  expectTrue(language .. ": Sprachwahl passt ins Fenster", L.LANGUAGE:len() * 6 + button:GetWidth() < options:GetWidth())

  SlashCmdList.LEVELTIMER("config")  -- schließen
end

checkOptions("deDE")
checkOptions("frFR")
checkOptions("esES")

---------------------------------------------------------------------------
-- Historie: Unterreiter (hier Speedrun) bleiben in der Breite, der Inhalt rückt nach unten
---------------------------------------------------------------------------
addon.Set("language", "deDE")
SlashCmdList.LEVELTIMER("history")
local history = LevelTimerHistory
expectTrue("Reiter Speedrun", wow.click(L.HISTORY_GROUP_SPEEDRUN))
-- lange Beschriftungen der Unterreiter erzwingen den Umbruch (das Fenster ist breit genug für die normalen)
local speedrunKeys = { "HISTORY_TAB_RUNS", "HISTORY_TAB_RECORDS", "HISTORY_TAB_PERSONAL_RECORDS",
  "HISTORY_TAB_WORLD_RECORDS", "HISTORY_TAB_QUEST_SPLITS" }
local savedLabels = {}
for _, key in ipairs(speedrunKeys) do
  savedLabels[key] = addon.locales.deDE[key]
  addon.locales.deDE[key] = string.rep("Sehr langer Unterreiter ", 3)
end
addon.ApplySettings()

local SUBTABS_TOP = addon.HistoryWindow.SubtabsTop()
local SINGLE_ROW_HEIGHT = -SUBTABS_TOP + 22 + addon.HistoryWindow.CONTENT_HEIGHT + 16  -- eine Unterreiter-Zeile
local contentRight = 16 + addon.HistoryWindow.CONTENT_WIDTH

local mainTabs = {}
for _, tab in ipairs(addon.HistoryWindow.MainTabs()) do mainTabs[tab] = true end

-- Unterreiter: sichtbare Buttons mit Anker "TOPLEFT", x, y ab der Unterreiter-Zeile (ohne Hauptreiter)
local subtabs = {}
wow.findFrame(function(frame)
  local label = rawget(frame, "label")
  local point = frame._points[1]
  if label and not mainTabs[frame] and frame:IsShown() and point and point[1] == "TOPLEFT" and #point == 3
    and type(point[3]) == "number" and point[3] <= SUBTABS_TOP then
    table.insert(subtabs, frame)
  end
  return false
end)
expectTrue("Unterreiter gefunden", #subtabs >= #speedrunKeys)

local wrapped = false
for _, subtab in ipairs(subtabs) do
  local x, y = subtab._points[1][2], subtab._points[1][3]
  expectTrue("Unterreiter " .. subtab.label._text .. " in der Breite", x + subtab:GetWidth() <= contentRight)
  if y < SUBTABS_TOP then wrapped = true end
end
expectTrue("Unterreiter brechen in eine zweite Zeile um", wrapped)
expectTrue("Fenster wächst mit den Zeilen", history:GetHeight() > SINGLE_ROW_HEIGHT)
for _, key in ipairs(speedrunKeys) do addon.locales.deDE[key] = savedLabels[key] end
addon.ApplySettings()

-- Hauptreiter: in jeder Sprache innerhalb der Inhaltsbreite (umbrechen statt über den Rand), die Unterreiter
-- beginnen unter der letzten Hauptreiter-Zeile
for _, language in ipairs({ "deDE", "enUS", "frFR", "esES" }) do
  addon.Set("language", language)
  local lowestMain = 0
  for _, tab in ipairs(addon.HistoryWindow.MainTabs()) do
    local x, y = tab._points[1][2], tab._points[1][3]
    expectTrue(language .. ": Hauptreiter " .. tab.label._text .. " in der Breite", x + tab:GetWidth() <= contentRight)
    lowestMain = math.min(lowestMain, y)
  end
  expectTrue(language .. ": Unterreiter unter den Hauptreitern", addon.HistoryWindow.SubtabsTop() < lowestMain)
end
-- Lange Beschriftungen erzwingen den Umbruch: mehrere Zeilen, Unterreiter rücken nach unten
local chartsLabel = addon.locales.enUS.HISTORY_TAB_CHARTS
addon.locales.enUS.HISTORY_TAB_CHARTS = string.rep("Long chart tab name ", 12)
addon.Set("language", "enUS")
addon.ApplySettings()
expectTrue("Hauptreiter brechen um", addon.HistoryWindow.SubtabsTop() < SUBTABS_TOP)
addon.locales.enUS.HISTORY_TAB_CHARTS = chartsLabel
addon.Set("language", "deDE")

-- Buttons mit übersetztem Text werden so breit wie ihr Text (Historie: Charakter-Dropdown, Profil speichern)
for _, language in ipairs({ "frFR", "esES", "deDE", "enUS" }) do
  addon.Set("language", language)
  if not LevelTimerHistory:IsShown() then SlashCmdList.LEVELTIMER("history") end
  addon.HistoryWindow.ShowView("HISTORY_TAB_LEVELS")  -- eine Ansicht mit Charakter-Auswahl
  local prefix = addon.L.HISTORY_CHARACTER_BUTTON:match("^(.-)%%s")
  local characterButton = wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    return label and label._text and label._text:sub(1, #prefix) == prefix and frame._scripts.OnClick ~= nil
  end)
  expectTrue(language .. ": Charakter-Dropdown passt", characterButton
    and characterButton:GetWidth() >= characterButton:GetTextWidth())
  SlashCmdList.LEVELTIMER("config")
  local saveButton = wow.findFrame(function(frame) return frame._text == addon.L.PROFILE_SAVE end)
  expectTrue(language .. ": Speichern-Button passt", saveButton and saveButton:GetWidth() >= saveButton:GetTextWidth())
end

---------------------------------------------------------------------------
-- Tabellen: Buttons der Werkzeugzeile überdecken "Filter" und das Suchfeld nie (Speedrun > Läufe hat die meisten
-- Buttons); die Spalten passen neben die Bildlaufleiste
---------------------------------------------------------------------------
local SCROLLBAR_ROOM = 14  -- Abstand und Breite der Bildlaufleiste (TableView.lua)

local function checkToolbar(language)
  addon.Set("language", language)
  if not LevelTimerHistory:IsShown() then SlashCmdList.LEVELTIMER("history") end
  expectTrue(language .. ": Reiter Speedrun", wow.click(addon.L.HISTORY_GROUP_SPEEDRUN))
  expectTrue(language .. ": Unterreiter Läufe", wow.click(addon.L.HISTORY_TAB_RUNS))
  local view = wow.shownTable()
  local width = addon.HistoryWindow.CONTENT_WIDTH

  -- rechter Rand des letzten Buttons links oben, Suchfeld oben rechts
  local buttonsRight, box = 0, nil
  wow.findFrame(function(frame)
    if rawget(frame, "_parent") ~= view then return false end
    local point = frame._points[1]
    if point and point[1] == "TOPLEFT" and point[3] == -1 and rawget(frame, "label") then
      buttonsRight = math.max(buttonsRight, point[2] + frame:GetWidth())
    elseif point and point[1] == "TOPRIGHT" then
      box = frame
    end
    return false
  end)
  expectTrue(language .. ": Buttons gefunden", buttonsRight > 0)
  expectTrue(language .. ": Suchfeld gefunden", box ~= nil)
  local boxPoint = box._points[1]
  local boxLeft = width + boxPoint[2] - box:GetWidth()
  expectTrue(language .. ": Suchfeld in der Breite", boxLeft >= 0)
  if view:ToolbarRows() == 1 then
    local labelLeft = boxLeft - 8 - addon.L.FILTER:len() * 6
    expectTrue(language .. ": Filter hinter den Buttons", labelLeft > buttonsRight)
    expect(language .. ": Suchfeld in der ersten Zeile", boxPoint[3], -2)
  else
    expectTrue(language .. ": Suchfeld in eigener Zeile", boxPoint[3] < -2)
  end

  -- Spaltenköpfe: letzte Zelle endet vor der Bildlaufleiste
  local header = wow.findFrame(function(frame)
    local cells = rawget(frame, "cells")
    return cells and rawget(frame, "_parent") == view and cells[2]._text == addon.L.HISTORY_CHARACTER_NAME
  end)
  local last
  for _, cell in ipairs(header.cells) do
    if cell:IsShown() then last = cell end  -- abgewählte Spalten haben Breite 0
  end
  expectTrue(language .. ": Spalten passen", last._points[1][2] + last:GetWidth() <= width - SCROLLBAR_ROOM)
end

for _, language in ipairs({ "deDE", "frFR", "esES", "enUS" }) do checkToolbar(language) end

-- Zu wenig Platz für das Suchfeld daneben: eigene zweite Zeile, die Tabelle rückt nach unten
local narrow = addon.TableView.Create({
  tab = "HISTORY_TAB_RUNS",
  columns = { { header = "HISTORY_CHARACTER_NAME", width = 100, value = function(r) return r.name end } },
  records = function() return { { name = "A" } } end,
  footer = function() return {} end,
  buttons = {
    { label = "RUNS_BACKUP", onClick = function() end },
    { label = "IMPORT", onClick = function() end },
    { label = "LIVESPLIT_EXPORT", onClick = function() end },
  },
}).Create(CreateFrame("Frame"), 380, 300)
narrow:Render("x", true)
expect("schmale Tabelle: Suchfeld in zweiter Zeile", narrow:ToolbarRows(), 2)
