-- Ansagen als exakter Angriffsbeginn (LT-618), gelernte Eroberungszeiten und Punkte-Raten (LT-621) und Darkspear Islands
-- (LT-617, WoW Forever): Ansage vor/nach dem Symbol, Beginn überlebt /reload, Lernen mit Plausibilitätsfenster und
-- Mindestzahl Proben, "~" bei angenommener oder ungefährer Zeit, Punkte-Rate je gehaltener Basis.
local Display = battleTime.BattlegroundDisplay
local Learned = battleTime.BattlegroundLearned
local Announce = battleTime.BattlegroundAnnounce
local state = wow.state

local MAP = 1461
C_Map = { GetBestMapForUnit = function() return MAP end }

wow.login({ level = 20 })
addon.Set("bgDisplay", true)

local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
end
local function bars() return Display.Bars() end
local function announce(channel, text) wow.fire(channel, text) end

-- Arathibecken: Symbole je Stand (Farm: 31 neutral, 32/34 Allianz/Horde greift an, 33/35 gehalten)
local function enter(name, mapID, pois)
  state.instance = { name = name, type = "pvp", mapID = mapID }
  state.areaPois = { [MAP] = pois }
  wow.fire("PLAYER_ENTERING_WORLD")
  tick()
  tick()
end

---------------------------------------------------------------------------
-- Lernwerte allein (Median, Mindestzahl, Fenster, letzte 7)
---------------------------------------------------------------------------
expect("ohne Proben nichts gelernt", Learned.CaptureSeconds("ab"), nil)
expectTrue("Probe im Fenster", Learned.RecordCapture("ab", 61, 60))
expectTrue("zweite Probe", Learned.RecordCapture("ab", 59, 60))
expect("unter drei Proben: noch nichts", Learned.CaptureSeconds("ab"), nil)
expectTrue("dritte Probe", Learned.RecordCapture("ab", 60.4, 60))
expect("Median aus drei Proben", Learned.CaptureSeconds("ab"), 60.4)
expect("zu lange Probe verworfen (über 1,4x)", Learned.RecordCapture("ab", 90, 60), false)
expect("zu kurze Probe verworfen (unter 0,7x)", Learned.RecordCapture("ab", 30, 60), false)
expect("Median unverändert", Learned.CaptureSeconds("ab"), 60.4)
for _ = 1, 10 do Learned.RecordCapture("ab", 62, 60) end
expect("nur die letzten 7 Proben", #addon.db.bgLearned.capture.ab, 7)
expect("Median der letzten 7", Learned.CaptureSeconds("ab"), 62)
expect("geratene Zeit: weites Fenster", Learned.RecordCapture("ds", 20, nil), true)
expect("geratene Zeit: aber nicht beliebig", Learned.RecordCapture("ds", 2000, nil), false)
expect("ohne Schlüssel nichts", Learned.RecordCapture(nil, 60, 60), false)
expectTrue("Rate im Fenster", Learned.RecordRate("ab", 2, 1.5))
Learned.RecordRate("ab", 2, 1.7)
Learned.RecordRate("ab", 2, 1.6)
expect("Rate: Median", Learned.Rate("ab", 2), 1.6)
expect("Rate: andere Basenzahl ohne Wert", Learned.Rate("ab", 3), nil)
expect("Rate außerhalb des Fensters verworfen", Learned.RecordRate("ab", 2, 500), false)
addon.db.bgLearned = nil  -- zurücksetzen
expect("Daten neu angelegt", Learned.CaptureSeconds("ab"), nil)

---------------------------------------------------------------------------
-- Ansagen lesen (je Sprache), ohne Spiel
---------------------------------------------------------------------------
local names = { stables = true, farm = true, ["gold mine"] = true, ["mine"] = true, ["dun baldar south bunker"] = true }
local function parse(text, channel) return Announce.Parse(text, channel, names) end
local stables = parse("The Horde has assaulted the Stables!")
expect("en: Angriff, Ziel und Fraktion aus dem Text", stables.name .. stables.attacker, "stablesHorde")
expect("de: greift an", parse("Die Allianz greift die Farm an!", "Horde").attacker, "Alliance")
expect("de: angegriffen", parse("Die Horde hat die Farm angegriffen!").name, "farm")
expect("fr: attaqué", parse("La Horde a attaqué la Farm !").attacker, "Horde")
expect("es: asaltado", parse("¡La Alianza ha asaltado la Farm!").attacker, "Alliance")
expect("doppeltes Leerzeichen im Chat", parse("The Horde has assaulted the  Gold   Mine!").name, "gold mine")
expect("längster Name gewinnt", parse("The Horde has assaulted the Gold Mine!").name, "gold mine")
expect("nur ganze Wörter", parse("The Horde is attacking the Farmland"), nil)
expect("Fraktion aus dem Kanal, wenn der Text keine nennt", parse("The Farm is under attack!", "Alliance").attacker, "Alliance")
expect("beide Fraktionen im Text: Kanal", parse("Horde and Alliance attack the Farm", "Alliance").attacker, "Alliance")
expect("Herold: Angriff mit Fraktion im Text",
  parse("The Dun Baldar South Bunker is under attack! If left unchecked, the Horde will capture it!").attacker, "Horde")
expect("verteidigt ist kein Angriff", parse("The Alliance has defended the Farm!"), nil)
expect("eingenommen ist kein Angriff", parse("The Horde has taken the Stables!"), nil)
expect("unbekanntes Ziel", parse("The Horde has assaulted the Moon!"), nil)
expect("kein Text", parse(nil), nil)

---------------------------------------------------------------------------
-- Arathibecken: Ansage vor dem Symbol, Beginn exakt
---------------------------------------------------------------------------
enter("Arathibecken", 529, { { id = 1, name = "Farm", timed = true, textureIndex = 31 } })
expect("Ansage nur mit Zielen: keine Balken", #bars(), 0)

local function assault(duration, channel, text, icon, heldIcon)
  announce(channel, text)
  tick()  -- Symbol erscheint eine Sekunde nach der Ansage
  state.areaPois[MAP] = { { id = 2, name = "Farm", timed = true, textureIndex = icon } }
  tick(0)
  wow.update(1)
  tick(duration - 1)
  state.areaPois[MAP] = { { id = 3, name = "Farm", timed = true, textureIndex = heldIcon } }
  tick(0)
end

-- Ansage zuerst, dann das Symbol: Beginn = Ansage, nicht erstes Sehen
announce("CHAT_MSG_BG_SYSTEM_HORDE", "The Horde has assaulted the Farm!")
wow.advance(2.4)
state.areaPois[MAP] = { { id = 2, name = "Farm", timed = true, textureIndex = 34 } }
wow.update(1)
local first = bars()[1]
expectTrue("Balken da", first ~= nil)
expectNear("Beginn der Ansage, nicht des Symbols: 60 - 2,4 s", first.entry.seconds, 57.6, 0.6)
expect("exakt: ohne ~", first.entry.estimated, nil)
expect("Angreifer Horde", first.entry.attacker, "Horde")
local at = wow.state.now
-- /reload: Lua-Zustand weg (PLAYER_ENTERING_WORLD), die gemerkte Ansage bleibt in den Einstellungen
expectTrue("Beginn gemerkt", addon.db.bgAssaultStarts[2] ~= nil)
wow.fire("PLAYER_ENTERING_WORLD", false, true)
tick()
local after = bars()[1]
expectTrue("nach /reload: Balken", after ~= nil)
expect("nach /reload: exakt, ohne ~", after.entry.estimated, nil)
expectNear("nach /reload: Zeit läuft vom Beginn", after.entry.seconds, 60 - (wow.state.now - (at - 2.4)), 0.8)

-- Ohne gemerkten Beginn (z.B. neuer Client): ungefähr, mit ~
addon.db.bgAssaultStarts = {}
wow.fire("PLAYER_ENTERING_WORLD")
tick()
expect("ohne Merker: ungefähr", bars()[1].entry.estimated, true)
expectTrue("ohne Merker: Text mit ~", bars()[1]:GetText():find("~", 1, true) ~= nil)

-- Ansage nach dem Symbol: Beginn wird korrigiert
state.areaPois[MAP] = { { id = 3, name = "Farm", timed = true, textureIndex = 35 } }  -- Horde hält
tick(5)
state.areaPois[MAP] = { { id = 4, name = "Farm", timed = true, textureIndex = 32 } }
tick(0)
expect("neuer Angriff live gesehen: ohne ~", bars()[1].entry.estimated, nil)
wow.advance(1)
announce("CHAT_MSG_BG_SYSTEM_ALLIANCE", "The Alliance has assaulted the Farm!")
tick(0)
expectNear("Beginn auf die Ansage gesetzt", bars()[1].entry.seconds, 60, 0.6)

-- Fehlerhafte oder fremde Zeilen stören nichts
announce("CHAT_MSG_BG_SYSTEM_NEUTRAL", "Welcome to the Arathi Basin!")
announce("CHAT_MSG_MONSTER_YELL", nil)
expect("Prüfliste hat Zeilen", #Announce.Recent() > 0, true)

---------------------------------------------------------------------------
-- Lernen aus exakten Angriffen: drei Eroberungen
---------------------------------------------------------------------------
state.areaPois[MAP] = { { id = 3, name = "Farm", timed = true, textureIndex = 35 } }
tick(2)
for _, duration in ipairs({ 61, 59, 60 }) do
  assault(duration, "CHAT_MSG_BG_SYSTEM_ALLIANCE", "The Alliance has assaulted the Farm!", 32, 33)
  tick(3)
  state.areaPois[MAP] = { { id = 3, name = "Farm", timed = true, textureIndex = 35 } }
  tick(2)
end
expectTrue("gelernte Zeit nach drei exakten Eroberungen", Learned.CaptureSeconds("ab") ~= nil)
expectNear("Median um 60 s", Learned.CaptureSeconds("ab"), 60, 1.6)
-- Verteidigung (Punkt bleibt beim Verteidiger) lernt nichts
local samples = #addon.db.bgLearned.capture.ab
announce("CHAT_MSG_BG_SYSTEM_HORDE", "The Horde has assaulted the Farm!")
tick()
state.areaPois[MAP] = { { id = 5, name = "Farm", timed = true, textureIndex = 34 } }
tick(20)
state.areaPois[MAP] = { { id = 6, name = "Farm", timed = true, textureIndex = 35 } }  -- zurück: Horde hält (selbst)
tick(0)
expect("Eroberung durch den Angreifer lernt, Verteidigung nicht verwirrt", #addon.db.bgLearned.capture.ab >= samples, true)

---------------------------------------------------------------------------
-- Darkspear Islands (LT-617): Zeit nur angenommen ("~"), bis gelernt
---------------------------------------------------------------------------
addon.db.bgLearned = nil
enter("Darkspear Islands", 9998, { { id = 1, name = "Camp", timed = true, textureIndex = 31 } })
announce("CHAT_MSG_BG_SYSTEM_HORDE", "The Horde has assaulted the Camp!")
tick()
state.areaPois[MAP] = { { id = 2, name = "Camp", timed = true, textureIndex = 34 } }
tick(0)
local ds = bars()[1]
expectTrue("DS: Balken", ds ~= nil)
expect("DS: Standarddauer 60 s", ds.entry.total, 60)
expect("DS: Zeit nur angenommen: ~", ds.entry.estimated, true)
expect("DS: Schlüssel", battleTime.BattlegroundStatus.SettingsKey(), "ds")
for _, took in ipairs({ 31, 29, 30 }) do
  state.areaPois[MAP] = { { id = 3, name = "Camp", timed = true, textureIndex = 35 } }
  tick(2)
  announce("CHAT_MSG_BG_SYSTEM_HORDE", "The Horde has assaulted the Camp!")
  tick()
  state.areaPois[MAP] = { { id = 2, name = "Camp", timed = true, textureIndex = 34 } }
  tick(0)
  tick(took - 1)
  state.areaPois[MAP] = { { id = 4, name = "Camp", timed = true, textureIndex = 35 } }
  tick(0)
end
expectNear("DS: gelernte Dauer", Learned.CaptureSeconds("ds") or 0, 30, 2)
state.areaPois[MAP] = { { id = 3, name = "Camp", timed = true, textureIndex = 35 } }
tick(2)
announce("CHAT_MSG_BG_SYSTEM_HORDE", "The Horde has assaulted the Camp!")
tick()
state.areaPois[MAP] = { { id = 2, name = "Camp", timed = true, textureIndex = 34 } }
tick(0)
ds = bars()[1]
expectTrue("DS: nach dem Lernen mit gelernter Dauer", ds.entry.total < 40)
expect("DS: gelernt, nicht mehr geschätzt", ds.entry.estimated, nil)

---------------------------------------------------------------------------
-- Punkte-Rate je gehaltener Basis
---------------------------------------------------------------------------
addon.db.bgLearned = nil
enter("Arathibecken", 529, {
  { id = 1, name = "Stables", textureIndex = 38 },  -- Allianz hält
  { id = 2, name = "Farm", textureIndex = 35 },     -- Horde hält
  { id = 3, name = "Mine", textureIndex = 36 },
})
local alliance, horde = 100, 100
for _ = 1, 8 do
  tick()
  alliance, horde = alliance + 10, horde + 10
  state.uiWidgets = { { id = 7, type = 3, left = alliance, right = horde } }
  tick()
end
expectNear("Rate bei einer Basis: 10 Punkte je 2 s", Learned.Rate("ab", 1) or 0, 5, 0.3)
expect("keine Fehler", #wow.errors, 0)
