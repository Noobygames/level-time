-- Schiffe und Zeppeline (Roadmap 440, Einstellung transportTimers, nicht in Retail): lernt aus eigenen Fahrten, wann
-- ein Transport an einem Anleger abfährt. Es gibt in keinem Client eine Abfahrtszeit-API, und die Annahme "feste
-- Schleifen, 3-5 Minuten, gleicher Takt seit dem Serverstart" ist UNGEPRÜFT. Darum steckt keine Zahl im Code, die
-- nicht beobachtet wurde. Perioden und Phase werden gelernt (oder aus den Spieldaten geschätzt).
--
-- Anleger sind Halte der Spieldaten (LT-806, Assist/TransportPaths.lua, TaxiPath-Halte): eine Position gilt nur als
-- Anleger, wenn sie innerhalb TransportPaths.MATCH_YARDS eines Halts liegt. Das schließt Reittiere, Aufzüge und Flüge
-- aus. Schlüssel eines Anlegers: "Pfad:Halt-Index" (zwei Anleger in einer Zone bleiben getrennt), einer Strecke:
-- "Pfad:von>nach" mit den Halt-Indizes.
--
-- Beobachtung einer Fahrt (Zustandsautomat im Ein-Sekunden-Takt, ns.Every):
--   1. Stehen: Der Spieler steht (IsPlayerMoving false, nicht im Flug, nicht tot, keine Instanz): die Stehposition und
--      die Halte in ihrer Reichweite werden gemerkt.
--   2. Abfahrt: Steht er weiter still und die Kartenposition ändert sich dauerhaft (> DEPART_DISTANCE), fährt der
--      Transport los, aber nur, wenn die Stehposition an einem Halt lag. Dieser Zeitpunkt (Serverzeit) ist ein Punkt im
--      Takt der Strecke.
--   3. Ankunft: Der Spieler steht und die Position bleibt STAND_MIN_SECONDS ruhig (angelegt) an einem anderen Halt
--      DESSELBEN Pfads, frühestens SAME_MAP_MIN_RIDE Sekunden nach der Abfahrt. Das gibt die Fahrzeit rideTime von
--      Anleger zu Anleger und daraus über die Spieldaten eine geschätzte Periode (Roadmap 482).
--   Taxi, Tod und Instanzen brechen die laufende Fahrt ab, ebenso MAX_RIDE_SECONDS.
-- Bei jeder Ankunft steht im Debug-Log, wie nah die Vorhersage an der beobachteten Abfahrt lag.
--
-- Speicher: LevelTimerStatsDB.transports[Flavor][Realm] = { version, docks = { ["Pfad:Index"] = { mapID, x, y, name,
-- npcIds = {...} } }, routes = { ["Pfad:von>nach"] = { path, from, to, kind, syncAt, period, periodError,
-- periodForeign, periodAt, samples = { Abfahrten... }, rideTime, sharedAt } } }. name ist der Kartenname in der Clientsprache.
-- Daten der alten Namensschlüssel (version fehlt) setzt Transports.Migrate beim Einloggen um; was keinem Pfad zuzuordnen ist, entfällt.
-- Takt: period (ungerundet, die echten Runden sind gebrochen) aus den Abfahrten; periodError = möglicher Fehler je Runde.
-- Ein Abstand verbessert die Periode nur, wenn seine Rundenzahl eindeutig ist. Vorhersage nächste Abfahrt =
-- syncAt + k * period >= jetzt; der Fehler wächst mit k: erst "ungefähr" ("~"), dann "unbekannt".
-- periodForeign = geteilt und noch von keiner eigenen Fahrt bestätigt: ersetzbar.
-- Teilen: Addon-Nachrichten wie Speedrun/FriendRace.lua (eigenes Präfix, Warteschlange, GroupChat.Locked), sprachfrei:
-- "Q:<Pfad>:<von>:<nach>:<Serverzeit>:<Periode>". Gesendet wird nach jeder eigenen Fahrt sowie ein Abgleich aller
-- frischen Phasen (jünger als SHARE_MAX_AGE, auch geteilte) beim Einloggen (Gruppe, Gilde) und wenn die Gruppe wächst.
-- Spieldaten (Roadmap 459): Sobald eine Strecke des Realms eine Periode hat, liefern die Rundkurse Periode und Fahrzeit
-- jeder Strecke; eine beobachtete Abfahrt gibt auch der Gegenrichtung ihre Phase (Abfahrt + Fahrzeit + Liegezeit am
-- Ziel). Gelernte Werte gehen vor.
local _, ns = ...

