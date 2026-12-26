-- Spielstand, Siegprognose und Gesundheit der Generäle im Schlachtfeld (LT-595, LT-619, LT-626, WoW Forever):
-- reine Rechnung der Prognose (Sieger, Zeit, Endstand, "braucht N Basen", Eroberungen unterwegs), Fensterzeilen aus den
-- Widgets oben mittig (Arathibecken, Alteractal-Verstärkung), Einstellungen, gelernte Raten, Vorschau und die Bosse im
-- Alteractal (nur gesehene, gedimmt nach dem Wegsehen, geheime Werte ungelesen).
local Display = battleTime.BattlegroundDisplay
local Status = battleTime.BattlegroundStatus
local Forecast = battleTime.BattlegroundForecast
local Bosses = battleTime.BattlegroundBosses
local state = wow.state

local MAP = 1461
C_Map = { GetBestMapForUnit = function() return MAP end }

wow.login({ level = 20 })
addon.Set("bgDisplay", true)

---------------------------------------------------------------------------
-- reine Rechnung (Punkte je Sekunde = Zahl der Basen)
---------------------------------------------------------------------------
local function rate(held) return held end
local function predict(input)
  input.goal, input.step, input.bases, input.rate = input.goal or 2000, input.step or 10, 5, rate
  return Forecast.Predict(input)
end

local p = predict({ scores = { Alliance = 1000, Horde = 500 }, held = { Alliance = 3, Horde = 2 } })
expect("Sieger", p.side, "Alliance")
expectNear("Zeit bis zum Sieg", p.left, 1000 / 3, 0.01)
expect("Endstand Sieger = Ziel", p.Alliance, 2000)
expect("Endstand Unterlegener (gerundet)", p.Horde, 1160)
expect("braucht N Basen zum Drehen", p.need, 4)

p = predict({ scores = { Alliance = 1000, Horde = 500 }, held = { Alliance = 2, Horde = 2 },
  assaults = { { seconds = 100, attacker = "Horde" } } })
expect("Eroberung unterwegs: Sieger bleibt", p.side, "Alliance")
expectNear("Eroberung unterwegs: Zeit", p.left, 500, 0.01)
expect("Eroberung unterwegs: Endstand", p.Horde, 1900)

p = predict({ scores = { Alliance = 1000, Horde = 800 }, held = { Alliance = 1, Horde = 1 },
  assaults = { { seconds = 60, attacker = "Horde" }, { seconds = 50, attacker = "Horde" } } })
expect("Eroberungen drehen den Sieger", p.side, "Horde")
expectNear("Zeit nach den Eroberungen", p.left, 60 + 1130 / 3, 0.01)
expect("Unterlegener braucht Basen", p.need, 3)

-- Eroberungen gelten nach Zeit, nicht nach Reihenfolge der Liste: die spätere (100 s) käme nach dem Sieg
p = predict({ scores = { Alliance = 1850, Horde = 1000 }, held = { Alliance = 3, Horde = 2 },
  assaults = { { seconds = 100, attacker = "Horde" }, { seconds = 20, attacker = "Alliance" } } })
expectNear("frühere Eroberung zuerst", p.left, 20 + 90 / 4, 0.01)

p = predict({ scores = { Alliance = 1000, Horde = 900 }, held = { Alliance = 3, Horde = 3 } })
expect("hält schon genug Basen: kein Hinweis", p.need, nil)
p = predict({ scores = { Alliance = 2000, Horde = 100 }, held = { Alliance = 3, Horde = 0 } })
expectTrue("Ziel erreicht", p.done)
expect("Ziel erreicht: Sieger", p.side, "Alliance")
expect("keine Punkte mehr: keine Prognose", predict({ scores = { Alliance = 1, Horde = 2 }, held = { Alliance = 0, Horde = 0 } }), nil)

