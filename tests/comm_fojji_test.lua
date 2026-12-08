-- Fojji-Core-Codec (LT-629): FOJJICORE-Nachrichten Thema BGQ werden an der Grenze in unser Warteschlangen-Format
-- übersetzt und unsere Gilden-Nachrichten zusätzlich als FOJJICORE gesendet; andere Themen, Kanäle und Versionen nicht.
local Comm = addon.Comm
local CommFojji = addon.CommFojji
local QueueMessage = addon.QueueMessage
local TOPIC = QueueMessage.TOPIC

wow.login({ name = "Neu", level = 60 })
wow.state.inGuild = true

local heard = {}
Comm.Listen(TOPIC, function(payload, sender, channel)
  table.insert(heard, { payload = payload, sender = sender, channel = channel })
end, { guild = true, whisper = true })

-- Wie FojjiCore_Battlegrounds/Queue.lua sendet: "1;KLASSE;KEY:sek,!KEY:rest,+KEY:0,-KEY:0" in einem Fojji-Rahmen
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2a~1~1~1;MAGE;WSG:125,AB:30,!AV:45,-DS:0", "GUILD", "Fojji-Testrealm")
expect("übersetzt", heard[1] and heard[1].payload, "1;MAGE;q:warsong:125,q:arathi:30,p:alterac:45,o:darkspear:0")
expect("Absender", heard[1].sender, "Fojji-Testrealm")
local model = QueueMessage.Parse(heard[1].payload)
expect("Klasse", model.class, "MAGE")
expect("Einträge", #model.entries, 4)

-- Fojji in anderer Sprache: Buchstaben des lokalisierten Namens als KEY
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2b~1~1~1;;Kriegshymnenschlucht:60,Augedessturms:5", "GUILD", "Fojji-Testrealm")
expect("deutscher Name erkannt", heard[2] and heard[2].payload, "1;;q:warsong:60,q:augedessturms:5")

wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~30~1~1~1;;GargantaGritodeGuerra:7,IslasLanzaNegra:8", "GUILD", "Fojji-Testrealm")
expect("spanische Namen erkannt", heard[3] and heard[3].payload, "1;;q:warsong:7,q:darkspear:8")
table.remove(heard, 3)
-- fremdes mehrteiliges Thema wird nicht zusammengebaut
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "GXP~1~1~2~x", "GUILD", "Fojji-Testrealm")
expect("fremdes Thema nicht gepuffert", Comm.InboxSize(), 0)

-- Leere Liste: nicht mehr in einer Warteschlange
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2c~1~1~1;MAGE;", "GUILD", "Fojji-Testrealm")
expect("leere Liste", heard[3] and heard[3].payload, "1;MAGE;")

-- Ignoriert: anderes Thema, andere Version, Flüstern, zu lang
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "FCV~1~1~1~1.2.3", "GUILD", "Fojji-Testrealm")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2d~1~1~2;MAGE;WSG:1", "GUILD", "Fojji-Testrealm")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2e~1~1~1;MAGE;WSG:1", "WHISPER", "Fojji-Testrealm")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~2f~1~1~1;MAGE;" .. string.rep("AB:1,", 30), "GUILD", "Fojji-Testrealm")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "kaputt", "GUILD", "Fojji-Testrealm")
expect("nichts weiter zugestellt", #heard, 3)

-- Senden in die Gilde: unser Format und Fojjis
local ours = "1;WARRIOR;q:warsong:65,p:alterac:40,i:arathi:0"
expect("gesendet", Comm.Send(TOPIC, ours, "GUILD"), true)
wow.update(1)
expect("zwei Nachrichten", #wow.addonMessages, 2)
expect("unsere", wow.addonMessages[1].prefix, Comm.PREFIX)
local fojji = wow.addonMessages[2]
expect("Fojji-Präfix", fojji.prefix, "FOJJICORE")
expect("Fojji-Rahmen", fojji.message:match("^BGQ~%x+~1~1~(.*)$"), "1;WARRIOR;WSG:65,!AV:40,+AB:0")
expect("Fojji-Kanal", fojji.chatType, "GUILD")

-- Rundweg: Fojjis Fassung zurück gelesen ergibt wieder unseren Text
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", fojji.message, "GUILD", "Anderer-Testrealm")
expect("Rundweg", heard[4] and heard[4].payload, ours)

-- Flüstern geht nur in unserem Format
wow.addonMessages = {}
wow.advance(1)
Comm.Send(TOPIC, ours, "WHISPER", "Freund")
wow.update(1)
expect("Flüstern: eine Nachricht", #wow.addonMessages, 1)
expect("Flüstern: unser Präfix", wow.addonMessages[1].prefix, Comm.PREFIX)

-- Fojjis Grenzen: höchstens 3 Warteschlangen, 2 Einladungen, 120 Byte
local many = QueueMessage.Build({ class = "MAGE", entries = {
  { key = "warsong", state = "queued", seconds = 1 }, { key = "arathi", state = "queued", seconds = 2 },
  { key = "alterac", state = "queued", seconds = 3 }, { key = "darkspear", state = "queued", seconds = 4 },
  { key = string.rep("x", 24), state = "pop", seconds = 5 }, { key = string.rep("y", 24), state = "pop", seconds = 6 },
} })
expect("Grenzen", CommFojji.EncodeQueue(many), "1;MAGE;WSG:1,AB:2,AV:3,!" .. string.rep("x", 24) .. ":5,!" .. string.rep("y", 24) .. ":6")
local long = QueueMessage.Build({ class = "WARRIOR", entries = {
  { key = string.rep("a", 24), state = "queued", seconds = 86399 }, { key = string.rep("b", 24), state = "queued", seconds = 86399 },
  { key = string.rep("c", 24), state = "queued", seconds = 86399 }, { key = string.rep("d", 24), state = "pop", seconds = 99 },
} })
expectTrue("höchstens 120 Byte", #CommFojji.EncodeQueue(long) <= 120)
expect("andere Version nicht übersetzbar", CommFojji.EncodeQueue("2;MAGE;"), nil)