local Transports = {
  PREFIX = ns.ADDON_ID .. "T",
  DATA_VERSION = 2,             -- Schlüsselformat der gespeicherten Daten (1 = Zonennamen)
  DOCK_RADIUS = 0.03,           -- Karten-Einheiten (0..1): ab hier gilt man als am Anleger
  DOCK_MOVED = 0.002,           -- so weit weg gilt ein gelernter Anleger als verschoben
  DEPART_DISTANCE = 0.006,      -- so weit muss sich ein stehender Spieler bewegen, damit es eine Abfahrt ist
  DEPART_MAX_STEP = 0.05,       -- ein größerer Sprung in einer Sekunde ist keine Abfahrt (Teleport, Karte gewechselt)
  STAND_MIN_SECONDS = 3,        -- so lange muss die Stehposition ruhig sein, bevor eine Bewegung als Abfahrt zählt
  SAME_MAP_MIN_RIDE = 40,       -- Sekunden: früheste Ankunft
  MAX_RIDE_SECONDS = 900,
  MIN_PERIOD = 60,              -- Grenzen für eine glaubwürdige Periode (Sekunden)
  MAX_PERIOD = 1800,
  PERIOD_TOLERANCE = 0.03,      -- Abstände dürfen höchstens so weit von einem Vielfachen abweichen (mind. 3 s)
  OBSERVE_ERROR = 1,            -- Sekunden: eine Abfahrt wird im Sekundentakt gesehen
  COUNTABLE_SHARE = 0.4,        -- Rundenzahl eindeutig, solange der mögliche Fehler unter diesem Teil der Periode bleibt
  MIN_TOLERANCE = 3,            -- Sekunden: so viel darf ein Abstand immer neben dem Vielfachen liegen
  APPROXIMATE_SECONDS = 10,     -- ab diesem möglichen Fehler ist eine Zeit nur ungefähr
  MEANINGLESS_SHARE = 1 / 2,    -- ab diesem Teil der Periode sagt sie nichts mehr
  MAX_SAMPLES = 8,
  SHARE_MAX_AGE = 2 * 86400,    -- geteilte Phasen älter als 2 Tage zählen nicht
  SHARE_MAX_FUTURE = 60,
  MAX_QUEUE = 40,              -- reicht für einen Abgleich aller Strecken an Gruppe und Gilde
  SEND_INTERVAL = 1,
}
ns.Transports = Transports

-- Bekannte Zeppelinmeister (NPC-IDs laut Wowhead Classic, Titel "Zeppelin Master"; Boote haben in Classic keinen
-- Meister): Durotar 9564 Frezza, 12136 Snurk Bucksquick; Tirisfal 3150 Hin Denburg, 9566 Zapetta; Schlingendorntal
-- 3149 Nez'raz, 12137 Squibby Overspeck. Sie werden dem nächsten gelernten Anleger zugeordnet, sobald man dort steht.
-- WoW Forever hat auch an Schiffsanlegern Meister mit Titel (Beutebucht: Grizzlowe <Schiffsmeister>, NPC-ID
-- unbekannt): sie erkennt der Titel (Teiltexte L.TRANSPORT_MASTER_TITLES; nur deDE im Spiel gesehen, der Rest ist
-- ungeprüft, Check 440.transport.state > targetTitle zeigt den echten Titel).
Transports.KNOWN_MASTERS = { [3149] = true, [3150] = true, [9564] = true, [9566] = true, [12136] = true,
  [12137] = true }

local notMasters = {}  -- NPC-IDs mit gelesenem Titel, der kein Meistertitel ist (Sitzung; spart Tooltip-Abfragen)
-- Kartentyp Zone (Enum.UIMapType, Retail und Classic); Kontinent- und Weltkarten taugen nicht als Anleger
local MAP_TYPE_ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3

-- Ist die Karte zu grob für einen Anleger (Kontinent, Welt)? Ohne lesbaren Kartentyp: nein
local function isCoarseMap(info)
  local mapType = type(info) == "table" and info.mapType or nil
  if ns.IsSecret(mapType) or type(mapType) ~= "number" then return false end
  return mapType < MAP_TYPE_ZONE
end
local queue = ns.GroupChat.NewAddonQueue(Transports.PREFIX, Transports.MAX_QUEUE, "transport")


---------------------------------------------------------------------------
-- Speicher
---------------------------------------------------------------------------
local function realmKey()
  return (ns.Database.RealmName():gsub("%s", ""))
end

function Transports.Data()
  local all = LevelTimerStatsDB.transports
  if not all then all = {}; LevelTimerStatsDB.transports = all end
  local flavor = ns.Client.Flavor()
  all[flavor] = all[flavor] or {}
  local realm = all[flavor][realmKey()]
  if not realm then
    realm = { docks = {}, routes = {}, version = Transports.DATA_VERSION }
    all[flavor][realmKey()] = realm
  end
  return realm
end

-- Zähler, der bei jeder Änderung von Anlegern oder Strecken steigt (Minimap baut ihre Pins dann neu auf)
local revision = 0
local function touch() revision = revision + 1 end
function Transports.Revision() return revision end

function Transports.IsAvailable()
  return not ns.Client.IsRetail() and ns.TransportPaths.IsAvailable()
end

function Transports.IsEnabled()
  return ns.db ~= nil and ns.db.transportTimers == true and Transports.IsAvailable()
end

-- Serverzeit (gleich für alle Spieler eines Realms), sonst die lokale Uhr
function Transports.Now()
  if GetServerTime then return GetServerTime() end
  return time()
end

function Transports.StopKey(path, index)
  return path .. ":" .. index
end

function Transports.RouteKey(path, from, to)
  return path .. ":" .. from .. ">" .. to
end

-- Pfad-ID aus einem Anlegerschlüssel
function Transports.PathOf(dockKey)
  return tonumber((dockKey:match("^(%d+):")))
end

