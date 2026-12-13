-- Chat-Befehl /ct (auch /cooldowntime): ohne Angabe die Einstellungen, "preview" zeigt alle Wirkungen für wenige
-- Sekunden, "list" Regeln und Stand, "help" die Befehle. Der Regel-Editor folgt in Phase 2.
CooldownTimeCore.Define("Core/Commands", function(_, ns)
local L = ns.L

local function showHelp()
  for line in L.CT_HELP:gmatch("[^\n]+") do ns.Print(line) end
end

local function preview()
  if ns.AuraAlerts.TogglePreview() then
    ns.Print(L.CT_PREVIEW_ON:format(ns.AuraAlerts.PREVIEW_SECONDS))
  else
    ns.Print(L.CT_PREVIEW_OFF)
  end
end

local function stateText(rule)
  if not rule.enabled then return L.CT_STATE_OFF end
  if rule.active then return L.CT_STATE_ACTIVE end
  return rule.active == nil and L.CT_STATE_UNKNOWN or L.CT_STATE_IDLE
end

local function list()
  local state = ns.AuraAlerts.State()
  if #state.rules == 0 then
    ns.Print(L.CT_LIST_EMPTY)
    return
  end
  for _, rule in ipairs(state.rules) do
    local extra = rule.container and (" [" .. L.CT_LIST_CONTAINER .. "]") or ""
    ns.Print(("%s: %s%s"):format(ns.AuraRules.DisplayName(rule), stateText(rule), extra))
  end
  if state.restricted then ns.Print(L.CT_LIST_FROZEN) end
end

ns.SlashCommands.Register({
  id = ns.CT_OPTS.slashId,
  names = ns.CT_OPTS.slash,
  commands = { [""] = function() ns.ToggleOptions() end, settings = function() ns.ShowOptionsPage() end,
    edit = function() ns.EditMode.Toggle() end,
    preview = preview, list = list, help = showHelp },
  onUnknown = showHelp,
})
end)
