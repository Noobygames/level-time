-- Schlachtfeld-Übersicht (LT-593, WoW Forever): Rangliste bei gehaltener Taste, nativ sortiert, geheime Werte nur
-- durchgereicht; Tab-Belegung nur im Schlachtfeld, nicht im Kampf, nicht bei eigener Taste.
local L = addon.L
local Overview = battleTime.BattlegroundOverview
local Key = battleTime.BattlegroundKey
local state = wow.state

wow.login({ level = 20 })
local HORDE, ALLIANCE = 0, 1
local function fakeScore(name, faction, class)
  -- geheime Zahlen: jeder Vergleich oder jede Rechnung damit wirft einen Fehler
  return { name = name, faction = faction, classToken = class, killingBlows = wow.SECRET, deaths = wow.SECRET,
    damageDone = wow.SECRET, healingDone = wow.SECRET, honorGained = wow.SECRET }
end
local own = state.name
state.scores = {
  fakeScore(own, HORDE, state.class),      -- gleicher Name, andere Fraktion: nicht eigene Zeile
  fakeScore(own, ALLIANCE, "MAGE"),        -- gleicher Name, andere Klasse: nicht eigene Zeile
  fakeScore(own, ALLIANCE, state.class),   -- eigene Zeile
  fakeScore("Anderer", ALLIANCE, "MAGE"),
}
local function rowsOwn()
  local flags = {}
  for _, row in ipairs(Overview.Rows()) do table.insert(flags, row.own) end
  return flags
end

-- Außerhalb eines Schlachtfelds: keine Übersicht
LevelTimer_BattlegroundOverview("down")
expect("draußen: verborgen", Overview.IsShown(), false)

