-- Schlachtfeld-Daten für die Anzeige (UI/BattlegroundDisplay.lua, Einstellung bgDisplay, Standard aus): nur Getter,
-- keine Rahmen.
--   Warteschlange  GetBattlefieldStatus(i) == "queued" (ohne Sperre): GetBattlefieldTimeWaited und
--                  GetBattlefieldEstimatedWaitTime in Millisekunden, wie Blizzards QueueStatusEntry_SetUpBattlefield.
--                  "confirm" (Einlass bereit): GetBattlefieldPortExpiration in Sekunden (nicht in Retail), als Eintrag mit
--                  ready = true; total = größte gesehene Restzeit der Einladung.
--   Geistheiler    GetAreaSpiritHealerTime (Sekunden bis zur nächsten Welle), nur solange der Spieler tot ist.
--   Spielstand     C_PvP.GetActiveMatchState/-Duration (nicht in Classic Era) und START_TIMER (timerType 0 = Beginn).
--   Ziele          C_AreaPoiInfo: Punkte der Karte mit Zeit (IsAreaPOITimed); ob Forever-Schlachtfelder sie melden,
--                  ist ungeprüft (Prüfung LT592.bg.status), es gibt keinen Ersatz über Chatzeilen.
-- Ereignisse nur, solange die Einstellung an ist (ns.NewEventGroup).
local _, ns = ...
if ns.INERT then return end  -- veraltete Basis oder Level Time: Platzhalter-Namespace, keine Rahmen anlegen
local L = ns.L

ns.RegisterDefaults({
  settings = {
    bgDisplay = false,
    bgDisplayCollapsed = false,  -- Einklappen im Schlachtfeld (Klick auf den Kopf)
    bgDisplayQueue = true,
    bgDisplayObjectives = true,
    bgReadySound = true,
  },
})

local BattlegroundStatus = {}
ns.BattlegroundStatus = BattlegroundStatus

local QUEUED = "queued"
local CONFIRM = "confirm"
local BEGIN_TIMER = 0  -- Enum.StartTimerType.PvPBeginTimer
local MS_PER_SECOND = 1000
local WINNER_HORDE, WINNER_ALLIANCE = 0, 1
-- Enum.PvPMatchState (Forever/Retail)
local MATCH_WAITING, MATCH_STARTUP, MATCH_ENGAGED, MATCH_POST_ROUND, MATCH_COMPLETE = 1, 2, 3, 4, 5

local SPIRIT_WAVE_SECONDS = 30  -- Abstand der Wiederbelebungswellen (Fülllänge des Balkens)
local readyTotal = {}  -- [Warteschlangen-Index] = größte gesehene Restzeit der Einladung
local startEndsAt  -- GetTime() am Ende des Start-Countdowns, nil = keiner

-- Zahl oder nil (geheime Werte und Nicht-Zahlen zählen als nicht vorhanden)
local function number(value)
  if ns.IsSecret(value) or type(value) ~= "number" then return nil end
  return value
end

-- Vorschau mit Beispieldaten (/bt preview av|ab|wsg|ds): die Getter unten liefern dann einen laufenden Beispielstand
-- statt der Spieldaten. Nur das Schlachtfeld-Fenster nutzt sie (ShowsBattleground); Übersicht, Kartenzeiten und
-- Verlauf bleiben bei den echten Daten. Nicht gespeichert, endet beim Laden einer Zone.
local PREVIEW_KEYS = { "av", "ab", "wsg", "ds" }
BattlegroundStatus.PREVIEW_KEYS = PREVIEW_KEYS
local PREVIEW_ENGAGED_SECONDS = 449  -- Spielzeit zu Beginn der Vorschau
local previewKey, previewStart

function BattlegroundStatus.IsEnabled()
  return ns.db ~= nil and (ns.db.bgDisplay == true or previewKey ~= nil)
end

function BattlegroundStatus.IsInBattleground()
  return ns.Client.IsInBattleground()
end

function BattlegroundStatus.IsPreviewKey(key)
  for _, known in ipairs(PREVIEW_KEYS) do
    if known == key then return true end
  end
  return false
end

function BattlegroundStatus.PreviewKey() return previewKey end

