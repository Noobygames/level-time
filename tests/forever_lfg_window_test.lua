-- WoW Forever: eigenes Gruppensuche-Fenster (UI/LFGWindow.lua, Assist/LFGSearch.lua) neben Blizzards (Einstiege:
-- Minikarten-Icon, Knopf an Blizzards Fenster, /lt lfg; Aufbaufehler öffnet Blizzards); Suche nur auf Klick mit
-- eigenem Sprachfilter, Liste, Filter, Detail, Flüstern/Einladen, eigener Eintrag. Todesminen (36): Quest 167 (Beute von NPC 626).
local L = addon.L
local LFGWindow = addon.LFGWindow

wow.login({ level = 22 })
wow.state.questTitles[167] = "Die Bruderschaft"
-- minLevelSuggestion = Blizzards (Classic-)Vorschlag; Level-Spannen und Sortierung kommen aus den Forever-Daten
-- (InstanceInfo): Todesminen 18-23, Schattenfang 22-30, Versunkener Tempel 50-60
wow.state.lfgActivities = {
  [900] = { mapID = 36, maxNumPlayers = 5, fullName = "Die Todesminen", shortName = "Todesminen", categoryID = 2,
    minLevelSuggestion = 15, maxLevelSuggestion = 24 },
  [901] = { mapID = 33, maxNumPlayers = 5, fullName = "Burg Schattenfang", shortName = "Schattenfang", categoryID = 2,
    minLevelSuggestion = 30, maxLevelSuggestion = 38 },
  [902] = { mapID = 109, maxNumPlayers = 5, fullName = "Versunkener Tempel", shortName = "Versunkener Tempel",
    categoryID = 2, minLevelSuggestion = 40, maxLevelSuggestion = 47 },
}
wow.state.lfgResults = {
  [7] = {
    { name = "Brakkus", level = 23, areaName = "Westfall", classFilename = "WARRIOR", assignedRole = "TANK", isLeader = true },
    { name = "Jaina", level = 20, classFilename = "MAGE", assignedRole = "DAMAGER" },
  },
  [8] = { { name = "Garrosh", level = 22, classFilename = "WARRIOR", lfgRoles = { tank = true, healer = false, dps = true } } },
  [9] = { { name = "Zu hoch", level = 40 } },
}
wow.state.lfgInfo = { [7] = { activityIDs = { 900 }, leaderName = "Brakkus", comment = "Nur Dungeonquests", age = 125,
    generalPlaystyle = 0 },  -- 0 = Enum.LFGEntryGeneralPlaystyle.None
  [8] = { activityIDs = { 900 }, leaderName = "Garrosh", age = 30 }, [9] = { activityIDs = { 900 }, leaderName = "Zu hoch", age = 5 } }
wow.state.lfgMemberCounts = { [7] = { TANK = 1, HEALER = 0, DAMAGER = 1 } }
wow.state.lfgWindow = { categories = { [2] = "Dungeons" }, activities = { [2] = { 900, 901, 902 } }, filtered = { 7, 8, 9 } }
wow.state.lfgLanguages = { filter = { enUS = true, deDE = true }, available = { "enUS", "deDE" }, defaults = { enUS = true } }

-- Dungeonliste nach Level aufsteigend, ohne Levelangabe ganz am Ende (unabhängig von der Reihenfolge der Blizzard-IDs)
wow.state.lfgActivities[903] = { mapID = 1, fullName = "Ohne Level", shortName = "Ohne Level", categoryID = 2 }
wow.state.lfgWindow.activities[2] = { 903, 902, 900, 901 }
local order = {}
for _, activity in ipairs(addon.LFGSearch.Activities(2)) do table.insert(order, activity.id) end
expect("Dungeonliste aufsteigend nach Level", table.concat(order, ","), "900,901,902,903")
wow.state.lfgActivities[903] = nil
wow.state.lfgWindow.activities[2] = { 900, 901, 902 }

local parts = LFGWindow.Parts()
local function click(button) button._scripts.OnClick(button, "LeftButton") end

-- Blizzards Fenster bleibt unberührt: Taste (Umschalten mit Reiter), Minikarten-Auge und Wer öffnen nur Blizzards
LFGVanilla_ToggleFrame(1)
expect("Blizzard: Umschalten öffnet", LFGParentFrame:IsShown(), true)
expect("Blizzard: eigenes Fenster bleibt zu", LFGWindow.IsShown(), false)
LFGVanilla_ToggleFrame(1)
expect("Blizzard: zweites Umschalten schließt", LFGParentFrame:IsShown(), false)
LFGVanilla_ToggleFrame()
LFGVanilla_ShowFrame(3)
expect("Blizzard: Reiter Wer", LFGParentFrame.selectedTab, 3)
expect("Blizzard: Wer offen, eigenes zu", LFGParentFrame:IsShown() and not LFGWindow.IsShown(), true)
LFGVanilla_ToggleFrame()
expect("Blizzard: Auge schließt", LFGParentFrame:IsShown(), false)

-- Minikarten-Icon (Standard an) schaltet unser Fenster um
local minimapButton = LFGWindow.minimapButton
expect("Minikarten-Icon sichtbar", minimapButton:IsShown(), true)
click(minimapButton)
expect("Icon öffnet", LFGWindow.IsShown(), true)
expect("Reiter Suchen gewählt", LFGWindow.panel.selectedTab, LFGWindow.TAB_SEARCH)
click(minimapButton)
expect("Icon schließt", LFGWindow.IsShown(), false)
addon.Set("lfgMinimapButton", false)
expect("Icon ausgeschaltet", minimapButton:IsShown(), false)
addon.Set("lfgMinimapButton", true)
expect("Icon wieder an", minimapButton:IsShown(), true)

