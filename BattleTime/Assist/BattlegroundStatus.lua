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

ns.RegisterDefaults({
  settings = {
    bgDisplay = false,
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

function BattlegroundStatus.IsEnabled()
  return ns.db ~= nil and ns.db.bgDisplay == true
end

function BattlegroundStatus.IsInBattleground()
  return ns.Client.IsInBattleground()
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
  if not GetAreaSpiritHealerTime or not BattlegroundStatus.IsInBattleground() then return nil end
  local dead = UnitIsDeadOrGhost("player")
  if ns.IsSecret(dead) or not dead then return nil end
  local seconds = number(GetAreaSpiritHealerTime())
  return seconds and seconds > 0 and seconds or nil
end

BattlegroundStatus.SPIRIT_WAVE_SECONDS = SPIRIT_WAVE_SECONDS

-- Enum.PvPMatchState, nil ohne die Funktion (Classic Era) oder außerhalb eines Schlachtfelds
function BattlegroundStatus.MatchState()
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
  local poi = C_AreaPoiInfo
  if not (poi and poi.GetAreaPOIForMap and poi.GetAreaPOIInfo and C_Map and C_Map.GetBestMapForUnit)
    or not BattlegroundStatus.IsInBattleground() then
    return list
  end
  local mapID = BattlegroundStatus.MapID()
  if not mapID then return list end
  local capture = captureSeconds()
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
      if attacker and not (seconds and seconds > 0) then seconds = contestedSecondsLeft(id, capture) end
      table.insert(list, {
        id = id, name = name, textureIndex = textureIndex, attacker = attacker, total = attacker and capture or nil,
        position = position(info),
        atlasName = type(atlasName) == "string" and not ns.IsSecret(atlasName) and atlasName or nil,
        seconds = seconds and seconds > 0 and seconds or nil,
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

-- Türme und Friedhöfe (Alteractal) nach Besitzer, textureIndex wie im Debug-Log und im Addon Capping: ein umkämpfter
-- Punkt gehört bis zur Eroberung noch dem Verteidiger (Symbol 9/4 = Allianz greift an, 12/14 = Horde greift an).
-- Zerstörte Türme (55) und Minen zählen nicht.
local TOWER_ICONS = { Horde = { [10] = true, [9] = true }, Alliance = { [11] = true, [12] = true } }
local GRAVEYARD_ICONS = { Horde = { [13] = true, [4] = true }, Alliance = { [15] = true, [14] = true } }
local TOWER_TOTAL = { [30] = 4 }  -- je Fraktion, nach Instanz-ID

-- { towers = { Horde = { standing, total }, Alliance = ... }, graveyards = { Horde = n, Alliance = n } }; nil, wo die
-- Karte keine Türme hat (nur Alteractal)
function BattlegroundStatus.Standing()
  local instanceID = GetInstanceInfo and select(8, GetInstanceInfo())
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

-- auch für die Übersicht (Start-Countdown)
ns.RegisterApply(function() events.SetActive(BattlegroundStatus.IsEnabled() or ns.db.bgOverview == true) end)
