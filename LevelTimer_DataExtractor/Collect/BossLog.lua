-- Bosskampf-Mitschnitt (LT-708), Speicher: eigene SavedVariable LevelTimerBossLog, getrennt vom allgemeinen Debug-Log
-- (dessen 25000 Zeilen kürzen den Anfang eines Raidabends weg). Wofür: spätere Bosshelfer (Timer, Mechanik-Warnungen).
-- Aufbau: lines = JSON-Zeilen (Reihenfolge = Zeit), attempt = laufende Nummer.
-- Jede Zeile gehört zu einem Versuch ("a"), hat die Art ("k") und die Zeit seit Versuchsbeginn in Sekunden ("dt"):
--   - Kampfversuch (fight): Art encounter (ENCOUNTER_START bis ENCOUNTER_END) oder pull (Kampf in einer Instanz ohne
--     Bossereignis, bis Kampfende); je höchstens CAPS[Art] Zeilen, der Rest wird nur gezählt (Zeile "end": dropped);
--   - Rahmenversuch (ambient): Art instance (Dungeon, Schlachtzug) oder bg (Schlachtfeld) vom Betreten bis Verlassen,
--     fängt alles außerhalb eines Kampfversuchs auf (Boss-Gespräche vor dem Pull, Aufbau, Schlachtfeld-Verlauf).
-- Die Schlusszeile ("end") nennt Dauer, Zeilen je Art ("counts") und was im Kampf geheim war ("secrets", Zähler
-- statt Fehler: Forever versteckt vieles im Kampf). Gekürzt wird ab MAX_LINES + TRIM_SLACK immer in ganzen Versuchen von
-- vorn (nie der laufende), damit kein halber Kampf übrig bleibt. Zeilen schreibt DebugLog.Encode (geheim = "<secret>").
local _, X = ...
local DebugLog = X.DebugLog
if not DebugLog then return end  -- ohne Level Time kein Debug-Teil

local BossLog = {}
X.BossLog = BossLog

BossLog.MAX_LINES = 40000  -- rund 8 MB; ein Raidabend mit 40 Versuchen à 1000 Zeilen passt
BossLog.CAPS = { encounter = 2500, pull = 600, instance = 1500, bg = 3000 }
local TRIM_SLACK = 2000

local store  -- LevelTimerBossLog, ab Login
local fight, ambient  -- laufende Versuche

local function newAttempt(kind)
  store.attempt = store.attempt + 1
  return { id = store.attempt, kind = kind, start = GetTime(), lines = 0, dropped = 0, counts = {}, secrets = {},
    cap = BossLog.CAPS[kind] }
end

