-- Cooldown Time hat immer einen eigenen Namespace, eigene Einstellungen in CooldownTimeDB und eigene Texte, auch neben
-- Level Time (anders als Battle Time, das dort dessen Namespace teilt: ns.HOSTED), denn die Aura-Alarme brauchen nichts
-- von Level Time. Mit Level Time gehört nur die Oberfläche dazu: Reiter in dessen Einstellungen (UI/Options.lua, AttachHost).
-- Cooldown Time lädt vor Level Time (dessen OptionalDeps), damit der Reiter beim Aufbau von dessen Fenster schon bauen kann.
local addonName, ns = ...

CooldownTimeAPI = ns

-- Veraltete oder fehlende Basis/Engine: lesbare Meldung statt Lua-Fehlerflut. Der Namespace wird zum stillen Platzhalter
-- (eine .toc lässt sich nicht vorzeitig beenden); Meldung englisch, weil noch keine Texte geladen sind.
local function disable(reason)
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
      print("|cffff5555Cooldown Time:|r disabled: " .. reason .. " is too old or missing. Update it and restart the game.")
    end)
  end)
end

if not (LevelTimerCore and (LevelTimerCore.API or 0) >= 10) then
  disable("Level Time Core")
  return
end
if not (CooldownTimeCore and (CooldownTimeCore.API or 0) >= 3) then
  disable("Cooldown Time Core")
  return
end

LevelTimerCore.Embed(addonName, ns, { displayName = "Cooldown Time", addonId = "CooldownTime" })

-- Alles, was Cooldown Time vom Addon unterscheidet, an einer Stelle (Datenbank, Befehle, Reiter, Namen in Texten),
-- damit die Engine (CooldownTime_Core) auch für andere Addons taugt; die Klassendaten (Data/ClassSets.lua) folgen nach dem Embed
ns.CT_OPTS = {
  savedVariables = "CooldownTimeDB",
  slash = { "/ct", "/cooldowntime" },  -- erster Eintrag steht in Hilfetexten
  slashId = "COOLDOWNTIME",  -- Schlüssel in SlashCmdList
  tab = "OPTIONS_TAB_COOLDOWNTIME",  -- Reiter in Level Time (Text = Addon-Name)
  icon = "Interface\\AddOns\\CooldownTime\\Media\\Icon",  -- Minimap-Knopf und Reiter (wie ## IconTexture)
}

CooldownTimeCore.Embed(addonName, ns, ns.CT_OPTS)
