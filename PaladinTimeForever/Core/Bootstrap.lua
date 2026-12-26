-- Paladin Time Forever: fertiges Paladin-Set für WoW Forever auf der Engine CooldownTime_Core. Wie Cooldown Time eigener
-- Namespace, eigene Einstellungen (PaladinTimeForeverDB) und Texte, auch neben Level Time; mit Level Time gehört nur die
-- Oberfläche dazu (Reiter, UI/Options/CooldownTime.lua). Lädt vor Level Time (dessen OptionalDeps).
local addonName, ns = ...

PaladinTimeForeverAPI = ns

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
      print("|cffff5555Paladin Time Forever:|r disabled: " .. reason .. " is too old or missing. Update it and restart the game.")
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

LevelTimerCore.Embed(addonName, ns, { displayName = "Paladin Time Forever", addonId = "PaladinTimeForever" })

-- Was dieses Addon von Cooldown Time unterscheidet, an einer Stelle (Datenbank, Befehle, Reiter); die Klassendaten
-- (Data/Paladin.lua) folgen nach dem Embed
ns.CT_OPTS = {
  savedVariables = "PaladinTimeForeverDB",
  slash = { "/ptf", "/paladintime" },  -- erster Eintrag steht in Hilfetexten
  class = "PALADIN",  -- für andere Klassen bleibt das Addon still (ClassSets.Active)
  slashId = "PALADINTIMEFOREVER",  -- Schlüssel in SlashCmdList
  tab = "OPTIONS_TAB_PALADINTIMEFOREVER",  -- Reiter in Level Time (Text = Addon-Name)
  intro = "PTF_INTRO",  -- Hinweis oben auf der ersten Seite
  icon = "Interface\\Icons\\Ability_Paladin_ShieldoftheTemplar",  -- Bollwerk des Templers: Minimap-Knopf und Reiter (wie ## IconTexture)
}

CooldownTimeCore.Embed(addonName, ns, ns.CT_OPTS)

-- Klasse anmelden: Cooldown Time zeigt für Paladine dann nichts mehr (CooldownTimeCore.ClaimClass)
CooldownTimeCore.ClaimClass("PALADIN", ns.DISPLAY_NAME)

-- Andere Klasse: für diesen Charakter in der Addon-Liste ausschalten (wie Blizzards AddonList in Forever: Charakter =
-- UnitGUID), ab dem nächsten Laden lädt das Addon dort gar nicht. In dieser Sitzung bleibt es still (ClassSets.Active).
local function disableForOtherClass()
  if select(2, UnitClass("player")) == "PALADIN" then return end
  local guid = UnitGUID("player")
  if not (C_AddOns and C_AddOns.DisableAddOn and type(guid) == "string") or ns.IsSecret(guid) then return end
  C_AddOns.DisableAddOn(addonName, guid)
  ns.Print(string.format(ns.L.PTF_DISABLED_OTHER_CLASS, ns.DISPLAY_NAME))
end
ns.OnLogin(disableForOtherClass)