state.instance = { name = "Arathibecken", type = "pvp" }
state.matchState = 3
state.matchDuration = 65
LevelTimer_BattlegroundOverview("down")
expectTrue("Taste unten: sichtbar", Overview.IsShown())
expectTrue("Daten angefordert", state.scoreRequests >= 1)
expect("vier Zeilen", #Overview.Rows(), 4)
local flags = rowsOwn()
expect("eigene Zeile: nur Name+Klasse+Fraktion, oben angeheftet", table.concat({ tostring(flags[1]), tostring(flags[2]),
  tostring(flags[3]), tostring(flags[4]) }, ","), "true,false,false,false")
wow.fire("UPDATE_BATTLEFIELD_SCORE")
expect("Neuzeichnen ohne Fehler", #wow.errors, 0)
LevelTimer_BattlegroundOverview("up")
expect("Taste oben: verborgen", Overview.IsShown(), false)

-- Spaltenkopf: native Sortierung, kein Lua-Vergleich
LevelTimer_BattlegroundOverview("down")
expectTrue("Kopf Schaden", wow.click(L.BG_COL_DAMAGE))
expect("Sortierung nativ", state.scoreSorts[#state.scoreSorts], "damage")
expectTrue("Ehre nur auf Forever vorhanden", wow.click(L.BG_COL_HONOR))
expect("Ehre sortiert mit cp", state.scoreSorts[#state.scoreSorts], "cp")

-- Sortierpfeil: nur an der gewählten Spalte, erster Klick absteigend, zweiter auf dieselbe Spalte aufsteigend
local function sortedHeader()
  for _, header in ipairs(Overview.Headers()) do
    if header.arrow then return header end
  end
end
local arrowHeader = sortedHeader()
expect("Pfeil an Ehre", arrowHeader.sort, "cp")
expect("erster Klick: absteigend", arrowHeader.descending, true)
wow.click(L.BG_COL_HONOR)
expect("zweiter Klick: aufsteigend", sortedHeader().descending, false)
wow.click(L.BG_COL_DAMAGE)
expect("andere Spalte: wieder absteigend", sortedHeader().sort .. tostring(sortedHeader().descending), "damagetrue")
-- Spaltenbreite: mindestens so breit wie der Kopftext samt Pfeil, nie unter der Mindestbreite
-- Langer Spaltenkopf (fr/es): die Spalte wächst über die Mindestbreite hinaus
local shortHeader = addon.L.BG_COL_HEALING
addon.L.BG_COL_HEALING = "Régénération totale"
Overview.Hide()
LevelTimer_BattlegroundOverview("down")
local grew = false
for _, header in ipairs(Overview.Headers()) do
  expectTrue("Kopf passt " .. header.sort, header.width >= header.textWidth + 12 + 9)
  if header.sort == "healing" and header.width > 74 then grew = true end
end
expectTrue("langer Kopf: Spalte breiter als 74", grew)
addon.L.BG_COL_HEALING = shortHeader
Overview.Hide()
LevelTimer_BattlegroundOverview("down")
for _, header in ipairs(Overview.Headers()) do
  expectTrue("Kopf passt: " .. header.sort, header.width >= header.textWidth + 12 + 9)
  expectTrue("Mindestbreite: " .. header.sort, header.width >= 74)
end

-- Fraktionsfilter
expectTrue("Chip Horde", wow.click(L.THEME_HORDE))
local hordeRows = Overview.Rows()
expect("nur Horde, eigene Zeile bleibt oben", #hordeRows, 2)
expect("eigene Zeile oben trotz Horde-Filter", tostring(hordeRows[1].own) .. "," .. tostring(hordeRows[1].rank), "true,nil")
expect("Horde-Zeile Platz 1", hordeRows[2].rank, 1)
expectTrue("Chip Allianz", wow.click(L.THEME_ALLIANCE))
local allianceRows = Overview.Rows()
expect("nur Allianz", #allianceRows, 3)
expect("Platz der eigenen Zeile unter Allianz", allianceRows[1].rank, 2)
expectTrue("Chip Alle", wow.click(L.BG_OVERVIEW_ALL))
expect("alle", #Overview.Rows(), 4)

-- Regelmäßig neu angefordert
local requests = state.scoreRequests
wow.advance(3)
wow.update(3)
expectTrue("Takt fordert neu an", state.scoreRequests > requests)
LevelTimer_BattlegroundOverview("up")
requests = state.scoreRequests
wow.advance(10)
wow.update(10)
expect("verborgen: keine Anfragen", state.scoreRequests, requests)

-- Klassenverteilung (LT-601): beide Teams, unabhängig vom Filter
state.scores = {
  fakeScore("H1", HORDE, "SHAMAN"), fakeScore("H2", HORDE, "SHAMAN"), fakeScore("H3", HORDE, "WARRIOR"),
  fakeScore("A1", ALLIANCE, "PRIEST"), fakeScore("A2", ALLIANCE, "DRUID"), fakeScore("A3", ALLIANCE, "MAGE"),
  fakeScore("A4", ALLIANCE, "PALADIN"),
}
LevelTimer_BattlegroundOverview("down")
expectTrue("Chip Horde (Verteilung)", wow.click(L.THEME_HORDE))
expect("Filter: nur 3 Zeilen", #Overview.Rows(), 3)
local horde, alliance = Overview.Distribution(HORDE), Overview.Distribution(ALLIANCE)
expect("Horde: zwei Klassen", #horde.classes, 2)
expect("Allianz: vier Klassen trotz Filter", #alliance.classes, 4)
LevelTimer_BattlegroundOverview("up")
wow.click(L.BG_OVERVIEW_ALL)

-- Viele Spieler (Alteractal): Mausrad scrollt, Zeilenzahl bleibt fest
state.scores = {}
for index = 1, 80 do table.insert(state.scores, fakeScore("Spieler" .. index, ALLIANCE, "MAGE")) end
LevelTimer_BattlegroundOverview("down")
expect("14 Zeilen", #Overview.Rows(), 14)
local frame = LevelTimerBattlegroundOverview
frame._scripts.OnMouseWheel(frame, -1)
expect("scrollt", Overview.Rows()[1].name, "Spieler2")
expect("Platzbereich", Overview.RangeText(), string.format(L.BG_OVERVIEW_RANGE, 2, 15, 80))
expect("Spielstand wie im Fenster", Overview.StateText(), string.format(L.BG_STATE_RUNNING, "1:05"))
LevelTimer_BattlegroundOverview("up")
state.matchState = 2
wow.fire("START_TIMER", 0, 30, 120)
LevelTimer_BattlegroundOverview("down")
expect("Vorbereitung mit Countdown", Overview.StateText(), string.format(L.BG_STATE_PREPARING_TIME, "0:30"))
state.matchState = 3
LevelTimer_BattlegroundOverview("up")

-- Eigene Zeile bleibt beim Scrollen oben stehen
table.insert(state.scores, 40, fakeScore(own, ALLIANCE, state.class))
LevelTimer_BattlegroundOverview("down")
frame._scripts.OnMouseWheel(frame, -1)
local scrolled = Overview.Rows()
expect("angeheftet: erste Zeile eigene", tostring(scrolled[1].own) .. "," .. scrolled[1].name, "true," .. own)
expect("darunter gescrollt", scrolled[2].name, "Spieler2")
expect("weiter 14 Zeilen", #scrolled, 14)
LevelTimer_BattlegroundOverview("up")

-- Verlorenes Loslassen: Ladebildschirm verbirgt
LevelTimer_BattlegroundOverview("down")
wow.fire("PLAYER_ENTERING_WORLD")
expect("Ladebildschirm verbirgt", Overview.IsShown(), false)

-- Einstellung aus
addon.Set("bgOverview", false)
LevelTimer_BattlegroundOverview("down")
expect("aus: verborgen", Overview.IsShown(), false)
addon.Set("bgOverview", true)

-- Shift+Tab-Belegung (Tab selbst bleibt frei)
local function tabBinding()
  local list = wow.overrideBindings[Key.owner]
  local binding = list and list["SHIFT-TAB"]
  return binding and binding.action
end
wow.fire("PLAYER_ENTERING_WORLD")
expect("im Schlachtfeld: Shift+Tab belegt", tabBinding(), "LEVELTIMER_BG_OVERVIEW")
expectTrue("aktiv", Key.IsActive())
-- LT-606: erneutes Betreten / Reload / Bindungsupdate: die eigene Override-Bindung zählt nicht als Spielertaste
wow.fire("PLAYER_ENTERING_WORLD")
wow.fire("UPDATE_BINDINGS")
expect("zweites Betreten: Shift+Tab bleibt", tabBinding(), "LEVELTIMER_BG_OVERVIEW")
expectTrue("zweites Betreten: aktiv", Key.IsActive())

state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("verlassen: gelöst", tabBinding(), nil)

-- Im Kampf: nichts setzen, nach dem Kampf nachholen
state.combatLockdown = true
state.instance = { name = "Arathibecken", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Kampf: nicht gesetzt", tabBinding(), nil)
state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("nach dem Kampf gesetzt", tabBinding(), "LEVELTIMER_BG_OVERVIEW")

-- Einstellung aus löst; im Kampf erst danach
state.combatLockdown = true
addon.Set("bgOverviewTab", false)
expect("Kampf: bleibt bis zum Ende", tabBinding(), "LEVELTIMER_BG_OVERVIEW")
state.combatLockdown = false
wow.fire("PLAYER_REGEN_ENABLED")
expect("gelöst nach Einstellung", tabBinding(), nil)
addon.Set("bgOverviewTab", true)
expect("wieder an: gesetzt", tabBinding(), "LEVELTIMER_BG_OVERVIEW")

-- Eigene Taste: Tab bleibt frei
state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
state.bindingKeys = { LEVELTIMER_BG_OVERVIEW = "F9" }
state.instance = { name = "Arathibecken", type = "pvp" }
wow.fire("UPDATE_BINDINGS")
expect("eigene Taste: Tab nicht belegt", tabBinding(), nil)
expect("Taste beschriftet", BINDING_NAME_LEVELTIMER_BG_OVERVIEW, L.BG_OVERVIEW_BINDING)

-- Eigene Zeile bei umbenanntem Realm: Vorname ohne Realm reicht (mit Klasse und Fraktion)
state.scores = { fakeScore("Anderer", ALLIANCE, "MAGE"), fakeScore(own .. "-NeuerRealm", ALLIANCE, state.class) }
LevelTimer_BattlegroundOverview("down")
expectTrue("Realm-Suffix: eigene Zeile erkannt", Overview.Rows()[1].own)
LevelTimer_BattlegroundOverview("up")

-- Über die GUID: genau der Name der Rangliste zählt, auch bei abweichender Fraktion (z.B. Söldnermodus)
state.ownScoreInfo = { name = "Sonderbar-Realm" }
state.scores = { fakeScore("Anderer", ALLIANCE, "MAGE"), fakeScore("Sonderbar-Realm", HORDE, state.class) }
LevelTimer_BattlegroundOverview("down")
local guidRows = Overview.Rows()
expect("GUID: eigene Zeile", tostring(guidRows[1].own) .. "," .. guidRows[1].name, "true,Sonderbar-Realm")
LevelTimer_BattlegroundOverview("up")
state.ownScoreInfo = nil
expect("keine Lua-Fehler", #wow.errors, 0)

-- Spalte "Ziele": laufende Eroberungen als Balken, kürzeste zuerst; Türme und Friedhöfe im Alteractal
local AV_MAP = 1459
C_Map = { GetBestMapForUnit = function() return AV_MAP end }
state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
state.areaPois = { [AV_MAP] = {
  { id = 1, name = "Turm A", textureIndex = 10 }, { id = 2, name = "Turm B", textureIndex = 10 },
  { id = 3, name = "Turm C", textureIndex = 10 }, { id = 4, name = "Turm D", textureIndex = 55 },   -- zerstört
  { id = 5, name = "Bunker A", textureIndex = 11 }, { id = 6, name = "Bunker B", textureIndex = 11, timed = true },
  { id = 7, name = "Friedhof H", textureIndex = 13 }, { id = 8, name = "Friedhof A", textureIndex = 15 },
  { id = 9, name = "Friedhof C", textureIndex = 15 },
} }
wow.fire("PLAYER_ENTERING_WORLD")
LevelTimer_BattlegroundOverview("down")
expect("ohne Eroberung: Hinweis", Overview.ObjectivesEmptyShown(), true)
expect("ohne Eroberung: keine Balken", #Overview.Objectives(), 0)
local towers, graveyards = Overview.StandingText()
-- Fraktionsnamen in Fraktionsfarbe
local hordeName = addon.Theme.Hex("bad") .. L.THEME_HORDE .. "|r"
local allianceName = addon.Theme.Hex("info") .. L.THEME_ALLIANCE .. "|r"
expect("Türme", towers, string.format(L.BG_OVERVIEW_TOWERS, hordeName, 3, 4, allianceName, 2, 4))
expect("Friedhöfe", graveyards,
  string.format(L.BG_OVERVIEW_GRAVEYARDS, hordeName, 1, allianceName, 2))
table.insert(state.areaPois[AV_MAP], { id = 10, name = "Turm E", textureIndex = 9 })  -- Allianz greift Horde-Turm an
wow.advance(1)
wow.update(1)  -- erstes Sehen von Turm E
wow.advance(60)
table.insert(state.areaPois[AV_MAP], { id = 11, name = "Bunker C", textureIndex = 12 })
wow.update(1)
wow.advance(1)
wow.update(1)
local bars = Overview.Objectives()
expect("zwei Balken", #bars, 2)
expect("kürzeste zuerst", bars[1].text, "Turm E 3:59")
expect("Allianz blau, Logo", bars[1].colorName .. "," .. bars[1].logoFaction, "info,Alliance")
expect("Horde rot", bars[2].colorName, "bad")
expect("Hinweis weg", Overview.ObjectivesEmptyShown(), false)
LevelTimer_BattlegroundOverview("up")

-- Ohne Türme (Arathibecken): keine Standzeilen
state.instance = { name = "Arathibecken", type = "pvp", mapID = 529 }
LevelTimer_BattlegroundOverview("down")
expect("kein Alteractal: keine Turmzeile", (Overview.StandingText()), "")
LevelTimer_BattlegroundOverview("up")
expect("keine Fehler", #wow.errors, 0)
