-- LT-743: Erweitert je Abschnitt, geänderte Seiten in der Navigation, Fußknöpfe je Reiter, eine Beschriftungskante je Abschnitt
local L = addon.L
local options = addon.OptionsWindow

wow.login()
addon.Set("optionsAdvanced", false)
SlashCmdList.LEVELTIMER("config")

local function entryOf(labelKey)
  for _, entry in ipairs(options.Search(L[labelKey])) do
    if entry.tipKey == labelKey .. "_TIP" then return entry end
  end
end

-- Sichtbarer Knopf, dessen Text so beginnt
local function buttonStarting(prefix)
  return wow.findFrame(function(f)
    local label = rawget(f, "label")
    return label and label._text and label._text:find(prefix, 1, true) == 1 and f:IsVisible() and f._scripts.OnClick ~= nil
  end)
end

-- 1. Zeile "Erweitert (n)" je Abschnitt
options.ShowPage("OPTIONS_PAGE_REMINDERS")
local interval = entryOf("REMINDER_INTERVAL")
local section = interval.item.section
expect("Einfach: erweiterter Baustein verborgen", interval.left:IsShown(), false)
local prefix = L.OPTIONS_SECTION_ADVANCED:gsub("%%d.*", "")
local row = buttonStarting("+ " .. prefix)
expectTrue("Zeile Erweitert sichtbar", row ~= nil)
row._scripts.OnClick(row)
expect("Abschnitt aufgeklappt", options.IsAdvancedOpen(section), true)
expect("erweiterter Baustein da", interval.left:IsShown(), true)
expect("globaler Modus bleibt Einfach", LevelTimerDB.optionsAdvanced, false)
expectTrue("Zeile zeigt -", buttonStarting("- " .. prefix) ~= nil)
row = buttonStarting("- " .. prefix)
row._scripts.OnClick(row)
expect("wieder zu", interval.left:IsShown(), false)
addon.Set("optionsAdvanced", true)
expect("Alle Optionen: keine Zeile", buttonStarting("+ " .. prefix), nil)
expect("Alle Optionen: Baustein da", interval.left:IsShown(), true)
addon.Set("optionsAdvanced", false)

-- 2. Punkt an Reiter und Unterseite, Zähler am Standard-Knopf
options.ShowPage("OPTIONS_PAGE_ALERT_KINDS")
local tab, sub = options.CurrentPage()
local resetButton = buttonStarting(L.OPTIONS_RESET_PAGE)
expect("Standard gesperrt bei 0", resetButton:IsEnabled(), false)
addon.Set("alertStyle", "text")
addon.Set("alertDuration", 7)
expect("Unterseite mit Punkt", options.IsNavChanged(sub), true)
expect("Reiter mit Punkt", options.IsNavChanged(tab), true)
resetButton = buttonStarting(L.OPTIONS_RESET_PAGE)
expectTrue("Standard zeigt Zahl", resetButton.label._text:find("%(%d+%)") ~= nil)
expect("Standard bedienbar", resetButton:IsEnabled(), true)
options.ResetPage(sub)
expect("Punkt weg", options.IsNavChanged(sub), false)
expect("Reiter ohne Punkt", options.IsNavChanged(tab), false)
expect("Standard wieder gesperrt", buttonStarting(L.OPTIONS_RESET_PAGE):IsEnabled(), false)

-- 3. Fußknopf von Level Time fehlt auf den Reitern eingebetteter Addons
local recap = wow.findFrame(function(f)
  local label = rawget(f, "label")
  return label and label._text == L.RECAP_TITLE and f._scripts.OnClick ~= nil
end)
options.ShowPage("OPTIONS_TAB_MAIN")
expect("Zusammenfassung auf Level-Time-Reiter", recap:IsShown(), true)
addon.OptionsCore.tabEditModes.OPTIONS_TAB_COMFORT = function() end
options.ShowPage("OPTIONS_TAB_COMFORT")
expect("Zusammenfassung auf fremdem Reiter weg", recap:IsShown(), false)
options.ShowPage("OPTIONS_TAB_MAIN")
expect("Zusammenfassung wieder da", recap:IsShown(), true)
addon.OptionsCore.tabEditModes.OPTIONS_TAB_COMFORT = nil

-- 4. Eine Beschriftungskante je Abschnitt: Dropdowns und Auswahlzeilen eines Abschnitts haben gleiche Spaltenbreite
local sections = 0
for _, widths in ipairs(options.LabelColumnWidths()) do
  sections = sections + 1
  for _, width in ipairs(widths) do
    expectTrue("Spaltenbreite mindestens 96", width >= 96)
    expect("eine Kante je Abschnitt", width, widths[1])
  end
end
expectTrue("Beschriftungen gemessen", sections > 3)