---------------------------------------------------------------------------
-- Vorschau: Spielstand und Prognose im Fenster
---------------------------------------------------------------------------
local function lines() wow.update(1) return table.concat(Display.Lines(), "\n") end
Status.SetPreview("ab")
local text = lines()
expectTrue("Vorschau AB: Stand", text:find("1130 : 960", 1, true) ~= nil)
expectTrue("Vorschau AB: Prognose", text:find("~", 1, true) ~= nil and #Display.ForecastLines() >= 1)
addon.Set("bgDisplayScore", false)
expect("Spielstand abgeschaltet", Display.ScoreLine(), nil)
addon.Set("bgDisplayScore", true)
addon.Set("bgDisplayForecast", false)
expect("Prognose abgeschaltet", #Display.ForecastLines(), 0)
addon.Set("bgDisplayForecast", true)
-- Einstellung je Schlachtfeld
addon.BattlegroundSettings.Set("ab", "bgDisplayForecast", false)
expect("Prognose je Schlachtfeld aus", #Display.ForecastLines(), 0)
addon.BattlegroundSettings.Reset("ab", "bgDisplayForecast")
expectTrue("Prognose je Schlachtfeld zurück", #Display.ForecastLines() >= 1)

Status.SetPreview("ds")
lines()
local ds = Display.ForecastLines()
expectTrue("Darkspear: Prognose", #ds >= 1)

Status.SetPreview("wsg")
expectTrue("Warsong: Stand", lines():find("1 : 2", 1, true) ~= nil)
expect("Warsong: keine Prognose", #Display.ForecastLines(), 0)

Status.SetPreview("av")
text = lines()
expectTrue("Alteractal: Verstärkung", text:find("380 : 410", 1, true) ~= nil)
expect("Alteractal: zwei Generäle in der Vorschau", #Display.BossBars(), 2)
addon.Set("bgDisplayBosses", false)
lines()
expect("Generäle abgeschaltet", #Display.BossBars(), 0)
addon.Set("bgDisplayBosses", true)
Status.SetPreview(nil)

---------------------------------------------------------------------------
-- Arathibecken echt: Widgets, gehaltene Basen, laufende Eroberung, gelernte Raten
---------------------------------------------------------------------------
local function enter(name, pois)
  state.instance = { name = name, type = "pvp", mapID = MAP }
  state.areaPois = { [MAP] = pois }
  state.matchState = 3
  wow.fire("PLAYER_ENTERING_WORLD")
  wow.advance(1)
  wow.update(1)
end
enter("Arathibecken", {
  { id = 1, name = "Farm", textureIndex = 33 },   -- Allianz hält
  { id = 2, name = "Mine", textureIndex = 20 },   -- Horde hält
  { id = 3, name = "Stables", textureIndex = 39, timed = true },  -- Horde greift an
})
state.uiWidgets = { { id = 7, type = 3, left = 1000, right = 500, max = 2000 } }
expect("Widgets: Ziel", Status.TeamScores().goal, 2000)
expectTrue("Stand im Fenster", lines():find("1000 : 500", 1, true) ~= nil)
local base = Status.BaseState()
expect("gehaltene Basen Allianz", base.held.Alliance, 1)
expect("gehaltene Basen Horde", base.held.Horde, 1)
expect("laufende Eroberung", #base.assaults, 1)
expect("Angreifer der Eroberung", base.assaults[1].attacker, "Horde")
local real = Forecast.Current()
expect("Prognose AB: Sieger", real.side, "Alliance")
-- gelernte Rate ersetzt die Tabelle
for _ = 1, 3 do battleTime.BattlegroundLearned.RecordRate("ab", 1, 5) end
local learned = Forecast.Current()
expectNear("gelernte Rate: Sieger schneller", learned.left < real.left and 1 or 0, 1, 0)
-- unlesbarer Stand: keine Zeilen
state.uiWidgets = nil
expect("ohne Widgets keine Prognose", Forecast.Current(), nil)
expect("ohne Widgets keine Stand-Zeile", Display.ScoreLine(), nil)

-- Hauptfenster-Zeile (Teamstand)
state.uiWidgets = { { id = 7, type = 3, left = 12, right = 34 } }
local rowText
for _, row in ipairs(battleTime.BATTLEGROUND_ROWS or addon.BATTLEGROUND_ROWS) do
  if row.label == "ROW_BG_SCORE" then rowText = row.value() end
end
expect("Zeile Teamstand", rowText, "12 : 34")

---------------------------------------------------------------------------
-- Alteractal echt: Verstärkung aus Textwidgets
---------------------------------------------------------------------------
enter("Alteractal", {})
state.uiWidgets = { { id = 1, type = 0, text = "Verstärkung: 540" }, { id = 2, type = 0, text = "Verstärkung: 480" } }
local reinforcements = Status.Reinforcements()
expect("Verstärkung Allianz", reinforcements.Alliance, 540)
expect("Verstärkung Horde", reinforcements.Horde, 480)
expect("TeamScores bleibt ohne n/max leer (Verlauf)", Status.TeamScores(), nil)
expectTrue("Verstärkung im Fenster", lines():find("540 : 480", 1, true) ~= nil)

---------------------------------------------------------------------------
-- Generäle: erkannt über die NPC-ID, gedimmt nach dem Wegsehen, geheime Werte nur durchgereicht
---------------------------------------------------------------------------
expect("noch kein General gesehen", #Display.BossBars(), 0)
state.units.target = { name = "Vanndar Stormpike", guid = "Creature-0-4170-30-98-11948-00001A2B3C", health = 700, healthMax = 1000 }
wow.update(1)
wow.advance(1)
wow.update(1)
expect("General erkannt", #Bosses.Seen(), 1)
expect("General: Name", Bosses.Seen()[1].boss.name, "Vanndar")
expectTrue("General lebt im Blick", Bosses.Seen()[1].live)
expect("Balken im Fenster", #Display.BossBars(), 1)
state.units.target = nil
wow.advance(1)
wow.update(1)
expect("nach dem Wegsehen gemerkt", #Bosses.Seen(), 1)
expect("nach dem Wegsehen gedimmt", Bosses.Seen()[1].live, false)
-- keine Prüfung gegen Werte: geheime GUID bleibt unerkannt, geheime Gesundheit wird gemerkt
state.units.target = { name = wow.SECRET, guid = wow.SECRET, health = 5, healthMax = 10 }
wow.advance(1)
wow.update(1)
expect("geheime GUID: kein zweiter General", #Bosses.Seen(), 1)
state.units.target = { name = "Captain Galvangar", guid = "Creature-0-4170-30-98-11947-00001A2B3D", health = wow.SECRET,
  healthMax = wow.SECRET }
wow.advance(1)
wow.update(1)
expect("zweiter General (geheime Gesundheit)", #Bosses.Seen(), 2)
expectTrue("geheimer Wert gemerkt, nicht gelesen", addon.IsSecret(Bosses.Seen()[2].hp))
expect("Dump kennt beide", #Bosses.Dump(), 2)
expectTrue("keine abgefangenen Fehler", #wow.errors == 0)
-- neues Schlachtfeld: Liste leer
wow.fire("PLAYER_ENTERING_WORLD")
expect("neue Zone: Liste leer", #Bosses.Seen(), 0)
