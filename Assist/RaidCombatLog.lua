-- Kampflog im Schlachtzug (Reiter Komfort, System; raidCombatLog, Standard an): betritt der Spieler einen
-- Schlachtzug, wird das Kampflog wie mit /combatlog eingeschaltet (WoWCombatLog.txt, z.B. für Warcraft Logs).
-- LoggingCombat(bool) ist global in allen Clients (Blizzards /combatlog in SlashCommands.lua). Beim Verlassen wird es
-- nur ausgeschaltet, wenn dieses Modul es eingeschaltet hat; ein vom Spieler gestartetes Log bleibt unberührt.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    raidCombatLog = true,
  },
})

-- true = dieses Modul hat das Log eingeschaltet (nur Sitzung; nach /reload zählt das Log als vom Spieler)
local enabledByUs = false

local function update()
  if not ns.db then return end
  local _, instanceType = IsInInstance()
  local wanted = ns.db.raidCombatLog == true and instanceType == "raid"
  local logging = LoggingCombat() == true
  if wanted and not logging then
    LoggingCombat(true)
    enabledByUs = true
    ns.Print(COMBATLOGENABLED)
    ns.Debug("comfort", "combat log enabled in raid")
  elseif not wanted and logging and enabledByUs then
    LoggingCombat(false)
    ns.Print(COMBATLOGDISABLED)
    ns.Debug("comfort", "combat log disabled after raid")
  end
  if not wanted then enabledByUs = false end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", update)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", update)
ns.RegisterApply(update)