-- /lt lfg schaltet um, der Knopf an Blizzards Fenster schließt dessen Fenster und öffnet unseres
SlashCmdList.LEVELTIMER("lfg")
expect("/lt lfg öffnet", LFGWindow.IsShown(), true)
SlashCmdList.LEVELTIMER("lfg")
expect("/lt lfg schließt", LFGWindow.IsShown(), false)
-- LT-351: Seitenreiter an Blizzards Fenster (nur Starter), unter LFG Forever, falls installiert
local function mouseUp(tab) tab._scripts.OnMouseUp(tab, "LeftButton", true) end
local blizzardTab = LFGWindow.blizzardTab
expect("Seitenreiter an Blizzards Fenster", blizzardTab:GetParent(), LFGParentFrame)
LFGForeverBlizzardTab = CreateFrame("Frame")
local foreverClicks = { 0 }
LFGForeverBlizzardTab:SetScript("OnMouseUp", function() foreverClicks[1] = foreverClicks[1] + 1 end)
LFGVanilla_ShowFrame(2)
local tabAnchor = { blizzardTab:GetPoint(1) }
expect("unter dem Reiter von LFG Forever", tabAnchor[2], LFGForeverBlizzardTab)
expect("Blizzards Reiter bleibt gewählt", LFGParentFrame.selectedTab, 2)
wow.state.combatLockdown = true
mouseUp(blizzardTab)
expect("im Kampf: Blizzards Fenster bleibt", LFGParentFrame:IsShown(), true)
expect("im Kampf: eigenes Fenster trotzdem offen", LFGWindow.IsShown(), true)
wow.state.combatLockdown = nil
LFGWindow.Hide()
mouseUp(blizzardTab)
expect("Reiter: Blizzards Fenster zu", LFGParentFrame:IsShown(), false)
expect("Reiter: eigenes Fenster offen", LFGWindow.IsShown(), true)
-- Gleiche Seitenleiste an unserem Fenster: Blizzards Reiter, LFG Forever, unserer
local sideTabs = LFGWindow.sideTabs
expect("Seitenleiste: fünf Reiter", #sideTabs, 5)
expect("LFG Forever sichtbar, wenn installiert", LFGWindow.lfgForeverSideTab:IsShown(), true)
expect("erster Reiter rechts am Fenster", ({ sideTabs[1]:GetPoint(1) })[2], LFGWindow.panel)
mouseUp(LFGWindow.lfgForeverSideTab)
expect("LFG Forever über dessen Reiter geöffnet", foreverClicks[1], 1)
expect("LFG Forever: eigenes Fenster zu", LFGWindow.IsShown(), false)
LFGWindow.Show()
wow.state.combatLockdown = true
mouseUp(sideTabs[3])
expect("im Kampf kein Blizzard-Fenster", LFGParentFrame:IsShown(), false)
wow.state.combatLockdown = nil
mouseUp(sideTabs[3])
expect("Reiter Wer öffnet Blizzards Fenster", LFGParentFrame.selectedTab, 3)
expect("Reiter Wer schließt unseres", LFGWindow.IsShown(), false)
LFGForeverBlizzardTab = nil
LFGParentFrame:Hide()
LFGWindow.Show()
expect("ohne LFG Forever kein Reiter", LFGWindow.lfgForeverSideTab:IsShown(), false)

-- Scheitert der Aufbau, öffnet Blizzards Fenster statt keinem
LFGWindow.Hide()
local realRefresh = LFGWindow.Refresh
LFGWindow.Refresh = function() error("Aufbau kaputt") end
click(minimapButton)
LFGWindow.Refresh = realRefresh
expect("Fehler: eigenes Fenster zu", LFGWindow.IsShown(), false)
expect("Fehler: Blizzards Fenster offen", LFGParentFrame:IsShown(), true)
LFGParentFrame:Hide()
click(minimapButton)
expect("danach öffnet es wieder", LFGWindow.IsShown(), true)
expect("vor der Suche: Hinweis", parts.emptyText:GetText(), L.LFG_STATE_START)
expect("vor der Suche keine Suche", #wow.lfgCalls, 0)

-- Suche nur auf Klick, mit eigenem Sprachfilter (Pflichtsprache enUS plus Chip deDE aus Blizzards Filter)
click(parts.searchButton)
local call = wow.lfgCalls[1]
expect("Suche aufgerufen", call[1], "Search")
expect("Kategorie", call[2], 2)
expect("Sprachfilter enthält Chip", call[5].deDE, true)
expect("Aktivitäten der Kategorie", #call[8], 3)
expect("Suchlauf zeigt Hinweis", parts.emptyText:GetText(), L.LFG_STATE_SEARCHING)
wow.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
expect("Ergebnisse blenden den Suchhinweis aus", parts.emptyText:GetText(), "")
expect("kein Seitenfenster ohne Auswahl", parts.detail:IsShown(), false)

-- Ergebnis trifft schon während Search ein (vor dem Zurückkehren): Hinweis bleibt nicht stehen
local realSearch = C_LFGList.Search
C_LFGList.Search = function(...)
  realSearch(...)
  wow.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
end
click(parts.searchButton)
C_LFGList.Search = realSearch
expect("Ereignis während Search: fertig", LFGWindow.State().status, "done")
expect("Ereignis während Search: kein Hinweis", parts.emptyText:GetText(), "")

-- Aktivitätsliste: nach Level aufsteigend, mit Level-Spanne
local activityEntries = parts.activityDropdown.entriesFn()
expect("Alle zuerst", activityEntries[1].key, 0)
expect("niedrigste Spanne zuerst", activityEntries[2].key, 900)
expect("dann nach Mindestlevel", activityEntries[3].key, 901)
expect("höchste zuletzt", activityEntries[4].key, 902)
expectTrue("Spanne im Text", activityEntries[4].text:find("(50 - 60)", 1, true) ~= nil)
-- LT-326: allein unterwegs zuerst der Abschnitt Gruppen, dann Einzelspieler (je neueste zuerst)
expect("Kopf Gruppen", parts.rows[1].section, "groups")
expect("Gruppen-Kopf mit Zahl", parts.rows[1].sectionLabel:GetText(), L.LFG_KIND_GROUPS .. " (1)")
expect("Gruppe unter dem Kopf", parts.rows[2].resultID, 7)
expect("Kopf Einzelspieler", parts.rows[3].section, "solo")
expect("neuester Einzelspieler zuerst", parts.rows[4].resultID, 9)
expect("Garrosh danach", parts.rows[5].resultID, 8)
expect("nicht mehr Zeilen", parts.rows[6] == nil or not parts.rows[6]:IsShown(), true)
expectTrue("Leiter als Titel", parts.rows[2].title:GetText():find("Brakkus", 1, true) ~= nil)
expectTrue("Krone bei Gruppen", parts.rows[2].title:GetText():find("groupfinder-icon-leader", 1, true) ~= nil)
expectTrue("keine Krone bei Einzelspielern", parts.rows[5].title:GetText():find("groupfinder-icon-leader", 1, true) == nil)
expectTrue("Aktivität mit Level-Spanne", parts.rows[2].activity:GetText():find("20-23", 1, true) ~= nil)
expectTrue("Kommentar ohne Spielstil", parts.rows[2].comment:GetText():find("Nur Dungeonquests", 1, true) ~= nil)
expectTrue("Einzelspieler zeigt Rollen", parts.rows[5].roles:GetText():find("tank", 1, true) ~= nil)
expectTrue("Rolle je Mitglied", parts.rows[2].roles:GetText():find("dps", 1, true) ~= nil)
-- LT-305: Karten wie Blizzard: freie Plätze als leere Symbole (2 von 5 belegt), Kopf und Karte verschieden hoch
local _, emptySlots = parts.rows[2].roles:GetText():gsub("groupfinder%-icon%-emptyslot", "")
expect("drei freie Plätze", emptySlots, 3)
expectTrue("Karte höher als Kopf", parts.rows[2]:GetHeight() > parts.rows[1]:GetHeight())
expect("Kopf ohne Kartenteile", parts.rows[1].title:IsShown(), false)
expect("Karte ohne Kopfteile", parts.rows[2].sectionLabel:IsShown(), false)
-- Ohne Auswahl: kein Seitenfenster, keine grauen Knöpfe, stattdessen ein Hinweis (LT-584)
expect("ohne Auswahl kein Seitenfenster", parts.detail:IsShown(), false)
expect("ohne Auswahl kein Flüstern", parts.whisperButton:IsShown(), false)
expect("ohne Auswahl kein Einladen", parts.inviteButton:IsShown(), false)
expect("Aktionsknopf im Seitenfenster", parts.whisperButton:GetParent(), parts.detail)
expect("Hinweis ohne Auswahl", parts.hintText:GetText(), L.LFG_SELECT_HINT)
expect("Rollenabfrage im Reiter Eigene Gruppe", parts.rolePollButton:GetParent(), LFGWindow.listingContainer)
expect("drei Reiter", #parts.tabs, 3)
expect("Fensterhöhe 680", LFGWindow.HEIGHT, 680)
expect("keine Karte gewählt", parts.rows[2].selected, false)
-- In einer Gruppe sucht man Leute: Einzelspieler oben
wow.state.inGroup = true
LFGWindow.Refresh()
expect("in Gruppe: Einzelspieler oben", parts.rows[1].section, "solo")
wow.state.inGroup = nil
LFGWindow.Refresh()
-- Abschnitt einklappen und wieder aufklappen
parts.rows[3]._scripts.OnClick(parts.rows[3], "LeftButton")
expect("eingeklappt: Kopf bleibt", parts.rows[3].section, "solo")
expect("eingeklappt: Karten weg", parts.rows[4]:IsShown(), false)
expect("eingeklappt: Zeichen", parts.rows[3].collapsed, true)
expect("eingeklappt: Zahl zählt alle", #LFGWindow.State().results, 3)
parts.rows[3]._scripts.OnClick(parts.rows[3], "LeftButton")
expect("aufgeklappt", parts.rows[4].resultID, 9)
expect("aufgeklappt: Zeichen", parts.rows[3].collapsed, false)

-- "Passend für mich": Level 40 passt nicht zu Level 22; Aktivitäten nach Level-Spanne (Todesminen und Schattenfang),
-- Suche nur mit passenden
parts.fitCheck:SetChecked(true)
parts.fitCheck._scripts.OnClick(parts.fitCheck)
expect("Passend: nur Aktivitäten zum Level", #parts.activityDropdown.entriesFn(), 3)
expect("Passend: Todesminen", parts.activityDropdown.entriesFn()[2].key, 900)
wow.lfgCalls = {}
click(parts.searchButton)
expect("Passend: Suche nur mit passenden Aktivitäten", #wow.lfgCalls[1][8], 2)
expect("Passend: Aktivität 900", wow.lfgCalls[1][8][1], 900)
wow.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
expect("Passend: Level 40 weg", parts.rows[4].resultID, 8)
expect("Passend: nur vier Zeilen", parts.rows[5]:IsShown(), false)
parts.fitCheck:SetChecked(false)
parts.fitCheck._scripts.OnClick(parts.fitCheck)
expect("ohne Filter wieder fünf Zeilen", parts.rows[5]:IsShown(), true)

-- LT-347: Trefferzahl getrennt nach Gruppen und Einzelspielern, Abschnittskopf mit Tooltip
expect("nichts ausgeblendet: keine Zahl", parts.countText:GetText(), "")
parts.rows[1]._scripts.OnEnter(parts.rows[1])
expectTrue("Kopf erklärt Einklappen", table.concat(GameTooltip._lines or {}, " "):find(L.LFG_SECTION_TIP, 1, true) ~= nil)

-- Weitere Filter: Ansicht im Seitenfenster, die Liste bleibt; Sprachen unter "Erweitert"
click(parts.moreButton)
local view = parts.filterView.parts
expect("Filteransicht offen", parts.filterView.frame:IsShown(), true)
expect("Filter im Seitenfenster", parts.detail:IsShown(), true)
expect("Liste bleibt bei offenen Filtern", parts.rows[1]:IsShown(), true)
expect("kein Suchhinweis über den Filtern", parts.emptyText:GetText(), "")
expect("Sprachen eingeklappt", view.languageChecks[1], nil)
click(view.advancedButton)
expect("Pflichtsprache nicht abwählbar", view.languageChecks[1]:IsEnabled(), false)
expect("Sprache als Haken", view.languageChecks[2]:GetChecked(), true)
view.languageChecks[2]:SetChecked(false)
view.languageChecks[2]._scripts.OnClick(view.languageChecks[2])
expect("Sprache abgewählt", addon.LFGSearch.Languages()[2].enabled, false)
view.languageChecks[2]:SetChecked(true)
view.languageChecks[2]._scripts.OnClick(view.languageChecks[2])
view.groupChecks[1]:SetChecked(true)  -- Tank frei: Gruppe 7 hat einen Tank, bleibt aber wegen Schaden frei? nein: weg
view.groupChecks[1]._scripts.OnClick(view.groupChecks[1])
expectTrue("Weitere Filter zählt Sprache und Rolle", parts.moreButton:GetText():find("(2)", 1, true) ~= nil)
expect("Tank frei: Gruppe 7 weg", parts.rows[1].section, "solo")
expect("Tank frei: nur Einzelspieler", parts.rows[2]:IsShown() and parts.rows[2].section == false, true)
-- Alles ausgeblendet: Hinweis mit Zahl und Knopf zum Zurücksetzen (statt "Keine Gruppen gefunden")
view.playerChecks[1]:SetChecked(false)
LFGWindow.State().fitOnly = false
addon.LFGFilters.Get().levelMin = 99
LFGWindow.Refresh()
expect("alles ausgeblendet: Zahl", parts.emptyText:GetText(), string.format(L.LFG_STATE_HIDDEN, 3))
expect("alles ausgeblendet: Knopf", parts.resetFiltersButton:IsShown(), true)
expect("oben: n ausgeblendet", parts.countText:GetText(), string.format(L.LFG_HIDDEN_COUNT, 3))
click(parts.resetFiltersButton)
expect("Zurücksetzen: Treffer wieder da", #LFGWindow.State().results, 3)
expect("Zurücksetzen: Knopf weg", parts.resetFiltersButton:IsShown(), false)
click(parts.moreButton)
expect("Filteransicht zu", parts.filterView.frame:IsShown(), false)
expect("Filteransicht zu: kein Seitenfenster", parts.detail:IsShown(), false)

-- Mit Treffern schließen und wieder öffnen (LT-309: die Titel-Farbe warf hier, das Fenster blieb zu)
LFGWindow.Hide()
click(minimapButton)
expect("mit Treffern wieder offen", LFGWindow.IsShown(), true)
expectTrue("Titel-Farbe gesetzt", parts.rows[2].title._textColor[3] ~= nil)

-- Layout: die Filterzeile liegt unter dem Porträtring am linken Rand, jede Zeile hängt an der vorigen
local function anchorOf(frame)
  local point, relative, relativePoint, x, y = unpack(frame._points[#frame._points])
  return { point = point, relative = relative, relativePoint = relativePoint, x = x or 0, y = y or 0 }
end
local fitAnchor = anchorOf(parts.fitCheck)
-- parts.categoryDropdown ist die des Reiters Eigene Gruppe; die Aktivität hängt rechts an der Kategorie der Suche
local searchCategory = anchorOf(parts.activityDropdown).relative
expect("Kategorie am linken Rand", anchorOf(searchCategory).x, LFGWindow.PAD)
expectTrue("Kategorie unter dem Porträt", anchorOf(searchCategory).y <= -60)
expectTrue("Passend unter der Kategorie", fitAnchor.relative == searchCategory
  and fitAnchor.relativePoint == "BOTTOMLEFT" and fitAnchor.x == 0 and fitAnchor.y < 0)
local moreAnchor = anchorOf(parts.moreButton)
expectTrue("Weitere Filter unter Suchen", moreAnchor.relative == parts.searchButton and moreAnchor.y < 0)
expectTrue("Kopf unter Weitere Filter", anchorOf(parts.header).relative == parts.moreButton)
expectTrue("Filteransicht im Seitenfenster", anchorOf(parts.filterView.frame).relative == parts.detail)
-- Viele Sprachen: Kästchen brechen um und bleiben in der Breite
wow.state.lfgLanguages.available = { "enUS", "deDE", "frFR", "esES", "ruRU", "ptBR", "itIT", "koKR", "zhCN", "zhTW",
  "esMX", "ptPT", "enGB", "nlNL" }
click(parts.moreButton)
view = parts.filterView.parts
local filterWidth = LFGWindow.DETAIL_WIDTH - 2 * LFGWindow.DETAIL_SIDE
local wrapped, firstY = false, nil
for _, check in ipairs(view.languageChecks) do
  local anchor = anchorOf(check)
  firstY = firstY or anchor.y
  expectTrue("Kästchen in der Breite", anchor.x + 28 + check.label:GetStringWidth() <= filterWidth)
  wrapped = wrapped or anchor.y < firstY
end
expect("Kästchen brechen um", wrapped, true)
wow.state.lfgLanguages.available = { "enUS", "deDE" }
click(parts.moreButton)

-- Detail: Mitglieder, Quest, Aktionen
parts.rows[2]._scripts.OnClick(parts.rows[2], "LeftButton")
expect("Gruppe gewählt", LFGWindow.State().selected, 7)
expect("Karte markiert", parts.rows[2].selected, true)
expect("andere Karte nicht markiert", parts.rows[5].selected, false)
expect("mit Auswahl Flüstern an", parts.whisperButton:IsEnabled(), true)
expect("Seitenfenster bei Auswahl", parts.detail:IsShown(), true)
local text = parts.detailText:GetText()
expectTrue("Detail: Mitglied", text:find("Brakkus", 1, true) ~= nil)
expectTrue("Detail: Quest", text:find("Die Bruderschaft", 1, true) ~= nil)
expect("Detail: Alter als Label-Wert", parts.detailFields.age.value:GetText(), "2m 05s")
expectTrue("Detail: Level-Spanne", parts.detailFields.level.value:GetText():find("20-23", 1, true) ~= nil)
click(parts.whisperButton)
-- Flüstervorlage (LT-390): Platzhalter, Standardtext, 255-Byte-Grenze, Senden nur auf Klick
local sent = wow.sentChat[#wow.sentChat]
expect("Flüstern: Standardvorlage an den Leiter", sent.chatType, "WHISPER")
expectTrue("Flüstern: Level und Dungeon ersetzt", sent.message:find("22", 1, true) and sent.message:find("Die Todesminen", 1, true))
expectTrue("Flüstern: keine offenen Platzhalter", not sent.message:find("{", 1, true))
-- LT-584: eine Gruppe zeigt nur Flüstern, Symbol auf der Karte erst nach dem Flüstern, Haken nach der Antwort
expect("Gruppe: Flüstern sichtbar", parts.whisperButton:IsShown(), true)
expect("Gruppe: Einladen unsichtbar", parts.inviteButton:IsShown(), false)
expectTrue("Karte: Flüster-Symbol", parts.rows[2].title:GetText():find("UI-ChatIcon-Chat-Up", 1, true) ~= nil)
expectTrue("Karte: noch keine Antwort", parts.rows[2].title:GetText():find("ReadyCheck-Ready", 1, true) == nil)
expect("Flüster-Status angeflüstert", addon.LFGWhispers.Status("Brakkus"), "whispered")
addon.Set("lfgWhisperTemplate", "{level} {class}  {dungeon} {unbekannt}")
expectTrue("Vorlage: eigener Text", addon.LFGSearch.WhisperText(addon.LFGSearch.Summary(7)):find("22 .+ Die Todesminen {unbekannt}") ~= nil)
addon.Set("lfgWhisperTemplate", "Hallo! {class} ({role}), Level {level}.")
expect("Vorlage: ohne Rolle keine leeren Klammern", addon.LFGSearch.WhisperText(addon.LFGSearch.Summary(7)):find("()", 1, true), nil)
addon.Set("lfgWhisperTemplate", string.rep("ä", 200))
local long = addon.LFGSearch.WhisperText()
expectTrue("Vorlage: höchstens 255 Bytes, kein halbes Zeichen", #long <= 255 and #long % 2 == 0)
addon.Set("lfgWhisperTemplate", "")
parts.rows[5]._scripts.OnClick(parts.rows[5], "LeftButton")
expect("Einzelspieler: Einladen sichtbar", parts.inviteButton:IsShown(), true)
expect("Einzelspieler: Flüstern unsichtbar", parts.whisperButton:IsShown(), false)
expect("Einzelspieler einladbar", parts.inviteButton:IsEnabled(), true)
click(parts.inviteButton)
expect("Einladung", wow.socialActions[#wow.socialActions][1], "invite")
expect("Einladung an den Leiter", wow.socialActions[#wow.socialActions][2], "Garrosh")

-- Eigene Gruppe: eintragen, aktualisieren, austragen
LFGWindow.SetTab(1)
expect("kein Eintrag", parts.listingStatus:GetText(), L.LFG_LISTING_NONE)
expect("ohne Aktivität kein Eintragen", parts.postButton:IsEnabled(), false)
expect("Grund im Hinweis", parts.listingNotice:GetText(), L.LFG_NOTICE_NO_ACTIVITY)
expect("Kategorie vorbelegt", LFGWindow.State().listingCategoryID, 2)
expect("Liste nur mit passender Aktivität", parts.activityRows[1].activityID, 900)
expect("Liste: Schattenfang passt auch", parts.activityRows[2].activityID, 901)
expect("Liste: dritte Zeile leer", parts.activityRows[3]:IsShown(), false)
parts.allLevelsCheck:SetChecked(true)
parts.allLevelsCheck._scripts.OnClick(parts.allLevelsCheck)
expect("Alle Stufen: niedrigste Spanne zuerst", parts.activityRows[1].activityID, 900)
expect("Alle Stufen: Spanne rechts", parts.activityRows[3].level:GetText(), "(50 - 60)")
expect("Alle Stufen: drei Zeilen", parts.activityRows[3].activityID, 902)
parts.activityRows[1]._scripts.OnClick(parts.activityRows[1], "LeftButton")
expect("Aktivität gewählt", LFGWindow.State().listingActivities[900], true)
expect("ohne Spielstil kein Eintragen", parts.postButton:IsEnabled(), false)
parts.playstyleDropdown.pick(1)
expect("mit Spielstil eintragbar", parts.postButton:IsEnabled(), true)
parts.roleChecks.TANK:SetChecked(true)
parts.newPlayerCheck:SetChecked(true)
wow.lfgCalls = {}
click(parts.postButton)
expect("Rollen gesetzt", wow.lfgCalls[1][1], "SetRoles")
expect("Rolle Tank", wow.lfgCalls[1][2].tank, true)
expect("Eintrag erstellt", wow.lfgCalls[2][1], "CreateListing")
expect("Aktivität im Eintrag", wow.lfgCalls[2][2].activityIDs[1], 900)
expect("einsteigerfreundlich", wow.lfgCalls[2][2].newPlayerFriendly, true)
expect("Spielstil im neuen Eintrag", wow.lfgCalls[2][2].generalPlaystyle, 1)
expect("Voicechat im Eintrag", wow.lfgCalls[2][2].voiceMode, nil)
wow.state.lfgWindow.entry = { activityIDs = { 900 }, newPlayerFriendly = true }
wow.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
expectTrue("Status nennt die Aktivität", parts.listingStatus:GetText():find("Todesminen", 1, true) ~= nil)
wow.lfgCalls = {}
click(parts.postButton)
expect("Eintrag aktualisiert", wow.lfgCalls[2][1], "UpdateListing")
expect("Aktualisierung ohne Spielstil", wow.lfgCalls[2][2].generalPlaystyle, nil)
click(parts.unlistButton)
expect("Eintrag entfernt", wow.lfgCalls[3][1], "RemoveListing")

-- Geänderter Eintrag vom Server ersetzt die Eingaben: Aktivitäten, Einsteiger, Rollen, Voicechat
local firstEntry, firstRoles = wow.state.lfgWindow.entry, wow.state.lfgRoles
wow.state.lfgWindow.entry = { activityIDs = { 901, 902 }, newPlayerFriendly = false, voiceMode = 2, generalPlaystyle = 3 }
wow.state.lfgRoles = { healer = true }
wow.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
local listing = LFGWindow.State()
expect("Eintrag geladen: alte Aktivität abgewählt", listing.listingActivities[900], nil)
expect("Eintrag geladen: neue Aktivitäten", listing.listingActivities[901] and listing.listingActivities[902], true)
expect("Eintrag geladen: Einsteiger", parts.newPlayerCheck:GetChecked(), false)
expect("Eintrag geladen: Rolle Heiler", parts.roleChecks.HEALER:GetChecked(), true)
expect("Eintrag geladen: Rolle Tank aus", parts.roleChecks.TANK:GetChecked(), false)
expect("Eintrag geladen: Voicechat", listing.voiceMode, 2)
expect("Eintrag geladen: Spielstil", listing.playstyle, 3)
wow.state.lfgWindow.entry, wow.state.lfgRoles = firstEntry, firstRoles
wow.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")

-- Nur der Leiter darf den Eintrag ändern
wow.state.inGroup = true
LFGWindow.Refresh()
expectTrue("Hinweis für Mitglieder", parts.listingNotice:GetText() == L.LFG_LEADER_ONLY)
expect("Mitglied darf nicht eintragen", parts.postButton:IsEnabled(), false)

-- Lange Liste: Bildlaufleiste und Mausrad verschieben die sichtbaren Zeilen
LFGWindow.SetTab(2)
for id = 10, 29 do
  wow.state.lfgResults[id] = { { name = "Spieler" .. id, level = 22, classFilename = "MAGE" } }
  wow.state.lfgInfo[id] = { activityIDs = { 900 }, leaderName = "Spieler" .. id, age = id }
  table.insert(wow.state.lfgWindow.filtered, id)
end
click(parts.searchButton)
wow.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
local total = #LFGWindow.State().results
expect("23 Treffer", total, 23)
expect("Leiste sichtbar", parts.scrollBar:IsShown(), true)
local first = parts.rows[1].resultID
parts.scrollBar:SetValue(5)
parts.scrollBar._scripts.OnValueChanged(parts.scrollBar, 5)
expect("Leiste verschiebt die Liste", LFGWindow.State().offset, 5)
expectTrue("andere erste Zeile", parts.rows[1].resultID ~= first)
LFGWindow.State().offset = 0
LFGWindow.Refresh()
local searchFrame = LFGWindow.searchContainer
searchFrame._scripts.OnMouseWheel(searchFrame, -1)
expect("Mausrad scrollt drei Zeilen", LFGWindow.State().offset, 3)
searchFrame._scripts.OnMouseWheel(searchFrame, -10)
expect("Mausrad endet am Listenende", LFGWindow.State().offset, #LFGWindow.State().lines - 7)  -- 512 px Liste: sieben Zeilen am Ende

-- Flüster-Verlauf (LT-389): nur angeflüsterte Leiter, neueste zuerst, Obergrenze, Klick öffnet den Chat
local Whispers = addon.LFGWhispers
wow.fire("CHAT_MSG_WHISPER", "Fremder Text", "Fremder-Realm")
expect("Verlauf: Fremde nicht", #Whispers.GetEntries(), 0)
wow.fire("CHAT_MSG_WHISPER_INFORM", sent.message, "Brakkus")
wow.fire("CHAT_MSG_WHISPER", "Ja, komm mit", "Brakkus-Realm")
expect("Verlauf: Senden und Antwort", #Whispers.GetEntries(), 2)
expect("Verlauf: neueste zuerst", Whispers.GetEntries()[1].text, "Ja, komm mit")
expect("Flüster-Status geantwortet", Whispers.Status("Brakkus"), "replied")
LFGWindow.SetTab(LFGWindow.TAB_CONTACTS)
expect("Reiter Kontakte zeigt Flüstern", LFGWindow.contactsContainer:IsShown(), true)
expect("Reiter Flüstern zeigt Zeilen", parts.whisperRows[2]:IsShown(), true)
expect("Reiter: Kopf der Antwort", parts.whisperRows[1].head:GetText():find("Von Brakkus-Realm", 1, true) ~= nil, true)
click(parts.whisperRows[1])
expect("Klick öffnet den Chat", wow.socialActions[#wow.socialActions][2], "Brakkus-Realm")
for i = 1, Whispers.MAX_ENTRIES + 3 do wow.fire("CHAT_MSG_WHISPER", "x" .. i, "Brakkus") end
expect("Verlauf: Obergrenze", #Whispers.GetEntries(), Whispers.MAX_ENTRIES)
expect("Prüfung: alle Ereignisse lesbar", Whispers.Stats().readable, Whispers.Stats().seen)
-- Mitspieler (LT-392): Gruppenliste merkt sich Spieler, Abbrecher nur in einer Instanz, Klick bewertet, Marker in der Suche
local Players = addon.LFGPlayers
wow.state.units.party1 = { name = "Brakkus" }
wow.state.units.party2 = { name = "Lunaria" }
wow.state.inGroup, wow.state.groupSize = true, 3
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: zwei gemerkt", #Players.GetList(), 2)
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Gehen draußen ist kein Abbruch", Players.Stats().leavers, 0)
wow.state.units.party2 = { name = "Lunaria" }
wow.state.groupSize = 3
wow.fire("GROUP_ROSTER_UPDATE")
wow.state.instance = { name = "Die Todesminen", type = "party" }
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Abbrecher in der Instanz", Players.Get("Lunaria").leaves, 1)
-- LT-512: nach dem Abschluss des Laufs und im Schlachtfeld ist Gehen kein Abbruch
wow.state.units.party2 = { name = "Lunaria" }
wow.state.groupSize = 3
wow.fire("GROUP_ROSTER_UPDATE")
wow.fire("LFG_COMPLETION_REWARD")
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Gehen nach Lauf-Ende ist kein Abbruch", Players.Get("Lunaria").leaves, 1)
wow.state.instance = { name = "Kriegshymnenschlucht", type = "pvp" }
wow.state.units.party2 = { name = "Lunaria" }
wow.state.groupSize = 3
wow.fire("GROUP_ROSTER_UPDATE")
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Gehen im Schlachtfeld ist kein Abbruch", Players.Get("Lunaria").leaves, 1)
wow.state.instance = { name = "Die Todesminen", type = "party" }
wow.fire("GROUP_ROSTER_UPDATE")
-- LT-552: wer per Abstimmung entfernt wird, ist kein Abbrecher
wow.state.units.party2 = { name = "Lunaria" }
wow.state.groupSize = 3
wow.fire("GROUP_ROSTER_UPDATE")
wow.state.lfgBoot = { true, false, false, "Lunaria-Realm" }
wow.fire("LFG_BOOT_PROPOSAL_UPDATE")
wow.state.lfgBoot = nil
wow.fire("LFG_BOOT_PROPOSAL_UPDATE")
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: per Abstimmung entfernt ist kein Abbruch", Players.Get("Lunaria").leaves, 1)
-- LT-552: selbst gebaute Gruppe, der Endboss schließt den Lauf ab (kein LFG_COMPLETION_REWARD)
wow.state.instance = { name = "Die Todesminen", type = "party", difficulty = 1, mapID = 36, maxPlayers = 5 }
wow.state.units.party2 = { name = "Lunaria" }
wow.state.groupSize = 3
wow.fire("PLAYER_ENTERING_WORLD")
local deadminesBosses = addon.InstanceBosses.List(36, 1)
wow.fire("ENCOUNTER_END", addon.InstanceBosses.EndBoss(deadminesBosses), "x", 1, 5, 1)
wow.state.units.party2 = nil
wow.state.groupSize = 2
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Gehen nach dem Endboss ist kein Abbruch", Players.Get("Lunaria").leaves, 1)
wow.state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
wow.state.instance = { name = "Die Todesminen", type = "party" }
wow.fire("GROUP_ROSTER_UPDATE")
-- Ladebildschirm: Name kurz "Unbekannt" -> niemand wird Abbrecher
UNKNOWNOBJECT = "Unbekannt"
wow.state.units.party1 = { name = UNKNOWNOBJECT }
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: unbekannter Name ist kein Abbruch", Players.Get("Brakkus").leaves, nil)
wow.state.units.party1 = { name = "Brakkus", class = "WARRIOR", level = 21, role = "TANK" }
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: Klasse gemerkt", Players.Get("Brakkus").class, "WARRIOR")
expect("Mitspieler: Stufe gemerkt", Players.Get("Brakkus").level, 21)
expect("Mitspieler: Rolle gemerkt", Players.Get("Brakkus").role, "TANK")
expect("Mitspieler: gemeinsamer Dungeon", Players.Get("Brakkus").dungeon, "Die Todesminen")
-- Rolle "NONE" (keine Rollenabfrage) behält die alte
wow.state.units.party1.role = "NONE"
wow.fire("GROUP_ROSTER_UPDATE")
expect("Mitspieler: NONE behält Rolle", Players.Get("Brakkus").role, "TANK")
-- Schlachtzug: raid1..N enthält einen selbst, man steht nicht in der eigenen Mitspielerliste
local listBefore = #Players.GetList()
wow.state.inRaid, wow.state.groupSize = true, 3
local playerUnit = wow.state.units.player
wow.state.units.player = playerUnit or { name = (UnitName("player")) }
wow.state.units.raid1 = wow.state.units.player
wow.state.units.raid2 = wow.state.units.party1
wow.state.units.raid3 = { name = "Lunaria" }
wow.fire("GROUP_ROSTER_UPDATE")
expect("Schlachtzug: man selbst nicht gemerkt", Players.Get(wow.state.units.player.name), nil)
expect("Schlachtzug: Liste unverändert", #Players.GetList(), listBefore)
wow.state.inRaid, wow.state.groupSize = false, 2
wow.state.units.raid1, wow.state.units.raid2, wow.state.units.raid3 = nil, nil, nil
wow.state.units.player = playerUnit
wow.fire("GROUP_ROSTER_UPDATE")
wow.state.instance = nil
LFGWindow.SetTab(LFGWindow.TAB_CONTACTS)
expect("Reiter Mitspieler zeigt Zeilen", parts.playersRows[2]:IsShown(), true)
local brakkusRow = parts.playersRows[1].entry.name == "Brakkus" and parts.playersRows[1] or parts.playersRows[2]
expect("Zeile: Dungeon in der zweiten Zeile", brakkusRow.detail:GetText():find("Die Todesminen", 1, true) ~= nil, true)
click(brakkusRow.upButton)
expect("Knopf +: Daumen hoch", Players.Get("Brakkus").rating, Players.UP)
expect("Marker +", Players.Marker("Brakkus-Realm"):find("+", 1, true) ~= nil, true)
expect("Marker Abbrecher", Players.Marker("Lunaria"):find("!", 1, true) ~= nil, true)
click(brakkusRow.downButton)
expect("Knopf -: Daumen runter", Players.Get("Brakkus").rating, Players.DOWN)
click(brakkusRow.downButton)
expect("Knopf - noch einmal: Bewertung wieder leer", Players.Get("Brakkus").rating, nil)
LFGWindow.SetTab(2)
LFGWindow.State().selected = nil
expect("Prüfung: Gruppenlisten-Namen lesbar", Players.Stats().rosterSecret, 0)
wow.state.inGroup = false

-- Seitenfenster gehört zur Suche; Eigene Gruppe hat keinen Zurück-Knopf mehr
LFGWindow.State().selected = 7
LFGWindow.SetTab(1)
expect("Seitenfenster nur im Reiter Suchen", parts.detail:IsShown(), false)
expect("kein Zurück-Knopf", parts.backButton, nil)
LFGWindow.SetTab(2)

-- LT-541: Edit-Modus zeigt nur für das offene Fenster einen Rahmen (es hat keine Vorschau)
LFGWindow.Hide()
addon.EditMode.Enter()
expect("geschlossen: kein Rahmen im Edit-Modus", LevelTimerEdit_lfgWindow, nil)
addon.EditMode.Leave()
LFGWindow.Show()
addon.EditMode.Enter()
expectTrue("offen: Rahmen im Edit-Modus", LevelTimerEdit_lfgWindow ~= nil and LevelTimerEdit_lfgWindow:IsShown())
addon.EditMode.Leave()

expect("keine Lua-Fehler", #wow.errors, 0)
