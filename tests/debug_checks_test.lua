-- /lt debug check in Retail: jede Prüfung aus DebugChecks.lua läuft ohne Lua-Fehler und schreibt ein Ergebnis;
-- Ereignis-Proben für Taint und Chatzeilen (ns.Print) landen im laufenden Log. Gleiche Prüfung für Classic Era
-- (era_debug_checks) und WoW Forever (forever_debug_checks).
local function hasLine(text)
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find(text, 1, true) then return line end
  end
end

local CHECKS = {
  "LT815.mail.senderFormat", "LT815.instance.difficultyOnEntry", "LT818.skills.list", "LT813.spellbook.coldLogin",
  "LT812.bg.mercenary", "LT817.flight.earlyLanding", "LT817.profession.wrap", "LT816.rend.logout",
  "LT725.cooldowns.groups", "LT806.transport.minimap", "LT806.transport.worldmap",
  "LT740.reals.currency", "LT740.reals.reset",
  "LT720.sprites.slots", "LT720.sprites.preview", "LT756.ct.icons", "LT754.glow.nativeOverlay", "LT754.glow.findButtons",
  "LT754.glow.containerAnchor", "LT754.glow.combatReanchor",
  "LT592.bg.status",
  "LT593.bg.overview",
  "LT600.bg.marks",
  "LT595.bg.widgets",
  "LT619.bg.forecast",
  "LT626.bg.generalUnit", "LT596.bg.matchEntries",
  "LT670.bg.carriers",
  "LT671.bg.flagState",
  "LT599.bg.flag",
  "LT630.bg.map",
  "LT602.bg.alarm",
  "LT620.bg.finalScore",
  "LT617.bg.ds",
  "LT618.bg.announce",
  "LT621.bg.learned",
  "LT596.bg.history",
  "LT603.bg.enemy",
  "LT605.bg.mainwindow",
  "LT573.crits.secret",
  "LT572.honor.currency",
  "LT566.bagSets.setList",
  "LT474.xp.drop_without_levelup",
  "settings.all", "window.rows.level", "window.rows.session", "window.rows.instance", "window.state", "frames.addon",
  "238.moveFrames.frames", "329.cvars", "194.format.units",
  "280.deaths.recent",
  "240.questMarks.plates", "249.trainer.cache", "268.questItem.pick", "268.questItem.bagItems",
  "269.mapCoordinates",
  "277.playHours", "279.progressCurve", "493.instances.wing",
  "LT287.books.collected", "LT10.mechanics.mouseover", "LT808.tooltip.text", "284.splitList.lines",
  "246.battleground",
  "329.social.target", "329.chat.windows", "329.chat.colors", "329.classColors", "329.characterFrame", "329.minimap",
  "358.frames.positions",
  "364.lootRoll.api", "LT483.xpBar.afterLogin",
  "LT436.friendRace.whisperOffline", "LT388.graphics.cvars",
  "360.window.layout",
  "450.mail", "451.minimapBar.buttons", "character.guid", "452.swing.combatlog",
  "479.lootSparkles.skinning",
  "488.reagents", "500.collapsedBuffs",
  "LT52.combatlog.guid", "LT708.raid.capture",
  "LT708.raid.timelineLive", "LT708.raid.restrictions", "LT708.raid.castIdentity", "LT708.raid.castDetect", "LT708.raid.bossUnits",
  "LT708.raid.bossEmote", "LT708.raid.targetSwap", "LT708.raid.auraSound",
  "LT279.kills.events", "LT267.combatlog.api", "LT259.questArrow.state", "LT254.attunements",
  "LT252.map.zoneLevels",
  "LT271.lfg.finder", "LT271.lfg.encounters", "LT271.lfg.languages",
  "LT273.questmarks.instance",
  "LT285.damageMeter.api",
  "LT393.dungeonArt.coverage", "LT395.icons.spells",
  "LT404.guide.spellLinks", "LT408.lfg.realms",
  "LT405.recap.run", "LT707.runMeter.sessionsReset", "LT407.lfg.levelOrder", "LT411.dungeonQuests.markAll",
  "LT416.alerts.eliteGate", "LT416.cleanup.leftoversTitles",
  "LT401.tracker.layout",
  "LT321.bossKills.sources",
  "LT349.waterShield.display",
  "LT659.auras.container",
  "LT663.auras.alertSecrecy",
  "LT663.auras.alertContainer",
  "LT663.auras.combatTrace",
  "LT663.auras.coverState", "LT713.range.sources", "LT717.ct.baseCooldown",
  "LT666.cd.durationObject", "LT666.cd.charges", "LT666.cd.barState",
  "LT798.cd.readyCurve", "LT798.auras.containerStyle",
  "LT668.sounds.fileIds", "LT668.sounds.auraSoundFileId", "LT668.sounds.lsm",
  "LT667.auras.restriction", "LT667.auras.container", "LT667.auras.barState",
  "LT668.sounds.registrations", "LT668.sounds.targets",
  "LT658.classbuffs.weaponEnchant",
  "LT660.emergency.curve",
  "LT661.range.event",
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
expect("keine Lua-Fehler", #wow.errors, 0)

-- Laufendes Log: Taint-Meldungen und Chatzeilen des Addons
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