local function append(attempt, kind, fields)
  fields.a = attempt.id
  fields.k = kind
  fields.dt = math.floor((GetTime() - attempt.start) * 100 + 0.5) / 100
  local line = DebugLog.Encode(fields)
  store.lines[#store.lines + 1] = line
  return line
end

local function attemptId(line)
  return tonumber((line:match('^{"a":(%d+)')))
end

-- Ältere Versuche von vorn entfernen, bis höchstens MAX_LINES übrig sind (ganze Versuche, nie der laufende)
local function trim()
  local lines = store.lines
  if #lines < BossLog.MAX_LINES + TRIM_SLACK then return end
  local cut = #lines - BossLog.MAX_LINES + 1
  local boundary = attemptId(lines[cut])
  while cut <= #lines do
    local id = attemptId(lines[cut])
    if id ~= boundary or (fight and id == fight.id) or (ambient and id == ambient.id) then break end
    cut = cut + 1
  end
  local kept = {}
  for i = cut, #lines do kept[#kept + 1] = lines[i] end
  store.lines = kept
end

local function begin(kind, fields)
  if not store then return nil end
  local attempt = newAttempt(kind)
  append(attempt, "begin", fields or {})
  attempt.lines = 1
  trim()
  return attempt
end

local function finish(attempt, fields)
  fields = fields or {}
  fields.duration = math.floor((GetTime() - attempt.start) * 100 + 0.5) / 100
  fields.kind = attempt.kind
  fields.counts, fields.secrets, fields.dropped = attempt.counts, attempt.secrets, attempt.dropped
  fields.lines = attempt.lines
  append(attempt, "end", fields)
end

local function isFight(kind) return kind == "encounter" or kind == "pull" end

-- Neuer Versuch der Art (encounter/pull ersetzen einen laufenden Kampfversuch, instance/bg den Rahmenversuch);
-- fields = Kopfdaten der Zeile "begin"
function BossLog.Begin(kind, fields)
  if isFight(kind) then
    if fight then BossLog.End("fight", { reason = "superseded" }) end
    fight = begin(kind, fields)
  else
    if ambient then BossLog.End("ambient", { reason = "superseded" }) end
    ambient = begin(kind, fields)
  end
end

-- which = "fight" oder "ambient"; fields = Ergebnis (success, reason ...)
function BossLog.End(which, fields)
  local attempt = which == "fight" and fight or ambient
  if which ~= "fight" and which ~= "ambient" then return end
  if not attempt then return end
  finish(attempt, fields)
  if which == "fight" then fight = nil else ambient = nil end
end

function BossLog.Fight() return fight end
function BossLog.Ambient() return ambient end

-- Zeile in den Kampfversuch, sonst in den Rahmenversuch; liefert die Zeile, false ohne Versuch oder an der Obergrenze
function BossLog.Add(kind, fields)
  local attempt = fight or ambient
  if not attempt then return false end
  attempt.counts[kind] = (attempt.counts[kind] or 0) + 1
  if attempt.lines >= attempt.cap then
    attempt.dropped = attempt.dropped + 1
    return false
  end
  attempt.lines = attempt.lines + 1
  local line = append(attempt, kind, fields or {})
  trim()
  return line
end

-- Geschriebene Zeile nachträglich ändern (liegt fast immer ganz hinten)
local function rewrite(entry)
  if not entry.line then return end  -- an der Obergrenze verworfen
  for i = #store.lines, 1, -1 do
    if store.lines[i] == entry.line then
      entry.line = DebugLog.Encode(entry.fields)
      store.lines[i] = entry.line
      return
    end
  end
end

-- Zeile mit "n": weitere Treffer desselben Schlüssels im selben Versuch innerhalb von window Sekunden zählen in ihr
-- hoch; sofort geschrieben, damit die Anzahl weder am Versuchsende noch beim Logout verloren geht
function BossLog.AddMerged(cache, key, window, kind, fields)
  local attempt, now = fight or ambient, GetTime()
  local last = cache[key]
  if last and last.attempt == attempt and now - last.time < window then
    last.fields.n = last.fields.n + 1
    rewrite(last)
    return
  end
  fields.n = 1
  cache[key] = { attempt = attempt, time = now, fields = fields, line = BossLog.Add(kind, fields) }
end

-- Zähler im laufenden Versuch ohne Zeile (Plaketten kommen/gehen, Zauberereignisse je Einheitenart), steht in "end" unter counts
function BossLog.Tally(name)
  local attempt = fight or ambient
  if attempt then attempt.counts[name] = (attempt.counts[name] or 0) + 1 end
end

-- Geheimen Wert zählen statt schreiben; liefert den Wert, wenn lesbar (sonst nil)
function BossLog.Read(what, value)
  if not X.IsSecret(value) then return value end
  local attempt = fight or ambient
  if attempt then attempt.secrets[what] = (attempt.secrets[what] or 0) + 1 end
  return nil
end

-- Spieler (auch Gruppe) über die Einheit statt über die GUID, die auf Forever bei fremden NPCs geheim ist;
-- unlesbar gilt als "kein Spieler"
function BossLog.IsPlayerUnit(unit)
  if not UnitIsPlayer then return false end
  local ok, isPlayer = pcall(UnitIsPlayer, unit)
  return ok and not X.IsSecret(isPlayer) and isPlayer == true
end

-- Stufe (-1 = Boss), Einstufung und Feindlichkeit einer Einheit für Zeilen ohne lesbare GUID (Geheimes wird gezählt)
function BossLog.UnitInfo(unit)
  local info = {}
  if UnitLevel then info.level = BossLog.Read("unitLevel", UnitLevel(unit)) end
  if UnitClassification then info.class = BossLog.Read("unitClass", UnitClassification(unit)) end
  if UnitCanAttack then info.hostile = BossLog.Read("unitHostile", UnitCanAttack("player", unit)) end
  if UnitReaction then info.reaction = BossLog.Read("unitReaction", UnitReaction("player", unit)) end
  return info
end

-- Für die Prüfung LT708.raid.capture
function BossLog.Status()
  local attempt = fight or ambient
  return { lines = store and #store.lines or 0, attempt = store and store.attempt or 0, fight = fight and fight.kind,
    ambient = ambient and ambient.kind, secrets = attempt and attempt.secrets or {},
    counts = attempt and attempt.counts or {} }
end

function BossLog.Lines()
  return store and store.lines or {}
end

-- /reload und Logout: laufende Versuche abschließen, sonst fehlen Zähler, Verworfenes und Dauer
X.On("PLAYER_LOGOUT", function()
  BossLog.End("fight", { reason = "logout" })
  BossLog.End("ambient", { reason = "logout" })
end)

X.OnLogin(function()
  LevelTimerBossLog = LevelTimerBossLog or {}
  store = LevelTimerBossLog
  store.lines = store.lines or {}
  store.attempt = store.attempt or 0
  fight, ambient = nil, nil
end)
