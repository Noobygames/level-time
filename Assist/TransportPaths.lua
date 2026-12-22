-- Schiffs- und Zeppelin-Rundkurse aus den Spieldaten (Roadmap 459; Assist/TransportData/<flavor>.lua, generiert von
-- tools/flights aus TaxiPathNode): Halte mit Weltposition, Liegezeit (in Era/TBC/Forever 60 s) und Yards bis zum
-- nächsten Halt. Die Halte sind die einzigen gültigen Anleger (LT-806): Assist/TransportTimes.lua lernt eine Strecke nur
-- von einem Halt zu einem anderen Halt desselben Pfads, Schlüssel "Pfad:Halt-Index". Daraus wird ein ganzer Fahrplan:
--   Halt     StopsNear(Karte, x, y): Kartenposition -> Weltposition über Lib/MapCoords.lua (Client-API, sonst erzeugte
--            Kartenbereiche) -> alle Halte innerhalb MATCH_YARDS ({ path, index }). Die Achsen der Weltposition werden
--            in beiden Reihenfolgen geprüft (ungeprüft, welche der Client liefert).
--   Art      Kind(Pfad): "zeppelin" für die geprüften Zeppelin-Pfade (ZEPPELIN_PATHS), sonst "boat".
--   Tempo    liegt beim Server, steht nicht in den Daten: Yards je Sekunde aus jeder Strecke mit gelernter Periode
--            (Rundkurs-Yards / (Periode - Liegezeiten)), sonst aus der gemessenen Fahrzeit Halt zu Halt
--            (Yards der Strecke / Fahrzeit), Median über alle Strecken des Realms.
--   Ergebnis Periode jeder Strecke, Fahrzeit Start -> Ziel und Liegezeit am Ziel (für die Phase der Gegenrichtung).
--            Ohne Tempo: nil, dann bleibt es beim Lernen.
local _, ns = ...

local TransportPaths = {}
ns.TransportPaths = TransportPaths

TransportPaths.MATCH_YARDS = 150   -- Abstand Stehplatz an Deck <-> Haltepunkt des Pfads

-- Geprüfte Zeppelin-Pfade (TaxiPath-IDs, in Forever, Era und Jubiläum gleich): 285 Schlingendorntal <> Durotar,
-- 301 Schlingendorntal <> Tirisfal, 302 Durotar <> Tirisfal. Alles andere sind Schiffe.
local ZEPPELIN_PATHS = { [285] = true, [301] = true, [302] = true }

local function paths()
  return ns.TransportData and ns.TransportData.paths
end

function TransportPaths.IsAvailable()
  return paths() ~= nil
end

function TransportPaths.Stops(pathID)
  local all = paths()
  return all and all[pathID] or nil
end

function TransportPaths.Kind(pathID)
  return ZEPPELIN_PATHS[pathID] and "zeppelin" or "boat"
end

-- Gibt es den Pfad, und sind from/to zwei verschiedene Halte darauf?
function TransportPaths.IsValid(pathID, from, to)
  local stops = TransportPaths.Stops(pathID)
  return stops ~= nil and from ~= to and stops[from] ~= nil and stops[to] ~= nil
end

local function nearStop(world, stop)
  if stop.continent ~= world.continent then return false end
  local limit = TransportPaths.MATCH_YARDS ^ 2
  return (stop.x - world.x) ^ 2 + (stop.y - world.y) ^ 2 <= limit
    or (stop.x - world.y) ^ 2 + (stop.y - world.x) ^ 2 <= limit
end