-- Im Schlachtfeld oder in der Vorschau: das Fenster zeigt dann den Schlachtfeld-Inhalt
function BattlegroundStatus.ShowsBattleground()
  return previewKey ~= nil or ns.Client.IsInBattleground()
end

-- Name des Schlachtfelds, wie der Client es nennt (Schlachtfeld-Liste von Blizzard, je Sprache korrekt); key wie in
-- QueueMessage.KeyFor ("alterac", "arathi", "warsong", "darkspear"); nil, solange die Liste leer ist oder der Name fehlt
local clientNames  -- Schlüssel -> Name aus GetBattlegroundInfo; einmal gelesen, sobald die Liste Einträge hat
local function readClientNames()
  if not GetNumBattlegroundTypes then return nil end
  local count = GetNumBattlegroundTypes() or 0
  if ns.IsSecret(count) or count == 0 then return nil end
  local names = {}
  for index = 1, count do
    local name
    if C_PvP and C_PvP.GetBattlegroundInfo then
      local info = C_PvP.GetBattlegroundInfo(index)
      name = type(info) == "table" and info.name
    elseif GetBattlegroundInfo then
      name = GetBattlegroundInfo(index)
    end
    local key = type(name) == "string" and not ns.IsSecret(name) and ns.QueueMessage.KeyFor(name)
    if key and not names[key] then names[key] = name end
  end
  return names
end

function BattlegroundStatus.ClientName(key)
  clientNames = clientNames or readClientNames()
  return clientNames and clientNames[key]
end

-- Vorschau-Schlüssel -> Schlüssel der Warteschlangen-Nachricht
local PREVIEW_QUEUE_KEYS = { av = "alterac", ab = "arathi", wsg = "warsong", ds = "darkspear" }

-- Kartenname für den Fenstertitel: in der Vorschau der Beispielname, im Schlachtfeld GetInstanceInfo (nie geheim);
-- nil, wenn unbekannt
function BattlegroundStatus.MapName()
  if previewKey then return string.format(L.BG_PREVIEW_TITLE, BattlegroundStatus.PreviewName(previewKey)) end
  if not (GetInstanceInfo and ns.Client.IsInBattleground()) then return nil end
  local name = GetInstanceInfo()
  if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
  return name
end

-- Name des Beispiel-Schlachtfelds: der des Clients, sonst unser Text
function BattlegroundStatus.PreviewName(key)
  return BattlegroundStatus.ClientName(PREVIEW_QUEUE_KEYS[key]) or L["BT_PREVIEW_NAME_" .. key:upper()]
end

-- Mit Level Time liegt dessen Einstellungsseite in einem anderen Namensraum: der Knopf dort ruft diesen Haken
if ns.HOSTED then
  LevelTimerAPI.CycleBattlegroundPreview = function() return BattlegroundStatus.CyclePreview() end
  LevelTimerAPI.StopBattlegroundPreview = function() return BattlegroundStatus.StopPreview() end
  LevelTimerAPI.BattlegroundPreviewKey = function() return BattlegroundStatus.PreviewKey() end
  LevelTimerAPI.BattlegroundPreviewButtonText = function() return BattlegroundStatus.PreviewButtonText() end
end

-- Beispielziele je Schlachtfeld; Texte erst beim Aufruf, damit die Sprache stimmt. Symbole wie CONTESTED_ICONS und
-- TOWER_ICONS weiter unten (umkämpft: Angreifer, Zeit läuft; sonst ein gehaltener Turm bzw. Friedhof).
local function previewPoints(key)
  if key == "av" then
    return {
      { id = 1, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 9, attacker = "Alliance", seconds = 210, total = 300 },
      { id = 2, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 14, attacker = "Horde", seconds = 95, total = 300 },
      { id = 3, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 10 },
      { id = 4, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 10 },
      { id = 5, name = L.BG_PREVIEW_AV_TOWER, textureIndex = 11 },
      { id = 6, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 13 },
      { id = 7, name = L.BG_PREVIEW_AV_GRAVEYARD, textureIndex = 15 },
    }
  elseif key == "ab" then
    return {
      { id = 1, name = L.BG_PREVIEW_STABLES, textureIndex = 37, attacker = "Alliance", seconds = 12, total = 60 },
      { id = 2, name = L.BG_PREVIEW_FORGE, textureIndex = 27, attacker = "Horde", seconds = 41, total = 60 },
    }
  elseif key == "ds" then
    return { { id = 1, name = L.BG_PREVIEW_MINE, textureIndex = 17, attacker = "Horde", seconds = 33, total = 60 } }
  end
  return {}  -- Warsongschlucht: Flaggen haben keine Eroberungszeit, es bleibt der Spielstand
