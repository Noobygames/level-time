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

  -- Schalterpaare: stehen zwei in verschiedenen Spalten (spaltenweise gefüllt), überlappen sie nicht und passen ins
  -- Fenster; die Seiten stehen rechts neben der Navigation (Breite 232)
  local NAV_WIDTH = 232
  for _, pair in ipairs({
    { "SHOW_XP_BAR", "AUTO_INSTANCE_TAB" },
    { "STAT_XP_RATE", "STAT_RECENT_XP_RATE" },
    { "ALERT_TOGGLE_RARE", "ALERT_TOGGLE_ELITE" },
    { "WARN_BAGS_FULL_TOGGLE", "WARN_DURABILITY_TOGGLE" },
    { "AUTO_ACCEPT_QUESTS", "AUTO_ACCEPT_SHARED" },
  }) do
    local left, right = findByLabel(L[pair[1]]), findByLabel(L[pair[2]])
    for _, switch in ipairs({ left, right }) do
      expectTrue(language .. ": " .. switch.label._text .. " passt ins Fenster",
        NAV_WIDTH + anchorX(switch) + switch:GetWidth() + addon.Widgets.CHECKBOX_LABEL_GAP + switch.label:GetStringWidth()
          <= options:GetWidth())
    end
    if anchorX(right) ~= anchorX(left) then
      local first, second = left, right
      if anchorX(second) < anchorX(first) then first, second = right, left end
      local firstEnd = anchorX(first) + first:GetWidth() + addon.Widgets.CHECKBOX_LABEL_GAP + first.label:GetStringWidth()
      expectTrue(language .. ": " .. pair[2] .. " beginnt hinter " .. pair[1], anchorX(second) > firstEnd)
    end
  end

  -- Navigation: jede Unterseite hat einen Eintrag, der in die Navigation passt
  for _, page in ipairs(addon.OptionsWindow.PageKeys()) do
    if page.sub then
      local entry = findByLabel(L[page.sub])
      expectTrue(language .. ": Eintrag " .. page.sub, entry and entry:GetWidth() <= NAV_WIDTH)
    end
  end

  -- Suchfeld steht in der Navigation
  local search = LevelTimerOptionsSearch
  expectTrue(language .. ": Suchfeld in der Navigation", search:GetWidth() < NAV_WIDTH)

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
-- Historie: Navigationsliste links (LT-795): jeder Eintrag bleibt in seiner Spalte, auch mit langen Beschriftungen;
-- die gewählte Gruppe klappt auf, die Ansichten rücken ein, der Inhalt liegt rechts daneben
---------------------------------------------------------------------------
for _, language in ipairs({ "deDE", "enUS", "frFR", "esES" }) do
  addon.Set("language", language)
  if not LevelTimerHistory:IsShown() then SlashCmdList.LEVELTIMER("history") end
  expectTrue(language .. ": Reiter Speedrun", wow.click(L.HISTORY_GROUP_SPEEDRUN))
  local navRight = 16 + addon.HistoryWindow.NAV_WIDTH
  local lastY = 0
  for _, entry in ipairs(addon.HistoryWindow.Entries()) do
    local buttons = { entry.tabButton }
    for _, view in ipairs(entry.members) do table.insert(buttons, view.subtabButton) end
    for _, button in ipairs(buttons) do
      if button:IsShown() then
        local point = button._points[1]
        expectTrue(language .. ": Eintrag " .. button.label._text .. " in der Spalte", point[4] + button:GetWidth() <= navRight)
        expectTrue(language .. ": Einträge untereinander", point[5] < lastY)
        lastY = point[5]
      end
    end
  end
  local speedrun = addon.HistoryWindow.Entries()[6]
  expectTrue(language .. ": gewählte Gruppe zeigt ihre Ansichten", speedrun.members[1].subtabButton:IsShown())
  expectTrue(language .. ": Fenster nicht höher als 680", LevelTimerHistory:GetHeight() <= 680)
  expectTrue(language .. ": Fenster nicht breiter als 1000", LevelTimerHistory:GetWidth() <= 1000)
end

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
  -- Eigene zweite Zeile bei zu wenig Platz: unten mit der schmalen Tabelle
  expect(language .. ": eine Werkzeugzeile", view:ToolbarRows(), 1)
  local labelLeft = boxLeft - 8 - addon.L.FILTER:len() * 6
  expectTrue(language .. ": Filter hinter den Buttons", labelLeft > buttonsRight)
  expect(language .. ": Suchfeld in der ersten Zeile", boxPoint[3], -2)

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
