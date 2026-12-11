-- Bosskampf-Mitschnitt (LT-708), Zeile "snapshot" zu Beginn jedes Kampfversuchs (ENCOUNTER_START, Pull): was der Client
-- an diesem Abend kann. Bossleiste und Boss-Warnungen (Schalter, Ereignisse, Anzahl), aktive Addon-Beschränkungen
-- (C_RestrictedActions Typ 0-5 als Text "Combat,Encounter,..."), Chat-Sperre, Kampflog, Geheimhaltung für boss1/target
-- (C_Secrets), welche boss1-5 existieren. Dazu "restriction" je ADDON_RESTRICTION_STATE_CHANGED (type, state 0/1/2).
-- Fehlende API = nil (Feld fehlt), Geheimes = secrets.snapshot.
local _, X = ...
local BossLog = X.BossLog
if not BossLog then return end

local RESTRICTION_TYPES = { [0] = "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map", "Chat" }
local MAX_BOSS_UNITS = 5

-- Funktion unter Pfad geschützt aufrufen; false/0 bleiben erhalten (X.Call würde false zu nil machen)
local function call(path, ...)
  local fn = X.Api(path)
  if not fn then return nil end
  local ok, value = pcall(fn, ...)
  if not ok then return nil end
  return BossLog.Read("snapshot", value)
end

local function activeRestrictions()
  if not X.Api("C_RestrictedActions.IsAddOnRestrictionActive") then return nil end
  local active = {}
  for restriction = 0, #RESTRICTION_TYPES do
    if call("C_RestrictedActions.IsAddOnRestrictionActive", restriction) == true then
      active[#active + 1] = RESTRICTION_TYPES[restriction]
    end
  end
  return table.concat(active, ",")
end

local function bossUnits()
  local present = {}
  for i = 1, MAX_BOSS_UNITS do
    if UnitExists("boss" .. i) then present[#present + 1] = i end
  end
  return table.concat(present, ",")
end

local function eventCount()
  local list = call("C_EncounterTimeline.GetEventList")
  return type(list) == "table" and #list or nil
end

-- Felder der Zeile; auch für die Prüfungen LT708.raid.* (Debug/DebugChecks.lua)
function BossLog.SnapshotFields(reason)
  return { reason = reason,
    timelineAvailable = call("C_EncounterTimeline.IsFeatureAvailable"), timelineEnabled = call("C_EncounterTimeline.IsFeatureEnabled"),
    warningsAvailable = call("C_EncounterWarnings.IsFeatureAvailable"), warningsEnabled = call("C_EncounterWarnings.IsFeatureEnabled"),
    showTimeline = call("C_InstanceEncounter.ShouldShowTimelineForEncounter"),
    timelineEvents = eventCount(), timelineHasEvents = call("C_EncounterTimeline.HasAnyEvents"),
    timelineEventValid = call("C_EventUtils.IsEventValid", "ENCOUNTER_TIMELINE_EVENT_ADDED"),
    warningEventValid = call("C_EventUtils.IsEventValid", "ENCOUNTER_WARNING"),
    restrictions = activeRestrictions(), chatLockdown = call("C_ChatInfo.InChatMessagingLockdown"),
    combatLogRestricted = call("C_CombatLog.IsCombatLogRestricted"), combatLog = X.GET_COMBAT_EVENT ~= nil,
    bossUnits = bossUnits(),
    bossCastSecret = call("C_Secrets.ShouldUnitSpellCastingBeSecret", "boss1"),
    bossIdentitySecret = call("C_Secrets.ShouldUnitIdentityBeSecret", "boss1"),
    targetIdentitySecret = call("C_Secrets.ShouldUnitIdentityBeSecret", "target"),
    aurasSecret = call("C_Secrets.ShouldAurasBeSecret") }
end

local function snapshot(reason) BossLog.Add("snapshot", BossLog.SnapshotFields(reason)) end

X.On("ENCOUNTER_START", function() snapshot("encounter") end)
X.On("PLAYER_REGEN_DISABLED", function()
  local fight = BossLog.Fight()
  if fight and fight.kind == "pull" and fight.lines == 1 then snapshot("pull") end  -- nur gleich nach dem Pullbeginn
end)

X.On("ADDON_RESTRICTION_STATE_CHANGED", function(restriction, state)
  restriction = X.Readable(restriction)
  BossLog.Add("restriction", { type = restriction, name = RESTRICTION_TYPES[restriction], state = X.Readable(state) })
end)