end

-- key = "av", "ab", "wsg", "ds" oder nil (aus); gibt zurück, ob die Vorschau danach an ist
function BattlegroundStatus.SetPreview(key)
  -- im echten Schlachtfeld keine Vorschau: sie ersetzte Ziele, Spielstand und Dauer für Fenster, Teilen und Verlauf
  if key and BattlegroundStatus.IsInBattleground() then
    ns.Print(L.BT_PREVIEW_UNAVAILABLE)
    key = nil
  end
  previewKey, previewStart = key, key and GetTime() or nil
  if ns.db then ns.ApplySettings() end
  return previewKey ~= nil
end

-- Chatzeile zum Stand der Vorschau (/bt preview und Knöpfe); nach einer abgelehnten Vorschau im Schlachtfeld still
function BattlegroundStatus.AnnouncePreview(active)
  if not active and BattlegroundStatus.IsInBattleground() then return end
  ns.Print(active and string.format(L.BT_PREVIEW_ON, BattlegroundStatus.PreviewName(previewKey)) or L.BT_PREVIEW_OFF)
end

-- Vorschau beenden (Einstellungen: Seitenwechsel, Schließen); meldet es im Chat, wenn eine lief
function BattlegroundStatus.StopPreview()
  if not previewKey then return end
  BattlegroundStatus.SetPreview(nil)
  BattlegroundStatus.AnnouncePreview(false)
end

-- Nächstes Schlachtfeld der Reihe, nach dem letzten aus; meldet den neuen Stand im Chat
-- Beschriftung des Vorschau-Knopfs während der Vorschau: nächstes Schlachtfeld oder "Vorschau beenden" beim letzten
function BattlegroundStatus.PreviewButtonText()
  for index, key in ipairs(PREVIEW_KEYS) do
    if key == previewKey then
      local nextKey = PREVIEW_KEYS[index + 1]
      return nextKey and string.format(L.BT_PREVIEW_NEXT, BattlegroundStatus.PreviewName(nextKey)) or L.OPTIONS_PREVIEW_STOP
    end
  end
end

function BattlegroundStatus.CyclePreview()
  local nextIndex = 1
  for index, key in ipairs(PREVIEW_KEYS) do
    if key == previewKey then nextIndex = index + 1 end
  end
  local active = BattlegroundStatus.SetPreview(PREVIEW_KEYS[nextIndex])
  BattlegroundStatus.AnnouncePreview(active)
  return active
end

-- Wartende Schlachtfelder: { { name, waited, estimated } } in Sekunden; estimated nil = unbekannt. Einladungen mit
-- Restzeit (Einlass bereit) stehen vorn als { name, ready = true, seconds, total }.
function BattlegroundStatus.Queues()
  local queues, ready = {}, {}
  if not (GetBattlefieldStatus and GetMaxBattlefieldID and GetBattlefieldTimeWaited) then return queues end
  local confirming = {}
  for index = 1, GetMaxBattlefieldID() or 0 do
    local status, mapName, _, _, suspend = GetBattlefieldStatus(index)
    if not ns.IsSecret(status) and not ns.IsSecret(mapName) and mapName then
      if status == CONFIRM then
        local seconds = GetBattlefieldPortExpiration and number(GetBattlefieldPortExpiration(index))
        if seconds and seconds > 0 then
          confirming[index] = true
          readyTotal[index] = math.max(readyTotal[index] or 0, seconds)
          table.insert(ready, { name = mapName, ready = true, seconds = seconds, total = readyTotal[index] })
        end
      elseif status == QUEUED and not ns.IsSecret(suspend) and not suspend then
        local waited = number(GetBattlefieldTimeWaited(index))
        local estimated = GetBattlefieldEstimatedWaitTime and number(GetBattlefieldEstimatedWaitTime(index))
        if waited then
          table.insert(queues, {
            name = mapName, waited = waited / MS_PER_SECOND,
            estimated = estimated and estimated > 0 and estimated / MS_PER_SECOND or nil,
          })
        end
      end
    end
  end
  for index in pairs(readyTotal) do
    if not confirming[index] then readyTotal[index] = nil end
  end
  for _, entry in ipairs(queues) do table.insert(ready, entry) end
  return ready
