-- Level Time Data Extractor (LT-708), Era mit Kampflog: Bosskampf-Mitschnitt aus dem Kampflog (BossCombatLog.lua):
-- NPC-Zauber, Auren auf Spieler (je Sekunde zusammengefasst), Spielertod mit den letzten Treffern, NPC-Tod.
local BOSS = "Creature-0-1-2-3-645-0000000001"
local PLAYER = "Player-1-0000ABCD"
local function clog(subevent, sourceGUID, destGUID, spellID, spellName, amount)
  wow.state.combatLog = { wow.state.now, subevent, false, sourceGUID, "Quelle", 0, 0, destGUID, "Ziel", 0, 0,
    spellID, spellName, 8, amount }
  wow.fire("COMBAT_LOG_EVENT_UNFILTERED")
end
local function count(kind)
  local total = 0
  for _, line in ipairs(LevelTimerBossLog.lines) do
    if line:find('"k":"' .. kind .. '"', 1, true) then total = total + 1 end
  end
  return total
end

wow.login()
wow.state.instance = { name = "Die Todesminen", type = "party", mapID = 36 }
wow.fire("PLAYER_ENTERING_WORLD")
wow.fire("ENCOUNTER_START", 100, "Boss", 1, 5)
clog("SPELL_CAST_START", BOSS, PLAYER, 5174, "Kochen")
clog("SPELL_AURA_APPLIED", BOSS, PLAYER, 6306, "Gift")
clog("SPELL_AURA_APPLIED", BOSS, PLAYER, 6306, "Gift")  -- gleiche Sekunde: zusammengefasst
clog("SPELL_DAMAGE", BOSS, PLAYER, 5174, "Kochen", 900)
clog("SWING_DAMAGE", BOSS, PLAYER, 450)
clog("UNIT_DIED", nil, PLAYER)
clog("UNIT_DIED", nil, BOSS)
expect("Zauber", count("cast"), 1)
expect("Aura zusammengefasst", count("aura"), 1)
expect("Spielertod", count("death"), 1)
expect("NPC-Tod", count("npc_death"), 1)
local death
for _, line in ipairs(LevelTimerBossLog.lines) do
  if line:find('"k":"death"', 1, true) then death = line end
end
expectTrue("letzte Treffer", death:find('"amount":900', 1, true) ~= nil and death:find('"name":"melee"', 1, true) ~= nil)
local function auras()
  local found = {}
  for _, line in ipairs(LevelTimerBossLog.lines) do
    if line:find('"k":"aura"', 1, true) then found[#found + 1] = line end
  end
  return found
end
expectTrue("n steht in der Zeile der Welle", auras()[1]:find('"n":2', 1, true) ~= nil)
-- neuer Versuch in derselben Sekunde: eigene Zeile, nichts wird in den alten gezählt
wow.fire("ENCOUNTER_END", 100, "Boss", 1, 5, 0)
wow.fire("ENCOUNTER_START", 100, "Boss", 1, 5)
clog("SPELL_AURA_APPLIED", BOSS, PLAYER, 6306, "Gift")
expectTrue("neuer Versuch zählt neu", #auras() == 2 and auras()[2]:find('"n":1', 1, true) ~= nil)
expect("keine Lua-Fehler", #wow.errors, 0)
