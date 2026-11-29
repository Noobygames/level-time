-- /lt debug check in Retail: jede Prüfung aus DebugChecks.lua läuft ohne Lua-Fehler und schreibt ein Ergebnis;
-- Ereignis-Proben für Taint und Chatzeilen (ns.Print) landen im laufenden Log. Gleiche Prüfung für Classic Era
-- (era_debug_checks) und WoW Forever (forever_debug_checks).
local function hasLine(text)
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find(text, 1, true) then return line end
  end
end

local CHECKS = {
  "LT474.xp.drop_without_levelup",
  "settings.all", "window.rows.level", "window.rows.session", "window.rows.instance", "window.state", "frames.addon",
  "238.moveFrames.frames", "329.cvars", "95.daily.dst", "90.xp.rates", "118.maxLevel", "194.format.units",
  "145.chatCopy.lines", "157.help", "175.level.records", "280.deaths.recent", "237.alerts.icons",
  "240.questMarks.plates", "249.trainer.cache", "253.coverage", "259.questLevels.log", "268.questItem.pick", "268.questItem.bagItems",
  "269.mapCoordinates", "270.questLogXp", "271.rested.estimate", "272.personalRecords", "274.tooltip.killsToLevel",
  "276.money.periods", "277.playHours", "278.reputation", "279.progressCurve", "282.instances", "483.bosses", "493.instances.wing",
  "LT287.books.collected", "LT10.mechanics.mouseover", "497.dungeonEntrances", "284.splitList.lines",
  "286.bracketForecast", "287.ssf", "288.customSplits", "290.runs", "293.friendRace", "246.battleground",
  "329.social.target", "329.chat.windows", "329.chat.colors", "329.classColors", "329.characterFrame", "329.minimap",
  "357.theme", "358.frames.positions", "359.editMode",
  "364.lootRoll.api", "365.blizzardXpBar", "LT483.xpBar.afterLogin",
  "LT436.friendRace.whisperOffline", "258.flight.estimates", "440.transport.state", "LT388.graphics.cvars",
  "360.window.layout", "360.xpTooltip", "362.visibility", "371.blizzardFrames", "403.blizzardSettings", "361.readability",
  "443.threat", "445.qol", "450.mail", "453.partyQuestSync", "451.minimapBar.buttons", "character.guid", "452.swing.combatlog",
  "487.spellHistory.rank", "479.lootSparkles.skinning",
  "486.questRewards", "488.reagents", "481.minimapBar.layers", "500.collapsedBuffs", "LT352.lfg.api",
  "LT52.combatlog.guid", "LT279.kills.events", "LT267.combatlog.api", "LT259.questArrow.state", "LT254.attunements",
  "LT252.map.zoneLevels",
  "LT271.lfg.finder", "LT271.lfg.encounters", "LT271.lfg.languages", "LT272.lfg.window", "LT351.lfg.sidetab",
  "LT273.questmarks.instance",
  "LT285.damageMeter.api",
  "LT352.lfg.filters", "LT338.sync.groupApi", "LT393.dungeonArt.coverage", "LT395.icons.spells",
  "LT404.guide.spellLinks", "LT408.lfg.realms", "LT412.trivialTracking.api", "LT413.realm.sources",
  "LT405.recap.run", "LT407.lfg.levelOrder", "LT411.dungeonQuests.markAll",
  "LT412.trivialChain.state", "LT416.alerts.eliteGate", "LT416.cleanup.leftoversTitles",
  "LT401.tracker.layout",
  "LT321.bossKills.sources",
  "LT390.lfg.templates",
  "LT349.waterShield.display",
  "LT389.lfg.whisperLog",
  "LT278.spells.casts",
  "LT392.lfg.players",
  "LT353.quests.added",
  "LT517.xp.levelup_order",
  "LT553.trainer.kind",
  "LT556.lfg.memberRemoved",
  "LT554.changelog.loginCombat",
}

wow.login()
SlashCmdList.LEVELTIMER("debug check")
for _, name in ipairs(CHECKS) do
  local line = hasLine('"name":"' .. name .. '"')
  expectTrue("Prüfung " .. name .. " geschrieben", line ~= nil)
  expect("Prüfung " .. name .. " ohne Fehler", line and line:match('"error":"([^"]*)"'), nil)
end
expectTrue("Zeitumstellung kommt weiter", hasLine('"stuckHours":0') ~= nil)
expect("keine Lua-Fehler", #wow.errors, 0)

-- Laufendes Log: Taint-Meldungen und Chatzeilen des Addons
addon.DebugLog.SetEnabled(true)
wow.fire("ADDON_ACTION_BLOCKED", "LevelTimer", "TargetUnit()")
expectTrue("Taint-Probe", hasLine('"event":"ADDON_ACTION_BLOCKED"') ~= nil and hasLine('"TargetUnit()"') ~= nil)
addon.Print("Testzeile")
expectTrue("Chatzeile im Log", hasLine('"area":"print"') ~= nil and hasLine('"msg":"Testzeile"') ~= nil)
-- LT-517: Reihenfolge von XP-Update und Level-Up als eigene Probe (beim Level-Up und beim ersten XP-Update danach)
wow.fire("PLAYER_XP_UPDATE", "player")
wow.fire("PLAYER_LEVEL_UP", 11)
expectTrue("Level-Up-Probe", hasLine('"event":"LT517.xp.levelup_order"') ~= nil and hasLine('"phase":"levelUp"') ~= nil
  and hasLine('"secondsBefore":0') ~= nil)
expect("XP-Update danach noch offen", hasLine('"phase":"xpUpdateAfter"'), nil)
wow.advance(1)
wow.fire("PLAYER_XP_UPDATE", "player")
expectTrue("XP-Update nach dem Level-Up", hasLine('"phase":"xpUpdateAfter"') ~= nil and hasLine('"secondsAfter":1') ~= nil)
-- LT-474: XP sinkt ohne Level-Up -> nach dem Zeitfenster als Rückgang gemeldet; mit Level-Up danach nicht
wow.advance(10)
local xpBefore = wow.state.xp
wow.state.xp = 500
wow.fire("PLAYER_XP_UPDATE", "player")
wow.state.xp = 100
wow.fire("PLAYER_XP_UPDATE", "player")
expect("XP-Rückgang noch im Zeitfenster", hasLine('"event":"LT474.xp.drop_without_levelup"'), nil)
wow.advance(6)
wow.fire("PLAYER_XP_UPDATE", "player")
expectTrue("XP-Rückgang ohne Level-Up gemeldet", hasLine('"event":"LT474.xp.drop_without_levelup"') ~= nil)
wow.state.xp = xpBefore
expect("keine Lua-Fehler im Log-Betrieb", #wow.errors, 0)

-- Entscheidungen der Module als Debug-Zeilen: im Kampf zurückgehaltene Einblendung
wow.state.inCombat = true
addon.Alerts.Show("Kampftest", addon.Alerts.WARNING_COLOR, { combat = "hold" })
expectTrue("Einblendung zurückgehalten", hasLine('"msg":"in combat: hold"') ~= nil)
wow.state.inCombat = false
wow.fire("PLAYER_REGEN_ENABLED")
expectTrue("nach dem Kampf gezeigt", hasLine("combat over, showing 1 held") ~= nil and hasLine("shown Kampftest") ~= nil)
expect("keine Lua-Fehler am Ende", #wow.errors, 0)
