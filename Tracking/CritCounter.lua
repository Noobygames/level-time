-- Zählt kritische Treffer und Heilungen des Spielers (LT-573), die Crit-Quote, den höchsten Crit je Bereich und den
-- Rekord des Charakters (ns.character.critRecord, mit Zaubername); ein neuer Rekord löst die Einblendung "critRecord" aus.
-- Aktiv nur mit showCrits oder alertCritRecord. Zwei Pfade, einmal beim Laden gewählt (CritCounter.Source()):
--   combatlog  Classic Era: COMBAT_LOG_EVENT_UNFILTERED, nur Ereignisse mit dem Spieler als Quelle (kein Begleiter).
--              SWING_DAMAGE: Betrag 12, kritisch 18; SPELL_/RANGE_/SPELL_PERIODIC_DAMAGE: Name 13, Betrag 15, kritisch 21;
--              SPELL_(PERIODIC_)HEAL: Name 13, Betrag 15, kritisch 18 (Feldnummern nach dem Zeitstempel = 1).
--   unitcombat Forever/Retail: kein lesbares Kampflog. UNIT_COMBAT(unit, event, flagText, amount) meldet für die
--              getroffene Einheit WOUND (Schaden) oder HEAL, flagText "CRITICAL" = Crit. Der Betrag ist dort geheim
--              (Höchstwert und Rekord nur, wenn er lesbar ist). Wer trifft, verrät das Ereignis nicht: gezählt wird nur
--              eindeutig Eigenes, nämlich allein (keine Gruppe), ohne Begleiter und kurz nach einem eigenen Schlag
--              (PLAYER_SWING) oder erfolgreichen Zauber (ATTRIBUTION_WINDOW). Schaden nur auf das Ziel, Heilung nur auf
--              den Spieler selbst; Heilung anderer ist nie eindeutig.
-- shortcut: Namensplaketten (nicht anvisierte Gegner, Flächenschaden) zählen auf Forever nicht; nachrüsten, falls
-- die Quote zu niedrig wirkt.
local _, ns = ...

ns.RegisterDefaults({
  settings = { showCrits = false, alertCritRecord = false },
  counters = { critHits = 0, critHeals = 0, critCandidates = 0, critMaxDamage = 0, critMaxHeal = 0 },
})
local Stats = ns.Stats

local CritCounter = {}
ns.CritCounter = CritCounter

local SOURCE_COMBATLOG, SOURCE_UNIT_COMBAT = "combatlog", "unitcombat"
local DAMAGE, HEAL = "damage", "heal"
local ATTRIBUTION_WINDOW = 1.0  -- Sekunden nach eigenem Schlag oder Zauber, in denen ein Treffer als eigener gilt

local source = (ns.Client.CombatLogEventInfo and not ns.Client.IsRetail() and not ns.Client.IsForever())
  and SOURCE_COMBATLOG or SOURCE_UNIT_COMBAT  -- Forever: Kampflog-Abruf fehlt oder ist geheim

function CritCounter.Source() return source end

-- Beträge (Höchstwert, Rekord) gibt es nur im Kampflog; UNIT_COMBAT meldet sie im Kampf geheim (Forever, Retail)
function CritCounter.HasAmounts() return source == SOURCE_COMBATLOG end

local COUNTERS = {
  [DAMAGE] = { crits = Stats.CRIT_HITS, max = Stats.CRIT_MAX_DAMAGE, alert = "critRecord" },
  [HEAL] = { crits = Stats.CRIT_HEALS, max = Stats.CRIT_MAX_HEAL, alert = "critRecordHeal" },
}

-- Rekord des Charakters als Text "1,2k (Feuerball)"; nil ohne Rekord. kind = "damage" oder "heal".
function CritCounter.RecordText(kind)
  local record = ns.character and ns.character.critRecord[kind]
  if not record then return nil end
  local amount = ns.Format.Number(record.amount)
  return record.spell and string.format("%s (%s)", amount, record.spell) or amount
end

-- Neuer Rekord des Charakters; die Einblendung nur, wenn ein früherer Rekord übertroffen wurde
local function checkRecord(kind, amount, spell)
  local records = ns.character.critRecord
  local old = records[kind]
  if old and amount <= old.amount then return end
  records[kind] = { amount = amount, spell = spell, time = time() }
  ns.Debug("crits", "new %s record %s (%s)", kind, amount, spell)
  if old then ns.Alerts.Raise(COUNTERS[kind].alert, CritCounter.RecordText(kind)) end
end

-- Ein Treffer oder eine Heilung des Spielers. amount/spell nur lesbar (nil = unbekannt), critical = true bei Crit.
local function tally(kind, critical, amount, spell)
  Stats.Increment(Stats.CRIT_CANDIDATES)
  if not critical then return end
  local counters = COUNTERS[kind]
  Stats.Increment(counters.crits)
  if type(amount) ~= "number" or amount <= 0 then return end
  Stats.SetMax(counters.max, amount)
  checkRecord(kind, amount, spell)
end

