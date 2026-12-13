-- Wählbare Alarmtöne: Blizzards Datei-IDs (nichts gebündelt), nach Kategorie gruppiert (docs/research/sounds.md).
-- Eintrag { file = Datei-ID, name = Teil des Textschlüssels CT_SOUND_<name>, category = Schlüssel aus CATEGORIES }.
-- Länger als ca. 3 s (AddAuraSound kappt nach 5 s): FOGHORN, SCOURGE, LEVELUP, BELL_*, GONG, DWARF_HORN.
-- Ob der Forever-Client alle Dateien hat, klärt die Prüfung LT668.sounds.fileIds.
CooldownTimeCore.Define("UI/SoundList", function(_, ns)

local SoundList = {}
ns.SoundList = SoundList

-- Reihenfolge der Gruppen in der Auswahl; Überschrift = CT_SOUND_CAT_<KATEGORIE>
SoundList.CATEGORIES = { "WARN", "READY", "SIGNAL", "VOICE" }

SoundList.ENTRIES = {
  { file = 567397, name = "RAID", category = "WARN" },          -- RaidWarning.ogg
  { file = 567394, name = "BOSS", category = "WARN" },          -- RaidBossWarning.ogg
  { file = 567488, name = "PVP", category = "WARN" },           -- PVPWARNING.ogg
  { file = 567401, name = "AGGRO_WARN", category = "WARN" },    -- Aggro_Enter_Warning_State.ogg
  { file = 567471, name = "AGGRO_PULL", category = "WARN" },    -- Aggro_Pulled_Aggro.ogg
  { file = 567436, name = "ALARM1", category = "WARN" },        -- AlarmClockWarning1.ogg
  { file = 567399, name = "ALARM", category = "WARN" },         -- AlarmClockWarning2.ogg
  { file = 567458, name = "ALARM3", category = "WARN" },        -- AlarmClockWarning3.ogg
  { file = 567450, name = "GM", category = "WARN" },            -- GM_ChatWarning.ogg
  { file = 567415, name = "ERROR", category = "WARN" },         -- Error.ogg
  { file = 567459, name = "QUEST_FAILED", category = "WARN" },  -- igQuestFailed.ogg
  { file = 567094, name = "FOGHORN", category = "WARN" },       -- LightHouseFogHorn.ogg
  { file = 567386, name = "SCOURGE", category = "WARN" },       -- scourge_horn.ogg
  { file = 567409, name = "READY", category = "READY" },        -- ReadyCheck.ogg
  { file = 567513, name = "ROLE", category = "READY" },         -- LFG_RoleCheck.ogg
  { file = 567465, name = "DUNGEON", category = "READY" },      -- LFG_DungeonReady.ogg
  { file = 568011, name = "BG_READY", category = "READY" },     -- PVPThroughQueue.ogg
  { file = 568587, name = "QUEUE", category = "READY" },        -- PVPEnterQueue.ogg
  { file = 567439, name = "QUEST_DONE", category = "READY" },   -- iQuestComplete.ogg
  { file = 567476, name = "AUTO_QUEST", category = "READY" },   -- AutoQuestComplete.ogg
  { file = 567431, name = "LEVELUP", category = "READY" },      -- LevelUp.ogg
  { file = 567478, name = "LEVELUP2", category = "READY" },     -- levelup2.ogg
  { file = 568667, name = "RESURRECT", category = "READY" },    -- Resurrection.ogg
  { file = 567516, name = "QUEST_UPDATE", category = "SIGNAL" },  -- iQuestUpdate.ogg
  { file = 567416, name = "PING", category = "SIGNAL" },        -- MapPing.ogg
  { file = 567421, name = "WHISPER", category = "SIGNAL" },     -- iTellMessage.ogg
  { file = 567402, name = "BNET", category = "SIGNAL" },        -- UI_BnetToast.ogg
  { file = 567474, name = "COUNT_TICK", category = "SIGNAL" },  -- UI_BattlegroundCountdown_Timer.ogg
  { file = 567438, name = "COUNT_END", category = "SIGNAL" },   -- UI_BattlegroundCountdown_End.ogg
  { file = 567466, name = "FLAG_TAKEN", category = "SIGNAL" },  -- PVPFlagTakenMono.ogg
  { file = 567434, name = "FLAG_CAPTURED", category = "SIGNAL" },  -- PVPFlagCapturedmono.ogg
  { file = 567428, name = "COINS", category = "SIGNAL" },       -- LootCoinSmall.ogg
  { file = 567455, name = "MAGIC", category = "SIGNAL" },       -- MagicClick.ogg
  { file = 569772, name = "FIZZLE", category = "SIGNAL" },      -- FizzleHolyA.ogg
  { file = 566564, name = "BELL_ALLIANCE", category = "SIGNAL" },  -- BellTollAlliance.ogg
  { file = 565853, name = "BELL_HORDE", category = "SIGNAL" },  -- BellTollHorde.ogg
  { file = 568154, name = "HANDBELL", category = "SIGNAL" },    -- ShaysBell.ogg
  { file = 565564, name = "GONG", category = "SIGNAL" },        -- G_GongTroll01.ogg
  { file = 566064, name = "DWARF_HORN", category = "SIGNAL" },  -- DwarfHorn.ogg
  { file = 556000, name = "MURLOC", category = "VOICE" },       -- mMurlocAggroOld.ogg
}
end)
