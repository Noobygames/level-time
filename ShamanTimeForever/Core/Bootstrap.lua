-- Shaman Time Forever: fertiges Schamanen-Set für WoW Forever auf der Engine CooldownTime_Core. Wie Cooldown Time eigener
-- Namespace, eigene Einstellungen (ShamanTimeForeverDB) und Texte, auch neben Level Time; mit Level Time gehört nur die
-- Oberfläche dazu (Reiter, UI/Options/CooldownTime.lua). Lädt vor Level Time (dessen OptionalDeps).
local addonName, ns = ...

ShamanTimeForeverAPI = ns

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
      print("|cffff5555Shaman Time Forever:|r disabled: " .. reason .. " is too old or missing. Update it and restart the game.")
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

LevelTimerCore.Embed(addonName, ns, { displayName = "Shaman Time Forever", addonId = "ShamanTimeForever" })

-- Was dieses Addon von Cooldown Time unterscheidet, an einer Stelle (Datenbank, Befehle, Reiter); die Klassendaten
-- (Data/Shaman.lua) folgen nach dem Embed
ns.CT_OPTS = {
  savedVariables = "ShamanTimeForeverDB",
  slash = { "/stf", "/shamantime" },  -- erster Eintrag steht in Hilfetexten
  class = "SHAMAN",  -- für andere Klassen bleibt das Addon still (ClassSets.Active)
  slashId = "SHAMANTIMEFOREVER",  -- Schlüssel in SlashCmdList
  tab = "OPTIONS_TAB_SHAMANTIMEFOREVER",  -- Reiter in Level Time (Text = Addon-Name)
  intro = "STF_INTRO",  -- Hinweis oben auf der ersten Seite
  icon = "Interface\\Icons\\Ability_Shaman_Stormstrike",  -- Sturmschlag: Minimap-Knopf und Reiter (wie ## IconTexture)
}

CooldownTimeCore.Embed(addonName, ns, ns.CT_OPTS)

-- Klasse anmelden: Cooldown Time zeigt für Schamanen dann nichts mehr (CooldownTimeCore.ClaimClass)
CooldownTimeCore.ClaimClass("SHAMAN", ns.DISPLAY_NAME)

-- Andere Klasse: für diesen Charakter in der Addon-Liste ausschalten (wie Blizzards AddonList in Forever: Charakter =
-- UnitGUID), ab dem nächsten Laden lädt das Addon dort gar nicht. In dieser Sitzung bleibt es still (ClassSets.Active).
local function disableForOtherClass()
  if select(2, UnitClass("player")) == "SHAMAN" then return end
  local guid = UnitGUID("player")
  if not (C_AddOns and C_AddOns.DisableAddOn and type(guid) == "string") or ns.IsSecret(guid) then return end
  C_AddOns.DisableAddOn(addonName, guid)
  ns.Print(string.format(ns.L.STF_DISABLED_OTHER_CLASS, ns.DISPLAY_NAME))
end
ns.OnLogin(disableForOtherClass)
