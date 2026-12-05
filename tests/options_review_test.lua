-- LT-587 (UI-Review): Reiter Zeit-Anzeigen nach Hinweise & Warnungen, Stil & Position oben bei den Ereignissen,
-- Erklärungen als "?" am Abschnitt, Fußleiste ohne Historie/Neue Session mit Primärknopf, Fensterhöhe gedeckelt,
-- "Einfach" zeigt nur Hauptschalter.
local L = addon.L
local options = addon.OptionsWindow

wow.login()
addon.Set("optionsAdvanced", false)
SlashCmdList.LEVELTIMER("config")

-- Reiterreihenfolge: Zeit-Anzeigen direkt nach Hinweise & Warnungen
local order = {}
for _, page in ipairs(options.PageKeys()) do
  if order[#order] ~= page.tab then order[#order + 1] = page.tab end
end
local hintsAt
for i, tab in ipairs(order) do if tab == "OPTIONS_TAB_HINTS" then hintsAt = i end end
expect("Zeit-Anzeigen nach Hinweise", order[hintsAt + 1], "OPTIONS_TAB_TIME_DISPLAYS")

-- Stil & Position ist Abschnitt der Seite Ereignisse, die eigene Seite und der verweisende Hinweis entfallen
expectTrue("Abschnitt Stil & Position", options.SectionOf("OPTIONS_PAGE_ALERT_LOOK") ~= nil)
for _, page in ipairs(options.PageKeys()) do
  expectTrue("keine Seite Stil & Position", page.sub ~= "OPTIONS_PAGE_ALERT_LOOK")
end
expect("Hinweis WARN_LOOK_HINT entfällt", L.WARN_LOOK_HINT, "WARN_LOOK_HINT")
-- Erinnerungen stehen nur noch auf einer Seite
local reminders = 0
for _, page in ipairs(options.PageKeys()) do
  if page.sub == "OPTIONS_PAGE_REMINDERS" then reminders = reminders + 1 end
end
expect("eine Erinnerungen-Seite", reminders, 1)

-- Erklärung als "?" am Abschnittskopf mit Tooltip
options.ShowPage("OPTIONS_PAGE_LEVEL_UP")
local banner = options.SectionOf("SECTION_LEVEL_UP_BANNER")
expect("Hinweis am Abschnittskopf", banner.hints[1], "LEVEL_UP_BANNER_HINT")
expect("Hinweis vor dem ersten Abschnitt wandert zum Abschnitt", options.SectionOf("SECTION_STREAM_MODE").hints[1], "STREAM_MODE_HINT")

-- Fußleiste: Layout bearbeiten (Primärknopf) und Zusammenfassung, ohne Historie und Neue Session
local function footerButton(text)
  return wow.findFrame(function(frame)
    local label = rawget(frame, "label")
    return label and label._text == text and frame._scripts.OnClick ~= nil and frame:GetParent() == LevelTimerOptions
  end)
end
expectTrue("Layout bearbeiten", footerButton(L.EDIT_MODE) ~= nil)
expect("Layout bearbeiten ist primär", footerButton(L.EDIT_MODE).primary, true)
expectTrue("Zusammenfassung", footerButton(L.RECAP_TITLE) ~= nil)
expect("keine Historie im Fuß", footerButton(L.HISTORY), nil)
-- Neue Session gibt es nur noch per Shift+Rechtsklick auf das Fenster (mit Rückfrage), der Fußknopf samt Text entfällt
expect("keine neue Session im Fuß", L.NEW_SESSION, "NEW_SESSION")

-- Höhe höchstens 680
expectTrue("Fensterhöhe gedeckelt", LevelTimerOptions:GetHeight() <= 680)

-- "Einfach": Hauptschalter sichtbar, Unteroptionen und Feineinstellungen verborgen
local function entryOf(labelKey)
  for _, entry in ipairs(options.Search(L[labelKey])) do
    if entry.tipKey == labelKey .. "_TIP" then return entry end
  end
end
options.ShowPage("OPTIONS_PAGE_LEVEL_UP")
expectTrue("Hauptschalter sichtbar", entryOf("LEVEL_UP_WINDOW_TOGGLE").left:IsVisible())
expect("Unteroption verborgen", entryOf("LEVEL_UP_COMPACT").left:IsShown(), false)
expect("Dauer verborgen", entryOf("LEVEL_UP_DURATION").left:IsShown(), false)
options.ShowPage("OPTIONS_PAGE_ALERT_KINDS")
expect("Ton der Einblendungen verborgen", entryOf("ALERT_SOUND").left:IsShown(), false)
expectTrue("Stil sichtbar", entryOf("ALERT_STYLE").left:IsVisible())

-- Instanzlimit: Warnung heißt anders als der Wert im Hauptfenster
expectTrue("Warnung: Instanzlimit", L.WARN_INSTANCE_LIMIT_TOGGLE ~= L.STAT_INSTANCE_LIMIT)

LevelTimerOptions:Hide()
expect("keine Fehler", #wow.errors, 0)
