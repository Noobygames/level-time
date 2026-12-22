-- Level Time Data Extractor (LT-708), WoW Forever (kein Kampflog): Bosskampf-Mitschnitt in LevelTimerBossLog.
-- Rahmenversuch beim Betreten, Kampfversuch ab ENCOUNTER_START mit Zeiten relativ dazu, Zauber, Auren, Emotes, Bossleiste,
-- Gesundheit, Spawns, Tode, Geheimes als Zähler statt Fehler.
local X = extractor
local BossLog = X.BossLog

local function lines() return LevelTimerBossLog.lines end
local function find(kind)
  for _, line in ipairs(lines()) do
    if line:find('"k":"' .. kind .. '"', 1, true) then return line end
  end
end
local function count(kind)
  local total = 0
  for _, line in ipairs(lines()) do
    if line:find('"k":"' .. kind .. '"', 1, true) then total = total + 1 end
  end
  return total
end

wow.login()
expect("Speicher angelegt", type(LevelTimerBossLog.lines), "table")
expect("ohne Instanz kein Versuch", BossLog.Status().ambient, nil)

wow.state.instance = { name = "Naxxramas", type = "raid", mapID = 533, difficulty = 3, maxPlayers = 40 }
wow.fire("PLAYER_ENTERING_WORLD")
expect("Rahmenversuch Instanz", BossLog.Status().ambient, "instance")
expectTrue("Kopfzeile Instanz", find("begin") and find("begin"):find('"map":533', 1, true))

-- Boss-Gespräch vor dem Pull landet im Rahmenversuch
wow.fire("CHAT_MSG_MONSTER_YELL", "Ihr seid verloren!", "Anub'Rekhan", nil, nil, nil, nil, nil, nil, nil, nil, nil,
  "Creature-0-1-533-3-15956-0000000001")
expectTrue("Ruf vor dem Pull", find("chat") and find("chat"):find('"npc":15956', 1, true))

