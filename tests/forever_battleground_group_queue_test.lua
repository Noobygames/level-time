-- Warteschlangen von Gilde und Freunden (LT-631): fremde Warteschlangen aus der Gilde (unser Format und Fojji Core)
-- und von Freunden (Flüstern) in der Schlachtfeld-Anzeige, Hochzählen, Offline und Verfall; eigenes Teilen mit Halten,
-- Einladung, Betreten und leerer Liste am Ende, nie im Kampf.
local L = addon.L
local Comm = addon.Comm
local GroupQueue = battleTime.BattlegroundGroupQueue
local Display = battleTime.BattlegroundDisplay
local state = wow.state

wow.login({ name = "Neu", level = 60 })
state.inGuild = true
state.friends["Freund-Testrealm"] = true

local function tick(seconds)
  wow.advance(seconds or 1)
  wow.update(1)
end

-- Gesendete Nachrichten eines Präfixes und Kanals (Text ohne Rahmen)
local function sent(prefix, channel)
  local list = {}
  for _, message in ipairs(wow.addonMessages) do
    if message.prefix == prefix and message.chatType == channel then
      table.insert(list, { text = message.message:match("~%x+~%x+~%x+~(.*)$"), target = message.target })
    end
  end
  return list
end

expect("Teilen Gilde: Standard aus", addon.db.bgShareQueueGuild, false)
expect("Teilen Freunde: Standard aus", addon.db.bgShareQueueFriends, false)
expect("Anzeigen: Standard an", addon.db.bgShowGroupQueue, true)

-- Schlachtfeld-Anzeige aus: kein Hörer
tick()
expect("ohne Anzeige: Präfix nicht angemeldet", wow.addonPrefixes[Comm.PREFIX], nil)
addon.Set("bgDisplay", true)
tick()
expect("mit Anzeige: Präfix angemeldet", wow.addonPrefixes[Comm.PREFIX], true)

-- Gilde (unser Format), Fojji Core (Gilde), Freund (Flüstern), Fremder (Flüstern, ignoriert)
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~1~1~1~1;MAGE;q:warsong:65", "GUILD", "Gildi-Testrealm")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~7~1~1~1;PRIEST;AB:30,!AV:20", "GUILD", "Fojji-Testrealm")
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~2~1~1~1;ROGUE;q:alterac:600", "WHISPER", "Freund-Testrealm")
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~3~1~1~1;ROGUE;q:alterac:5", "WHISPER", "Fremder-Testrealm")
local others = GroupQueue.Others()
expect("vier Einträge", #others, 4)
expect("Einladung zuerst", others[1].name .. " " .. others[1].key .. " " .. others[1].state, "Fojji alterac pop")
expect("Restzeit der Einladung", others[1].seconds, 20)
expect("längste Wartezeit zuerst: Freund", others[2].name .. " " .. others[2].key, "Freund alterac")
expect("danach Gilde", others[3].name .. " " .. others[3].class, "Gildi MAGE")
expect("kürzeste zuletzt: Fojji wartet", others[4].name .. " " .. others[4].key, "Fojji arathi")

tick(10)
expect("Wartezeit zählt hoch", GroupQueue.Others()[3].seconds, 75)
-- ohne eigene Schlange keine fremden Zeilen (das Fenster ginge sonst beim Questen auf)
expect("ohne eigene Schlange: keine Gilde", Display.Text():find("Gildi", 1, true), nil)
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 1000, estimated = 0 } }
tick(0)
local text = Display.Text()
expect("Anzeige: Gilde mit Zustand als Text", text:find(string.format(L.BG_GROUP_ROW_QUEUED, "Gildi", "1:15"), 1, true) ~= nil, true)
expect("Anzeige: Einladung mit Zustand als Text", text:find(string.format(L.BG_GROUP_ROW_POP, "Fojji", "0:10"), 1, true) ~= nil, true)
-- Gruppen je Schlachtfeld: eigenes (Warsong, du wartest) zuerst, dann Alterac mit zwei Einträgen vor Arathi
local ownHeader = string.format(L.BG_GROUP_HEAD_OWN, L.BG_NAME_WARSONG, 1, "0:01")
local alterac = string.format(L.BG_GROUP_HEAD, L.BG_NAME_ALTERAC, 2)
local arathi = string.format(L.BG_GROUP_HEAD, L.BG_NAME_ARATHI, 1)
local posOwn, posAlterac, posArathi = text:find(ownHeader, 1, true), text:find(alterac, 1, true), text:find(arathi, 1, true)
expectTrue("Kopfzeile eigene Gruppe mit eigener Wartezeit", posOwn ~= nil)
expectTrue("Gruppe Alterac mit Anzahl 2", posAlterac ~= nil)
expectTrue("Gruppen: eigene, dann größte, dann kleinere", posOwn < posAlterac and posAlterac < posArathi)
expectTrue("Gruppe Alterac: Einladung vor der längeren Wartezeit",
  text:find("Fojji", posAlterac, true) < text:find("Freund", posAlterac, true))
