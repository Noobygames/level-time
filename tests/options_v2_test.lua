-- Einstellungen V2 (LT-796): Navigation links mit Gruppen und aufklappenden Unterseiten, Schalter statt Haken,
-- Schalter spaltenweise gefüllt, Seite zurücksetzen im Seitenkopf.
local L = addon.L
local options = addon.OptionsWindow

wow.login()
SlashCmdList.LEVELTIMER("config")

local function findByLabel(text)
  return wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    return label and label._text == text and frame._scripts.OnClick ~= nil
  end)
end
local function anchor(frame)
  local point = frame._points[1]
  return point[#point - 1], point[#point]
end

-- Gruppen: Leveln & Inhalte, Komfort & Darstellung, Eigene Addons; Allgemein steht ganz unten, ohne Überschrift
local groups = options.NavOrder()
expect("Gruppe 1", groups[1].label, "OPTIONS_GROUP_LEVELING")
expect("Hauptfenster zuerst", groups[1].pages[1].key, "OPTIONS_TAB_MAIN")
expect("Gruppe 2", groups[2].label, "OPTIONS_GROUP_COMFORT")
expect("Gruppe 3", groups[3].label, "OPTIONS_GROUP_ADDONS")
local lastGroup = groups[#groups]
expect("Allgemein angeheftet", lastGroup.pages[#lastGroup.pages].key, "SECTION_GENERAL")
expect("angeheftete ohne Überschrift", lastGroup.label, nil)
expectTrue("Gruppentexte in allen Sprachen", L.OPTIONS_GROUP_LEVELING ~= "OPTIONS_GROUP_LEVELING")

-- Nur die gezeigte Seite klappt ihre Unterseiten auf
options.ShowPage("OPTIONS_TAB_MAIN")
local warnings = findByLabel(L.OPTIONS_PAGE_WARNINGS)
expect("Unterseite einer anderen Seite verborgen", warnings:IsShown(), false)
options.ShowPage("OPTIONS_TAB_HINTS")
expect("Unterseite der gezeigten Seite sichtbar", warnings:IsShown(), true)

-- Klick auf eine Unterseite einer nicht gezeigten Seite zeigt Seite und Unterseite
expectTrue("Unterseite Komfort > Soziales klickbar", wow.click(L.COMFORT_PAGE_SOCIAL))
local tab, sub = options.CurrentPage()
expect("Seite", tab, "OPTIONS_TAB_COMFORT")
expect("Unterseite", sub, "COMFORT_PAGE_SOCIAL")

-- Bausteine vor dem ersten Abschnitt einer Unterseite stehen in einer eigenen Karte unter der Preset-Karte der Elternseite,
-- nicht auf deren Rand
options.ShowPage("OPTIONS_PAGE_WINDOW")
local presets = options.SectionOf("SECTION_STAT_PRESETS")
local presetBottom = presets.card.fill._points[2][5]
local sizeSlider = wow.findFrame(function(frame)
  local label = rawget(frame, "label")
  return label and label._text == L.WINDOW_SIZE and frame:IsShown()
end)
expectTrue("Größe-Regler gefunden", sizeSlider ~= nil)
expectTrue("Regler unter der Preset-Karte", sizeSlider and select(2, anchor(sizeSlider)) < presetBottom - 8)

-- Schalter statt Haken: Spur 28 breit, bedient wie ein Haken
options.ShowPage("OPTIONS_PAGE_CHANGELOG")
local switch = findByLabel(L.CHANGELOG_AUTO_SHOW)
expect("Schalter 28 breit", switch:GetWidth(), 28)
local before = addon.db.changelogAutoShow
switch:SetChecked(not before)
wow.click(L.CHANGELOG_AUTO_SHOW)
expect("Schalter setzt die Einstellung", addon.db.changelogAutoShow, not before)

-- Schalter einer Gruppe stehen spaltenweise: erst links von oben nach unten, dann rechts
local builder = addon.OptionsBuilder.New({ name = "LevelTimerTestColumns", alpha = 1, title = function() return "Test" end })
builder.AddPage("OPTIONS_TAB_GENERAL")
local state = {}
local list = {}
for _, key in ipairs({ "Spalte A", "Spalte B", "Spalte C", "Spalte D", "Spalte E" }) do
  list[#list + 1] = { label = "SHOW_MINIMAP", text = function() return key end,
    get = function() return state[key] end, set = function(on) state[key] = on end }
end
builder.AddToggles(list)
builder.FinishPage()
builder.Finish()
builder.panel:Show()
builder.Refresh(addon.db)
local x1, y1 = anchor(findByLabel("Spalte A"))
local x2, y2 = anchor(findByLabel("Spalte B"))
local x3, y3 = anchor(findByLabel("Spalte C"))
local x4, y4 = anchor(findByLabel("Spalte D"))
local x5, y5 = anchor(findByLabel("Spalte E"))
expectTrue("zweiter Schalter unter dem ersten", x2 == x1 and y2 < y1)
expectTrue("dritter Schalter noch links", x3 == x1 and y3 < y2)
expectTrue("vierter Schalter rechts oben", x4 > x1 and y4 == y1)
expectTrue("fünfter Schalter rechts darunter", x5 == x4 and y5 < y4)

expect("keine Fehler", #wow.errors, 0)
