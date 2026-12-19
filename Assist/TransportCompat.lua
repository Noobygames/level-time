-- Schiffs- und Zeppelinzeiten anderer Addons ausblenden, solange Level Time sie zeigt (sonst doppelte Symbole auf
-- Weltkarte und Minimap): heute FojjiCore Dungeon Journal (FojjiCore_DungeonJournal/Ferry.lua, Schalter
-- "ferryTimes" = "Show boats and zeppelins on the map and minimap"). Umgeschaltet über dessen eigene Funktion
-- FDJ:SetOption (zeichnet sofort neu, sichtbar in dessen Einstellungen); gemerkt in transportOtherHidden, damit nur
-- zurückgestellt wird, was Level Time ausgeschaltet hat. Schaltet der Spieler es dort wieder ein, bleibt es an.
local _, ns = ...
local L = ns.L
local Transports = ns.Transports

ns.RegisterDefaults({
  settings = {
    transportOtherHidden = false,
  },
})

local FOJJI_NAME = "FojjiCore Dungeon Journal"
local FOJJI_OPTION = "ferryTimes"

-- Dungeon Journal von FojjiCore, sobald seine Einstellungen geladen sind (dessen PLAYER_LOGIN), sonst nil
local function fojji()
  local core = rawget(_G, "FojjiCoreNS")
  local journal = type(core) == "table" and core.DJ
  if type(journal) ~= "table" or type(journal.opt) ~= "table" or type(journal.SetOption) ~= "function" then return nil end
  return journal
end

local function apply()
  local db, journal = ns.db, fojji()
  if not (db and journal) then return end
  if Transports.IsEnabled() then
    if journal.opt[FOJJI_OPTION] and not db.transportOtherHidden then
      journal:SetOption(FOJJI_OPTION, false)
      db.transportOtherHidden = true
      ns.Debug("transport", "hid ferry times of %s", FOJJI_NAME)
      ns.Print(string.format(L.TRANSPORT_OTHER_HIDDEN, FOJJI_NAME))
    end
  elseif db.transportOtherHidden then
    db.transportOtherHidden = false
    if not journal.opt[FOJJI_OPTION] then
      journal:SetOption(FOJJI_OPTION, true)
      ns.Print(string.format(L.TRANSPORT_OTHER_RESTORED, FOJJI_NAME))
    end
  end
end

-- FojjiCore lädt seine Einstellungen selbst bei PLAYER_LOGIN: einen Takt später sicher da
ns.OnLogin(function() C_Timer.After(0, apply) end)
ns.RegisterApply(apply)
