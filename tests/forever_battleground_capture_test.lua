-- Eroberungsbalken im Schlachtfeld-Fenster (LT-594, WoW Forever): Ziele mit Zeit sortiert, Klick auf einen Balken
-- sendet eine Zeile an die Gruppe (gedrosselt), Shift+Klick alle Zeiten; Countdown, Verteidigung und Farben.
local L = addon.L
local Display = battleTime.BattlegroundDisplay
local state = wow.state

local MAP = 1459
C_Map = { GetBestMapForUnit = function() return MAP end }
LE_PARTY_CATEGORY_INSTANCE = 2

wow.login({ level = 20 })
addon.Set("bgDisplay", true)

local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
end
local function click(bar, shift)
  state.shiftDown = shift
  bar:GetScript("OnClick")(bar)
  state.shiftDown = nil
end
local function bars() return Display.Bars() end

state.areaPois = { [MAP] = {
  { id = 1252, name = "Eisblut-Turm", timed = true, seconds = 151, textureIndex = 21 },
  { id = 1250, name = "Dun Baldar-Nordbunker", timed = true, seconds = 45, textureIndex = 22 },
  { id = 3, name = "Frostwolf-Friedhof", timed = true, textureIndex = 13 },
  { id = 4, name = "Stormpike-Friedhof", timed = false, textureIndex = 15 },
} }

-- Außerhalb eines Schlachtfelds nichts
tick()
expect("außerhalb: verborgen", Display.Shown(), false)

