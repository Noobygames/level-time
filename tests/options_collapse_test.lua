-- Roadmap 406: einklappbare Abschnitte (Oberfläche > Ausblenden in Gruppen, Quests > Questlog): Klick auf die Überschrift
-- blendet die Bausteine darunter aus, die folgenden rücken nach oben; die Suche klappt wieder auf.
local L = addon.L
local options = addon.OptionsWindow

wow.login()
addon.Set("optionsAdvanced", true)  -- die Elementlisten unter Ausblenden sind erweitert
SlashCmdList.LEVELTIMER("config")
options.ShowPage("OPTIONS_PAGE_QUEST_LOG")

local function entryOf(labelKey)
  for _, entry in ipairs(options.Search(L[labelKey])) do
    if entry.tipKey == labelKey .. "_TIP" then return entry end
  end
end

local section = options.SectionOf("SECTION_QUEST_NOTICES")
expectTrue("Abschnitt Quest-Hinweise gefunden", section ~= nil)
local accept = entryOf("QUEST_PROGRESS_TOGGLE")
local progress = entryOf("QUEST_CLEANUP_TOGGLE")
local yBefore = progress.cell.y
expectTrue("Schalter sichtbar", accept.left:IsVisible())

-- Einklappen per Klick auf die Überschrift
local header = section.widgets[1]
header._scripts.OnMouseUp(header, "LeftButton")
expect("eingeklappt", options.IsCollapsed(section), true)
expect("Schalter darunter weg", accept.left:IsShown(), false)
expectTrue("folgender Abschnitt rückt hoch", progress.cell.y > yBefore)
expectTrue("Kopf zeigt Plus", header.toggle:GetTexture():find("PlusButton", 1, true) ~= nil)
expectTrue("Titel ohne Zeichen davor", header.label._text:find("^[%+%-]") == nil)
-- LT-655: eingeklappt nennt der Kopf, wie viele Schalter an sind
local count = options.SectionCount(section)
expectTrue("Zähler vorhanden", count ~= nil)
expectTrue("Kopf zeigt Zähler", header.label._text:find(count, 1, true) ~= nil)
addon.Set("announceQuestProgress", not LevelTimerDB.announceQuestProgress)
expectTrue("Zähler folgt den Werten", options.SectionCount(section) ~= count)
addon.Set("announceQuestProgress", not LevelTimerDB.announceQuestProgress)

-- Suche nach einem eingeklappten Schalter klappt auf
options.Reveal(accept)
expect("aufgeklappt", options.IsCollapsed(section), false)
expect("Schalter wieder da", accept.left:IsShown(), true)
expect("zurück an der alten Stelle", progress.cell.y, yBefore)

-- Ausblenden: Blizzard-Liste in Gruppen, jede einklappbar
options.ShowPage("COMFORT_PAGE_HIDE")
for _, key in ipairs({ "SECTION_BLIZZ_UNIT_FRAMES", "SECTION_BLIZZ_MINIMAP_BUFFS", "SECTION_BLIZZ_BARS" }) do
  local group = options.SectionOf(key)
  expectTrue("Gruppe " .. key, group ~= nil and group.collapsible)
end
local units = options.SectionOf("SECTION_BLIZZ_UNIT_FRAMES")
options.SetCollapsed(units, true)
local bars = options.SectionOf("SECTION_BLIZZ_BARS")
options.SetCollapsed(units, false)
local barsShiftOpen = bars.shift  -- ausgeblendete Zeilen "Erweitert (n)" davor zählen schon mit
options.SetCollapsed(units, true)
expectTrue("Leisten-Gruppe rückt hoch", bars.shift > barsShiftOpen)
options.SetCollapsed(units, false)
expect("wieder unten", bars.shift, barsShiftOpen)

LevelTimerOptions:Hide()
expect("keine Fehler", #wow.errors, 0)
