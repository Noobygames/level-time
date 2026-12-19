-- Suche in den Einstellungen: findet Beschriftungen und Tooltip-Texte auf allen Reitern und Unterseiten, ein Treffer
-- zeigt Reiter und Unterseite, scrollt hin und hebt den Baustein kurz hervor; Sprache wechselt live.
local L = addon.L
local options = addon.OptionsWindow
local box = LevelTimerOptionsSearch

-- Treffer-Buchstaben stehen in Gold (Farbcodes); für Vergleiche ohne
local function plain(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

wow.login()
SlashCmdList.LEVELTIMER("config")
expect("keine Liste beim Öffnen", options.SearchResultRows()[1], nil)

-- Zu kurze Eingabe sucht nicht
options.SetSearchText("a")
expect("ein Zeichen: keine Liste", #options.SearchResultRows(), 0)

-- Beschriftung: "Reparieren" steht unter Komfort > Automatik
options.SetSearchText(L.AUTO_REPAIR)
local rows = options.SearchResultRows()
expectTrue("Treffer da", #rows >= 1)
local first = rows[1]
expect("Treffer zeigt die Beschriftung", plain(first.text), L.AUTO_REPAIR)
expectTrue("Treffer-Buchstaben hervorgehoben", first.text ~= L.AUTO_REPAIR)
expectTrue("Treffer zeigt den Ort mit Abschnitt",
  first.where:find(L.OPTIONS_TAB_COMFORT .. " > " .. L.COMFORT_PAGE_AUTOMATION .. " · ", 1, true) == 1)

-- Klick: Reiter und Unterseite gezeigt, Feld geleert, Baustein hervorgehoben
first.click()
local tab, sub = options.CurrentPage()
expect("Reiter Komfort", tab, "OPTIONS_TAB_COMFORT")
expect("Unterseite Automatik", sub, "COMFORT_PAGE_AUTOMATION")
expect("Feld geleert", box:GetText(), "")
expect("Liste zu", #options.SearchResultRows(), 0)
local highlight = options.Highlighted()
expectTrue("hervorgehoben", highlight ~= nil)
local repair = first.entry
expect("Hervorhebung am Schalter", highlight._points[1][2], repair.left)
expect("Hervorhebung bis zur Beschriftung", highlight._points[2][2], repair.left.label)
wow.runTimers()
expect("Hervorhebung verschwindet", options.Highlighted(), nil)

-- Tooltip-Text: ein Wort nur aus dem Tooltip findet den Schalter (Titel-Treffer zuerst)
local tipOnly = "Tooltip"  -- steht in vielen Tooltip-Texten, z.B. Quest-Effizienz
local matches = options.Search(tipOnly)
expectTrue("Tooltip-Treffer", #matches > 0)
local titleMatches, sawTip = 0, false
for _, entry in ipairs(matches) do
  local inTitle = entry.title() and entry.title():lower():find(tipOnly:lower(), 1, true)
  if inTitle then
    expect("Titel-Treffer vor Tooltip-Treffern", sawTip, false)
    titleMatches = titleMatches + 1
  else
    sawTip = true
  end
end
expectTrue("auch reine Tooltip-Treffer", sawTip)

-- Viele Treffer: höchstens 30 Zeilen plus "... und n weitere"; nichts gefunden: eine Zeile
LevelTimerOptions:SetHeight(300)  -- kleines Fenster: Liste endet am Fensterrand
options.SetSearchText("en")
expectTrue("kleines Fenster: weniger Zeilen", #options.SearchResultRows() < 31)
LevelTimerOptions:SetHeight(2000)
options.SetSearchText("")
options.SetSearchText("en")
rows = options.SearchResultRows()
expect("30 Treffer plus Rest", #rows, 31)
expect("Rest-Zeile", rows[31].text, string.format(L.OPTIONS_SEARCH_MORE, #options.Search("en") - 30))
expect("Rest-Zeile ohne Sprung", rows[31].entry, nil)

-- LT-634: Beschriftung am Wortanfang vor Treffern mitten im Wort
local ranked = options.Search("rep")
local sawInner = false
for _, entry in ipairs(ranked) do
  local title = (entry.title() or ""):lower()
  local position = title:find("rep", 1, true)
  if position then
    local start = position == 1 or title:sub(position - 1, position - 1):match("[%s%p]")
    if start then expect("Wortanfang vor Wortinnerem", sawInner, false) else sawInner = true end
  end
end

-- Tippfehler: unscharf erst bei weniger als 3 genauen Treffern
local typo = L.AUTO_REPAIR:gsub("reparieren", "reperieren")
local fuzzy = options.Search(typo)
expectTrue("Tippfehler findet", #fuzzy > 0 and fuzzy[1].title() == L.AUTO_REPAIR)

-- Pfeiltasten wählen, Enter springt zur gewählten Zeile
options.SetSearchText(L.AUTO_REPAIR)
rows = options.SearchResultRows()
box._scripts.OnArrowPressed(box, "DOWN")  -- erste Zeile
box._scripts.OnArrowPressed(box, "UP")    -- umlaufend: von der ersten auf die letzte
local last = 0
for i, row in ipairs(rows) do if row.entry then last = i end end
local wanted = rows[last].entry
box._scripts.OnEnterPressed(box)
expect("Enter: gewählte Zeile", options.Highlighted() ~= nil, true)
expect("Enter: gewählter Treffer gezeigt", select(2, options.CurrentPage()), wanted.sub and wanted.sub.key)

-- Leeres Feld zeigt die letzten Treffer (zuletzt gewählter zuerst), gemerkt im Fenster-Zustand
box._scripts.OnEditFocusGained(box)
wow.focus = box
options.SetSearchText("")
rows = options.SearchResultRows()
expectTrue("letzte Treffer", #rows >= 2 and rows[1].entry == wanted)
expect("gemerkt", LevelTimerDB.optionsWindows.LevelTimerOptions.recent[1].tip, wanted.tipKey)
options.SetSearchText("zzqqxx")
rows = options.SearchResultRows()
expect("nichts gefunden: eine Zeile", #rows, 1)
expect("nichts gefunden", rows[1].text, L.OPTIONS_SEARCH_NONE)

-- Enter springt zum ersten Treffer, auch auf eine tiefe Zeile (gescrollt)
options.SetSearchText(L.WARN_BREATH_BELOW)
box._scripts.OnEnterPressed(box)
tab, sub = options.CurrentPage()
expect("Enter: Reiter", tab, "OPTIONS_TAB_HINTS")
expect("Enter: Unterseite", sub, "OPTIONS_PAGE_WARNINGS")
local breath
for _, entry in ipairs(options.Search(L.WARN_BREATH_BELOW)) do
  if entry.tipKey == "WARN_BREATH_BELOW_TIP" then breath = entry end
end
expectTrue("gescrollt", breath.tab.scroll:GetVerticalScroll() > 62)

-- Esc leert das Feld; Treffer für Seiten selbst zeigen die Seite
options.SetSearchText("Speedrun")
box._scripts.OnEscapePressed(box)
expect("Esc leert", box:GetText(), "")
expect("Esc schließt die Liste", #options.SearchResultRows(), 0)
expect("erstes Esc: Fenster bleibt", LevelTimerOptions:IsShown(), true)
box._scripts.OnEscapePressed(box)
expect("zweites Esc schließt das Fenster", LevelTimerOptions:IsShown(), false)
LevelTimerOptions:Show()
local pageHit
for _, entry in ipairs(options.Search(L.OPTIONS_PAGE_SSF)) do
  if entry.isPage then pageHit = entry end
end
options.Reveal(pageHit)
_, sub = options.CurrentPage()
expect("Seiten-Treffer", sub, "OPTIONS_PAGE_SSF")

-- Sprache wechseln: die Suche nimmt die neuen Texte
addon.Set("language", "enUS")
expectTrue("englisch gefunden", #options.Search("Auto repair") > 0 or #options.Search(L.AUTO_REPAIR) > 0)
expect("deutsch nicht mehr", #options.Search("Automatisch reparieren"), 0)
addon.Set("language", "deDE")

-- Schließen leert die Suche
options.SetSearchText("Minimap")
LevelTimerOptions:Hide()
expect("Schließen leert", box:GetText(), "")
expect("keine Fehler", #wow.errors, 0)

-- LT-800: Trefferzahlen an der Navigation, Seiten ohne Treffer gedimmt, Seitenbeschreibung, Fußhinweis
options.SetSearchText(L.AUTO_REPAIR)
local comfortHits, comfortAlpha = options.NavHits("OPTIONS_TAB_COMFORT")
local mainHits, mainAlpha = options.NavHits("OPTIONS_TAB_MAIN")
expectTrue("Trefferzahl an Komfort", tonumber(comfortHits) >= 1)
expect("Seite mit Treffern nicht gedimmt", comfortAlpha, 1)
expect("Seite ohne Treffer ohne Zahl", mainHits, "")
expect("Seite ohne Treffer gedimmt", mainAlpha, 0.4)
options.SetSearchText("")
expect("Zahl nach der Suche weg", (options.NavHits("OPTIONS_TAB_COMFORT")), "")
expect("Dimmung nach der Suche weg", select(2, options.NavHits("OPTIONS_TAB_MAIN")), 1)
options.ShowPage("OPTIONS_TAB_MAIN")
expect("Fußhinweis", options.FooterHint(), L.OPTIONS_APPLIES_INSTANTLY)
expect("keine Fehler (LT-800)", #wow.errors, 0)
