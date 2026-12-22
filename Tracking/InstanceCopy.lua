-- Instanz-Kopien: in welcher Kopie eines Dungeons, Raids oder Szenarios man ist. Die API liefert für
-- 5er-Dungeons keine Instanz-ID; erkennbar ist die Kopie an der zoneUID in den GUIDs ihrer Gegner
-- (Creature-0-Server-InstanzID-zoneUID-NpcID-SpawnUID, siehe warcraft.wiki.gg/wiki/GUID), so wie es
-- auch Nova Instance Tracker macht. Beim Betreten wird deshalb zuerst geschätzt, später bestätigt:
--   Schätzung    neue Kopie, wenn der Charakter die Instanz nicht kennt, sie seitdem zurückgesetzt wurde
--                oder er sie vor mehr als REUSE_SECONDS verlassen hat; sonst dieselbe
--   Bestätigung  sobald CONFIRM_SIGHTINGS verschiedene Gegner (Ziel, Maus, Namensplakette) dieselbe
--                zoneUID zeigen. Weicht sie von der gemerkten ab, war es eine andere Kopie (Reset, den
--                man nicht gesehen hat, oder Kopie eines anderen Gruppenleiters).
-- In Retail und WoW Forever kann UnitGUID geheim sein (SecretWhenUnitIdentityRestricted); dann bleibt
-- es bei der Schätzung.
-- Als Geist zurück zur Leiche ist es sicher dieselbe Kopie (die Leiche liegt dort): wer die Instanz als Geist
-- verlassen hat und als Geist wieder betritt, kommt zurück in den gemerkten Besuch, auch wenn Schwierigkeit oder
-- Zeit etwas anderes nahelegen. In WoW Forever sind die GUIDs in Instanzen geheim, dort gibt es keine Bestätigung.
-- Ebenso nach /reload (Logout in der Instanz, Wiedereintritt innerhalb RELOAD_SECONDS): dieselbe Kopie.
-- Reset: INSTANCE_RESET_SUCCESS oder INSTANCE_RESET_FAILED im Systemchat. Beide bekommt nur der
-- Gruppenleiter; FAILED ("noch Spieler drin") setzt die Instanz für alle draußen trotzdem zurück.
-- Ohne Reset-Meldung und ohne zoneUID (Gruppenmitglied, WoW Forever) zwei billige Hinweise auf eine neue Kopie:
--   abgeschlossen  der Endboss ist gefallen (MarkCompleted aus InstanceBosses.lua): wer danach rausgeht und wieder
--                  reinkommt (nicht als Geist, nicht nach /reload), ist in einer neuen Kopie. shortcut: kurz raus und
--                  zurück zur Beute gibt dann ohne zoneUID einen leeren neuen Lauf; bei Klagen Beute-Fenster abwarten.
--   Boss lebt      ein Boss, der vor dem letzten Betreten schon fiel, stirbt noch einmal (ReportNewCopy aus
--                  InstanceBosses.lua): Korrektur wie bei einer abweichenden zoneUID, geteilt wird beim letzten Betreten.
-- Flügel (Scharlachrotes Kloster: Name und Karten-ID gleich) sind beim Betreten nicht unterscheidbar; offen im
-- Debug-Log (Prüfung 493.instances.wing: uiMapID, Zonentexte, lesbare Trash-Namen je Flügel?).
-- Je Charakter gemerkt: character.instanceVisits[Schlüssel] = { zoneUID, leftAt, pending, completed }. Schlüssel =
-- Name und Schwierigkeit ("Name#difficultyID"): Normal und Heroisch sind verschiedene Kopien gleichen
-- Namens. Abonnenten bekommen den Namen; ob es eine neue Kopie ist, sagt ihnen isNew.
-- Ändert sich drinnen nur die Schwierigkeit (der Client meldet direkt nach dem Betreten kurz 0), bleibt es
-- derselbe Aufenthalt: kein Verlassen, kein neuer Lauf, kein zweiter Eintrag fürs Instanzlimit.
--
-- Schwierigkeit 0 (noch nicht bekannt) passt beim Betreten zu jedem Besuch gleichen Namens und umgekehrt.
--
-- Abonnenten (Instances.lua, InstanceLimit.lua):
--   OnEnter(fn(name, instanceType, isNew))                     isNew = Schätzung
--   OnLeave(fn(name, isLogout))                               isLogout = Logout oder /reload in der Instanz
--   OnCorrected(fn(name, instanceType, isNew, enteredAt))     die zoneUID widerspricht der Schätzung
--   OnConfirmed(fn(name, zoneUID))                            Kopie steht fest
--   OnReset(fn(name))                                         alte Kopie ist weg
local _, ns = ...
local ChatPatterns = ns.ChatPatterns

