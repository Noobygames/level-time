-- Gemeinsames Bedienelement der Anzeigebedingungen (Core/Conditions.lua) für jede Seite der Einstellungen: "Nur im Kampf"
-- und die Orte (Gruppe, Raid, Dungeon, Schlachtfeld, Arena). builder = Baustein von OptionsPages (bindet die Datenbank von
-- Cooldown Time); keyOf() liefert den Schlüssel des Eintrags (bei Auswahllisten der gewählte), nil = nichts gewählt.
CooldownTimeCore.Define("UI/ConditionOptions", function(_, ns)
local Conditions = ns.Conditions

local ConditionOptions = {}
ns.ConditionOptions = ConditionOptions

local function toggle(field, keyOf, enabled)
  local function active(db) return keyOf() ~= nil and (enabled == nil or enabled(db)) end
  return {
    label = "CT_WHEN_" .. field:upper(), enabled = active,
    get = function() return keyOf() ~= nil and Conditions.Get(keyOf(), field) end,
    set = function(checked) Conditions.Set(keyOf(), field, checked) end,
    reset = { get = function() return keyOf() ~= nil and Conditions.Get(keyOf(), field) end,
      set = function(value) if keyOf() then Conditions.Set(keyOf(), field, value) end end,
      default = function() return false end },
  }
end

-- Schalter in den aktuellen Abschnitt der Seite setzen; der Hinweis am Abschnittskopf erklärt, dass bei den Orten einer genügt
function ConditionOptions.Add(builder, keyOf, enabled)
  builder.AddHint("CT_WHEN_PLACES")
  local list = { toggle(Conditions.COMBAT, keyOf, enabled) }
  for _, place in ipairs(Conditions.PLACES) do list[#list + 1] = toggle(place, keyOf, enabled) end
  builder.AddToggles(list)
end

-- Schlüssel fest
function ConditionOptions.Fixed(key)
  return function() return key end
end
end)