end

-- Sekunden bis zur nächsten Geistheiler-Welle, nil wenn der Spieler lebt, nicht im Schlachtfeld ist oder es keine
-- Angabe gibt
function BattlegroundStatus.SpiritHealerSeconds()
  if previewKey then return nil end
  if not GetAreaSpiritHealerTime or not BattlegroundStatus.IsInBattleground() then return nil end
  local dead = UnitIsDeadOrGhost("player")
  if ns.IsSecret(dead) or not dead then return nil end
  local seconds = number(GetAreaSpiritHealerTime())
  return seconds and seconds > 0 and seconds or nil
end

BattlegroundStatus.SPIRIT_WAVE_SECONDS = SPIRIT_WAVE_SECONDS

-- Enum.PvPMatchState, nil ohne die Funktion (Classic Era) oder außerhalb eines Schlachtfelds
function BattlegroundStatus.MatchState()
  if previewKey then return MATCH_ENGAGED end
  if not (C_PvP and C_PvP.GetActiveMatchState) or not BattlegroundStatus.IsInBattleground() then return nil end
  return number(C_PvP.GetActiveMatchState())
end

function BattlegroundStatus.IsPreparing()
  local state = BattlegroundStatus.MatchState()
  return state == MATCH_WAITING or state == MATCH_STARTUP
end

function BattlegroundStatus.IsEngaged()
  return BattlegroundStatus.MatchState() == MATCH_ENGAGED
end

function BattlegroundStatus.IsEnded()
  local state = BattlegroundStatus.MatchState()
  return state == MATCH_POST_ROUND or state == MATCH_COMPLETE
end

-- Spielzeit in Sekunden, nil ohne Angabe
function BattlegroundStatus.Duration()
  if previewKey then return PREVIEW_ENGAGED_SECONDS + GetTime() - previewStart end
  if not (C_PvP and C_PvP.GetActiveMatchDuration) then return nil end
  return number(C_PvP.GetActiveMatchDuration())
end

-- "Horde" oder "Alliance"; nil bei Unentschieden, unbekannt oder ohne Angabe
function BattlegroundStatus.Winner()
  if not GetBattlefieldWinner then return nil end
  local winner = number(GetBattlefieldWinner())
  if winner == WINNER_HORDE then return "Horde" end
  if winner == WINNER_ALLIANCE then return "Alliance" end
  return nil
end

-- Eigene Rangliste-Zeile. Zuerst über die eigene GUID (C_PvP.GetScoreInfoByPlayerGuid, Forever/Retail): deren Name
-- ist genau der Name der Rangliste. Sonst Vorname ohne Realm (umbenannte Realms passen nicht zu GetRealmName), Klasse
-- und Fraktion (Forever erlaubt gleiche Vornamen).
local function shortName(name)
  return name:match("^([^%-]+)") or name
end

function BattlegroundStatus.OwnIdentity()
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local own = {
    name = UnitName("player"),
    classToken = select(2, UnitClass("player")),
    faction = faction == "Horde" and WINNER_HORDE or faction == "Alliance" and WINNER_ALLIANCE or nil,
  }
  local guid = UnitGUID and UnitGUID("player")
  if C_PvP and C_PvP.GetScoreInfoByPlayerGuid and guid and not ns.IsSecret(guid) then
    local info = C_PvP.GetScoreInfoByPlayerGuid(guid)
    if type(info) == "table" and type(info.name) == "string" and not ns.IsSecret(info.name) then
      own.scoreName = info.name
    end
  end
  return own
end

function BattlegroundStatus.IsOwn(info, own)
  local name = info.name
  if ns.IsSecret(name) or type(name) ~= "string" or info.classToken ~= own.classToken then return false end
  if own.scoreName then return name == own.scoreName end
  return shortName(name) == own.name and info.faction == own.faction
