-- Cooldown Time hat immer einen eigenen Namespace, eigene Einstellungen in CooldownTimeDB und eigene Texte, auch neben
-- Level Time (anders als Battle Time, das dort dessen Namespace teilt: ns.HOSTED), denn die Aura-Alarme brauchen nichts
-- von Level Time. Mit Level Time gehört nur die Oberfläche dazu: Reiter in dessen Einstellungen (UI/Options.lua, AttachHost).
-- Cooldown Time lädt vor Level Time (dessen OptionalDeps), damit der Reiter beim Aufbau von dessen Fenster schon bauen kann.
local addonName, ns = ...

CooldownTimeAPI = ns

-- Veraltete Basis: lesbare Meldung statt Lua-Fehlerflut. Der Namespace wird zum stillen Platzhalter (eine .toc lässt sich
-- nicht vorzeitig beenden); Meldung englisch, weil noch keine Texte geladen sind.
if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 8) then
  local inert = {}
  local function swallow() return inert end
  setmetatable(inert, { __index = swallow, __newindex = function() end, __call = swallow })
  for key in pairs(ns) do ns[key] = nil end
  setmetatable(ns, getmetatable(inert))
  rawset(ns, "INERT", true)
  local frame = CreateFrame("Frame")
  frame:RegisterEvent("PLAYER_LOGIN")
  frame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(5, function()
      print("|cffff5555Cooldown Time:|r disabled: Level Time Core is too old or missing. Update it and restart the game.")
    end)
  end)
  return
end

LevelTimerCore.Embed(addonName, ns, { displayName = "Cooldown Time", addonId = "CooldownTime" })
