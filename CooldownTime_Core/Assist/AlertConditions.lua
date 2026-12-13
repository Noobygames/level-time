-- Bedingungen und Text der Alarme: "nur wenn" (Kampf, Ziel, Gruppe) und Zeit/Stapel im Symbol.
-- Geheime Werte (Forever im Kampf) gelten als erfüllt: lieber ein Alarm zu viel als keiner.
CooldownTimeCore.Define("Assist/AlertConditions", function(_, ns)

local Conditions = {}
ns.AlertConditions = Conditions

local SECONDS_PER_MINUTE = 60
local DECIMAL_BELOW = 10  -- unter zehn Sekunden mit einer Nachkommastelle

-- true/false oder nil, wenn der Wert geheim ist
local function flag(value)
  if ns.IsSecret(value) then return nil end
  return value and true or false
end

local CHECKS = {
  any = function() return true end,
  combat = function() return flag(UnitAffectingCombat("player")) end,
  nocombat = function()
    local fighting = flag(UnitAffectingCombat("player"))
    if fighting == nil then return nil end
    return not fighting
  end,
  target = function() return flag(UnitExists("target")) end,
  group = function()
    local grouped, instanced = flag(IsInGroup()), flag((IsInInstance()))
    if grouped == nil or instanced == nil then return nil end
    return grouped or instanced
  end,
}

function Conditions.Met(rule)
  local met = CHECKS[ns.RuleConfig.Get(rule, "cond")]()
  return met == nil or met
end

function Conditions.FormatTime(seconds)
  if seconds >= SECONDS_PER_MINUTE then
    return ("%d:%02d"):format(seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE)
  end
  if seconds >= DECIMAL_BELOW then return ("%d"):format(seconds) end
  return ("%.1f"):format(math.max(seconds, 0))
end

-- Text im Symbol laut Einstellung; result = Eintrag aus AuraRules.Scan (nur lesbarer Pfad)
function Conditions.Text(rule, result)
  if rule.condition == "item" then return result and tostring(result.stacks) or "" end  -- Bestand immer
  local mode = ns.RuleConfig.Get(rule, "text")
  if not result or mode == "none" then return "" end
  local parts = {}
  if (mode == "time" or mode == "both") and result.timeLeft then
    parts[#parts + 1] = Conditions.FormatTime(result.timeLeft)
  end
  if (mode == "stacks" or mode == "both") and result.stacks > 1 then parts[#parts + 1] = tostring(result.stacks) end
  return table.concat(parts, " ")
end

-- Beispielwerte für Vorschau und Layout-Modus: Stapel- und Gegenstands-Alarme zeigen ihre eingestellte Schwelle
local SAMPLE_STACKS, SAMPLE_SECONDS = 5, 12
function Conditions.Sample(rule)
  local stacks = SAMPLE_STACKS
  if rule.condition == "stacks" then stacks = ns.RuleConfig.Get(rule, "stacks") end
  if rule.condition == "item" then stacks = ns.RuleConfig.Get(rule, "count") end
  return { stacks = stacks, timeLeft = SAMPLE_SECONDS }
end
end)