end

-- Eigene Werte als Tabelle der Übersicht-Felder (killingBlows, deaths, honorableKills, honorGained, damageDone,
-- healingDone), nil ohne eigene Zeile. Die Zahlen sind im Spiel während der Partie geheim (Forever): nur durchreichen.
-- Zuerst über die eigene GUID (Forever/Retail), sonst die Rangliste durchsuchen (Era: GetBattlefieldScore).
function BattlegroundStatus.OwnScore()
  local guid = UnitGUID and UnitGUID("player")
  if C_PvP and C_PvP.GetScoreInfoByPlayerGuid and guid and not ns.IsSecret(guid) then
    local info = C_PvP.GetScoreInfoByPlayerGuid(guid)
    if type(info) == "table" then return info end
  end
  local count = number(GetNumBattlefieldScores and GetNumBattlefieldScores())
  if not count then return nil end
  local own = BattlegroundStatus.OwnIdentity()
  for index = 1, count do
    local info
    if C_PvP and C_PvP.GetScoreInfo then
      info = C_PvP.GetScoreInfo(index)
    elseif GetBattlefieldScore then
      local name, kb, hk, deaths, honor, faction, _, _, _, classToken, damage, healing = GetBattlefieldScore(index)
      info = { name = name, killingBlows = kb, honorableKills = hk, deaths = deaths, honorGained = honor,
        faction = faction, classToken = classToken, damageDone = damage, healingDone = healing }
    end
    if type(info) == "table" and BattlegroundStatus.IsOwn(info, own) then return info end
  end
  return nil
end

-- Restsekunden bis zum Start (START_TIMER), nil ohne laufenden Countdown
function BattlegroundStatus.StartSecondsLeft()
  if not startEndsAt then return nil end
  local left = startEndsAt - GetTime()
  if left <= 0 then
    startEndsAt = nil
    return nil
  end
  return left
end

-- Eroberungszeit: Forever liefert für umkämpfte Punkte keine Restzeit (GetAreaPOISecondsLeft bleibt nil, Debug-Log AV
-- 06.12.2026). Jeder Zustand ist ein eigener Kartenpunkt mit eigener ID; ein umkämpfter erscheint beim Angriff und
-- verschwindet nach der Eroberungszeit. Restzeit = Dauer - Zeit seit dem ersten Sehen. Umkämpft-Symbole und Dauern wie
-- im Addon Capping (Core.lua, Forever/Retail-Symbole; AV 300 s, AB 60 s), AV im Debug-Log nachgemessen (5:01).
-- textureIndex des umkämpften Symbols -> angreifende Fraktion
local CONTESTED_ICONS = {
  [4] = "Alliance", [14] = "Horde",     -- Friedhof
  [9] = "Alliance", [12] = "Horde",     -- Turm/Bunker
  [17] = "Alliance", [19] = "Horde",    -- Mine
  [22] = "Alliance", [24] = "Horde",    -- Sägewerk
  [27] = "Alliance", [29] = "Horde",    -- Schmiede
  [32] = "Alliance", [34] = "Horde",    -- Hof
  [37] = "Alliance", [39] = "Horde",    -- Ställe
}
-- Eroberungszeit in Sekunden je Instanz-ID (GetInstanceInfo, 8. Wert)
local CAPTURE_SECONDS = {
  [30] = 300,   -- Alteractal
  [529] = 60,   -- Arathibecken
}
local firstSeen = {}  -- [Kartenpunkt-ID] = GetTime() beim ersten Sehen; false = schon beim Betreten umkämpft
local baselineDone = false

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function() firstSeen, baselineDone = {}, false end)

-- Unbekannte Schlachtfelder (neue Forever-Karten, Auge des Sturms u. a.): Standarddauer, in der Anzeige als "~"
-- (geschätzt) markiert. Wie bei Fojji die Rückfall-Definition, die Punkte kommen aus den gemeldeten Kartenpunkten.
local FALLBACK_CAPTURE_SECONDS = 60

local function captureSeconds()
  if not GetInstanceInfo then return nil end
  local instanceID = select(8, GetInstanceInfo())
  return not ns.IsSecret(instanceID) and CAPTURE_SECONDS[instanceID] or nil