-- Werte aus dem Kampflog oder von UNIT_COMBAT: geheime fallen weg (nil)
local function readable(value)
  if ns.IsSecret(value) then return nil end
  return value
end

local function meleeLabel() return ns.L.CRIT_MELEE end

---------------------------------------------------------------------------
-- Pfad Kampflog (Classic Era)
---------------------------------------------------------------------------
local getCombatLogEventInfo = ns.Client.CombatLogEventInfo
local playerGUID
local SPELL_DAMAGE_EVENTS = { SPELL_DAMAGE = true, RANGE_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true }
local HEAL_EVENTS = { SPELL_HEAL = true, SPELL_PERIODIC_HEAL = true }

-- Läuft für jedes Kampflog-Event: zuerst der billigste Abbruch (Quelle ist nicht der Spieler)
local function onCombatLogEvent()
  local ok, _, subevent, _, sourceGUID, _, _, _, _, _, _, _, a12, a13, _, a15, _, _, a18, _, _, a21 =
    pcall(getCombatLogEventInfo)
  if not ok or not playerGUID or ns.IsSecret(sourceGUID) or sourceGUID ~= playerGUID then return end
  if subevent == "SWING_DAMAGE" then
    tally(DAMAGE, readable(a18) == true, readable(a12), meleeLabel())
  elseif SPELL_DAMAGE_EVENTS[subevent] then
    tally(DAMAGE, readable(a21) == true, readable(a15), readable(a13))
  elseif HEAL_EVENTS[subevent] then
    tally(HEAL, readable(a18) == true, readable(a15), readable(a13))
  end
end

local combatLogFrame = CreateFrame("Frame")
ns.SetEventScript(combatLogFrame, "COMBAT_LOG_EVENT_UNFILTERED CritCounter", onCombatLogEvent)

local function setCombatLog(active)
  if active then
    pcall(combatLogFrame.RegisterEvent, combatLogFrame, "COMBAT_LOG_EVENT_UNFILTERED")
  else
    combatLogFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
  end
end

---------------------------------------------------------------------------
-- Pfad UNIT_COMBAT (Forever, Retail)
---------------------------------------------------------------------------
-- flagText von Treffern, die Schaden oder Heilung anrichten (Fehlschlag, Ausweichen, Absorbieren ... kommen als WOUND
-- mit Betrag 0, der Betrag selbst kann geheim sein)
local HIT_FLAGS = { [""] = true, CRITICAL = true, GLANCING = true, CRUSHING = true, BLOCK_REDUCED = true }
local SWING_TYPE_RANGED = 2  -- Enum.PlayerSwingType (PLAYER_SWING)

local actionAt, actionLabel  -- letzter eigener Schlag oder Zauber (GetTime) und sein Name
local lastSample = {}        -- für den Debug-Check: das zuletzt gesehene UNIT_COMBAT, nie der geheime Betrag selbst

function CritCounter.LastSample() return lastSample end

local function noteAction(label)
  actionAt, actionLabel = GetTime(), label
end

-- Eindeutig eigen: allein, ohne Begleiter, kurz nach einem eigenen Schlag oder Zauber
local function isOwnAction()
  if not actionAt or GetTime() - actionAt > ATTRIBUTION_WINDOW then return false end
  local grouped, hasPet = IsInGroup(), UnitExists("pet")
  return not ns.IsSecret(grouped) and not grouped and not ns.IsSecret(hasPet) and not hasPet
end

local function onUnitCombat(unit, event, flagText, amount)
  local sample = lastSample
  sample.unit, sample.event, sample.time = readable(unit), readable(event), GetTime()
  sample.flagText, sample.amountSecret, sample.attributed = readable(flagText), ns.IsSecret(amount), false
  local kind
  if sample.event == "WOUND" and sample.unit == "target" then
    kind = DAMAGE
  elseif sample.event == "HEAL" and sample.unit == "player" then
    kind = HEAL
  end
  local flag = sample.flagText or ""
  if not kind or not HIT_FLAGS[flag] or not isOwnAction() then return end
  sample.attributed = true
  tally(kind, flag == "CRITICAL", readable(amount), actionLabel)
end

local events = ns.NewEventGroup()
if C_SwingTimer then  -- PLAYER_SWING gibt es nur in WoW Forever
  events.Add("PLAYER_SWING", nil, function(_, swingType)
    if ns.IsSecret(swingType) then return end
    noteAction(swingType ~= SWING_TYPE_RANGED and meleeLabel() or nil)
  end)
end
events.Add("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, spellId)
  local name = not ns.IsSecret(spellId) and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellId)
  noteAction(type(name) == "string" and not ns.IsSecret(name) and name or nil)
end)
events.Add("UNIT_COMBAT", { "target", "player" }, onUnitCombat)

ns.OnLogin(function()
  playerGUID = UnitGUID("player")
  if ns.IsSecret(playerGUID) then playerGUID = nil end
end)

ns.RegisterApply(function(db)
  local active = db.showCrits == true or db.alertCritRecord == true
  if source == SOURCE_COMBATLOG then
    setCombatLog(active)
  else
    events.SetActive(active)
  end
end)
