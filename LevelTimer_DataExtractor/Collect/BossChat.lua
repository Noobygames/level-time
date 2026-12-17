-- Bosskampf-Mitschnitt (LT-708), Texte von Bossen: Zeile "chat" mit event, text, speaker (Sprecher), npc (NPC-ID aus der
-- Sprecher-GUID), target (nur RAID_BOSS_*: angesprochener Spieler), time (Anzeigedauer in Sekunden). Quellen:
-- RAID_BOSS_EMOTE/RAID_BOSS_WHISPER (Bossmeldung am Bildschirm, "Der Boss ... auf EUCH"), CHAT_MSG_RAID_BOSS_EMOTE/
-- _WHISPER, CHAT_MSG_MONSTER_YELL/EMOTE/SAY/WHISPER (Rufe, Gespräche vor dem Pull) und ENCOUNTER_WARNING (Blizzards
-- Boss-Warnung, neu auf Forever: text, caster, target, spell; alles außer Spielername/Anzeigedauer ist im Kampf geheim).
-- Geheimer Text zählt als secrets.chat; die Zeile bleibt (Zeitpunkt zählt), das Feld text entfällt.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local function npcOf(guid)
  local _, npcID = X.ParseGuid(guid)
  return npcID
end

for _, event in ipairs({ "RAID_BOSS_EMOTE", "RAID_BOSS_WHISPER" }) do
  X.On(event, function(text, playerName, displayTime)
    BossLog.Add("chat", { event = event, text = BossLog.Read("chat", text), target = BossLog.Read("chat", playerName),
      time = X.Readable(displayTime) })
  end)
end

for _, event in ipairs({ "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_RAID_BOSS_WHISPER", "CHAT_MSG_MONSTER_YELL",
  "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_WHISPER", "CHAT_MSG_MONSTER_PARTY" }) do
  X.On(event, function(text, speaker, _, _, target, _, _, _, _, _, _, guid)
    BossLog.Add("chat", { event = event, text = BossLog.Read("chat", text), speaker = BossLog.Read("chat", speaker),
      target = BossLog.Read("chat", target), npc = npcOf(BossLog.Read("chat", guid)) })
  end)
end

X.On("ENCOUNTER_WARNING", function(info)
  if type(info) ~= "table" or X.IsSecret(info) then
    BossLog.Read("chat", info)
    BossLog.Add("warning", {})
    return
  end
  BossLog.Add("warning", { text = BossLog.Read("chat", info.text), caster = BossLog.Read("chat", info.casterName),
    npc = npcOf(BossLog.Read("chat", info.casterGUID)), target = BossLog.Read("chat", info.targetName),
    spell = BossLog.Read("chat", info.tooltipSpellID), icon = BossLog.Read("chat", info.iconFileID),
    deadly = BossLog.Read("chat", info.isDeadly), time = X.Readable(info.duration or info.displayTime),
    severity = X.Readable(info.severity), show = X.Readable(info.shouldShowWarning),
    sound = X.Readable(info.shouldPlaySound == nil and info.enableBossEmoteWarningSound or info.shouldPlaySound) })
end)