end

-- Restzeit eines umkämpften Punkts aus dem ersten Sehen; nil, wenn der Beginn unbekannt ist (/reload mitten im Angriff)
local function contestedSecondsLeft(id, capture)
  if firstSeen[id] == nil then
    -- erster Blick nach dem Betreten: laufende Angriffe haben keinen bekannten Beginn
    firstSeen[id] = baselineDone and GetTime() or false
  end
  if not (firstSeen[id] and capture) then return nil end
  local left = capture - (GetTime() - firstSeen[id])
  return left > 0 and left or nil
end

-- Kartenpunkt-ID des Spielers (nil außerhalb eines Schlachtfelds)
function BattlegroundStatus.MapID()
  if not (C_Map and C_Map.GetBestMapForUnit) or not BattlegroundStatus.IsInBattleground() then return nil end
  return number(C_Map.GetBestMapForUnit("player"))
end

-- Normierte Kartenposition (0..1) eines Punkts, nil ohne Angabe
local function position(info)
  local vector = info.position
  if type(vector) ~= "table" or not vector.GetXY then return nil end
  local x, y = vector:GetXY()
  x, y = number(x), number(y)
  return x and y and { x = x, y = y } or nil
end

-- Alle Ziele der Karte des Spielers (Türme, Bunker, Friedhöfe, Basen): { { id, name, textureIndex, atlasName,
-- attacker, seconds, total, position } }, sortiert nach id (stabile Anordnung). attacker = angreifende Fraktion bei
-- umkämpften Punkten. seconds = Restzeit: vom Spiel, sonst aus der Eroberungszeit (oben); nil ohne laufende Zeit.
-- total = Eroberungszeit des Schlachtfelds (nur bei umkämpften Punkten, sonst nil); position = { x, y } auf der Karte.
function BattlegroundStatus.Points()
  local list = {}
  if previewKey then
    -- laufender Countdown: Restzeit zählt herunter und beginnt wieder bei voller Zeit
    for _, point in ipairs(previewPoints(previewKey)) do
      if point.seconds then point.seconds = (point.seconds - (GetTime() - previewStart)) % point.total end
      if point.seconds and point.seconds <= 0 then point.seconds = point.total end
      table.insert(list, point)
    end
    return list
  end
  local poi = C_AreaPoiInfo
  if not (poi and poi.GetAreaPOIForMap and poi.GetAreaPOIInfo and C_Map and C_Map.GetBestMapForUnit)
    or not BattlegroundStatus.IsInBattleground() then
    return list
  end
  local mapID = BattlegroundStatus.MapID()
  if not mapID then return list end
  local capture = captureSeconds()
  local estimated = capture == nil
  capture = capture or FALLBACK_CAPTURE_SECONDS
  local contested = {}
  for _, id in ipairs(poi.GetAreaPOIForMap(mapID) or {}) do
    local info = poi.GetAreaPOIInfo(mapID, id)
    local name = type(info) == "table" and info.name
    if name and not ns.IsSecret(name) and number(id) then
      local seconds
      if poi.IsAreaPOITimed and poi.GetAreaPOISecondsLeft then
        local timed = poi.IsAreaPOITimed(id)
        if not ns.IsSecret(timed) and timed then seconds = number(poi.GetAreaPOISecondsLeft(id)) end
      end
      local atlasName = info.atlasName
      local textureIndex = number(info.textureIndex)
      local attacker = textureIndex and CONTESTED_ICONS[textureIndex]
      if attacker then contested[id] = true end
      local measured = false  -- Zeit aus der Standarddauer statt vom Spiel
      if attacker and not (seconds and seconds > 0) then
        seconds, measured = contestedSecondsLeft(id, capture), true
      end
      table.insert(list, {
        id = id, name = name, textureIndex = textureIndex, attacker = attacker, total = attacker and capture or nil,
        position = position(info),
        atlasName = type(atlasName) == "string" and not ns.IsSecret(atlasName) and atlasName or nil,
        seconds = seconds and seconds > 0 and seconds or nil,
        estimated = (measured and estimated and seconds ~= nil) or nil,
      })
    end
  end
  -- verteidigt oder erobert: Punkt-ID ist weg; ein neuer Angriff (gleiche ID) beginnt wieder bei voller Zeit
  for id in pairs(firstSeen) do
    if not contested[id] then firstSeen[id] = nil end
  end
  baselineDone = true
  table.sort(list, function(a, b) return a.id < b.id end)
  return list
