-- Klassen-Sets: Daten (Data/ClassSets.lua) und Engine sind getrennt. Ein Set ist
-- { class (nil = alle Klassen), rules = { Alarm-Regeln }, cooldowns = { Rang-Listen }, auraBar = { buffs, debuffs },
--   stackAuras = { Definitionen } }. ForPlayer(Feld) liefert die Einträge aller Sets der Klasse des Spielers (und der Sets
-- ohne Klasse) in Registrierreihenfolge; geht schon beim Laden (UnitClass ist da bereit).
-- Hat ein anderes Addon die Klasse des Spielers angemeldet (CooldownTimeCore.ClaimClass), liefert ForPlayer nichts:
-- das Klassen-Addon zeigt sie. Gespeicherte Daten und eigene Einträge des Spielers bleiben unberührt.
CooldownTimeCore.Define("Core/ClassSets", function(_, ns)

local ClassSets = {}
ns.ClassSets = ClassSets

local sets = {}
local cache = {}

-- Name des Addons, das die Klasse des Spielers für sich angemeldet hat, wenn es nicht dieses ist (sonst nil)
function ClassSets.ClaimedBy()
  local owner = CooldownTimeCore.ClassOwner((select(2, UnitClass("player"))))
  if owner and owner ~= ns.DISPLAY_NAME then return owner end
end

-- Ein reines Klassen-Addon (opts.class) bleibt für andere Klassen still; Cooldown Time zeigt nichts, wenn die Klasse
-- woanders angezeigt wird
function ClassSets.Active()
  local class = select(2, UnitClass("player"))
  return not ClassSets.ClaimedBy() and (ns.CT_OPTS.class == nil or ns.CT_OPTS.class == class)
end

function ClassSets.Register(set)
  sets[#sets + 1] = set
  cache = {}
end

-- Einträge des Feldes (bei auraBar zusätzlich sub = "buffs" | "debuffs"); die Liste ist zwischengespeichert, nicht ändern
function ClassSets.ForPlayer(field, sub)
  local key = field .. "/" .. (sub or "")
  if cache[key] then return cache[key] end
  local class = select(2, UnitClass("player"))
  local list = {}
  for _, set in ipairs(ClassSets.Active() and sets or {}) do
    local items = (set.class == nil or set.class == class) and set[field]
    if items and sub then items = items[sub] end
    for _, item in ipairs(items or {}) do list[#list + 1] = item end
  end
  cache[key] = list
  return list
end
end)