expect("Anzeige sichtbar", Display.Shown(), true)
expectTrue("Überschrift Gilde & Freunde", text:find(L.SECTION_BG_GROUP_QUEUE, 1, true) ~= nil)
-- eigene Nachricht mit abweichender Realm-Schreibweise (z. B. Fojji Core auf demselben Charakter) bleibt draußen
local me = UnitName("player")
wow.fire("CHAT_MSG_ADDON", "FOJJICORE", "BGQ~8~1~1~1;WARRIOR;AB:30", "GUILD", me .. "-Anderer Realm")
local selfShown = false
for _, row in ipairs(GroupQueue.Others()) do if row.name == me then selfShown = true end end
expect("uns selbst nicht zeigen", selfShown, false)
-- WoW Forever: Absender mit Nachname; gleicher Vorname mit anderem Nachnamen ist ein anderer Spieler
state.surname = "Ontwitch"
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~12~1~1~1;WARRIOR;q:arathi:30", "GUILD", me .. " Ontwitch")
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~13~1~1~1;WARRIOR;q:arathi:30", "GUILD", me .. " Anders")
local names = {}
for _, row in ipairs(GroupQueue.Others()) do names[row.name] = true end
expect("eigener voller Name nicht zeigen", names[me .. " Ontwitch"], nil)
expect("gleicher Vorname zeigen", names[me .. " Anders"], true)
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~14~1~1~1;WARRIOR;", "GUILD", me .. " Anders")
state.surname = nil
-- eigene Einladung bleibt sichtbar, auch wenn in dem Schlachtfeld sonst niemand steht
state.battlefieldQueues = { { status = "confirm", mapName = "Talsperre", expiration = 40 } }
tick(0)
expectTrue("eigene Einladung: Zeile bleibt", Display.Text():find(string.format(L.BG_GROUP_OWN_POP, "0:40"), 1, true) ~= nil)
state.battlefieldQueues = {}
tick(0)