local InstanceCopy = {}
ns.InstanceCopy = InstanceCopy

local TRACKED_TYPES = { party = true, raid = true, scenario = true }
local REUSE_SECONDS = 30 * 60   -- so lange nach dem Verlassen gilt die Instanz als dieselbe Kopie
-- Raids: Pausen am Raidabend dauern länger, die Kopie bleibt dieselbe. Nicht unbegrenzt, sonst hinge der Raid der
-- nächsten Woche am alten Lauf
local RAID_REUSE_SECONDS = 4 * 3600
local RELOAD_SECONDS = 5 * 60   -- so lange nach einem Logout in der Instanz gilt der Wiedereintritt als /reload
local CONFIRM_SIGHTINGS = 2    -- so viele verschiedene Gegner müssen dieselbe zoneUID zeigen
-- DifficultyID 0 = keine (warcraft.wiki.gg/wiki/DifficultyID; Blizzards DifficultyUtil.ID kennt keine 0). In einer
-- Instanz heißt das: noch nicht bekannt. WoW Forever meldet sie so direkt nach dem Betreten, manchmal bis zum Verlassen.
local UNSETTLED_DIFFICULTY = 0

local resetPatterns = ChatPatterns.CompileGlobals({ "INSTANCE_RESET_SUCCESS", "INSTANCE_RESET_FAILED" })

-- Aktueller Aufenthalt: { name, instanceType, enteredAt, guessNew, expectedZoneUID,
-- candidate, sightings, lastGuid, confirmed }; nil draußen
local inside
-- Zuletzt als Geist verlassene Instanz: { key, name }; nil, sobald man sie lebend verlassen hat
local leftAsGhost

local listeners = { enter = {}, leave = {}, corrected = {}, confirmed = {}, reset = {}, settled = {} }

local function notify(kind, ...)
  for _, listener in ipairs(listeners[kind]) do
    ns.SafeCall(listener, ...)
  end
end

function InstanceCopy.OnEnter(fn) table.insert(listeners.enter, fn) end
function InstanceCopy.OnLeave(fn) table.insert(listeners.leave, fn) end
function InstanceCopy.OnCorrected(fn) table.insert(listeners.corrected, fn) end
function InstanceCopy.OnConfirmed(fn) table.insert(listeners.confirmed, fn) end
function InstanceCopy.OnSettled(fn) table.insert(listeners.settled, fn) end
function InstanceCopy.OnReset(fn) table.insert(listeners.reset, fn) end

-- Name der Instanz, in der man gerade ist; nil draußen
function InstanceCopy.GetInsideName()
  return inside and inside.name
end

-- zoneUID aus der GUID eines Gegners; nil für Spieler, Begleiter, geheime oder unbekannte GUIDs
function InstanceCopy.ZoneUIDOf(guid)
  if ns.IsSecret(guid) or not guid then return nil end
  local digits = guid:match("^Creature%-%d+%-%d+%-%d+%-(%d+)%-")
  local zoneUID = digits and tonumber(digits)
  return zoneUID and zoneUID > 0 and zoneUID or nil
end

local function visits()
  return ns.character.instanceVisits
end

local function copyKey(name, difficultyID)
  return name .. "#" .. (difficultyID or UNSETTLED_DIFFICULTY)
end

