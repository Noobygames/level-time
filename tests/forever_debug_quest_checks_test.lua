-- /lt debug check in WoW Forever (Interface 16001): Prüfungen und Proben für die Quest-, Karten-, Reise- und Komfort-Tasks
-- (ChecksQuests.lua).
local Checks = dofile(ADDON_DIR .. "/tests/debug_check_helper.lua")
local hasLine = Checks.Line

local CHECKS = {
  "LT152.quests.counters", "LT154.quests.targetButton",
  "LT174.quests.efficiency", "LT176.quests.itemTooltip", "LT179.quests.leftovers", "LT177.map.questPoints",
  "LT84.ready.state",
}

wow.login()
Checks.Run(CHECKS)

-- Proben schreiben nur bei laufendem Log
wow.fire("RAID_TARGET_UPDATE")
expectTrue("Zielmarker-Probe", hasLine('"event":"RAID_TARGET_UPDATE"') ~= nil)
wow.fire("MERCHANT_SHOW")
expectTrue("Händler-Probe", hasLine('"event":"quests.merchantLeftovers"') ~= nil)
wow.fire("READY_CHECK", "Tester", 30)
expectTrue("Bereit-Probe", hasLine('"name":"LT84.ready.event"') ~= nil)
wow.fire("READY_CHECK_FINISHED")
wow.fire("UPDATE_BATTLEFIELD_STATUS")
wow.fire("ZONE_CHANGED_NEW_AREA")
expectTrue("Zonen-Probe", hasLine('"name":"LT330.dungeon.zoneEntered"') ~= nil)
addon.QuestCleanup.Abandon(999999)
expectTrue("Abbrechen-Probe", hasLine('"event":"quests.abandon"') ~= nil)
addon.MinimapBar.RestoreAll()
expectTrue("Minimap-Leisten-Probe", hasLine('"event":"minimapBar.restoreAll"') ~= nil)
expect("keine Lua-Fehler bei den Proben", #wow.errors, 0)
