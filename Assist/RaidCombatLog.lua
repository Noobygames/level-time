-- Kampflog in Instanzen (Reiter Komfort, System): betritt der Spieler einen Schlachtzug (raidCombatLog, Standard an)
-- oder einen Dungeon (dungeonCombatLog, Standard aus), wird das Kampflog wie mit /combatlog eingeschaltet
-- (WoWCombatLog.txt, z.B. für Warcraft Logs).
-- LoggingCombat(bool) ist global in allen Clients (Blizzards /combatlog in SlashCommands.lua). Beim Verlassen wird es
-- nur ausgeschaltet, wenn dieses Modul es eingeschaltet hat; ein vom Spieler gestartetes Log bleibt unberührt.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    raidCombatLog = true,
    dungeonCombatLog = false,
  },
})

-- true = dieses Modul hat das Log eingeschaltet (nur Sitzung; nach /reload zählt das Log als vom Spieler)
local enabledByUs = false

local function update()
  if not ns.db then return end
  local _, instanceType = IsInInstance()
  local wanted = (instanceType == "raid" and ns.db.raidCombatLog == true)
    or (instanceType == "party" and ns.db.dungeonCombatLog == true)
  local logging = LoggingCombat() == true
  if wanted and not logging then
    LoggingCombat(true)
    enabledByUs = true
    ns.Print(COMBATLOGENABLED)
    ns.Debug("comfort", "combat log enabled in %s", instanceType)
  elseif not wanted and logging and enabledByUs then
    LoggingCombat(false)
    ns.Print(COMBATLOGDISABLED)
    ns.Debug("comfort", "combat log disabled after instance")
  end
  if not wanted then enabledByUs = false end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", update)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", update)
ns.RegisterApply(update)