-- Alle Halte in Reichweite einer Kartenposition: { { path, index } ... }, nach Pfad und Index sortiert (leer = kein
-- Anleger). Mehrere Treffer gibt es, wo Pfade denselben Halt teilen.
function TransportPaths.StopsNear(mapID, x, y)
  local list, all = {}, paths()
  if not all then return list end
  local continent, worldX, worldY = ns.MapCoords.MapToWorld(mapID, x, y)
  if not continent then return list end
  local world = { continent = continent, x = worldX, y = worldY }
  for id, stops in pairs(all) do
    for index, stop in ipairs(stops) do
      if nearStop(world, stop) then list[#list + 1] = { path = id, index = index } end
    end
  end
  table.sort(list, function(a, b) return a.path < b.path or (a.path == b.path and a.index < b.index) end)
  return list
end

-- Der erste Halt in Reichweite: Pfad, Index (oder nil)
function TransportPaths.StopNear(mapID, x, y)
  local first = TransportPaths.StopsNear(mapID, x, y)[1]
  if first then return first.path, first.index end
  return nil
end

-- Rundkurs einer Strecke: { id, stops, from = Index, to = Index } oder nil
function TransportPaths.Match(route)
  local stops = route.path and TransportPaths.Stops(route.path)
  if not (stops and stops[route.from] and stops[route.to]) then return nil end
  return { id = route.path, stops = stops, from = route.from, to = route.to }
end

-- Yards und Liegezeiten des ganzen Rundkurses
local function loop(stops)
  local yards, waits = 0, 0
  for _, stop in ipairs(stops) do yards, waits = yards + stop.next, waits + stop.wait end
  return yards, waits
end

-- Yards von Halt a bis Halt b und die Liegezeiten der Halte dazwischen
local function between(stops, a, b)
  local yards, waits, index = 0, 0, a
  repeat
    yards = yards + stops[index].next
    index = index % #stops + 1
    if index ~= b then waits = waits + stops[index].wait end
  until index == b
  return yards, waits
end

local function median(values)
  if #values == 0 then return nil end
  table.sort(values)
  local middle = (#values + 1) / 2
  return (values[math.floor(middle)] + values[math.ceil(middle)]) / 2
end

-- Tempo (Yards je Sekunde) aus allen Strecken mit gelernter Periode (ganzer Rundkurs) oder gemessener Fahrzeit
-- (Anleger zu Anleger, Roadmap 482) oder nil
local function speedsOf(withForeign)
  local speeds = {}
  for _, route in pairs(ns.Transports.Data().routes) do
    local period = (withForeign or not ns.Transports.IsForeign(route)) and route.period or nil
    local match = (period or route.rideTime) and TransportPaths.Match(route)
    if match then
      local seconds, yards, waits = period, loop(match.stops)
      if not seconds then
        seconds = route.rideTime
        yards, waits = between(match.stops, match.from, match.to)
      end
      if seconds > waits then speeds[#speeds + 1] = yards / (seconds - waits) end
    end
  end
  return speeds
end

function TransportPaths.Speed()
  -- Geteilte Perioden nur, wenn es nichts Eigenes gibt
  return median(speedsOf(false)) or median(speedsOf(true))
end

-- Periode der Strecke aus Rundkurs und Tempo (Sekunden) oder nil
function TransportPaths.Period(route)
  local match, speed = TransportPaths.Match(route), TransportPaths.Speed()
  if not (match and speed) then return nil end
  local yards, waits = loop(match.stops)
  return waits + yards / speed
end

-- Fahrzeit von der Abfahrt am Start bis zur Ankunft am Ziel (Sekunden) oder nil
function TransportPaths.Travel(route)
  local match, speed = TransportPaths.Match(route), TransportPaths.Speed()
  if not (match and speed) then return nil end
  local yards, waits = between(match.stops, match.from, match.to)
  return waits + yards / speed
end

-- Liegezeit am Ziel der Strecke (Sekunden) oder nil
function TransportPaths.WaitAtDestination(route)
  local match = TransportPaths.Match(route)
  return match and match.stops[match.to].wait or nil
end

-- Für den Debug-Check: je Strecke Pfad, Halte-Indizes, Periode und Fahrzeit
function TransportPaths.Summary()
  local routes = {}
  for key, route in pairs(ns.Transports.Data().routes) do
    routes[key] = { path = route.path, from = route.from, to = route.to,
      period = TransportPaths.Period(route), travel = TransportPaths.Travel(route) }
  end
  return { build = ns.TransportData and ns.TransportData.build, speed = TransportPaths.Speed(), routes = routes,
    worldApi = type(C_Map and C_Map.GetWorldPosFromMapPos) }
end