end

-- Der Beginn eines Angriffs wird nur beim Abfragen von Points() gemerkt: im Schlachtfeld einmal je Sekunde abfragen,
-- sobald ein Verbraucher (Fensterziele, Kartenbalken, Übersicht) an ist, sonst zeigt ein später geöffnetes Fenster
-- (Tab, Karte) für einen längst laufenden Angriff die volle Zeit.
local POLL_SECONDS = 1
ns.Every(POLL_SECONDS, function()
  if BattlegroundStatus.IsInBattleground() then BattlegroundStatus.Points() end
end, function(db)
  return db.bgMapTimers == true or db.bgOverview == true or (db.bgDisplay == true and db.bgDisplayObjectives == true)
end)

-- Türme und Friedhöfe (Alteractal) nach Besitzer, textureIndex wie im Debug-Log und im Addon Capping: ein umkämpfter
-- Punkt gehört bis zur Eroberung noch dem Verteidiger (Symbol 9/4 = Allianz greift an, 12/14 = Horde greift an).
-- Zerstörte Türme (55) und Minen zählen nicht.
local TOWER_ICONS = { Horde = { [10] = true, [9] = true }, Alliance = { [11] = true, [12] = true } }
local GRAVEYARD_ICONS = { Horde = { [13] = true, [4] = true }, Alliance = { [15] = true, [14] = true } }
local AV_INSTANCE_ID = 30
local TOWER_TOTAL = { [AV_INSTANCE_ID] = 4 }  -- je Fraktion, nach Instanz-ID

-- { towers = { Horde = { standing, total }, Alliance = ... }, graveyards = { Horde = n, Alliance = n } }; nil, wo die
-- Karte keine Türme hat (nur Alteractal)
function BattlegroundStatus.Standing()
  local instanceID = GetInstanceInfo and select(8, GetInstanceInfo())
  if previewKey then instanceID = previewKey == "av" and AV_INSTANCE_ID or nil end
  local total = not ns.IsSecret(instanceID) and TOWER_TOTAL[instanceID]
  if not total then return nil end
  local result = { towers = {}, graveyards = {} }
  for faction in pairs(TOWER_ICONS) do
    result.towers[faction] = { standing = 0, total = total }
    result.graveyards[faction] = 0
  end
  local any = false
  for _, point in ipairs(BattlegroundStatus.Points()) do
    for faction in pairs(TOWER_ICONS) do
      if TOWER_ICONS[faction][point.textureIndex] then
        result.towers[faction].standing, any = result.towers[faction].standing + 1, true
      elseif GRAVEYARD_ICONS[faction][point.textureIndex] then
        result.graveyards[faction] = result.graveyards[faction] + 1
      end
    end
  end
  return any and result or nil
end

-- Ziele mit Zeit auf der Karte des Spielers: { { name, seconds } }, kürzeste Restzeit zuerst
function BattlegroundStatus.Objectives()
  local list = {}
  for _, point in ipairs(BattlegroundStatus.Points()) do
    if point.seconds then table.insert(list, point) end
  end
  table.sort(list, function(a, b) return a.seconds < b.seconds end)
  return list
end

local events = ns.NewEventGroup()
events.Add("START_TIMER", nil, function(timerType, timeRemaining)
  if ns.IsSecret(timerType) or timerType ~= BEGIN_TIMER then return end
  timeRemaining = number(timeRemaining)
  startEndsAt = timeRemaining and GetTime() + timeRemaining or nil
end)
events.Add("PLAYER_ENTERING_WORLD", nil, function() startEndsAt = nil end)
-- Vorschau endet mit dem Zonenwechsel (auch ohne eingeschaltete Anzeige)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
  if previewKey then BattlegroundStatus.SetPreview(nil) end
end)

-- auch für die Übersicht (Start-Countdown)
ns.RegisterApply(function() events.SetActive(BattlegroundStatus.IsEnabled() or ns.db.bgOverview == true) end)
