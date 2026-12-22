-- Schlachtfeld-Verlauf (LT-596): ein Eintrag je beendeter Partie in ns.character.battlegrounds (älteste zuerst):
--   { time, map, faction = "Horde"|"Alliance", result = "win"|"loss"|"draw"|"unknown", duration, kb, deaths, hk, honor,
--     damage, healing, marks, rep, scoreAlliance, scoreHorde }  (Endstand optional, LT-620: aus den Punktestand-Widgets,
--     BattlegroundStatus.TeamScores; ältere Einträge haben ihn nicht)
-- Ende der Partie: Spielstand nach Blizzard (Winner/IsEnded, Forever) oder GetBattlefieldWinner (Era; kein
-- GetActiveMatchState). Eigene Endwerte aus C_PvP.GetScoreInfo (Forever) bzw. GetBattlefieldScore (Era), gefunden wie in
-- der Übersicht (Name, Klasse, Fraktion). Geheime Werte werden nicht gespeichert (nil, Anzeige "-"); spätere
-- UPDATE_BATTLEFIELD_SCORE derselben Partie füllen fehlende Werte nach. Marken = Zuwachs seit Betreten des Schlachtfelds.
-- Ruf = Zuwachs des Rufstands der sechs Schlachtfeld-Fraktionen seit Betreten (C_Reputation.GetFactionDataByID, Era
-- GetFactionInfoByID); unabhängig von der Chatmeldung, die der Ruf-Zähler in Instanzen geheim überspringt. Der Ruf kommt
-- kurz nach dem Ende, der Wert wird bis zum Verlassen nachgeführt.
-- Jede Partie wird genau einmal gebucht (matchId zählt PLAYER_ENTERING_WORLD).
local _, ns = ...
local Status = ns.BattlegroundStatus

local BattlegroundHistory = {}
ns.BattlegroundHistory = BattlegroundHistory

local SECONDS_PER_HOUR = 3600
local POLL_SECONDS = 3
local WINNER_FIELDS = { Horde = 0, Alliance = 1 }
-- Feld im Eintrag -> Feld der Rangliste
local SCORE_FIELDS = { kb = "killingBlows", deaths = "deaths", hk = "honorableKills", honor = "honorGained",
  damage = "damageDone", healing = "healingDone" }

-- Kriegshymnenschlucht, Arathibecken, Alteractal: je Horde- und Allianz-Fraktion
local BATTLEGROUND_FACTIONS = {
  889, 890,  -- Vorhut des Kriegshymnenklans, Silberschwingen
  510, 509,  -- Die Entweihten, Der Bund von Arathor
  729, 730,  -- Frostwolfklan, Sturmlanzengarde
}

local matchId = 0
local recordedId     -- matchId der gebuchten Partie
local record         -- gebuchter Eintrag der laufenden Partie (zum Nachfüllen)
local enteredAt      -- GetTime() beim Betreten
local marksAtStart   -- Marken beim Betreten
local honorAtStart   -- Ehre-Zähler der Session beim Betreten
local repAtStart     -- { [Fraktion] = Rufstand } beim Betreten

-- Zahl oder nil (geheime Werte zählen nicht)
local function number(value)
  if ns.IsSecret(value) or type(value) ~= "number" then return nil end
  return value
end

-- Lesbare Endwerte in den Eintrag schreiben; vorhandene Werte bleiben, wenn der neue nicht lesbar ist
local function fillScores(entry)
  local info = Status.OwnScore()
  if not info then return end
  for field, source in pairs(SCORE_FIELDS) do
    entry[field] = number(info[source]) or entry[field]
  end
end

-- Endstand der Teams (Widgets oben mittig); ohne lesbare Werte bleibt ein vorhandener Stand
local function fillTeamScores(entry)
  local scores = Status.TeamScores()
  if not scores then return end
  entry.scoreAlliance, entry.scoreHorde = scores.Alliance, scores.Horde
end

local function rawWinner()
  return GetBattlefieldWinner and number(GetBattlefieldWinner())
end

local function isEnded()
  return Status.IsEnded() or rawWinner() ~= nil
end

local function resultOf(faction)
  local winner = rawWinner()
  if winner == nil or not WINNER_FIELDS[faction] then return "unknown" end
  if winner ~= WINNER_FIELDS.Horde and winner ~= WINNER_FIELDS.Alliance then return "draw" end
  return winner == WINNER_FIELDS[faction] and "win" or "loss"
