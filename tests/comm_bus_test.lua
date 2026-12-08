-- Nachrichten-Bus (LT-629): Präfix erst mit Hörer, Stückelung und Zusammenbau, Dedup, Opt-in für GUILD/WHISPER,
-- Chat-Sperre, kein Senden im Schlachtfeld, Puffer-Grenze, geheime Werte.
local Comm = addon.Comm
local PREFIX = Comm.PREFIX

wow.login({ name = "Neu", level = 10 })
wow.state.inGuild = true

expect("ohne Hörer: Präfix nicht angemeldet", wow.addonPrefixes[PREFIX], nil)

local heard = {}
local function onTest(payload, sender, channel) table.insert(heard, { payload = payload, sender = sender, channel = channel }) end
Comm.Listen("TEST", onTest)
expect("Hörer: Präfix angemeldet", wow.addonPrefixes[PREFIX], true)
expect("Hörer: Fojji-Präfix angemeldet", wow.addonPrefixes.FOJJICORE, true)

-- Senden: erster Teil sofort, Format "1~thema~serie~teil~teile~text"
expect("gesendet", Comm.Send("TEST", "hallo", "GUILD"), true)
expect("sofort ein Teil", #wow.addonMessages, 1)
local first = wow.addonMessages[1]
expect("Format", first.message, "1~TEST~1~1~1~hallo")
expect("Präfix", first.prefix, PREFIX)
expect("Kanal", first.chatType, "GUILD")

-- Ungültige Werte
expect("Thema mit Leerzeichen", Comm.Send("A B", "x", "GUILD"), false)
expect("Flüstern ohne Ziel", Comm.Send("TEST", "x", "WHISPER"), false)
expect("ohne Gruppe kein Kanal", Comm.Send("TEST", "x"), false)
issecretvalue = function(value) return value == "geheim" end
expect("geheimer Text", Comm.Send("TEST", "geheim", "GUILD"), false)
issecretvalue = nil

-- Stückelung: langer Text in mehrere Teile, je Takt einer, jeder unter 255 Byte
wow.addonMessages = {}
local long = string.rep("abcdefghij", 60)  -- 600 Byte
wow.advance(1)
expect("lang gesendet", Comm.Send("TEST", long, "GUILD"), true)
wow.update(1); wow.update(1); wow.update(1)
expect("drei Teile", #wow.addonMessages, 3)
for index, message in ipairs(wow.addonMessages) do
  expectTrue("Teil " .. index .. " unter 255 Byte", #message.message <= 255)
end
expect("Teil 2 Kopf", wow.addonMessages[2].message:match("^1~TEST~%x+~2~3~") ~= nil, true)

-- Zusammenbau beim Empfänger, Reihenfolge egal; Absender sieht seine eigenen Nachrichten nicht
local parts = wow.addonMessages
wow.fire("CHAT_MSG_ADDON", PREFIX, parts[3].message, "PARTY", "Freund-Testrealm")
wow.fire("CHAT_MSG_ADDON", PREFIX, parts[1].message, "PARTY", "Freund-Testrealm")
expect("unvollständig: nichts zugestellt", #heard, 0)
expect("Puffer: eine offene Nachricht", Comm.InboxSize(), 1)
wow.fire("CHAT_MSG_ADDON", PREFIX, parts[2].message, "PARTY", "Freund-Testrealm")
expect("zusammengebaut", heard[1] and heard[1].payload, long)
expect("Absender", heard[1].sender, "Freund-Testrealm")
expect("Puffer leer", Comm.InboxSize(), 0)
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~9~1~1~eigen", "PARTY", "Neu")
expect("eigene ignoriert", #heard, 1)
wow.fire("CHAT_MSG_ADDON", PREFIX, "2~TEST~9~1~1~neu", "PARTY", "Freund-Testrealm")
expect("andere Version ignoriert", #heard, 1)
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~9~1~13~x", "PARTY", "Freund-Testrealm")
expect("zu viele Teile ignoriert", Comm.InboxSize(), 0)

-- Opt-in: GUILD und WHISPER erst mit angemeldetem Hörer
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~a~1~1~gilde", "GUILD", "Gildi-Testrealm")
expect("Gilde ohne Opt-in ignoriert", #heard, 1)
Comm.Listen("TEST", onTest, { guild = true })
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~a~1~1~gilde", "GUILD", "Gildi-Testrealm")
expect("Gilde mit Opt-in", heard[2] and heard[2].payload, "gilde")
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~b~1~1~flüstern", "WHISPER", "Freund-Testrealm")
expect("Flüstern ohne Opt-in ignoriert", #heard, 2)

-- Puffer-Grenze: höchstens 50 offene Nachrichten
for index = 1, 60 do
  wow.fire("CHAT_MSG_ADDON", PREFIX, string.format("1~TEST~%x~1~2~x", index), "PARTY", "Freund-Testrealm")
end
expect("Puffer begrenzt", Comm.InboxSize(), 50)
wow.advance(61)
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~fff~1~2~x", "PARTY", "Freund-Testrealm")
expect("abgelaufene verworfen", Comm.InboxSize(), 1)

-- Dedup: neuer Stand desselben Themas ersetzt den noch nicht begonnenen
wow.addonMessages = {}
wow.state.chatLockdown = true
Comm.Send("STAND", "alt", "GUILD")
Comm.Send("STAND", "neu", "GUILD")
Comm.Send("STAND", "anders", "WHISPER", "Freund")
wow.update(1)
expect("Chat-Sperre: nichts gesendet", #wow.addonMessages, 0)
expect("Dedup: zwei warten", Comm.QueueSize(), 2)
wow.state.chatLockdown = false
wow.update(1); wow.update(1)
expect("nach der Sperre gesendet", #wow.addonMessages, 2)
expect("nur der neue Stand", wow.addonMessages[1].message:match("~([^~]*)$"), "neu")
expect("Flüstern danach", wow.addonMessages[2].target, "Freund")

-- Drossel: Ergebnis 3 (AddonMessageThrottle) wird wiederholt, 10 (NotInGuild) nicht
wow.addonMessages = {}
local results = { 3 }
local send = C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage = function(...)
  send(...)
  return table.remove(results, 1) or 0
end
wow.advance(1)
Comm.Send("STAND", "drossel", "GUILD")
wow.update(1)
expect("gedrosselt: wiederholt", #wow.addonMessages, 2)
expect("danach leer", Comm.QueueSize(), 0)
results = { 10 }
wow.advance(1)
Comm.Send("STAND", "ohne Gilde", "GUILD")
expect("NotInGuild: verworfen", Comm.QueueSize(), 0)
C_ChatInfo.SendAddonMessage = send

-- Schlachtfeld: kein Senden, wartende Teile fallen weg
wow.addonMessages = {}
wow.state.chatLockdown = true
Comm.Send("STAND", "vorher", "GUILD")
wow.state.instance = { type = "pvp" }
expect("im Schlachtfeld abgelehnt", Comm.Send("STAND", "drin", "GUILD"), false)
wow.state.chatLockdown = false
wow.update(1)
expect("Schlange geleert", Comm.QueueSize(), 0)
expect("nichts gesendet", #wow.addonMessages, 0)
wow.state.instance = nil

Comm.Unlisten("TEST", onTest)
wow.fire("CHAT_MSG_ADDON", PREFIX, "1~TEST~c~1~1~weg", "PARTY", "Freund-Testrealm")
expect("abgemeldet", #heard, 2)
