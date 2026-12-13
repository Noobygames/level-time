-- Anzeigebedingungen (LT-734): je Eintrag ein Schlüssel, z.B. "alert:<Regel-Id>", "stack:<Regel-Id>", "bar:cooldowns",
-- "bar:auras"; ns.db.showWhen[Schlüssel] = { combat = true, group = true, raid = true, dungeon = true, battleground = true,
-- arena = true }, nur gesetzte Felder. Modell: "combat" ist ein eigener Schalter (muss zutreffen, mit allem kombinierbar);
-- die Orte (group, raid, dungeon, battleground, arena) sind eine Menge: trifft einer der gewählten zu, gilt die Bedingung,
-- ist keiner gewählt, gilt sie überall. Ohne Eintrag wird immer gezeigt.
-- Der Stand (Kampf, Ort) wird nur bei Ereignissen gelesen und zwischengespeichert; Met() liest nur diesen Stand und die
-- Datenbank, ist also auch bei geheimen Werten und im Kampf gefahrlos. Wer versteckt, ändert nur die Deckkraft eigener
-- Rahmen (Conditions.Apply), nie Show/Hide: Blizzards Aura-Container hören nur, solange sie gezeigt sind.
CooldownTimeCore.Define("Core/Conditions", function(_, ns)

local Conditions = {}
ns.Conditions = Conditions

-- Orte in Anzeigereihenfolge; Texte CT_WHEN_<SCHLÜSSEL in Großbuchstaben>
Conditions.PLACES = { "group", "raid", "dungeon", "battleground", "arena" }
Conditions.COMBAT = "combat"
local INSTANCE_PLACE = { raid = "raid", party = "dungeon", pvp = "battleground", arena = "arena" }  -- IsInInstance-Art -> Ort

local inCombat = false
local places = {}  -- aktueller Stand: [Ort] = true
local listeners = {}
local alphas = setmetatable({}, { __mode = "k" })  -- [Rahmen] = zuletzt gesetzte Deckkraft

local function readPlaces()
  local current = {}
  current.group = IsInGroup and IsInGroup() or false
  local inInstance, instanceType = false, nil
  if IsInInstance then inInstance, instanceType = IsInInstance() end
  local place = inInstance and INSTANCE_PLACE[instanceType]
  if place then current[place] = true end
  return current
end

local function samePlaces(a, b)
  for _, place in ipairs(Conditions.PLACES) do
    if (a[place] or false) ~= (b[place] or false) then return false end
  end
  return true
end

-- Wer die Anzeige nach dem Stand richtet, meldet sich hier an (Aufruf bei jeder Änderung des Stands)
function Conditions.OnChange(fn)
  listeners[#listeners + 1] = fn
end

local function notify()
  for _, fn in ipairs(listeners) do ns.SafeCall(fn) end
end

local function updatePlaces()
  local current = readPlaces()
  if samePlaces(current, places) then return end
  places = current
  notify()
end

local function setCombat(value)
  if inCombat == value then return end
  inCombat = value
  notify()
end

function Conditions.Get(key, field)
  local condition = ns.db and ns.db.showWhen[key]
  return condition ~= nil and condition[field] == true
end

function Conditions.Set(key, field, value)
  ns.SetBatch(function(db)
    local condition = db.showWhen[key] or {}
    condition[field] = value and true or nil
    db.showWhen[key] = next(condition) and condition or nil
  end)
end

-- Gilt die Bedingung des Eintrags gerade? (ohne Bedingung: immer)
function Conditions.Met(key)
  local condition = ns.db and ns.db.showWhen[key]
  if not condition then return true end
  if condition.combat and not inCombat then return false end
  local chosen = false
  for _, place in ipairs(Conditions.PLACES) do
    if condition[place] then
      chosen = true
      if places[place] then return true end
    end
  end
  return not chosen
end

-- Rahmen nach der Bedingung sichtbar (Deckkraft 1) oder durchsichtig (0); nur bei Änderung, geschützt (pcall)
function Conditions.Apply(frame, key, forceShown)
  local alpha = (forceShown or Conditions.Met(key)) and 1 or 0
  if alphas[frame] == alpha then return end
  if pcall(frame.SetAlpha, frame, alpha) then alphas[frame] = alpha end
end

-- Stand für Tests
function Conditions.State()
  return { combat = inCombat, places = places }
end

ns.OnLogin(function()
  inCombat = UnitAffectingCombat and UnitAffectingCombat("player") or false
  places = readPlaces()
  notify()
end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function() setCombat(true) end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() setCombat(false) end)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", updatePlaces)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", updatePlaces)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", updatePlaces)
end)