end

local function mapName()
  local name = GetInstanceInfo and GetInstanceInfo()
  if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
  return name
end

local function marksGained()
  local now = ns.BattlegroundMarks and ns.BattlegroundMarks.TotalCount()
  if not (now and marksAtStart) then return nil end
  return math.max(0, now - marksAtStart)
end

-- /reload (oder Login) im beendeten Schlachtfeld: dieselbe Partie nicht noch einmal buchen. Nur für den Welteintritt
-- durch Reload/Login (enteredByReload); eine neue Partie derselben Karte betritt man über einen normalen Ladebildschirm.
-- Rauswurf nach dem Ende spätestens nach 2 Min.
local RELOAD_WINDOW_SECONDS = 150
local enteredByReload = false

local function alreadyBooked(map)
  if not enteredByReload then return nil end
  local list = ns.character.battlegrounds
  local last = list[#list]
  return last ~= nil and last.map == map and time() - last.time < RELOAD_WINDOW_SECONDS and last or nil
end

-- Rufstand einer Fraktion, nil ohne Angabe
local function standing(factionID)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local data = C_Reputation.GetFactionDataByID(factionID)
    return type(data) == "table" and number(data.currentStanding) or nil
  end
  if GetFactionInfoByID then return number((select(6, GetFactionInfoByID(factionID)))) end
  return nil
end

local function standings()
  local list = {}
  for _, factionID in ipairs(BATTLEGROUND_FACTIONS) do list[factionID] = standing(factionID) end
  return list
end

-- Ruf seit Betreten, Summe über die Schlachtfeld-Fraktionen (nur Zuwächse); nil ohne Ausgangswerte
local function repGained()
  if not repAtStart then return nil end
  local total, known = 0, false
  for factionID, before in pairs(repAtStart) do
    local now = standing(factionID)
    if now then
      known = true
      total = total + math.max(0, now - before)
    end
  end
  return known and total or nil
end

local function book()
  local previous = alreadyBooked(mapName())
  if previous then
    record, recordedId = previous, matchId
    fillScores(record)
    fillTeamScores(record)
    return
  end
  local faction = Status.Faction("player")
  record = {
    time = time(), map = mapName(), faction = faction, result = resultOf(faction),
    duration = Status.Duration() or (enteredAt and GetTime() - enteredAt) or nil, marks = marksGained(), rep = repGained(),
  }
  fillScores(record)
  fillTeamScores(record)
  table.insert(ns.character.battlegrounds, record)
  recordedId = matchId
  ns.Debug("battleground", "history: %s %s %s", record.map, record.faction, record.result)
  if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end  -- Endwerte nachliefern lassen
end

local function check()
  if not (ns.character and Status.IsInBattleground()) then return end
  if recordedId == matchId then
    if record then
      fillScores(record)
      fillTeamScores(record)
      if record.result == "unknown" then record.result = resultOf(record.faction) end  -- Sieger kam erst nach dem Buchen
      -- Marken kommen erst kurz nach dem Partieende; nie senken (nach /reload fehlen sonst die Ausgangswerte)
      local rep, marks = repGained(), marksGained()
      if rep then record.rep = math.max(record.rep or 0, rep) end
      if marks then record.marks = math.max(record.marks or 0, marks) end
    end
  elseif isEnded() then
    book()
  end
end

local function onEntering(isInitialLogin, isReloadingUi)
  enteredByReload = isInitialLogin == true or isReloadingUi == true
  matchId = matchId + 1
  record = nil
  if Status.IsInBattleground() then
    -- /reload mitten in der Partie: Ausgangswerte aus dem Charakter holen (GetTime() läuft über den Reload weiter).
    -- Nur beim Reload: nach neuem Login stimmen Sitzungs-Ehre und (nach Neustart des Rechners) GetTime() nicht mehr
    local saved = ns.character and ns.character.battlegroundStart
    if isReloadingUi == true and saved and saved.map == mapName() then
      enteredAt, marksAtStart, honorAtStart, repAtStart = saved.enteredAt, saved.marks, saved.honor, saved.rep
      return
    end
    enteredAt, marksAtStart = GetTime(), ns.BattlegroundMarks and ns.BattlegroundMarks.TotalCount()
    honorAtStart = ns.Stats and ns.Stats.Get(ns.Stats.SESSION, ns.Stats.HONOR_GAINED)  -- Ehre-Zähler nur mit Level Time
    repAtStart = standings()
    -- nach einem Verbindungsabbruch in derselben Partie zählen Marken und Ruf weiter ab dem ersten Betreten
    if isInitialLogin == true and saved and saved.map == mapName() then
      marksAtStart, repAtStart = saved.marks, saved.rep
    end
    if ns.character then
      ns.character.battlegroundStart = { map = mapName(), enteredAt = enteredAt, marks = marksAtStart, rep = repAtStart,
        honor = honorAtStart }
    end
  else
    enteredAt, marksAtStart, repAtStart, honorAtStart = nil, nil, nil, nil
    if ns.character then ns.character.battlegroundStart = nil end
  end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", onEntering)
ns.RegisterEvent("UPDATE_BATTLEFIELD_SCORE", check)
ns.RegisterEvent("PVP_MATCH_COMPLETE", check)
ns.Every(POLL_SECONDS, check)

-- Laufende Partie fürs Hauptfenster: { enteredAt, marks, rep (Zuwachs seit Betreten, nil = unbekannt), honor (Ehre-Zähler
-- seit Betreten, nie negativ) }; nil außerhalb eines Schlachtfelds
function BattlegroundHistory.Current()
  if not (enteredAt and Status.IsInBattleground()) then return nil end
  local honor = honorAtStart and math.max(0, ns.Stats.Get(ns.Stats.SESSION, ns.Stats.HONOR_GAINED) - honorAtStart)
  return { enteredAt = enteredAt, marks = marksGained(), rep = repGained(), honor = honor }
end

-- Alle Partien des Charakters, älteste zuerst; ohne Angabe der eingeloggte Charakter
function BattlegroundHistory.GetAll(characterKey)
  local key = characterKey or ns.characterKey
  local data
  if ns.HOSTED then data = ns.History.GetCharacter(key) else data = ns.CharacterData(key) end
  return data and data.battlegrounds or {}
end

-- Verlauf des Charakters leeren (gleiche Liste, damit Verweise gültig bleiben)
function BattlegroundHistory.Clear(characterKey)
  local list = BattlegroundHistory.GetAll(characterKey)
  for index = #list, 1, -1 do list[index] = nil end
  record = nil
end

-- Je Schlachtfeld: { map, matches, wins, draws, decided, winRate (Siege / Partien mit bekanntem Ergebnis, Unentschieden
-- zählen mit; 0..1, nil ohne), streak (+Siege / -Niederlagen in Folge, ein Unentschieden beendet die Serie),
-- honorPerHour (nil ohne Ehre oder Dauer), rep (Ruf gesamt) }, meiste Partien zuerst
function BattlegroundHistory.Summaries(characterKey)
  local byMap, list = {}, {}
  for _, match in ipairs(BattlegroundHistory.GetAll(characterKey)) do
    local name = match.map or "?"
    local entry = byMap[name]
    if not entry then
      entry = { map = name, matches = 0, wins = 0, draws = 0, decided = 0, streak = 0, honor = 0, honorSeconds = 0, rep = 0 }
      byMap[name] = entry
      table.insert(list, entry)
    end
    entry.matches = entry.matches + 1
    if match.result ~= "unknown" then
      entry.decided = entry.decided + 1
      local win = match.result == "win"
      if win then entry.wins = entry.wins + 1 end
      if match.result == "draw" then entry.draws = entry.draws + 1 end
      -- Serie: gleiche Richtung weiterzählen, sonst neu beginnen (älteste zuerst, am Ende gilt die neueste)
      if match.result == "draw" then
        entry.streak = 0
      elseif win then
        entry.streak = entry.streak > 0 and entry.streak + 1 or 1
      else
        entry.streak = entry.streak < 0 and entry.streak - 1 or -1
      end
    end
    entry.rep = entry.rep + (match.rep or 0)
    if match.honor and match.duration and match.duration > 0 then
      entry.honor = entry.honor + match.honor
      entry.honorSeconds = entry.honorSeconds + match.duration
    end
  end
  for _, entry in ipairs(list) do
    entry.winRate = entry.decided > 0 and entry.wins / entry.decided or nil
    entry.honorPerHour = entry.honorSeconds > 0 and entry.honor * SECONDS_PER_HOUR / entry.honorSeconds or nil
  end
  table.sort(list, function(a, b)
    if a.matches ~= b.matches then return a.matches > b.matches end
    return a.map < b.map
  end)
  return list
end
