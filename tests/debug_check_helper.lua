-- Gemeinsames der Debug-Check-Szenarien (*debug*_checks_test.lua): Zeilen im Debug-Log suchen, /lt debug check ausführen
-- und die Ergebnisse prüfen. Einbinden mit dofile(ADDON_DIR .. "/tests/debug_check_helper.lua").
local Helper = {}

-- Erste Log-Zeile, die den Text enthält; nil ohne Treffer
function Helper.Line(text)
  for _, line in ipairs(LevelTimerDebugLog.lines) do
    if line:find(text, 1, true) then return line end
  end
end

-- Jede genannte Prüfung schreibt eine Zeile ohne Fehler und mit Ergebnis (eine leere Prüfung liefert [])
function Helper.Run(names)
  SlashCmdList.LEVELTIMER("debug check")
  for _, name in ipairs(names) do
    local line = Helper.Line('"name":"' .. name .. '"')
    expectTrue("Prüfung " .. name .. " geschrieben", line ~= nil)
    expect("Prüfung " .. name .. " ohne Fehler", line and line:match('"error":"([^"]*)"'), nil)
    expect("Prüfung " .. name .. " mit Ergebnis", line and line:match('"result":%[n?u?l?l?%]'), nil)
  end
  expect("keine Lua-Fehler", #wow.errors, 0)
end

-- Laufendes Log: Taint-Meldungen und Chatzeilen des Addons
function Helper.CheckLiveLog()
  wow.fire("ADDON_ACTION_BLOCKED", "LevelTimer", "TargetUnit()")
  expectTrue("Taint-Probe", Helper.Line('"event":"ADDON_ACTION_BLOCKED"') ~= nil and Helper.Line('"TargetUnit()"') ~= nil)
  addon.Print("Testzeile")
  expectTrue("Chatzeile im Log", Helper.Line('"area":"print"') ~= nil and Helper.Line('"msg":"Testzeile"') ~= nil)
  expect("keine Lua-Fehler im Log-Betrieb", #wow.errors, 0)
end

-- Prüfungen, die in jedem Client laufen (Retail, Classic Era, WoW Forever)
Helper.ALL_CLIENTS = {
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

return Helper