state.instance = { name = "Alteractal", type = "pvp" }
tick()
expect("im Schlachtfeld: sichtbar", Display.Shown(), true)
local list = bars()
expect("zwei Ziele mit Zeit", #list, 2)
expect("kürzeste zuerst", list[1].entry.name, "Dun Baldar-Nordbunker")
expect("Name und Zeit getrennt", list[1].label._text .. "|" .. list[1].time._text, "Dun Baldar-Nordbunker|0:45")
expect("Text", list[1]:GetText(), "Dun Baldar-Nordbunker 0:45")

tick(10)
expect("Zeit läuft (neu gelesen)", bars()[1].entry.name, "Dun Baldar-Nordbunker")
state.areaPois[MAP][2].seconds = 35
wow.fire("AREA_POIS_UPDATED")
tick(0)
expect("Aktualisierung", bars()[1]:GetText(), "Dun Baldar-Nordbunker 0:35")

-- Ohne Gruppe: Zeile nur im eigenen Chat, nichts gesendet
click(bars()[1])
expect("ohne Gruppe: nichts gesendet", #wow.sentChat, 0)

-- Klick: eine Zeile in den Instanzchat, gleiches Ziel gedrosselt
state.inGroup = true
click(bars()[1])
expect("Klick: eine Zeile", #wow.sentChat, 1)
expect("Kanal im Schlachtfeld", wow.sentChat[1].chatType, "INSTANCE_CHAT")
expectTrue("Zeile englisch mit Name und Zeit", wow.sentChat[1].message:find("Dun Baldar North Bunker: 0:35 until captured", 1, true))
click(bars()[1])
expect("gleiches Ziel binnen 10 s: nichts", #wow.sentChat, 1)
click(bars()[2])
expect("anderes Ziel: gesendet", #wow.sentChat, 2)
tick(11)
click(bars()[1])
expect("nach 10 s wieder erlaubt", #wow.sentChat, 3)

-- Shift+Klick: alle laufenden Zeiten in einer Zeile
click(bars()[1], true)
expect("Shift+Klick: eine Zeile", #wow.sentChat, 4)
expectTrue("alle Zeiten", wow.sentChat[4].message:find("Captures: ", 1, true)
  and wow.sentChat[4].message:find("Iceblood Tower", 1, true)
  and wow.sentChat[4].message:find("Dun Baldar North Bunker", 1, true))
click(bars()[1], true)
expect("Shift+Klick gedrosselt", #wow.sentChat, 4)

-- Chat gesperrt: nichts gesendet, die Zeile steht im Chat-Eingabefeld für den Instanzchat
state.chatLockdown = true
tick(11)
click(bars()[1])
expect("Sperre: nichts gesendet", #wow.sentChat, 4)
expect("Sperre: Eingabefeld geöffnet", #wow.openedChat, 1)
expectTrue("Eingabefeld mit Instanzchat und Zeit", wow.openedChat[1]:find("^/i ")
  and wow.openedChat[1]:find("North Bunker", 1, true))
state.chatLockdown = false

-- Ende des Schlachtfelds
state.instance = nil
tick()
expect("verlassen: verborgen", Display.Shown(), false)

-- Forever liefert keine Restzeit: umkämpfte Symbole (Capping-Tabelle) zählen ab dem ersten Sehen die Eroberungszeit
-- herunter (Alteractal 300 s); was schon beim Betreten umkämpft war, bleibt ohne Zeit
state.instance = { name = "Alteractal", type = "pvp", mapID = 30 }
state.areaPois = { [MAP] = {
  { id = 10, name = "Eisblut-Turm", timed = true, textureIndex = 9 },        -- schon umkämpft beim Betreten
  { id = 11, name = "Frostwolf-Friedhof", timed = true, textureIndex = 13 }, -- gehalten
} }
wow.fire("PLAYER_ENTERING_WORLD")
tick()
expect("beim Betreten umkämpft: ohne Zeit, keine Balken", #bars(), 0)
table.insert(state.areaPois[MAP], { id = 12, name = "Stonehearth-Bunker", timed = true, textureIndex = 12 })
tick()
local captureBars = bars()
expect("neuer Angriff: Countdown", captureBars[1] and captureBars[1]:GetText(), "Stonehearth-Bunker 5:00")
expect("Angreifer aus dem Symbol", captureBars[1].entry.attacker, "Horde")
expectTrue("Alteractal: Stand unter der Kopfzeile", Display.Text():find(L.THEME_HORDE, 1, true) ~= nil)
tick(60)
expect("eine Minute später", bars()[1]:GetText(), "Stonehearth-Bunker 4:00")

-- verteidigt, später erneut angegriffen (gleiche Punkt-ID): wieder volle Eroberungszeit
local bunker = table.remove(state.areaPois[MAP])
tick()
expect("verteidigt: kein Balken", #bars(), 0)
tick(30)
table.insert(state.areaPois[MAP], bunker)
tick()
expect("neuer Angriff: volle Zeit", bars()[1]:GetText(), "Stonehearth-Bunker 5:00")
tick(60)

-- Balken (LT-594): Farbe und Wappen des Angreifers, Füllung nimmt ab (Restzeit / Gesamtzeit: noch 240 von 300 s = 80 %)
local bar = bars()[1]
expect("Horde greift an: rot", bar.colorName, "bad")
expect("Fraktionswappen des Angreifers", bar.logoFaction, "Horde")
expectNear("Füllung nach 60 von 300 s", bar.progressBar:GetProgress(), 0.8, 0.001)
table.insert(state.areaPois[MAP], { id = 13, name = "Dun Baldar-Nordbunker", timed = true, textureIndex = 9 })
tick()
local second = bars()
expect("kürzeste zuerst: ältester Angriff", second[1].entry.name, "Stonehearth-Bunker")
expect("Allianz greift an: blau", second[2].colorName, "info")
expect("Wappen Allianz", second[2].logoFaction, "Alliance")
expectNear("neuer Angriff: voll", second[2].progressBar:GetProgress(), 1, 0.001)
-- Zeit vom Spiel (ohne Gesamtdauer): Balken voll, ohne Angreifer Akzentfarbe, kein Wappen
state.areaPois = { [MAP] = { { id = 20, name = "Basis", timed = true, seconds = 30, textureIndex = 21 } } }
tick()
local plain = bars()[1]
expect("Spielzeit ohne Gesamtdauer: voll", plain.progressBar:GetProgress(), 1)
expect("ohne Angreifer: Akzent", plain.colorName, "accent")
expect("ohne Angreifer: kein Wappen", plain.logoFaction, false)
expect("keine Fehler", #wow.errors, 0)