-- Offline-Zeile des Clients entfernt sofort
wow.fire("CHAT_MSG_SYSTEM", "Gildi ist jetzt offline.")
expect("offline entfernt", #GroupQueue.Others(), 3)
-- Leere Liste: wartet nicht mehr
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~4~1~1~1;ROGUE;", "WHISPER", "Freund-Testrealm")
expect("leere Liste entfernt", #GroupQueue.Others(), 2)
-- Einladung ohne neue Nachricht verfällt mit ihrer Restzeit, der Rest nach 3 Minuten
tick(20)
expect("Einladung abgelaufen", #GroupQueue.Others(), 1)
tick(181)
expect("alles verfallen", #GroupQueue.Others(), 0)
tick()
expect("ohne Einträge verborgen", Display.Shown(), false)

-- Anzeigen aus: Hörer weg, nichts mehr angenommen
addon.Set("bgShowGroupQueue", false)
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~5~1~1~1;MAGE;q:warsong:65", "GUILD", "Gildi-Testrealm")
expect("aus: nichts angenommen", #GroupQueue.Others(), 0)
addon.Set("bgShowGroupQueue", true)

-- Eigene Warteschlange teilen: Gilde (unser Format und Fojji), Freunde online per Flüstern
state.friendList = { { name = "Freund", connected = true }, { name = "Weg", connected = false } }
addon.SetBatch(function(db)
  db.bgShareQueueGuild = true
  db.bgShareQueueFriends = true
end)
local queue = { status = "queued", mapName = "Warsongschlucht", waited = 65000, estimated = 180000 }
state.battlefieldQueues = { queue }
wow.addonMessages = {}
tick()
expect("halten: noch nichts", #wow.addonMessages, 0)
tick(2)
wow.update(1); wow.update(1)
expect("Gilde: unser Format", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;q:warsong:65")
expect("Gilde: Fojji", sent("FOJJICORE", "GUILD")[1].text, "1;WARRIOR;WSG:65")
local whispers = sent(Comm.PREFIX, "WHISPER")
expect("Freund online", #whispers, 1)
expect("an Freund", whispers[1].target, "Freund")
expect("kein Fojji per Flüstern", #sent("FOJJICORE", "WHISPER"), 0)
-- "Spieler nicht online" nach dem Flüstern versteckt; der Filter hängt nur kurz am Chat (verunreinigt sonst den Chat)
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."  -- Blizzard-String (globalstrings)
local notFound = string.format(ERR_CHAT_PLAYER_NOT_FOUND_S, "Freund")
expectTrue("Fehler zum Flüstern versteckt", wow.chatFiltered("CHAT_MSG_SYSTEM", notFound))
expect("Filter angemeldet", #(wow.chatFilters.CHAT_MSG_SYSTEM or {}), 1)
wow.advance(11)
wow.runTimers()
expect("Filter nach dem Fenster wieder ab", #(wow.chatFilters.CHAT_MSG_SYSTEM or {}), 0)

-- Gleicher Stand: erst nach 75 Sekunden erneut
wow.addonMessages = {}
tick(10)
expect("gleicher Stand: still", #wow.addonMessages, 0)
tick(70)
wow.update(1); wow.update(1)
expect("nach 75 s erneut", #sent(Comm.PREFIX, "GUILD"), 1)

-- Einladung geht sofort hinaus, mit Restzeit
wow.addonMessages = {}
queue.status, queue.expiration = "confirm", 40
tick()
expect("Einladung sofort", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;p:warsong:40")
wow.update(1)
expect("Einladung an Fojji", sent("FOJJICORE", "GUILD")[1].text, "1;WARRIOR;!WSG:40")

-- Betreten (Hook auf AcceptBattlefieldPort): sofort, vor dem Ladebildschirm
wow.addonMessages = {}
wow.advance(1)
AcceptBattlefieldPort(1, true)
expect("betreten sofort", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;i:warsong:0")
wow.update(1)
expect("betreten an Fojji", sent("FOJJICORE", "GUILD")[1].text, "1;WARRIOR;+WSG:0")

-- Im Schlachtfeld: nichts senden
wow.addonMessages = {}
state.battlefieldQueues = {}
state.instance = { type = "pvp" }
tick(20)
wow.update(1)
expect("im Schlachtfeld still", #wow.addonMessages, 0)

-- Wieder draußen in einer Warteschlange, aber im Kampf: erst danach
state.instance = nil
state.battlefieldQueues = { { status = "queued", mapName = "Arathibecken", waited = 1000, estimated = 0 } }
state.inCombat = true
tick(3)
tick(3)
expect("im Kampf still", #wow.addonMessages, 0)
state.inCombat = false
tick(3)
wow.update(1); wow.update(1)
expect("nach dem Kampf", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;q:arathi:1")

-- Keine Warteschlange mehr: einmal leer an Gilde und Freunde
wow.addonMessages = {}
state.battlefieldQueues = {}
tick()
tick(3)
wow.update(1); wow.update(1)
expect("leer an die Gilde", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;")
expect("leer an Fojji", sent("FOJJICORE", "GUILD")[1].text, "1;WARRIOR;")
expect("leer an Freunde", sent(Comm.PREFIX, "WHISPER")[1].text, "1;WARRIOR;")
wow.addonMessages = {}
tick(100)
expect("danach still", #wow.addonMessages, 0)

-- Freunde-Teilen aus (Gilde bleibt an): die Freunde erfahren einmal "keine Schlange mehr"
state.battlefieldQueues = { { status = "queued", mapName = "Warsongschlucht", waited = 1000, estimated = 0 } }
tick(); tick(3)
wow.update(1); wow.update(1)
wow.addonMessages = {}
addon.Set("bgShareQueueFriends", false)
state.battlefieldQueues = { { status = "queued", mapName = "Arathibecken", waited = 1000, estimated = 0 } }
tick(); tick(3)
wow.update(1); wow.update(1)
local retracted = sent(Comm.PREFIX, "WHISPER")
expect("Freunde ausgeschaltet: leer an Freund", retracted[1] and retracted[1].text, "1;WARRIOR;")
expect("Gilde bekommt den neuen Stand", sent(Comm.PREFIX, "GUILD")[1].text, "1;WARRIOR;q:arathi:1")
state.battlefieldQueues = {}
tick(); tick(3)

-- Schlachtfeldname aus der Liste des Clients (je Sprache korrekt) statt unserem Text
GetNumBattlegroundTypes = function() return 1 end
C_PvP.GetBattlegroundInfo = function() return { name = "Îles Darkspear" } end
state.battlefieldQueues = { { status = "queued", mapName = "Arathibecken", waited = 1000, estimated = 0 } }
wow.fire("CHAT_MSG_ADDON", Comm.PREFIX, "1~BGQ~9~1~1~1;MAGE;q:darkspear:30", "GUILD", "Gildi-Testrealm")
tick(0)
expectTrue("Name vom Client", Display.Text():find("Îles Darkspear", 1, true) ~= nil)
GetNumBattlegroundTypes, C_PvP.GetBattlegroundInfo = nil, nil