-- Kartenname des Anlegers (Clientsprache); "?" für einen Halt, an dem man noch nie stand (geteilte Strecke)
function Transports.DockName(dockKey)
  local dock = Transports.Data().docks[dockKey]
  return dock and dock.name or "?"
end

-- "Von > Nach" einer Strecke
function Transports.RouteName(route)
  return Transports.DockName(Transports.StopKey(route.path, route.from)) .. " > "
    .. Transports.DockName(Transports.StopKey(route.path, route.to))
end

local function newRoute(path, from, to)
  return { path = path, from = from, to = to, kind = ns.TransportPaths.Kind(path), samples = {} }
end

-- Erster gemeinsamer Pfad zweier Haltelisten (StopsNear): Pfad, Index in der ersten, Index in der zweiten Liste
local function commonPath(fromStops, toStops)
  for _, to in ipairs(toStops) do
    for _, from in ipairs(fromStops) do
      if from.path == to.path and from.index ~= to.index then return to.path, from.index, to.index end
    end
  end
  return nil
end

-- Alte Daten (Schlüssel = Zonenname) umsetzen: Strecken, deren Start und Ziel Halte eines Pfads sind, behalten Proben,
-- Phase, Periode und Fahrzeit; alles andere entfällt. Anleger behalten ihre Transportmeister.
local KEPT_ROUTE_FIELDS = { "samples", "syncAt", "period", "rideTime", "sharedAt" }  -- Version 1 kennt keinen periodError

