-- Level Time Goals, Roadmap 311: Gruppenziele (PartySync), Ziele teilen und gemeinsamen Fortschritt austauschen.
local Goals = streamGoal.Goals
local PartySync = streamGoal.PartySync

wow.login({ level = 20, name = "Held", inGroup = true })
expectTrue("StreamGoal Addon-Präfix registriert", wow.addonPrefixes["StreamGoal"] == true)

-- Ziel anlegen und teilen
SlashCmdList.STREAMGOAL("add kills 10")
local killGoal = Goals.Active()[1]
expect("Kill-Ziel vorhanden", killGoal.kind, "kills")

SlashCmdList.STREAMGOAL("share " .. killGoal.id)
expectTrue("Ziel als geteilt markiert", killGoal.shared == true)
expectTrue("sharedKey vorhanden", killGoal.sharedKey ~= nil)

PartySync.Flush()
expectTrue("Nachricht gesendet", #wow.addonMessages >= 1)
local shareMsg = wow.addonMessages[#wow.addonMessages]
expect("Präfix StreamGoal", shareMsg.prefix, "StreamGoal")
expect("An Gruppe gesendet", shareMsg.chatType, "PARTY")
expectTrue("Share-Format S:kills:10:...", shareMsg.message:find("^S:kills:10:") ~= nil)

-- Gruppenmitglied teilt ein Ziel (S:item:5:itemId=1234;name=Stoff)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:item:5:itemId=1234;name=Stoff", "PARTY", "Gefährte")
local itemGoal = Goals.Active()[#Goals.Active()]
expect("Neues Ziel angelegt", itemGoal.kind, "item")
expect("Zielbetrag 5", itemGoal.target, 5)
expectTrue("Item-Ziel als geteilt markiert", itemGoal.shared == true)

-- Gruppenmitglied teilt dasselbe Ziel noch einmal: kein Duplikat
local activeCount = #Goals.Active()
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:item:5:itemId=1234;name=Stoff", "PARTY", "Gefährte")
expect("Kein Duplikat", #Goals.Active(), activeCount)

-- Fortschritt vom Gruppenmitglied empfangen
local msgBefore = #wow.addonMessages
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. itemGoal.sharedKey .. ":2", "PARTY", "Gefährte")
expect("Fortschritt auf 2 gestiegen", itemGoal.progress, 2)

-- Echo-Schutz: Empfangener Fortschritt darf keine Nachricht senden
PartySync.Flush()
expect("Keine Nachricht als Echo gesendet", #wow.addonMessages, msgBefore)

-- Lokaler Fortschritt sendet P-Nachricht an Gruppe
Goals.Add("kills", function(g) return g.id == killGoal.id end, 1)
expect("Lokaler Fortschritt 1", killGoal.progress, 1)
PartySync.Flush()
expectTrue("Neue Nachricht gesendet", #wow.addonMessages > msgBefore)
local progressMsg = wow.addonMessages[#wow.addonMessages]
expect("P-Nachricht mit Delta 1", progressMsg.message, "P:" .. killGoal.sharedKey .. ":1")

-- Eigene Nachrichten ignorieren
local ownRealm = GetRealmName():gsub("%s", "")
local ownSender = UnitName("player") .. "-" .. ownRealm
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. itemGoal.sharedKey .. ":1", "PARTY", ownSender)
expect("Eigene Addon-Nachricht ignoriert", itemGoal.progress, 2)

-- Flüstern von Fremden ignorieren (nur Gruppenkanäle)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. itemGoal.sharedKey .. ":1", "WHISPER", "Fremder")
expect("Flüstern ignoriert", itemGoal.progress, 2)

-- CleanText entfernt Formatcodes
expect("Pipe entfernt", streamGoal.Kinds.CleanText("|cffff0000Hi|r"), "cffff0000Hir")

-- Geheime Nachrichten ignorieren
wow.fire("CHAT_MSG_ADDON", "StreamGoal", wow.SECRET, "PARTY", "Gefährte")
expect("Geheime Nachricht ignoriert", itemGoal.progress, 2)

-- partySync deaktiviert: keine Annahme fremder Ziele
streamGoal.SetSetting("partySync", false)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:explore:3:", "PARTY", "Gefährte")
expect("Bei ausgeschaltetem partySync kein neues Ziel", #Goals.Active(), activeCount)

-- LT-430: nur bewusst geteilte Ziele tauschen Fortschritt aus; Fremde füllen die Plätze nicht
streamGoal.SetSetting("partySync", true)
SlashCmdList.STREAMGOAL("add kills 7")
local privateGoal = Goals.Active()[#Goals.Active()]
expect("privates Ziel angelegt", privateGoal.target, 7)
expectTrue("privates Ziel nicht geteilt", not privateGoal.shared)
local privateKey = PartySync.SharedKey(privateGoal.kind, privateGoal.target, privateGoal.params)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. privateKey .. ":3", "PARTY", "Gefährte")
expect("fremder Fortschritt auf ungeteiltem Ziel ignoriert", privateGoal.progress, 0)
-- fremdes S: mit gleichem Schlüssel macht das eigene Ziel nicht zum Gruppenziel
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:" .. privateKey, "PARTY", "Gefährte")
expectTrue("eigenes Ziel bleibt ungeteilt", not privateGoal.shared)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. privateKey .. ":3", "PARTY", "Gefährte")
expect("S: dann P: zählt das eigene Ziel nicht hoch", privateGoal.progress, 0)
-- lokaler Fortschritt eines ungeteilten Ziels wird nicht gemeldet
PartySync.Flush()
local sentBefore = #wow.addonMessages
Goals.Add("kills", function(g) return g.id == privateGoal.id end, 1)
PartySync.Flush()
expect("ungeteiltes Ziel meldet keinen Fortschritt", #wow.addonMessages, sentBefore)
-- Drossel je Absender: das nächste neue Ziel erst nach SHARE_COOLDOWN
local countBefore = #Goals.Active()
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:explore:3:", "PARTY", "Gefährte")
expect("zweites Ziel desselben Absenders gedrosselt", #Goals.Active(), countBefore)
wow.advance(PartySync.SHARE_COOLDOWN + 1)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "S:explore:3:", "PARTY", "Gefährte")
expect("nach der Wartezeit angenommen", #Goals.Active(), countBefore + 1)

-- Gold-Ziel teilen: gesendet wird die Eingabe (Gold), nicht das vorbereitete Ziel (Kupfer); Fortschritt in Kupfer zählt voll
wow.advance(PartySync.SHARE_COOLDOWN + 1)
SlashCmdList.STREAMGOAL("add gold 10")
local goldGoal = Goals.Active()[#Goals.Active()]
expect("Gold-Ziel in Kupfer", goldGoal.target, 100000)
SlashCmdList.STREAMGOAL("share " .. goldGoal.id)
PartySync.Flush()
local goldMsg = wow.addonMessages[#wow.addonMessages].message
expectTrue("Gold-Share sendet 10 Gold", goldMsg:find("^S:gold:10:") ~= nil)
expect("sharedKey passt zur gesendeten Eingabe", goldGoal.sharedKey, PartySync.SharedKey("gold", 10, goldGoal.source.params))
Goals.Cancel(goldGoal.id)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", goldMsg, "PARTY", "Gefährte2")
local recvGold
for _, g in ipairs(Goals.Active()) do if g.kind == "gold" and g.id ~= goldGoal.id then recvGold = g end end
expectTrue("Empfänger legt Gold-Ziel an", recvGold ~= nil)
expect("Empfänger-Ziel 10 Gold in Kupfer", recvGold and recvGold.target, 100000)
wow.fire("CHAT_MSG_ADDON", "StreamGoal", "P:" .. goldGoal.sharedKey .. ":50000", "PARTY", "Gefährte2")
expect("5 Gold Fortschritt zählt voll", recvGold.progress - recvGold.start, 50000)