-- Bosskampf
local BOSS = "Creature-0-1-533-3-15956-0000000002"
wow.state.units.boss1 = { guid = BOSS, name = "Anub'Rekhan", health = 100000, healthMax = 100000, hostile = true }
wow.state.spellNames[28785] = "Heuschreckenschwarm"
wow.fire("ENCOUNTER_START", 1107, "Anub'Rekhan", 3, 25)
expect("Kampfversuch encounter", BossLog.Status().fight, "encounter")
expectTrue("Start mit Boss-ID und Einheiten", lines()[#lines() - 1]:find('"enc":1107', 1, true) ~= nil)
wow.advance(2)

-- Zauber: Start, Erfolg desselben Wurfs über Plakette doppelt nur einmal, geheime Zauber-ID gezählt
wow.state.units.nameplate1 = { guid = BOSS, name = "Anub'Rekhan", hostile = true }
wow.fire("UNIT_SPELLCAST_START", "boss1", "Cast-1", 28785)
wow.fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-1", 28785)
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "boss1", "Cast-1", 28785)
wow.fire("UNIT_SPELLCAST_START", "boss1", "Cast-2", wow.SECRET)
wow.state.units.party1 = { guid = "Player-1-0000000A", name = "Spieler" }
wow.fire("UNIT_SPELLCAST_START", "party1", "Cast-3", 28785)  -- Gruppenmitglied zählt nicht
expect("Zauberzeilen (Plakette mit alias bleibt stehen)", count("cast"), 4)
expectTrue("Plakettenzeile trägt alias boss1", lines()[#lines() - 2]:find('"alias":"boss1"', 1, true) ~= nil)
expectTrue("Zauber mit NPC und Namen", find("cast"):find('"npc":15956', 1, true)
  and find("cast"):find('"name":"Heuschreckenschwarm"', 1, true))
expect("geheime Zauber-ID gezählt", BossLog.Status().secrets.castSpell, 1)

-- Emote, Flüstern, Boss-Warnung (geheimer Text)
wow.fire("RAID_BOSS_EMOTE", "Anub'Rekhan beschwört Schwärme!", "Anub'Rekhan", 5, true)
wow.fire("RAID_BOSS_WHISPER", wow.SECRET, "Spieler", 5, true)
expect("Chatzeilen", count("chat"), 3)
expect("geheimer Text gezählt", BossLog.Status().secrets.chat >= 1, true)
wow.fire("ENCOUNTER_WARNING", { text = wow.SECRET, casterName = wow.SECRET, casterGUID = wow.SECRET, targetName = wow.SECRET,
  targetGUID = wow.SECRET, tooltipSpellID = wow.SECRET, iconFileID = wow.SECRET, isDeadly = wow.SECRET, duration = 3,
  severity = 2, shouldShowWarning = true, shouldPlaySound = false })
expect("Boss-Warnung geschrieben", count("warning"), 1)
expectTrue("Boss-Warnung: lesbare Felder", find("warning"):find('"severity":2', 1, true) ~= nil
  and find("warning"):find('"time":3', 1, true) ~= nil and find("warning"):find('"show":true', 1, true) ~= nil)

-- Bossleiste (Forever): Ereignis mit Dauer, Zustand
wow.fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 7, source = 0, spellID = 28785, spellName = "Heuschreckenschwarm", duration = 90,
  maxQueueDuration = 0, severity = 1, isApproximate = false })
wow.fire("ENCOUNTER_TIMELINE_EVENT_ADDED", { id = 8, source = 0, spellID = wow.SECRET, spellName = wow.SECRET, duration = 30,
  maxQueueDuration = 0, severity = 1, isApproximate = false })
wow.fire("ENCOUNTER_TIMELINE_EVENT_REMOVED", 7)
expect("Bossleiste", count("timeline"), 3)
expectTrue("Dauer der geheimen Fähigkeit lesbar", lines()[#lines() - 1]:find('"duration":30', 1, true) ~= nil)
expect("geheime Fähigkeit gezählt", BossLog.Status().secrets.timeline >= 2, true)

-- Auren: Boss (neue Aura), Spieler (Debuff, je Sekunde eine Zeile), geheime Nutzlast gezählt
wow.fire("UNIT_AURA", "boss1", { addedAuras = { { spellId = 28786, name = "Wut", applications = 1,
  isHarmful = false, auraInstanceID = 5 } } })
wow.fire("UNIT_AURA", "player", { addedAuras = { { spellId = 28787, name = "Gift", applications = 1, isHarmful = true,
  auraInstanceID = 6, sourceUnit = "boss1" } } })
wow.fire("UNIT_AURA", "player", { addedAuras = { { spellId = 28787, name = "Gift", applications = 1, isHarmful = true,
  auraInstanceID = 7 } } })
wow.fire("UNIT_AURA", "player", { addedAuras = { { spellId = 28788, name = "Segen", applications = 1, isHarmful = false } } })
wow.fire("UNIT_AURA", "player", wow.SECRET)
expect("Aurazeilen: Boss + ein Debuff", count("aura"), 2)
expectTrue("Debuff mit Verursacher", find("aura"):find('"unit":"boss1"', 1, true) ~= nil)
expect("geheime Nutzlast gezählt", BossLog.Status().secrets.auraUpdate, 1)
wow.fire("UNIT_AURA", "party1", wow.SECRET)  -- in derselben Sekunde: zusammengefasst
wow.advance(1)
wow.fire("UNIT_AURA", "player", wow.SECRET)
local mergedTick = false
for _, line in ipairs(lines()) do
  mergedTick = mergedTick or (line:find('"k":"auraTick"', 1, true) and line:find('"n":2', 1, true)) ~= nil
end
expectTrue("geheime Gruppen-Auren als Zeitpunkt, je Sekunde zusammengefasst", count("auraTick") == 2 and mergedTick)
expectTrue("Anzahl steht in der Zeile der Welle, nicht in der nächsten", find("auraTick"):find('"n":2', 1, true) ~= nil)

-- Boss taucht ab, neue Einheiten
wow.fire("UNIT_TARGETABLE_CHANGED", "boss1")
expect("Targetable", count("targetable"), 1)
wow.fire("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
expect("Engage", count("engage"), 1)
wow.state.units.nameplate2 = { guid = "Creature-0-1-533-3-16286-0000000003", name = "Schwarmwächter", hostile = true }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
expect("Plakette erst nach Verzögerung gelesen", count("spawn"), 0)
wow.runTimers()
expect("Spawn nur einmal", count("spawn"), 1)

-- Gesundheit: erste Zeile mit hp/max, kleine Änderung nichts, Sprung schreibt, geheim zählt
wow.update(0.5)
expect("Boss über den Bossrahmen als Spawn", count("spawn"), 2)
expect("Gesundheit erste Zeile", count("health"), 1)
expectTrue("hp und max beim ersten Lesen", find("health"):find('"max":100000', 1, true) ~= nil)
wow.state.units.boss1.health = 99500
wow.update(0.5)
expect("unter 1 Prozentpunkt: nichts", count("health"), 1)
wow.state.units.boss1.health = 70000
wow.update(0.5)
expect("Sprung geschrieben", count("health"), 2)
wow.state.units.boss1.health = wow.SECRET
wow.update(0.5)
expect("geheime Gesundheit: keine Zeile", count("health"), 2)
expectTrue("geheime Gesundheit gezählt", BossLog.Status().secrets.health >= 1)
wow.state.units.boss1.health = 50000

-- Tode in der Gruppe (Takt 1 s)
wow.state.groupSize = 3
wow.state.units.party2 = { guid = "Player-1-0000000B", name = "Heiler" }
wow.update(1)
expect("noch niemand tot", count("death"), 0)
wow.state.units.party1.dead = true
wow.update(1)
wow.update(1)
expect("Tod einmal gemeldet", count("death"), 1)
expectTrue("Tod mit Namen und Lebenden", find("death"):find('"name":"Spieler"', 1, true) ~= nil
  and find("death"):find('"alive":2', 1, true) ~= nil)
wow.state.units.party1.dead = nil

-- Eigener Tod: Todesübersicht als recap-Zeilen (geheime Felder fallen weg)
local savedRecap = C_DeathRecap
C_DeathRecap = { GetRecapEvents = function()
  return { { spellName = "Wurzelschlag", sourceName = "Treant", amount = 1200, currentHP = 0 },
    { spellName = wow.SECRET, sourceName = "Treant", amount = 800 } }
end }
wow.fire("PLAYER_DEAD")
wow.runTimers()
expect("Todesübersicht: zwei Treffer", count("recap"), 2)
expectTrue("Treffer mit Zauber und Quelle", find("recap"):find('"spellName":"Wurzelschlag"', 1, true) ~= nil
  and find("recap"):find('"sourceName":"Treant"', 1, true) ~= nil)
C_DeathRecap = savedRecap

-- Bedrohung: Zeile nur bei Änderung
wow.state.threat = 3
wow.fire("UNIT_THREAT_SITUATION_UPDATE", "player")
wow.fire("UNIT_THREAT_SITUATION_UPDATE", "player")
wow.fire("UNIT_THREAT_SITUATION_UPDATE", "party1")
wow.state.threat = 0
wow.fire("UNIT_THREAT_SITUATION_UPDATE", "player")
expect("Bedrohung je Änderung", count("threat"), 2)
expectTrue("Bedrohung mit Stufe", find("threat"):find('"situation":3', 1, true) ~= nil)
wow.state.threat = nil

-- Wipe: Kampfende im Bosskampf beendet den Versuch nicht, ENCOUNTER_END schon (success 0)
wow.fire("PLAYER_REGEN_ENABLED")
expect("Bosskampf läuft weiter", BossLog.Status().fight, "encounter")
wow.fire("ENCOUNTER_END", 1107, "Anub'Rekhan", 3, 25, 0)
expect("Versuch beendet", BossLog.Status().fight, nil)
local ended = find("end")
expectTrue("Schlusszeile: Wipe, Dauer, Zähler, Geheimes", ended:find('"success":0', 1, true) and ended:find('"duration":', 1, true)
  and ended:find('"counts":{', 1, true) and ended:find('"secrets":{', 1, true))
expectTrue("Zeiten relativ zum Start", find("cast"):find('"dt":2', 1, true) ~= nil)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Forever im Kampf: GUID und castGUID fremder NPCs geheim, Zeile entsteht trotzdem (Einheit, Stufe, Einstufung)
C_RestrictedActions = C_RestrictedActions or {}
C_RestrictedActions.IsAddOnRestrictionActive = function(kind) return kind == 1 end
C_Secrets.ShouldUnitSpellCastingBeSecret = function() return true end
wow.state.units.boss1 = { guid = wow.SECRET, name = "Chillhowl", hostile = true, level = -1, classification = "worldboss" }
wow.state.units.nameplate3 = { guid = wow.SECRET, name = "Spieler", isPlayer = true, hostile = false }
wow.state.units.party1.dead = nil
wow.state.units.boss1target = wow.state.units.party1
wow.fire("ENCOUNTER_START", 1108, "Chillhowl", 3, 25)
local snapshot = lines()[#lines()]
expectTrue("Schnappschuss mit Beschränkung Encounter", snapshot ~= nil and snapshot:find('"restrictions":"Encounter"', 1, true) ~= nil
  and snapshot:find('"bossUnits":1', 1, true) ~= nil and snapshot:find('"bossCastSecret":true', 1, true) ~= nil)
wow.fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 2)
expect("Beschränkungswechsel", count("restriction"), 1)
local casts = count("cast")
wow.fire("UNIT_SPELLCAST_START", "boss1", wow.SECRET, wow.SECRET)
wow.fire("UNIT_SPELLCAST_START", "boss1", wow.SECRET, wow.SECRET)  -- Dublette innerhalb 1 s
wow.fire("UNIT_SPELLCAST_START", "nameplate3", wow.SECRET, wow.SECRET)  -- Spielerplakette zählt nicht
expect("Zeile trotz geheimer GUID, Dublette und Spieler weg", count("cast"), casts + 1)
wow.fire("UNIT_TARGET", "boss1")
wow.advance(1.5)
wow.fire("UNIT_SPELLCAST_SUCCEEDED", "boss1", wow.SECRET, wow.SECRET)
expect("Zielwechsel als Zeile", count("target"), 1)
expectTrue("Opfer ist die Gruppeneinheit", lines()[#lines() - 2]:find('"victim":"party1"', 1, true) ~= nil
  or find("target"):find('"victim":"party1"', 1, true) ~= nil)
local last
for _, line in ipairs(lines()) do
  if line:find('"k":"cast"', 1, true) and line:find('"ev":"success"', 1, true) then last = line end
end
expectTrue("Wirkzeit, Stufe, Einstufung, geheime GUID", last:find('"castTime":1.5', 1, true) and last:find('"level":-1', 1, true)
  and last:find('"class":"worldboss"', 1, true) and last:find('"guidSecret":true', 1, true))
wow.state.units.nameplate4 = { guid = wow.SECRET, name = "Wächter", hostile = true, level = 62, classification = "elite",
  mark = 8, health = 500, healthMax = 1000 }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
wow.runTimers()
local spawn4
for _, line in ipairs(lines()) do
  if line:find('"k":"spawn"', 1, true) and line:find('"unit":"nameplate4"', 1, true) then spawn4 = line end
end
expectTrue("Plakette: richtige Einheit, Stufe, Einstufung, feindlich", spawn4 ~= nil and spawn4:find('"level":62', 1, true)
  and spawn4:find('"class":"elite"', 1, true) and spawn4:find('"hostile":true', 1, true))
-- Fingerabdruck: Wirken auf der Plakette (Ziel = Plakette), Folgezauber zeigt seq und gap
wow.state.units.target = wow.state.units.nameplate4
wow.fire("UNIT_SPELLCAST_START", "nameplate4", "Cast-9", wow.SECRET)
wow.advance(6)
wow.fire("UNIT_SPELLCAST_STOP", "nameplate4", "Cast-9", wow.SECRET)
wow.fire("UNIT_SPELLCAST_START", "nameplate4", "Cast-10", wow.SECRET)
local fp
for _, line in ipairs(lines()) do
  if line:find('"k":"cast"', 1, true) and line:find('"unit":"nameplate4"', 1, true) and line:find('"seq":2', 1, true) then fp = line end
end
expectTrue("Plakettenzauber: seq, gap, mark, main, Stufe", fp ~= nil and fp:find('"gap":6', 1, true)
  and fp:find('"mark":8', 1, true) and fp:find('"main":"target"', 1, true) and fp:find('"level":62', 1, true))
expectTrue("Zähler Plaketten und Zauberereignisse", BossLog.Status().counts.plateAdded == 2
  and BossLog.Status().counts["castEv.nameplate"] >= 3)
wow.update(0.5)
local plateHealth
for _, line in ipairs(lines()) do
  if line:find('"k":"health"', 1, true) and line:find('"plate":true', 1, true) then plateHealth = line end
end
expectTrue("Elite-Plakette: Gesundheit in Prozent", plateHealth ~= nil and plateHealth:find('"pct":50', 1, true))
wow.fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
expect("Plakette entfernt gezählt", BossLog.Status().counts.plateRemoved, 1)
-- Erkennung wie die Fojji-Packs: castBarID verbindet Ziel und Plakette, Wiederholung ohne castGUID ist kein neuer Zauber,
-- Kick-Flags und interruptible aus der richtigen Rückgabe von UnitCastingInfo (8. = notInterruptible, 10. = castBarID)
local function lastCast(pattern)
  local found
  for _, line in ipairs(lines()) do
    if line:find('"k":"cast"', 1, true) and line:find(pattern, 1, true) then found = line end
  end
  return found
end
UnitCastingInfo = function()
  return "Zauber", "Zauber", 1, 1000, 3000, false, "Cast-30", false, wow.SECRET, 77
end
wow.fire("UNIT_SPELLCAST_START", "nameplate4", wow.SECRET, wow.SECRET, 77)
wow.fire("UNIT_SPELLCAST_START", "target", wow.SECRET, wow.SECRET, 77)
local barCast = lastCast('"bar":77')
expectTrue("castBarID, Dauer, unterbrechbar", barCast ~= nil and barCast:find('"dur":2', 1, true)
  and barCast:find('"interruptible":true', 1, true))
expectTrue("gleicher castBarID über Ziel und Plakette: alias", lastCast('"alias":"nameplate4"') ~= nil)
local function plateSeqs()
  local n = 0
  for _, line in ipairs(lines()) do
    if line:find('"k":"cast"', 1, true) and line:find('"unit":"nameplate4"', 1, true) and line:find('"seq":', 1, true) then n = n + 1 end
  end
  return n
end
local seqBefore = plateSeqs()
wow.fire("UNIT_SPELLCAST_START", "nameplate4", nil, wow.SECRET, 78)
local replayLine = lastCast('"replay":true')
expectTrue("Start ohne castGUID = Wiederholung ohne neue seq", replayLine ~= nil and not replayLine:find('"seq"', 1, true))
expect("keine neue seq auf der Plakette", plateSeqs(), seqBefore)
wow.advance(1)
wow.fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate4", wow.SECRET, wow.SECRET, wow.SECRET, 77)
local kick = lastCast('"ev":"interrupted"')
expectTrue("Unterbrechung: gekickt, Wirkzeit über castBarID", kick ~= nil and kick:find('"kicked":true', 1, true)
  and kick:find('"castTime":1', 1, true))
wow.fire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "nameplate4")
expectTrue("Kick-Flag als Zeile", lastCast('"ev":"unkickable"') ~= nil)
-- Zielzauber: aimed beim Start (geheimer Name zählt als Ziel) und Zeile "aim" kurz danach
UnitSpellTargetName = function() return wow.SECRET end
wow.fire("UNIT_SPELLCAST_START", "nameplate4", "Cast-31", wow.SECRET, 79)
expectTrue("Zielzauber: aimed", lastCast('"bar":79'):find('"aimed":true', 1, true) ~= nil)
wow.runTimers()
local aimLine
for _, line in ipairs(lines()) do
  if line:find('"k":"aim"', 1, true) and line:find('"bar":79', 1, true) then aimLine = line end
end
expectTrue("Zeile aim nach kurzer Zeit", aimLine ~= nil and aimLine:find('"aimed":true', 1, true) ~= nil)
UnitSpellTargetName = nil
-- Boss nur im Ziel eines Gruppenmitglieds: Abfrage findet den neuen castBarID einmal
wow.state.units.party1target = { guid = wow.SECRET, name = "Onyxia", hostile = true, level = -1, classification = "worldboss" }
UnitCastingInfo = function(unit)
  if unit == "party1target" then return "Atem", "Atem", 1, 1000, 6000, false, "Cast-40", true, wow.SECRET, 91 end
  return "Zauber", "Zauber", 1, 1000, 3000, false, "Cast-30", false, wow.SECRET, 79
end
wow.update(0.5)
wow.update(0.5)
local polled = 0
for _, line in ipairs(lines()) do
  if line:find('"ev":"poll"', 1, true) and line:find('"bar":91', 1, true) then polled = polled + 1 end
end
expect("Abfrage der Gruppenziele: eine Zeile je castBarID", polled, 1)
expectTrue("Abfrage: Dauer, nicht unterbrechbar", lastCast('"ev":"poll"'):find('"interruptible":false', 1, true) ~= nil)
wow.state.units.party1target = nil
UnitCastingInfo = nil
-- Gestaltwandel des Bosses, entprellt
wow.fire("UNIT_MODEL_CHANGED", "boss1")
wow.fire("UNIT_MODEL_CHANGED", "boss1")
expect("Modellwechsel einmal", count("model"), 1)
-- Nachlese nach dem Kampf: Auren wieder lesbar, je Zauber eine Zeile
local realAuras = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(unit, index)
  if index == 1 and (unit == "player" or unit == "party1") then
    return { spellId = 1258974, name = "Fäulnis", duration = 300, expirationTime = GetTime() + 120, applications = 2,
      dispelName = "Disease" }
  end
end
wow.fire("PLAYER_REGEN_ENABLED")
wow.runTimers()
C_UnitAuras.GetAuraDataByIndex = realAuras
local auraEnd = find("auraEnd")
expectTrue("Nachlese: Zauber, Restzeit, Anzahl", auraEnd ~= nil and auraEnd:find('"spell":1258974', 1, true)
  and auraEnd:find('"left":120', 1, true) and auraEnd:find('"n":2', 1, true) and auraEnd:find('"dispel":"Disease"', 1, true))
-- Plakette mitten im Kampf: Zauber nur über das plakettenspezifische RegisterUnitEvent (wie im Client), Zeile "spawn" auch
-- wenn UnitExists der Plakette im Kampf nichts liefert, Elite-Plakette zählt Gesundheits-Versuche
local castsBefore = BossLog.Status().counts["castEv.nameplate"] or 0
wow.state.units.nameplate7 = { guid = wow.SECRET, name = "Zigris", hostile = true, level = 62, classification = "elite",
  health = 800, healthMax = 1000 }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
wow.fire("UNIT_SPELLCAST_START", "nameplate7", "Cast-20", wow.SECRET)
expect("Plakettenzauber kommt über den Plakettenframe", BossLog.Status().counts["castEv.nameplate"], castsBefore + 1)
local plateCast
for _, line in ipairs(lines()) do
  if line:find('"k":"cast"', 1, true) and line:find('"unit":"nameplate7"', 1, true) then plateCast = line end
end
expectTrue("Plakettenzauber als Zeile", plateCast ~= nil and plateCast:find('"level":62', 1, true))
wow.state.units.nameplate8 = { guid = wow.SECRET, name = "Adds", hostile = true, level = 60 }
wow.fire("NAME_PLATE_UNIT_ADDED", "nameplate8")
local realUnitExists = UnitExists
UnitExists = function(unit) return unit ~= "nameplate8" and realUnitExists(unit) end  -- im Kampf leer, Plakette steht laut Ereignis
wow.runTimers()
UnitExists = realUnitExists
local spawn8
for _, line in ipairs(lines()) do
  if line:find('"k":"spawn"', 1, true) and line:find('"unit":"nameplate8"', 1, true) then spawn8 = line end
end
expectTrue("Spawn-Zeile trotz leerem UnitExists, mit exists", spawn8 ~= nil and spawn8:find('"exists":false', 1, true))
wow.update(0.5)
expectTrue("Plaketten-Versuche gezählt", (BossLog.Status().counts.plateBig or 0) >= 1)
wow.fire("NAME_PLATE_UNIT_REMOVED", "nameplate8")
wow.runTimers()

wow.state.units.target = nil
wow.fire("ENCOUNTER_END", 1108, "Chillhowl", 3, 25, 1)
expect("keine Lua-Fehler 3", #wow.errors, 0)

-- Pull ohne Bossereignis (Dungeon-Trash)
wow.fire("PLAYER_REGEN_DISABLED")
expect("Pull-Versuch", BossLog.Status().fight, "pull")
wow.fire("PLAYER_REGEN_ENABLED")
expect("Pull beendet", BossLog.Status().fight, nil)

-- Prüfung
SlashCmdList.LEVELTIMER("debug check")
local checkLine
for _, line in ipairs(LevelTimerDebugLog.lines) do
  if line:find('"name":"LT708.raid.capture"', 1, true) then checkLine = line end
end
expectTrue("Prüfung geschrieben, ohne Fehler", checkLine ~= nil and not checkLine:find('"error":', 1, true))
expectTrue("Prüfung nennt Bossleiste", checkLine:find('"api":{', 1, true) ~= nil)

-- Obergrenzen: je Versuch (Rest gezählt), insgesamt in ganzen Versuchen von vorn
BossLog.CAPS.encounter = 20
BossLog.Begin("encounter", { enc = 1 })
for _ = 1, 50 do BossLog.Add("cast", { ev = "x" }) end
local before = #lines()
BossLog.End("fight", { success = 1 })
expectTrue("Obergrenze je Versuch: Ende steht trotzdem", #lines() == before + 1 and lines()[#lines()]:find('"dropped":31', 1, true) ~= nil)
BossLog.MAX_LINES = 100
for _ = 1, 120 do
  BossLog.Begin("encounter", { enc = 2 })
  for _ = 1, 20 do BossLog.Add("cast", { ev = "y" }) end
  BossLog.End("fight", {})
end
expectTrue("gekürzt", #lines() <= 100 + 2000 + 25)
expectTrue("Anfang ist eine ganze Versuchskopfzeile", lines()[1]:find('"k":"begin"', 1, true) ~= nil)
expectTrue("neuester Versuch bleibt", lines()[#lines()]:find('"k":"end"', 1, true) ~= nil)
expect("keine Lua-Fehler 2", #wow.errors, 0)