local function adoptDock(docks, key, old, name)
  if docks[key] then return end
  local npcIds = {}
  for _, id in ipairs(type(old.npcIds) == "table" and old.npcIds or {}) do npcIds[#npcIds + 1] = id end
  docks[key] = { mapID = old.mapID, x = old.x, y = old.y, name = name, npcIds = npcIds }
end

local function stopsOf(dock)
  if type(dock) ~= "table" then return {} end
  return ns.TransportPaths.StopsNear(dock.mapID, dock.x, dock.y)
end

function Transports.Migrate()
  local realm = Transports.Data()
  if realm.version == Transports.DATA_VERSION or not ns.TransportPaths.IsAvailable() then return end
  local oldDocks, oldRoutes = realm.docks, realm.routes
  realm.docks, realm.routes, realm.version = {}, {}, Transports.DATA_VERSION
  touch()
  for oldKey, old in pairs(oldRoutes) do
    local path, fromIndex, toIndex = commonPath(stopsOf(oldDocks[old.from]), stopsOf(oldDocks[old.to]))
    if path then
      local route = newRoute(path, fromIndex, toIndex)
      for _, field in ipairs(KEPT_ROUTE_FIELDS) do route[field] = old[field] end
      realm.routes[Transports.RouteKey(path, fromIndex, toIndex)] = route
      adoptDock(realm.docks, Transports.StopKey(path, fromIndex), oldDocks[old.from], old.from)
      adoptDock(realm.docks, Transports.StopKey(path, toIndex), oldDocks[old.to], old.to)
      ns.Debug("transport", "migrated route %s to path %s (%s > %s)", oldKey, path, fromIndex, toIndex)
    else
      ns.Debug("transport", "dropped old route %s: no common path", oldKey)
    end
  end
  for name, old in pairs(oldDocks) do
    local first = stopsOf(old)[1]
    if first then adoptDock(realm.docks, Transports.StopKey(first.path, first.index), old, name) end
  end
end

ns.OnLogin(function()
  if Transports.IsAvailable() then Transports.Migrate() end
end)

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------
-- { mapID, x, y, name } oder nil (unlesbar, in Instanzen, ohne Karte, Kontinentkarte: kurz nach einem Ladebild
-- liefert GetBestMapForUnit noch den Kontinent, z.B. "Östliche Königreiche" statt "Tirisfal")
function Transports.PlayerPosition()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  if ns.IsSecret(mapID) or type(mapID) ~= "number" then return nil end
  local position = C_Map.GetPlayerMapPosition(mapID, "player")
  if not position or ns.IsSecret(position) then return nil end
  local x, y = position:GetXY()
  if ns.IsSecret(x) or ns.IsSecret(y) or type(x) ~= "number" or type(y) ~= "number" then return nil end
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
  if isCoarseMap(info) then return nil end
  local name = type(info) == "table" and not ns.IsSecret(info.name) and info.name or nil
  if not name and GetZoneText then name = GetZoneText() end
  if ns.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
  return { mapID = mapID, x = x, y = y, name = name }
end

local function distance(a, b)
  if a.mapID ~= b.mapID then return math.huge end
  return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Gelernter Anleger in Reichweite der Position (nächster): Schlüssel, Anleger oder nil
function Transports.NearestDock(position)
  if not position then return nil end
  local best, bestDistance
  for key, dock in pairs(Transports.Data().docks) do
    local d = distance(position, dock)
    if d <= Transports.DOCK_RADIUS and (not bestDistance or d < bestDistance) then best, bestDistance = key, d end
  end
  return best, best and Transports.Data().docks[best]
end

-- Anleger am Halt (Position mit Feld index) anlegen oder nachführen (wandert er, steigt die Revision)
local function rememberDock(key, position)
  local docks = Transports.Data().docks
  local dock = docks[key]
  if not dock then
    dock = { npcIds = {} }
    docks[key] = dock
  end
  if dock.mapID ~= position.mapID or distance(position, dock) > Transports.DOCK_MOVED then
    dock.mapID, dock.x, dock.y = position.mapID, position.x, position.y
    touch()
  end
  dock.name = position.name
  return dock
end

---------------------------------------------------------------------------
-- Takt lernen
---------------------------------------------------------------------------
-- Fehler eines Abstands: beide Abfahrten sind nur auf OBSERVE_ERROR genau
local function gapError()
  return 2 * Transports.OBSERVE_ERROR
end

local function plausible(period)
  return period ~= nil and period >= Transports.MIN_PERIOD and period <= Transports.MAX_PERIOD
end

-- Abstände aller Abfahrtspaare, kurze zuerst: jede Verbesserung macht den nächstlängeren zählbar
local function gapsOf(samples)
  local gaps = {}
  for later = 2, #samples do
    for earlier = 1, later - 1 do
      local gap = samples[later] - samples[earlier]
      if gap >= Transports.MIN_PERIOD then table.insert(gaps, gap) end
    end
  end
  table.sort(gaps)
  return gaps
end

-- Periode aus Abfahrtszeiten (aufsteigend), mit der Vorgabe seed (möglicher Fehler seedError je Runde), sonst mit dem
-- kürzesten Abstand als einer Runde. Ein Abstand zählt nur, wenn seine Rundenzahl eindeutig ist; liegt er dann neben
-- dem Vielfachen, widerspricht er (nil). Ergebnis: Periode, Fehler je Runde, ob ein Abstand gezählt hat.
function Transports.EstimatePeriod(samples, seed, seedError)
  if #samples < 2 then return nil end
  local gaps = gapsOf(samples)
  local period, err = seed, seedError or gapError()
  if not period then period = gaps[1] end
  if not plausible(period) then return nil end
  local counted = false
  for _, gap in ipairs(gaps) do
    local cycles = math.floor(gap / period + 0.5)
    local drift = cycles * err + gapError()
    if drift <= period * Transports.COUNTABLE_SHARE then
      if cycles < 1 or math.abs(gap - cycles * period) > math.max(Transports.MIN_TOLERANCE, drift) then return nil end
      counted = true
      if gapError() / cycles <= err then period, err = gap / cycles, gapError() / cycles end
    end
  end
  if not plausible(period) then return nil end
  return period, err, counted
end

local function reverseOf(route)
  return Transports.Data().routes[Transports.RouteKey(route.path, route.to, route.from)]
end

-- Geteilte Periode ohne eigene Bestätigung. Alte Daten haben kein Kennzeichen: eine eigene braucht zwei Abfahrten.
function Transports.IsForeign(route)
  if not route.period then return false end
  return route.periodForeign == true or (route.periodError == nil and #route.samples < 2)
end

local function errorOf(route)
  return route.periodError or gapError()  -- ältere Daten: auf ganze Sekunden gerundet
end

-- Periode und möglicher Fehler je Runde: eigene (auch der Gegenrichtung, derselbe Rundkurs), dann geteilte, zuletzt
-- aus den Spieldaten (geschätztes Tempo)
local function periodOf(route)
  local reverse = reverseOf(route)
  local foreign
  for _, candidate in ipairs({ route, reverse }) do  -- ohne Gegenrichtung endet die Liste nach route
    if candidate.period then
      if not Transports.IsForeign(candidate) then return candidate.period, errorOf(candidate) end
      foreign = foreign or candidate
    end
  end
  if foreign then return foreign.period, errorOf(foreign) end
  local estimate = ns.TransportPaths.Period(route)
  if estimate then return estimate, estimate * Transports.PERIOD_TOLERANCE end
end

-- Phase (Serverzeit einer Abfahrt): eigene, sonst aus der Gegenrichtung über Fahrzeit und Liegezeit
local function phaseOf(route)
  if route.syncAt then return route.syncAt end
  local reverse = reverseOf(route)
  if not (reverse and reverse.syncAt) then return nil end
  local travel, wait = ns.TransportPaths.Travel(reverse), ns.TransportPaths.WaitAtDestination(reverse)
  if not (travel and wait) then return nil end
  return reverse.syncAt + travel + wait
end

-- Fahrzeit: aus den Spieldaten (genau, auch über ein Ladebild), sonst die gemessene
local function travelOf(route)
  return ns.TransportPaths.Travel(route) or route.rideTime
end

-- Vorhersage-Güte ins Log: so weit lag die beobachtete Abfahrt neben der vorhergesagten (Sekunden, + = später)
local function logPrediction(route, departedAt)
  local seconds, period = Transports.SecondsToDeparture(route, departedAt), (periodOf(route))
  if not (seconds and period) then
    ns.Debug("transport", "no prediction for %s before this departure", Transports.RouteKey(route.path, route.from, route.to))
    return
  end
  local predicted = departedAt + (seconds > period / 2 and seconds - period or seconds)
  ns.Debug("transport", "predicted departure %s, observed %s, diff %s for %s", predicted, departedAt, departedAt - predicted,
    Transports.RouteKey(route.path, route.from, route.to))
end

local function forgetPeriod(route)
  route.period, route.periodError, route.periodForeign, route.periodAt = nil, nil, nil, nil
end

-- Periode aus den Abfahrten übernehmen; gibt die benutzte Schätzung aus den Spieldaten zurück
local function adoptPeriod(route, foreign)
  -- Eine geteilte Periode fällt beim ersten eigenen Widerspruch
  if foreign and #route.samples > 1 and not Transports.EstimatePeriod(route.samples, route.period, errorOf(route)) then
    forgetPeriod(route)
    foreign = false
  end
  local seed, seedError, estimate = route.period
  if seed then
    seedError = errorOf(route)
  else
    estimate = ns.TransportPaths.Period(route)
    seed, seedError = estimate, estimate and estimate * Transports.PERIOD_TOLERANCE
  end
  local period, err, counted = Transports.EstimatePeriod(route.samples, seed, seedError)
  if not period and #route.samples > 2 then
    route.samples = { route.samples[#route.samples] }
    forgetPeriod(route)
  elseif counted then
    route.period, route.periodError, route.periodForeign, route.periodAt = period, err, nil, nil
  elseif foreign then
    route.periodForeign = true
  end
  return estimate
end

-- Eine beobachtete Abfahrt (Serverzeit) einer Strecke verbuchen; from/to = Position mit Feld index (Halt auf dem Pfad)
function Transports.Record(path, from, to, departedAt, arrivedAt)
  if not ns.TransportPaths.IsValid(path, from.index, to.index) then return nil end
  local data = Transports.Data()
  rememberDock(Transports.StopKey(path, from.index), from)
  rememberDock(Transports.StopKey(path, to.index), to)
  local key = Transports.RouteKey(path, from.index, to.index)
  local route = data.routes[key]
  if not route then
    route = newRoute(path, from.index, to.index)
    data.routes[key] = route
  end
  -- Gegenrichtung anlegen, damit ihre Phase aus den Spieldaten angezeigt wird
  if not reverseOf(route) then data.routes[Transports.RouteKey(path, to.index, from.index)] = newRoute(path, to.index, from.index) end
  logPrediction(route, departedAt)
  local foreign = Transports.IsForeign(route)
  route.periodForeign = foreign or nil
  -- Abfahrten, die kein Vielfaches ergeben, ersetzen die alte Liste (Neustart des Servers, Fahrplanwechsel)
  table.insert(route.samples, departedAt)
  table.sort(route.samples)
  while #route.samples > Transports.MAX_SAMPLES do table.remove(route.samples, 1) end
  -- Gemessene Fahrzeit zuerst: aus ihr schätzen die Spieldaten die Periode, die dann weit auseinanderliegende
  -- Abfahrten zählbar macht (ohne Schätzung bräuchte es zwei Fahrten binnen MAX_PERIOD)
  if arrivedAt and arrivedAt > departedAt then route.rideTime = arrivedAt - departedAt end
  local estimate = adoptPeriod(route, foreign)
  route.syncAt, route.sharedAt = departedAt, nil
  ns.Debug("transport", "learned %s: departure %s, samples %s, period %s (estimate %s), ride time %s", key,
    departedAt, #route.samples, route.period or "unknown", estimate or "none", route.rideTime or "unknown")
  touch()
  Transports.Share(route)
  return route
end

---------------------------------------------------------------------------
-- Vorhersage
---------------------------------------------------------------------------
-- Nächstes Ereignis offset Sekunden nach einer Abfahrt: Sekunden bis dahin und ob nur ungefähr; nil = unbekannt
-- (keine Phase, keine Periode oder der mögliche Fehler ist zu groß)
local function nextAfter(route, now, offset)
  local period, err = periodOf(route)
  local syncAt = phaseOf(route)
  if not (syncAt and period and offset) then return nil end
  local first = syncAt + offset
  local cycles = math.max(0, math.ceil((now - first) / period))
  local uncertainty = (cycles + offset / period) * err + Transports.OBSERVE_ERROR
  if uncertainty >= period * Transports.MEANINGLESS_SHARE then return nil end
  return first + cycles * period - now, uncertainty > Transports.APPROXIMATE_SECONDS
end

-- Sekunden bis zur nächsten Abfahrt der Strecke, ungefähr?; nil = unbekannt
function Transports.SecondsToDeparture(route, now)
  return nextAfter(route, now or Transports.Now(), 0)
end

-- Sekunden bis zur Ankunft des nächsten Transports am Zielanleger (nur mit gelernter Fahrzeit), ungefähr?
function Transports.SecondsToArrival(route, now)
  return nextAfter(route, now or Transports.Now(), travelOf(route))
end
-- Zeilen für einen Anleger (Schlüssel): { { route, kind = "departs"|"arrives"|"unknown", seconds, approximate } ... }
function Transports.LinesFor(dockKey, now)
  local lines = {}
  for key, route in pairs(Transports.Data().routes) do
    if Transports.StopKey(route.path, route.from) == dockKey then
      local seconds, approximate = Transports.SecondsToDeparture(route, now)
      -- Gegenrichtung ohne eigene Messung (bei Record angelegt) nur zeigen, wenn die Spieldaten eine Zeit liefern
      if seconds or #route.samples > 0 or route.syncAt then
        table.insert(lines, { key = key, route = route, kind = seconds and "departs" or "unknown", seconds = seconds,
          approximate = approximate })
      end
    elseif Transports.StopKey(route.path, route.to) == dockKey then
      local seconds, approximate = Transports.SecondsToArrival(route, now)
      if seconds then
        table.insert(lines, { key = key, route = route, kind = "arrives", seconds = seconds, approximate = approximate })
      end
    end
  end
  table.sort(lines, function(a, b) return a.key < b.key end)
  return lines
end

-- Pfade, für die irgendeine Strecke eine bekannte nächste Abfahrt hat: { [Pfad] = true }
function Transports.CountdownPaths()
  local found = {}
  for _, route in pairs(Transports.Data().routes) do
    if not found[route.path] and Transports.SecondsToDeparture(route) then found[route.path] = true end
  end
  return found
end

-- Anleger, an dem der Transportmeister mit dieser NPC-ID steht (oder nil)
function Transports.DockOfNpc(npcId)
  for name, dock in pairs(Transports.Data().docks) do
    for _, id in ipairs(dock.npcIds or {}) do
      if id == npcId then return name end
    end
  end
  return nil
end

-- Titelzeile einer Einheit (zweite Tooltip-Zeile) oder nil. Nur mit C_TooltipInfo (Retail/Forever); in Era haben
-- Schiffe keine Meister und die Zeppelinmeister stehen in KNOWN_MASTERS.
function Transports.UnitTitle(unit)
  if type(unit) ~= "string" or not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
  if not ok or ns.IsSecret(data) or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local line = data.lines[2]
  local text = type(line) == "table" and line.leftText or nil
  if ns.IsSecret(text) or type(text) ~= "string" then return nil end
  return text
end

-- Ist das der Titel eines Schiffs- oder Zeppelinmeisters? Teiltexte ohne Groß-/Kleinschreibung (auch "-meisterin")
function Transports.IsMasterTitle(title)
  if type(title) ~= "string" then return false end
  title = title:lower()
  for part in ns.L.TRANSPORT_MASTER_TITLES:gmatch("[^|]+") do
    if title:find(part:lower(), 1, true) then return true end
  end
  return false
end

-- Anleger eines Transportmeisters: gemerkt, sonst bei einem bekannten Meister (NPC-ID oder Titel der Einheit) der
-- Anleger, an dem man steht
function Transports.DockOfMaster(npcId, unit)
  local dockName = Transports.DockOfNpc(npcId)
  if dockName or notMasters[npcId] then return dockName end
  local name, dock = Transports.NearestDock(Transports.PlayerPosition())
  if not name then return nil end
  if not Transports.KNOWN_MASTERS[npcId] then
    local title = Transports.UnitTitle(unit)
    if not Transports.IsMasterTitle(title) then
      if title then notMasters[npcId] = true end
      return nil
    end
  end
  table.insert(dock.npcIds, npcId)
  ns.Debug("transport", "known master npc %s assigned to dock %s", npcId, name)
  return name
end

function Transports.HasMasters()
  for _, dock in pairs(Transports.Data().docks) do
    if #(dock.npcIds or {}) > 0 then return true end
  end
  return false
end

-- NPC-ID aus einer Kreatur-GUID ("Creature-0-realm-instance-zone-npcId-spawn", 6. Feld)
function Transports.NpcId(guid)
  if ns.IsSecret(guid) or type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end

-- /lt transport master: das Ziel als Transportmeister des nächsten Anlegers merken
function Transports.MarkMaster(unit)
  local npcId = Transports.NpcId(UnitGUID(unit or "target"))
  if not npcId then return false, "no-npc" end
  local key, dock = Transports.NearestDock(Transports.PlayerPosition())
  if not key then return false, "no-dock" end
  for _, id in ipairs(dock.npcIds) do
    if id == npcId then return true, Transports.DockName(key) end
  end
  table.insert(dock.npcIds, npcId)
  ns.Debug("transport", "master npc %s marked at dock %s", npcId, key)
  return true, Transports.DockName(key)
end

---------------------------------------------------------------------------
-- Fahrt beobachten
---------------------------------------------------------------------------
local standing   -- Stehposition { mapID, x, y, name, since, stops }
local ride       -- { from = Stehposition, departedAt, startedAt, leftAt, still, moving }

function Transports.Ride() return ride end

local function cannotObserve()
  local taxi = UnitOnTaxi and UnitOnTaxi("player")
  local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
  local instance = IsInInstance and IsInInstance()
  if ns.IsSecret(taxi) or ns.IsSecret(dead) or ns.IsSecret(instance) then return true end
  return taxi == true or dead == true or instance == true
end

-- Position mit den Halten in ihrer Reichweite (stops) und dem Zeitpunkt, seit dem man dort steht
local function standAt(position)
  return { mapID = position.mapID, x = position.x, y = position.y, name = position.name, since = GetTime(),
    stops = ns.TransportPaths.StopsNear(position.mapID, position.x, position.y) }
end

-- Position als Halt eines Pfads (Feld index) für Record
local function atStop(position, index)
  return setmetatable({ index = index }, { __index = position })
end

-- Ziel dieser Position? Ein anderer Halt desselben Pfads wie der Start, frühestens SAME_MAP_MIN_RIDE Sekunden nach
-- der Abfahrt. Gibt Pfad, Start-Index, Ziel-Index zurück.
local function destination(spot, elapsed)
  if elapsed < Transports.SAME_MAP_MIN_RIDE then return nil end
  spot.stops = spot.stops or ns.TransportPaths.StopsNear(spot.mapID, spot.x, spot.y)
  return commonPath(ride.from.stops, spot.stops)
end

-- arrivedAt = Serverzeit des Anlegens am Ziel oder nil (unbekannt, dann keine Fahrzeit)
local function finishRide(spot, arrivedAt, path, fromIndex, toIndex)
  local current = ride
  ride = nil
  ns.Debug("transport", "arrival at %s (path %s stop %s), docked at server time %s", spot.name, path, toIndex,
    arrivedAt or "unknown")
  Transports.Record(path, atStop(current.from, fromIndex), atStop(spot, toIndex), current.departedAt, arrivedAt)
end

-- Ankunft: Spieler steht, Position bleibt STAND_MIN_SECONDS ruhig (Transport hat angelegt) an einem Halt des Pfads. So
-- zählt die Fahrzeit von Anleger zu Anleger und nicht bis zum Ladebild (danach fliegt der Zeppelin noch eine Weile).
-- Läuft der Spieler vorher los, gilt der letzte ruhige Punkt am Ziel, sonst die aktuelle Position ohne Ankunftszeit.
local function observeRide(position, moving)
  local elapsed = GetTime() - ride.startedAt
  if elapsed > Transports.MAX_RIDE_SECONDS then
    ns.Debug("transport", "ride from %s dropped: too long", ride.from.name)
    ride = nil
    return
  end
  if not position then return end
  -- Zeigt im Log, ob IsPlayerMoving auf dem fahrenden Transport true liefert (Check 222)
  if moving ~= ride.moving then
    ride.moving = moving
    ns.Debug("transport", "ride from %s: player moving %s on %s", ride.from.name, moving, position.name)
  end
  local still = ride.still
  if moving then
    if still then
      local path, fromIndex, toIndex = destination(still, elapsed)
      if path then return finishRide(still, still.at, path, fromIndex, toIndex) end
    end
    local path, fromIndex, toIndex = destination(position, elapsed)
    if path then finishRide(position, nil, path, fromIndex, toIndex) end
    return
  end
  if not still or distance(position, still) > Transports.DEPART_DISTANCE then
    ride.still = standAt(position)
    ride.still.at = Transports.Now()
  elseif GetTime() - still.since >= Transports.STAND_MIN_SECONDS then
    local path, fromIndex, toIndex = destination(still, elapsed)
    if path then finishRide(still, still.at, path, fromIndex, toIndex) end
  end
end

local function observe()
  if not Transports.IsEnabled() then standing, ride = nil, nil return end
  if cannotObserve() then
    if ride then ns.Debug("transport", "ride from %s dropped: taxi, dead or instance", ride.from.name) end
    standing, ride = nil, nil
    return
  end
  local position = Transports.PlayerPosition()
  local moving = IsPlayerMoving and IsPlayerMoving() == true
  if ride then observeRide(position, moving) return end
  if not position then return end
  if moving then standing = nil return end
  if not standing or standing.mapID ~= position.mapID then
    standing = standAt(position)
    return
  end
  local step = distance(position, standing)
  local settled = GetTime() - standing.since >= Transports.STAND_MIN_SECONDS
  -- Großer Sprung oder Bewegung vor der Ruhezeit (Transport legt noch an): neue Stehposition statt Abfahrt
  if step > Transports.DEPART_MAX_STEP or (step > Transports.DEPART_DISTANCE and not settled) then
    ns.Debug("transport", "no departure at %s: moved %s while standing %s s", position.name, step,
      GetTime() - standing.since)
    standing = standAt(position)
  elseif step > Transports.DEPART_DISTANCE then
    if #standing.stops == 0 then
      -- Kein Halt in Reichweite (Reittier, Aufzug, Fahrstuhl): keine Abfahrt
      standing = standAt(position)
      return
    end
    ride = { from = standing, departedAt = Transports.Now() - 1, startedAt = GetTime() }
    ns.Debug("transport", "departure from %s at %.3f,%.3f (server time %s)", standing.name, standing.x, standing.y,
      ride.departedAt)
    standing = nil
  end
end

ns.Every(1, observe, Transports.IsEnabled)

ns.RegisterEvent("PLAYER_LEAVING_WORLD", function()
  if ride and not ride.leftAt then
    ride.leftAt = GetTime()
    ns.Debug("transport", "loading screen during ride from %s", ride.from.name)
  end
  standing = nil
end)

---------------------------------------------------------------------------
-- Teilen
---------------------------------------------------------------------------
local enqueue, flush = queue.Push, queue.Flush

-- Nachricht "Q:<Pfad>:<von>:<nach>:<Serverzeit>:<Periode oder 0>" (Halt-Indizes, sprachfrei)
local function messageFor(route)
  if not (route.syncAt and route.path) then return nil end
  -- Ganze Sekunden: ältere Versionen lesen nur dieses Format
  local period = math.floor((route.period or 0) + 0.5)
  return string.format("Q:%d:%d:%d:%d:%d", route.path, route.from, route.to, route.syncAt, period)
end

local function shareEnabled()
  return ns.db ~= nil and ns.db.transportShare == true and Transports.IsEnabled()
end

function Transports.Share(route)
  if not shareEnabled() then return false end
  local message = messageFor(route)
  if not message then return false end
  local party, guild = ns.GroupChat.PartyChannel(), ns.GroupChat.GuildChannel()
  if party then enqueue(message, party) end
  if guild then enqueue(message, guild) end
  return true
end

-- Alle frischen Phasen an einen Kanal; gibt die Zahl der Nachrichten zurück
function Transports.ShareAll(chatType)
  if not (chatType and shareEnabled()) then return 0 end
  local oldest, count = Transports.Now() - Transports.SHARE_MAX_AGE, 0
  for _, route in pairs(Transports.Data().routes) do
    local message = route.syncAt and route.syncAt >= oldest and messageFor(route)
    if message then
      enqueue(message, chatType)
      count = count + 1
    end
  end
  ns.Debug("transport", "sync %s phases to %s", count, chatType)
  return count
end


-- Fremde Phase prüfen und übernehmen. Gibt true zurück, wenn die Strecke geändert wurde. Neue Strecken nur für Pfade
-- und Halte der Spieldaten: Fremde sollen die SavedVariables nicht aufblähen.
function Transports.Receive(body)
  local pathText, fromText, toText, syncText, periodText = body:match("^(%d+):(%d+):(%d+):(%d+):(%d+)$")
  if not pathText then return false end
  local path, from, to = tonumber(pathText), tonumber(fromText), tonumber(toText)
  if not ns.TransportPaths.IsValid(path, from, to) then return false end
  local syncAt, period = tonumber(syncText), tonumber(periodText)
  local now = Transports.Now()
  if syncAt > now + Transports.SHARE_MAX_FUTURE or syncAt < now - Transports.SHARE_MAX_AGE then return false end
  if period ~= 0 and (period < Transports.MIN_PERIOD or period > Transports.MAX_PERIOD) then return false end
  local data = Transports.Data()
  local key = Transports.RouteKey(path, from, to)
  local route = data.routes[key]
  if not route then
    route = newRoute(path, from, to)
    data.routes[key] = route
  end
  -- Eine eigene Periode bleibt; eine fremde füllt die Lücke oder ersetzt eine ältere fremde
  local newPeriod = period ~= 0
    and (not route.period or Transports.IsForeign(route) and syncAt > (route.periodAt or 0) and period ~= route.period)
  if newPeriod then
    route.period, route.periodError, route.periodForeign, route.periodAt = period, gapError(), true, syncAt
    touch()
    ns.Debug("transport", "shared period for %s: %s", key, period)
  end
  if route.syncAt and route.syncAt >= syncAt then return newPeriod end
  -- Eine eigene, frische Messung (sharedAt = nil) bleibt: sonst könnte jedes Gruppen- oder Gildenmitglied den Timer
  -- verstellen, und der falsche Wert ginge über ShareAll weiter
  if route.syncAt and not route.sharedAt and route.syncAt >= now - Transports.SHARE_MAX_AGE then return newPeriod end
  route.syncAt, route.sharedAt = syncAt, now
  touch()
  ns.Debug("transport", "shared phase for %s: %s, period %s", key, syncAt, route.period or "unknown")
  return true
end

-- Nur Gruppen- und Gildenkanäle; Flüstern von Fremden darf keine Phasen überschreiben
local SHARE_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true, GUILD = true }

ns.RegisterEvent("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
  if ns.IsSecret(prefix) or ns.IsSecret(text) or ns.IsSecret(sender) or ns.IsSecret(channel) then return end
  if not SHARE_CHANNELS[channel] then return end
  if prefix ~= Transports.PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
  if not shareEnabled() or ns.GroupChat.IsOwnSender(sender) then return end
  local kind, body = text:match("^(%u):(.*)$")
  if kind == "Q" then Transports.Receive(body) end
end)

-- Gruppengröße beim letzten Abgleich: nur wenn sie wächst, wird erneut gesendet
local groupSize = 0
local function currentGroupSize()
  return GetNumGroupMembers and GetNumGroupMembers() or 0
end

ns.GroupChat.RegisterPrefix(Transports.PREFIX, shareEnabled)

ns.OnLogin(function()
  groupSize = currentGroupSize()
  Transports.ShareAll(ns.GroupChat.PartyChannel())
  Transports.ShareAll(ns.GroupChat.GuildChannel())
end)

ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
  local size = currentGroupSize()
  if ns.IsSecret(size) or type(size) ~= "number" then return end
  local grew = size > groupSize
  groupSize = size
  if grew then Transports.ShareAll(ns.GroupChat.PartyChannel()) end
end)
ns.Every(Transports.SEND_INTERVAL, flush, function() return ns.db ~= nil and ns.db.transportShare == true end)

---------------------------------------------------------------------------
-- Einstellungen
---------------------------------------------------------------------------
ns.Database.RegisterDefaults({
  settings = {
    transportTimers = false,     -- Hauptschalter (nicht in Retail)
    transportMinimap = true,     -- Anleger-Symbole mit Countdown auf der Minimap
    transportNameplate = true,   -- Text über dem Transportmeister (befreundete NPC-Namensplaketten nötig)
    transportTooltip = true,     -- Zeile im Tooltip des Transportmeisters
    transportShare = true,       -- Phasen mit Gruppe und Gilde teilen
  },
})
