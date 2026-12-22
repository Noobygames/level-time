-- Gepostete Beute und Würfel-Aufforderungen (Forever): Link in Schlachtzugswarnung -> Eintrag und Fenster, Duplikate und
-- geheime Zeilen fallen weg, Würfe aus RANDOM_ROLL_RESULT (erster zählt, höchster zuerst), nichts außerhalb von Instanzen.
wow.loadExtractor()
local PostedLoot = addon.PostedLoot
local Window = addon.PostedLootWindow

local AXE = "|cff1eff00|Hitem:3030::::::::20:::::|h[Axt des Holzfällers]|h|r"
local RING = "|cffa335ee|Hitem:19382::::::::20:::::|h[Ring der Macht]|h|r"
local CLOAK = "|cnIQ4:|Hitem:17078::::::::60:1489:::::::::|h[Umhang der Sapphiron]|h|r"  -- Forever-Linkformat
RANDOM_ROLL_RESULT = "%s würfelt. Ergebnis: %d (%d-%d)"

wow.login()
addon.db.postedLoot = true
addon.ApplySettings()

wow.fire("CHAT_MSG_RAID_WARNING", "Roll jetzt: " .. AXE, "Lootmeister")
expect("draußen ignoriert", #PostedLoot.All(), 0)

wow.state.instance = { name = "Nerub-ar Palast", type = "raid" }
wow.fire("CHAT_MSG_RAID_WARNING", "Roll jetzt: " .. AXE .. " 30 sec", "Lootmeister")
expect("ein Eintrag", #PostedLoot.All(), 1)
expect("Poster", PostedLoot.All()[1].poster, "Lootmeister")
expect("Aufforderung aktiv", PostedLoot.Active(), PostedLoot.All()[1])
expect("Zeit gelesen", PostedLoot.Active().endsAt, wow.state.now + 30)
expect("Fenster sichtbar", Window.buttons.frame:GetParent():IsShown(), true)

wow.fire("CHAT_MSG_RAID_WARNING", "Roll jetzt: " .. AXE, "Lootmeister")
expect("Duplikat ignoriert", #PostedLoot.All(), 1)
wow.fire("CHAT_MSG_RAID", wow.SECRET, "Lootmeister")
expect("geheim ignoriert", #PostedLoot.All(), 1)
wow.fire("CHAT_MSG_RAID", "kein Link hier", "Lootmeister")
expect("ohne Link ignoriert", #PostedLoot.All(), 1)

wow.fire("CHAT_MSG_SYSTEM", "Anna würfelt. Ergebnis: 55 (1-100)")
wow.fire("CHAT_MSG_SYSTEM", "Bob würfelt. Ergebnis: 90 (1-99)")
wow.fire("CHAT_MSG_SYSTEM", "Cleo würfelt. Ergebnis: 71 (1-100)")
wow.fire("CHAT_MSG_SYSTEM", "Anna würfelt. Ergebnis: 99 (1-100)")  -- zweiter Wurf zählt nicht
wow.fire("CHAT_MSG_SYSTEM", wow.SECRET)
local sorted = PostedLoot.SortedRolls(PostedLoot.Active())
expect("drei Würfe", #sorted, 3)
expect("Platz 1: größter Bereich, höchster Wurf", sorted[1].name, "Cleo")
expect("Platz 2", sorted[2].name, "Anna")
expect("Platz 3: kleinerer Bereich", sorted[3].name, "Bob")
expect("erster Wurf von Anna", sorted[2].roll, 55)

-- Knöpfe würfeln
Window.buttons.roll[1]._scripts.OnClick(Window.buttons.roll[1], "LeftButton")
Window.buttons.roll[2]._scripts.OnClick(Window.buttons.roll[2], "LeftButton")
expect("Wurf 1-100", wow.randomRolls[1][2], 100)
expect("Wurf 1-99", wow.randomRolls[2][2], 99)

-- zweiter Gegenstand: neue Aufforderung, erster bleibt mit Höchstwurf in der Liste
wow.fire("CHAT_MSG_RAID_LEADER", "Würfeln: " .. RING, "Lootmeister")
expect("zwei Einträge", #PostedLoot.All(), 2)
expect("neue Aufforderung", PostedLoot.Active().link, RING)
expect("Gewinner des ersten", PostedLoot.Winner(PostedLoot.All()[1]).name, "Cleo")

-- bloße Beuteliste ohne Würfelwort ist keine Aufforderung
wow.fire("CHAT_MSG_RAID", "Gedroppt: " .. AXE .. " und mehr", "Lootmeister")
expect("Beute-Liste ist kein Wurf", PostedLoot.Active().link, RING)

-- Einstellung aus
addon.db.postedLoot = false
addon.ApplySettings()
wow.fire("CHAT_MSG_RAID_WARNING", "Roll " .. RING, "X")
expect("aus: nichts", #PostedLoot.All(), 0)

-- Forever-Linkformat (|cnIQ4:)
addon.db.postedLoot = true
addon.ApplySettings()
wow.fire("CHAT_MSG_RAID", "Gargul: " .. CLOAK, "Lootmeister")
expect("Forever-Link erkannt", PostedLoot.All()[#PostedLoot.All()].link, CLOAK)

-- Aufforderung hat Vorrang vor dem zuletzt gepostetem Gegenstand; Würfe nach Ablauf und außerhalb zählen nicht
PostedLoot.Clear()
wow.state.instance = { name = "Nerub-ar Palast", type = "raid" }
wow.fire("CHAT_MSG_RAID", "Gedroppt: " .. AXE .. RING .. CLOAK, "Lootmeister")
wow.fire("CHAT_MSG_RAID_WARNING", "Roll jetzt: " .. AXE .. " 10 sec", "Lootmeister")
expect("Fenster zeigt die Aufforderung", Window.buttons.frame:GetParent().title:GetText(), AXE)
expect("Würfelknopf aktiv", Window.buttons.roll[1]:IsEnabled(), true)
wow.advance(11)
wow.fire("CHAT_MSG_SYSTEM", "Anna würfelt. Ergebnis: 55 (1-100)")
expect("Wurf nach Ablauf ignoriert", #PostedLoot.Active().rolls, 0)
wow.state.instance = nil
wow.fire("PLAYER_ENTERING_WORLD")
expect("Instanz verlassen beendet die Aufforderung", PostedLoot.Active(), nil)

-- LT-811: "2 Stück"/"1 spec" sind keine Zeit, "Sek"/"s" schon
wow.state.instance = { name = "Nerub-ar Palast", type = "raid" }
PostedLoot.Clear()
for _, text in ipairs({ " 2 Stück", " 1 spec", " 100 SR" }) do
  PostedLoot.Clear()
  wow.fire("CHAT_MSG_RAID_WARNING", "Würfeln " .. AXE .. text, "Lootmeister")
  expect("keine Zeit:" .. text, PostedLoot.Active().endsAt, nil)
end
for _, text in ipairs({ " 20s", " 20 Sekunden", " 20 s!", " 20 segundos" }) do
  PostedLoot.Clear()
  wow.fire("CHAT_MSG_RAID_WARNING", "Würfeln " .. AXE .. text, "Lootmeister")
  expect("Zeit:" .. text, PostedLoot.Active().endsAt, wow.state.now + 20)
end

-- Eine gewöhnliche Zeile übernimmt den laufenden Wurf nicht
PostedLoot.Clear()
wow.fire("CHAT_MSG_RAID", "brauch jetzt noch wer " .. RING .. "?", "Mitglied")
wow.fire("CHAT_MSG_RAID", "Rolle egal, Scroll " .. CLOAK, "Mitglied")
expect("kein Würfelwort", PostedLoot.Active(), nil)
wow.fire("CHAT_MSG_RAID_WARNING", "Würfeln " .. AXE, "Lootmeister")
wow.fire("CHAT_MSG_RAID", "roll ich auf " .. RING .. "?", "Mitglied")
expect("fremde Zeile während des Wurfs", PostedLoot.Active().link, AXE)
wow.fire("CHAT_MSG_RAID_LEADER", "roll " .. RING, "Anführer")
expect("Anführer wechselt den Wurf", PostedLoot.Active().link, RING)

-- Glückwunsch als Schlachtzugswarnung nach über 60 s ist kein neuer Wurf
PostedLoot.Clear()
wow.fire("CHAT_MSG_RAID_WARNING", "Würfeln " .. AXE, "Lootmeister")
wow.fire("CHAT_MSG_SYSTEM", "Anna Schmidt würfelt. Ergebnis: 95 (1-100)")
wow.advance(61)
wow.fire("CHAT_MSG_RAID_WARNING", "Glückwunsch Anna: " .. AXE, "Lootmeister")
expect("kein zweiter Eintrag", #PostedLoot.All(), 1)
expect("Würfe bleiben", #PostedLoot.Active().rolls, 1)

-- /roll 1000 gewinnt nicht
wow.fire("CHAT_MSG_SYSTEM", "Bob würfelt. Ergebnis: 412 (1-1000)")
expect("Gewinner im erlaubten Bereich", PostedLoot.Winner(PostedLoot.Active()).name, "Anna Schmidt")

-- Geschlossenes Fenster kommt mit der Würfel-Aufforderung desselben Gegenstands wieder
PostedLoot.Clear()
wow.fire("CHAT_MSG_RAID", "Beute: " .. AXE, "Lootmeister")
local frame = Window.buttons.frame:GetParent()
Window.buttons.close._scripts.OnClick(Window.buttons.close, "LeftButton")
expect("geschlossen", frame:IsShown(), false)
wow.advance(20)
wow.fire("CHAT_MSG_RAID_WARNING", "Würfeln " .. AXE, "Lootmeister")
expect("Aufforderung zeigt das Fenster", frame:IsShown(), true)
expect("keine Fehler", #wow.errors, 0)
