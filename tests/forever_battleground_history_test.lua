-- Schlachtfeld-Verlauf (LT-596, WoW Forever): eine Partie = ein Eintrag, geheime Endwerte als nil, Nachfüllen späterer
-- Werte, Sieg/Niederlage aus Sieger und Fraktion, Tabellen im Verlauf.
local L = addon.L
local History = battleTime.BattlegroundHistory
local state = wow.state

wow.login({ level = 20 })
local HORDE, ALLIANCE = 0, 1
state.faction = "Alliance"
local own = state.name
local function score(values)
  local info = { name = own, faction = ALLIANCE, classToken = state.class }
  for key, value in pairs(values) do info[key] = value end
  return info
end
local function poll() wow.advance(3) wow.update(3) end

-- Partie läuft: noch kein Eintrag
state.instance = { name = "Warsongschlucht", type = "pvp" }
state.itemCounts = { [20558] = 2 }
state.reputation = { [890] = 1000, [730] = 500 }
wow.fire("PLAYER_ENTERING_WORLD")
state.matchState = 3
state.scores = { score({ killingBlows = wow.SECRET, deaths = wow.SECRET }) }
poll()
expect("laufend: kein Eintrag", #History.GetAll(), 0)

-- Ende: Winner Allianz, Werte teils geheim
state.matchState, state.matchDuration, state.battlefieldWinner = 5, 1234, ALLIANCE
state.reputation = { [890] = 1035, [730] = 500 }
state.scores = { score({ killingBlows = 7, deaths = wow.SECRET, honorableKills = 12, honorGained = 345,
  damageDone = wow.SECRET, healingDone = 800 }) }
wow.fire("PVP_MATCH_COMPLETE", ALLIANCE, 1234)
local match = History.GetAll()[1]
expect("ein Eintrag", #History.GetAll(), 1)
expect("Karte", match.map, "Warsongschlucht")
expect("Fraktion", match.faction, "Alliance")
expect("Sieg", match.result, "win")
expect("Dauer", match.duration, 1234)
expect("KB gelesen", match.kb, 7)
expect("Tode geheim = nil", match.deaths, nil)
expect("Schaden geheim = nil", match.damage, nil)
expect("Heilung", match.healing, 800)
expect("Ehre", match.honor, 345)
expect("Marken noch nicht da", match.marks, 0)
state.itemCounts = { [20558] = 5 }  -- Marken kommen erst kurz nach dem Partieende
poll()
expect("Marken seit Beginn nachgetragen", match.marks, 3)
expect("Ruf seit Beginn", match.rep, 35)

-- mehrfach melden/pollen: weiter ein Eintrag; später lesbare Werte füllen nach, bekannte bleiben
state.scores = { score({ killingBlows = wow.SECRET, deaths = 4, damageDone = 9000, honorableKills = 12 }) }
wow.fire("UPDATE_BATTLEFIELD_SCORE")
poll()
expect("immer noch ein Eintrag", #History.GetAll(), 1)
expect("Tode nachgefüllt", match.deaths, 4)
expect("Schaden nachgefüllt", match.damage, 9000)
state.reputation = { [890] = 1045, [730] = 500 }  -- Ruf kommt kurz nach dem Ende
poll()
expect("Ruf nachgeführt", match.rep, 45)
expect("KB bleibt trotz geheimem Wert", match.kb, 7)

-- neue Partie (neuer Welteintritt) verloren: zweiter Eintrag
wow.fire("PLAYER_ENTERING_WORLD")
state.instance = { name = "Arathibecken", type = "pvp" }
wow.fire("PLAYER_ENTERING_WORLD")
state.matchState, state.battlefieldWinner = 3, nil
poll()
expect("neue Partie läuft", #History.GetAll(), 1)
state.matchState, state.battlefieldWinner = 5, HORDE
state.scores = { score({ killingBlows = 1, deaths = 2, honorableKills = 3, honorGained = 10, damageDone = 4, healingDone = 5 }) }
poll()
expect("zwei Einträge", #History.GetAll(), 2)
expect("Niederlage", History.GetAll()[2].result, "loss")
expect("Karte 2", History.GetAll()[2].map, "Arathibecken")

-- /reload im beendeten Schlachtfeld: keine zweite Buchung derselben Partie
wow.fire("PLAYER_ENTERING_WORLD", false, true)
poll()
expect("nach /reload weiter zwei Einträge", #History.GetAll(), 2)

-- /reload im beendeten Schlachtfeld senkt die gebuchten Marken nicht (Ausgangswerte beim Betreten bleiben erhalten)
state.itemCounts = { [20558] = 8 }
poll()
expect("Marken vor dem Reload", History.GetAll()[2].marks, 3)
wow.fire("PLAYER_ENTERING_WORLD", false, true)
poll()
expect("Marken nach /reload nicht gesenkt", History.GetAll()[2].marks, 3)

-- /reload mitten in der Partie behält den Beginn (enteredAt) und die Ausgangswerte
wow.fire("PLAYER_ENTERING_WORLD", false, false)
local startedAt = History.Current().enteredAt
wow.advance(600)
wow.fire("PLAYER_ENTERING_WORLD", false, true)
expect("Beginn nach /reload mitten in der Partie", History.Current().enteredAt, startedAt)
expect("Marken seit Beginn nach /reload", History.Current().marks, 0)

-- gleiche Karte gleich wieder (neue Partie über Ladebildschirm, kein Reload): eigener Eintrag, alter bleibt unverändert
local before = History.GetAll()[2].kb
wow.fire("PLAYER_ENTERING_WORLD", false, false)
state.matchState, state.battlefieldWinner = 3, nil
poll()
state.matchState, state.battlefieldWinner = 5, ALLIANCE
state.scores = { score({ killingBlows = 99, deaths = 0, honorableKills = 3, honorGained = 10, damageDone = 4, healingDone = 5 }) }
poll()
expect("Ersatzpartie derselben Karte: dritter Eintrag", #History.GetAll(), 3)
expect("erster Eintrag unverändert", History.GetAll()[2].kb, before)
expect("Ersatzpartie gewonnen", History.GetAll()[3].result, "win")

-- Bilanz je Schlachtfeld
local summary = History.Summaries()
expect("zwei Schlachtfelder", #summary, 2)
local wsg = summary[1].map == "Warsongschlucht" and summary[1] or summary[2]
expect("WSG Partien", wsg.matches, 1)
expect("WSG Siegquote", wsg.winRate, 1)
expect("WSG Serie", wsg.streak, 1)
expectNear("WSG Ehre/h", wsg.honorPerHour, 345 * 3600 / 1234, 0.01)

-- Endstand (LT-620): Doppelbalken links Allianz, rechts Horde; alte Partien ohne Endstand zeigen "-"
expect("Partie 1 ohne Endstand", History.GetAll()[1].scoreAlliance, nil)
local scoreColumn
for _, column in ipairs(battleTime.BattlegroundTables.COLUMNS) do
  if column.header == "HISTORY_BG_SCORE" then scoreColumn = column end
end
expect("Endstand-Spalte: Strich ohne Wert", scoreColumn.value(History.GetAll()[1]), "-")
state.uiWidgets = { { id = 7, type = 3, left = 1500, right = 1230 } }
wow.fire("PLAYER_ENTERING_WORLD", false, false)
state.matchState, state.battlefieldWinner = 3, nil
poll()
state.matchState, state.battlefieldWinner = 5, 255  -- Unentschieden
poll()
local drawn = History.GetAll()[4]
expect("Unentschieden gespeichert", drawn.result, "draw")
expect("Endstand Allianz", drawn.scoreAlliance, 1500)
expect("Endstand Horde", drawn.scoreHorde, 1230)
expect("Endstand-Zelle", scoreColumn.value(drawn), "1500 : 1230")
expect("Unentschieden im Ergebnis", battleTime.BattlegroundTables.COLUMNS[4].value(drawn):find(L.HISTORY_BG_DRAW, 1, true) ~= nil, true)
-- zwei Textwidgets "n/max" ersetzen den Doppelbalken
state.uiWidgets = { { id = 1, type = 0, text = "Flaggen: 2/3" }, { id = 2, type = 0, text = "Flaggen: 1/3" } }
expect("Textwidgets: Allianz", battleTime.BattlegroundStatus.TeamScores().Alliance, 2)
expect("Textwidgets: Horde", battleTime.BattlegroundStatus.TeamScores().Horde, 1)
state.uiWidgets = nil
expect("ohne Widgets kein Endstand", battleTime.BattlegroundStatus.TeamScores(), nil)

-- Unentschieden beendet die Serie und zählt als gespielt, nicht als gewonnen
local arathi
for _, entry in ipairs(History.Summaries()) do if entry.map == "Arathibecken" then arathi = entry end end
expect("AB Unentschieden gezählt", arathi.draws, 1)
expect("AB Serie nach Unentschieden", arathi.streak, 0)
expectNear("AB Siegquote mit Unentschieden", arathi.winRate, 1 / 3, 0.001)
local tiles = battleTime.BattlegroundTables.WinRateTiles()
expect("Kacheln: meistgespielt zuerst", tiles[1].map, "Arathibecken")
expect("Kachel-Text", tiles[1].text, string.format(L.HISTORY_BG_TILE, 1, 3, 33))

-- Verlauf leeren
History.Clear()
expect("Verlauf geleert", #History.GetAll(), 0)
expect("keine Kacheln ohne Partien", #battleTime.BattlegroundTables.WinRateTiles(), 0)

-- Tabellen im Verlauf
SlashCmdList.LEVELTIMER("history")
expectTrue("Reiter Journal", wow.click(L.HISTORY_GROUP_JOURNAL))
expectTrue("Unterreiter Schlachtfelder", wow.click(L.HISTORY_TAB_BATTLEGROUNDS))
expectTrue("Reiter Auswertung", wow.click(L.HISTORY_GROUP_ANALYSIS))
expectTrue("Unterreiter Bilanz", wow.click(L.HISTORY_TAB_BG_SUMMARY))

-- Battle Time lädt nach Level Time: seine Unterreiter stehen trotzdem hinter ihrem Nachbarn (after)
local function tabAfter(group, tab)
  for _, entry in ipairs(addon.HistoryWindow.Entries()) do
    if entry.tab == group then
      for index, member in ipairs(entry.members) do
        if member.tab == tab then return entry.members[index - 1] and entry.members[index - 1].tab end
      end
    end
  end
end
expect("Schlachtfelder hinter Instanzen", tabAfter("HISTORY_GROUP_JOURNAL", "HISTORY_TAB_BATTLEGROUNDS"), "HISTORY_TAB_INSTANCES")
expect("Bilanz hinter Zonen", tabAfter("HISTORY_GROUP_ANALYSIS", "HISTORY_TAB_BG_SUMMARY"), "HISTORY_TAB_ZONES")
expect("keine Lua-Fehler", #wow.errors, 0)
