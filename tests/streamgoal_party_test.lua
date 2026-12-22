-- Level Time Goals, Roadmap 311: Gruppenziele (PartySync), Ziele teilen und gemeinsamen Fortschritt austauschen.
local Goals = streamGoal.Goals
local PartySync = streamGoal.PartySync

-- Sende-Takt: ein Durchlauf je Sekunde
local function tick() for _ = 1, 3 do wow.update(1) end end

wow.login({ level = 20, name = "Held", inGroup = true })
expectTrue("StreamGoal Addon-Präfix registriert", wow.addonPrefixes["StreamGoal"] == true)

-- Ziel anlegen und teilen
SlashCmdList.STREAMGOAL("add kills 10")
local killGoal = Goals.Active()[1]
expect("Kill-Ziel vorhanden", killGoal.kind, "kills")

SlashCmdList.STREAMGOAL("share " .. killGoal.id)
expectTrue("Ziel als geteilt markiert", killGoal.shared == true)
expectTrue("sharedKey vorhanden", killGoal.sharedKey ~= nil)

tick()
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
tick()
expect("Keine Nachricht als Echo gesendet", #wow.addonMessages, msgBefore)

-- Lokaler Fortschritt sendet P-Nachricht an Gruppe
Goals.Add("kills", function(g) return g.id == killGoal.id end, 1)
expect("Lokaler Fortschritt 1", killGoal.progress, 1)
tick()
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
tick()
local sentBefore = #wow.addonMessages
Goals.Add("kills", function(g) return g.id == privateGoal.id end, 1)
tick()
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
tick()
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

-- LT-818: Sonderzeichen, Formatcodes, nur zählende Arten, Summen bei Chat-Sperre, Drosselung des Clients
local function clear()
  local list = {}
  for _, goal in ipairs(Goals.Active()) do list[#list + 1] = goal end
  for _, goal in ipairs(list) do Goals.Cancel(goal.id) end
end
local function last() return wow.addonMessages[#wow.addonMessages].message end
local function receive(message, sender) wow.fire("CHAT_MSG_ADDON", "StreamGoal", message, "PARTY", sender or "Gefährte") end
clear()
tick()

-- Checkliste mit ";" und "%"
SlashCmdList.STREAMGOAL("add list Milch;Brot;50%3B")
local list = Goals.Active()[1]
SlashCmdList.STREAMGOAL("share " .. list.id)
tick()
local shared, key = last(), list.sharedKey
clear()
receive(shared, "Anna")
local got = Goals.Active()[1]
expect("alle Punkte angekommen", got and #got.params.items, 3)
expect("Sonderzeichen erhalten", got and got.params.items[3].text, "50%3B")
expect("Schlüssel gleich", got and got.sharedKey, key)
clear()

-- fremde Formatcodes fallen weg, Fortschritt passt trotzdem
receive("S:custom:1:text=|TInterface/x:16|tBoss", "Berta")
got = Goals.Active()[1]
expect("keine Codes", got and got.params.text, "TInterface/x:16tBoss")
receive("P:custom:1:text=|TInterface/x:16|tBoss:1", "Berta")
expect("Fortschritt trotz Codes", got and got.status, "done")
clear()

-- zu lang: ablehnen statt abschneiden
local long = string.rep("x", 70)
SlashCmdList.STREAMGOAL("add list " .. long .. ";" .. long .. ";" .. long .. ";" .. long)
list = Goals.Active()[1]
local sent = #wow.addonMessages
expect("zu lang", select(2, PartySync.ShareGoal(list.id)), streamGoal.L.SG_ERR_SHARE_LONG)
tick()
expect("nichts gesendet", #wow.addonMessages, sent)
expectTrue("nicht geteilt", not list.shared)
clear()

-- Zustands-Ziele tauschen keinen Fortschritt
local level = Goals.Create("level", {}, 21)
level.shared, level.sharedKey = true, PartySync.SharedKey("level", 21, {})
receive("P:" .. level.sharedKey .. ":1")
expect("fremdes Level zählt nicht", level.progress, 20)
clear()

-- Chat-Sperre: eine Summe je Ziel, nichts geht verloren
SlashCmdList.STREAMGOAL("add kills 500")
local kills = Goals.Active()[1]
PartySync.ShareGoal(kills.id)
tick()
wow.state.chatLockdown = true
sent = #wow.addonMessages
for _ = 1, 80 do Goals.Add("kills", function() return true end, 1) wow.update(1) end
expect("gesperrt: nichts gesendet", #wow.addonMessages, sent)
wow.state.chatLockdown = false
tick()
expect("eine Nachricht", #wow.addonMessages, sent + 1)
expect("mit der ganzen Summe", last(), "P:" .. kills.sharedKey .. ":80")

-- Drosselung durch den Client: Nachricht bleibt in der Schlange
local send = C_ChatInfo.SendAddonMessage
local throttled = true
C_ChatInfo.SendAddonMessage = function(...)
  if throttled then return 3 end
  return send(...)
end
sent = #wow.addonMessages
Goals.Add("kills", function() return true end, 2)
tick()
throttled = false
tick()
expect("nach der Drosselung gesendet", #wow.addonMessages, sent + 1)
expect("vollständig", last(), "P:" .. kills.sharedKey .. ":2")

-- Freitext, der wie eine Zahl oder ein Wahrheitswert aussieht, kommt als Text an
for _, text in ipairs({ "1000", "007", "true" }) do
  clear()
  wow.advance(PartySync.SHARE_COOLDOWN + 1)
  receive("S:custom::" .. PartySync.EncodeParams({ text = text }))
  local received = Goals.Active()[1]
  expect("Freitext " .. text, received and received.params.text, text)
end