-- Schwierigkeit aus einem Schlüssel "Name#difficultyID" der Instanz name; nil für einen anderen Namen
local function difficultyOf(key, name)
  local prefix = name .. "#"
  if key:sub(1, #prefix) ~= prefix then return nil end
  return tonumber(key:sub(#prefix + 1))
end

-- Besuch gleichen Namens, dessen Schwierigkeit zu difficultyID passen kann: eine der beiden ist noch nicht bekannt.
-- Bei mehreren der zuletzt verlassene. Rückgabe: Schlüssel oder nil
local function unsettledSibling(key, name, difficultyID)
  local found, foundLeftAt
  for otherKey, visit in pairs(visits()) do
    local other = difficultyOf(otherKey, name)
    if otherKey ~= key and other and (other == UNSETTLED_DIFFICULTY or difficultyID == UNSETTLED_DIFFICULTY) then
      local leftAt = visit.leftAt or math.huge
      if not found or leftAt > foundLeftAt then found, foundLeftAt = otherKey, leftAt end
    end
  end
  return found
end

-- Besuch zu einem Schlüssel; Besuche aus v2.8 hießen nur nach der Instanz und werden übernommen. Steht die
-- Schwierigkeit (hier oder beim gemerkten Besuch) noch nicht fest, gilt der Besuch gleichen Namens (zieht um).
local function visitOf(key, name, difficultyID)
  local all = visits()
  if not all[key] and all[name] then
    all[key], all[name] = all[name], nil
  end
  if not all[key] then
    local sibling = unsettledSibling(key, name, difficultyID)
    if sibling then
      ns.Debug("instances", "difficulty not settled: visit %s continues as %s", sibling, key)
      all[key], all[sibling] = all[sibling], nil
    end
  end
  return all[key]
end

local function isNewCopy(visit, now, instanceType)
  local reuse = instanceType == "raid" and RAID_REUSE_SECONDS or REUSE_SECONDS
  return not visit or visit.completed or (visit.leftAt ~= nil and now - visit.leftAt > reuse)
end

local function stay(key, name, instanceType, enteredAt, guessNew, expectedZoneUID)
  return { key = key, name = name, instanceType = instanceType, enteredAt = enteredAt, guessNew = guessNew,
    expectedZoneUID = expectedZoneUID, sightings = 0 }
end

-- Besuch unter einem neuen Schlüssel weiterführen (der Client meldet eine andere Schwierigkeit als beim Verlassen)
local function moveVisit(fromKey, toKey)
  local visit = visits()[fromKey]
  if fromKey ~= toKey then
    visits()[fromKey], visits()[toKey] = nil, visit
  end
  if visit then visit.leftAt = nil end
end

-- Als Geist zurück in die Instanz, die man als Geist verlassen hat
local function ghostReturn(key, name)
  local ghost = leftAsGhost
  leftAsGhost = nil
  if not ghost or ghost.name ~= name or not UnitIsDeadOrGhost("player") then return false end
  moveVisit(ghost.key, key)
  ns.Debug("instances", "ghost back in %s (left as %s)", key, ghost.key)
  return true
end

-- Nach /reload oder kurzem Logout zurück in dieselbe Instanz (character.instanceLogout, gespeichert beim Logout):
-- sicher dieselbe Kopie, auch wenn der Client nach dem Laden eine andere Schwierigkeit meldet
local function reloadReturn(key, name)
  local last = ns.character.instanceLogout
  ns.character.instanceLogout = nil
  if not last or last.name ~= name or time() - last.at > RELOAD_SECONDS then return false end
  moveVisit(last.key, key)
  ns.Debug("instances", "back after reload in %s (left as %s)", key, last.key)
  return true
end

-- Bis zur Bestätigung merkt sich der Besuch die Schätzung (pending = { guessNew, expected, enteredAt }),
-- damit /reload oder kurzes Rausgehen sie nicht verlieren: sonst fehlte später der Vergleichswert.
local function enter(key, name, instanceType, difficultyID)
  local now = time()
  local ghost = ghostReturn(key, name)
  local reloaded = reloadReturn(key, name)
  local visit = visitOf(key, name, difficultyID)
  local pending = visit and visit.pending
  local guessNew = not ghost and not reloaded and isNewCopy(visit, now, instanceType)
  ns.Debug("instances", "enter %s: visit %s, left %s s ago, zoneUID %s, pending %s, ghost %s", key, visit ~= nil,
    visit and visit.leftAt and (now - visit.leftAt), visit and visit.zoneUID, pending ~= nil, UnitIsDeadOrGhost("player"))
  if pending and not guessNew then
    -- Dieselbe, noch unbestätigte Kopie wie beim letzten Aufenthalt: deren Schätzung gilt weiter
    inside = stay(key, name, instanceType, pending.enteredAt, pending.guessNew, pending.expected)
    inside.lastEnteredAt = now  -- Zeitpunkt dieses Betretens (enteredAt ist das erste der unbestätigten Kette)
    visit.leftAt = nil
    ns.Debug("instances", "back in unconfirmed %s", name)
    notify("enter", name, instanceType, false, ghost or reloaded)
    return
  end
  local expected = visit and (visit.zoneUID or (pending and pending.expected))
  inside = stay(key, name, instanceType, now, guessNew, expected)
  -- Bis zur Bestätigung gilt die gemerkte zoneUID nur, wenn es dieselbe Kopie sein dürfte
  visits()[key] = {
    zoneUID = not guessNew and visit and visit.zoneUID or nil,
    completed = not guessNew and visit and visit.completed or nil,  -- als Geist oder nach /reload zurück
    pending = { guessNew = guessNew, expected = expected, enteredAt = now },
  }
  ns.Debug("instances", "enter %s, new copy guessed: %s", name, guessNew)
  notify("enter", name, instanceType, guessNew, ghost or reloaded)
end

local function leave(isLogout)
  local name = inside.name
  local visit = visits()[inside.key]
  if visit then visit.leftAt = time() end
  local ghost = UnitIsDeadOrGhost("player")
  leftAsGhost = ghost and { key = inside.key, name = name } or nil
  ns.Debug("instances", "leave %s, ghost %s", inside.key, ghost)
  inside = nil
  notify("leave", name, isLogout)
end

local function confirm(zoneUID)
  inside.confirmed = true
  local visit = visits()[inside.key] or {}
  visits()[inside.key] = visit
  visit.zoneUID = zoneUID
  visit.pending = nil
  local expected = inside.expectedZoneUID
  ns.Debug("instances", "confirmed %s: zoneUID %s, expected %s, guessed new %s", inside.key, zoneUID, expected,
    inside.guessNew)
  if expected then
    local isNew = zoneUID ~= expected
    if isNew ~= inside.guessNew then
      ns.Debug("instances", "%s: zoneUID %s vs %s, new copy: %s", inside.name, zoneUID, expected, isNew)
      notify("corrected", inside.name, inside.instanceType, isNew, inside.lastEnteredAt or inside.enteredAt)
    end
  end
  notify("confirmed", inside.name, zoneUID)
end

-- Endboss der Kopie, in der man steht, ist gefallen: nach Verlassen und Wiederkommen ist es eine neue Kopie
function InstanceCopy.MarkCompleted()
  local visit = inside and visits()[inside.key]
  if visit then visit.completed = true end
end

-- Ein schon besiegter Boss lebte wieder: die Kopie, in der man steht, ist neu (unbemerkter Reset). Wie eine
-- abweichende zoneUID; eine spätere zoneUID-Bestätigung korrigiert nicht mehr zurück.
function InstanceCopy.ReportNewCopy()
  if not inside then return end
  ns.Debug("instances", "boss alive again in %s: new copy", inside.key)
  inside.guessNew, inside.expectedZoneUID = true, nil
  local enteredAt = inside.lastEnteredAt or inside.enteredAt
  visits()[inside.key] = { pending = { guessNew = true, enteredAt = enteredAt } }
  notify("corrected", inside.name, inside.instanceType, true, enteredAt)
end

-- Gegner gesehen: zoneUID zählt erst, wenn CONFIRM_SIGHTINGS verschiedene Gegner sie zeigen
local function sighted(unit)
  if not inside or inside.confirmed or not unit then return end
  local guid = UnitGUID(unit)
  local zoneUID = InstanceCopy.ZoneUIDOf(guid)
  if not zoneUID or guid == inside.lastGuid then return end
  inside.lastGuid = guid
  if zoneUID == inside.candidate then
    inside.sightings = inside.sightings + 1
  else
    inside.candidate, inside.sightings = zoneUID, 1
  end
  ns.Debug("instances", "sighted %s: zoneUID %s (%s/%s), guid %s", unit, zoneUID, inside.sightings, CONFIRM_SIGHTINGS, guid)
  if inside.sightings >= CONFIRM_SIGHTINGS then
    confirm(zoneUID)
  end
end

-- Schlüssel, Name und Art der verfolgten Instanz, in der man gerade ist; nil in der offenen Welt.
-- difficultyID = 3. Rückgabe von GetInstanceInfo in allen Clients.
local function trackedInstance()
  local inInstance, instanceType = IsInInstance()
  if not inInstance or not TRACKED_TYPES[instanceType] then return nil end
  local name, _, difficultyID = GetInstanceInfo()
  if ns.IsSecret(name) or ns.IsSecret(difficultyID) then
    ns.Debug("instances", "instance info secret, not tracked")
    return nil
  end
  difficultyID = difficultyID or UNSETTLED_DIFFICULTY
  return copyKey(name, difficultyID), name, instanceType, difficultyID
end

-- Drinnen meldet der Client eine andere Schwierigkeit, ohne dass man die Instanz verlassen hat (direkt nach dem
-- Betreten zuerst 0, Sekunden später die echte): derselbe Aufenthalt, der Besuch zieht nur auf den neuen Schlüssel um
local function difficultySettled(key)
  ns.Debug("instances", "difficulty changed inside %s: %s -> %s, same visit", inside.name, inside.key, key)
  local all = visits()
  all[key], all[inside.key] = all[inside.key], nil
  inside.key = key
  notify("settled", inside.name)
end

local function onWorldChanged()
  if not ns.character then return end  -- Instanz-Ereignisse nach /reload kommen vor PLAYER_LOGIN
  local key, name, instanceType, difficultyID = trackedInstance()
  if key == (inside and inside.key) then return end
  if inside and key and name == inside.name then
    difficultySettled(key)
    return
  end
  if inside then leave() end
  if key then enter(key, name, instanceType, difficultyID) end
end

-- "Die Todesminen wurde zurückgesetzt.": die alte Kopie gibt es nicht mehr
local function onSystemMessage(message)
  if ns.IsSecret(message) then return end
  local args = ChatPatterns.MatchAny(message, resetPatterns)
  if not args then return end
  local name = args[1]
  -- Die Kopie, in der man steht, wird nicht zurückgesetzt (der Reset trifft nur Leere bzw. die draußen)
  if name == InstanceCopy.GetInsideName() then return end
  ns.Debug("instances", "reset %s", name)
  -- Alle Schwierigkeiten dieses Namens (und ein Besuch im Format aus v2.8)
  local prefix = name .. "#"
  for key in pairs(visits()) do
    if key == name or key:sub(1, #prefix) == prefix then visits()[key] = nil end
  end
  notify("reset", name)
end

-- Nach dem Login die aktuelle Instanz einlesen. Normal kommt danach ohnehin PLAYER_ENTERING_WORLD;
-- nötig ist es beim Neustart nach dem Löschen des eingeloggten Charakters mitten in einer Instanz.
-- Verzögert, damit alle Login-Callbacks (z.B. Instances) vorher gelaufen sind.
ns.OnLogin(function()
  inside, leftAsGhost = nil, nil
  C_Timer.After(0, onWorldChanged)
end)

-- Logout in der Instanz gilt als Verlassen, damit der nächste Login die Pause sieht
ns.OnLogout(function()
  if not inside then return end
  ns.character.instanceLogout = { key = inside.key, name = inside.name, at = time() }
  leave(true)
end)

ns.RegisterEvent("PLAYER_ENTERING_WORLD", onWorldChanged)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", onWorldChanged)
-- Die Schwierigkeit steht oft erst nach dem Betreten fest; diese Ereignisse melden das (falls der Client sie kennt)
ns.RegisterEvent("PLAYER_DIFFICULTY_CHANGED", onWorldChanged)
ns.RegisterEvent("UPDATE_INSTANCE_INFO", onWorldChanged)
ns.RegisterEvent("CHAT_MSG_SYSTEM", onSystemMessage)
ns.RegisterEvent("PLAYER_TARGET_CHANGED", function() sighted("target") end)
ns.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() sighted("mouseover") end)
ns.RegisterEvent("NAME_PLATE_UNIT_ADDED", sighted)
