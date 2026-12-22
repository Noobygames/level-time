-- Reichweiten-Anzeige am Zielrahmen (Roadmap 447): Kompakte Entfernungsanzeige (0-10, 10-11, 11-28, 28+) am
-- Zielrahmen; die Schwellen von CheckInteractDistance sind Yards, die Einheit kommt aus L.TARGET_RANGE_DISTANCE
-- (englisch "yd", sonst "m" wie im Spiel). Gedrosselt über ns.Every(0.25) nur bei vorhandenem Ziel.
-- Nutzt CheckInteractDistance mit Schutz vor geheimen Werten (ns.IsSecret). In der Kampfsperre ist das geschützt;
-- dort (LT-661) zählt die Reichweite des Angriffszaubers mit der größten Reichweite auf den Leisten: "0-30" bzw. "30+"
-- (Heilzauber prüfen gegen Gegner keine Reichweite).
-- Den Platz wählen wir außerhalb des Kampfs, C_ActionBar.EnableActionRangeCheck meldet dann ACTION_RANGE_CHECK_UPDATE
-- (slot, isInRange, checksRange; laut Doku ohne Secret-Flags, im Kampf ungeprüft: Debug-Check LT661.range.event).
-- Zuerst gilt C_ActionBar.IsActionInRange (Blizzard kann die Event-Prüfung des Platzes abschalten, wenn ein Knopf ihn
-- verlässt; dann wäre der Event-Stand veraltet), das Event nur, wenn die Abfrage nichts Lesbares liefert. Abgeschaltet
-- wird der Platz nie: Blizzards Aktionsknöpfe schalten ihn selbst ein und aus (ActionBarButtonRangeCheckFrameMixin),
-- ein Ausschalten von uns nähme ihnen die Anzeige.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    showTargetRange = false,
  },
})

local TargetRange = {}
ns.TargetRange = TargetRange

local function checkDistance(unit, index)
  if not CheckInteractDistance then return false end
  local ok, val = pcall(CheckInteractDistance, unit, index)
  if not ok or ns.IsSecret(val) then return false end
  return val == true
end

local rangeSlot, rangeYards  -- Aktionsplatz mit der größten Zauber-Reichweite, außerhalb des Kampfs gewählt
local slotsDirty = true
local inRange                -- letzter lesbarer Stand aus ACTION_RANGE_CHECK_UPDATE; nil = unbekannt
local lastRangeEvent = {}    -- fürs Debug-Log: was das Event zuletzt brachte
local lastPoll = {}          -- fürs Debug-Log: was IsActionInRange zuletzt brachte

local function spellRange(slot)
  local actionType, id = GetActionInfo(slot)
  if ns.IsSecret(actionType) or ns.IsSecret(id) or actionType ~= "spell" then return nil end
  local helpful = C_Spell and C_Spell.IsSpellHelpful and C_Spell.IsSpellHelpful(id)
  if not ns.IsSecret(helpful) and helpful then return nil end
  local minRange, maxRange
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    minRange, maxRange = info and info.minRange, info and info.maxRange
  elseif GetSpellInfo then
    minRange, maxRange = select(5, GetSpellInfo(id))
  end
  -- mit Mindestreichweite (Schießen, Sturmangriff) meldete IsActionInRange im Nahkampf "außer Reichweite"
  if ns.IsSecret(minRange) or minRange ~= 0 then return nil end
  if ns.IsSecret(maxRange) or type(maxRange) ~= "number" or maxRange <= 0 then return nil end
  return maxRange
end

local function chooseRangeSlot()
  slotsDirty = false
  if not (C_ActionBar and C_ActionBar.EnableActionRangeCheck and GetActionInfo) then return end
  local bestSlot, bestRange
  for _, button in ipairs(ns.ActionBars.Buttons()) do
    local slot = button.action
    local range = type(slot) == "number" and not ns.IsSecret(slot) and spellRange(slot) or nil
    if range and (not bestRange or range > bestRange) then bestSlot, bestRange = slot, range end
  end
  if bestSlot ~= rangeSlot then inRange = nil end
  rangeSlot, rangeYards = bestSlot, bestRange
  ns.Debug("targetRange", "range slot %s, %s yd", bestSlot, bestRange)
  if bestSlot then C_ActionBar.EnableActionRangeCheck(bestSlot, true) end
end

local function readable(value)
  return value ~= nil and not ns.IsSecret(value)
end

-- Im Kampf: nur über den Zauber auf dem gewählten Platz
local function combatEstimate(unit)
  if unit ~= "target" or not rangeSlot then return nil end
  local within
  if C_ActionBar and C_ActionBar.IsActionInRange then
    local ok, value = pcall(C_ActionBar.IsActionInRange, rangeSlot, unit)
    lastPoll.ok, lastPoll.secret, lastPoll.isNil = ok, ok and ns.IsSecret(value), ok and value == nil
    if ok and readable(value) then within = value == true end
  end
  if within == nil then within = inRange end
  if within == nil then return nil end
  local band = within and ("0-" .. rangeYards) or (rangeYards .. "+")
  return string.format(ns.L.TARGET_RANGE_DISTANCE, band)
end

function TargetRange.Estimate(unit)
  unit = unit or "target"
  if not UnitExists(unit) then return nil end
  local dead = UnitIsDeadOrGhost(unit)
  if not ns.IsSecret(dead) and dead == true then return nil end
  -- CheckInteractDistance ist in der Kampfsperre geschützt: WoW meldet ADDON_ACTION_BLOCKED, pcall fängt das nicht
  if InCombatLockdown() then return combatEstimate(unit) end

  local band = checkDistance(unit, 3) and "0-10" or checkDistance(unit, 2) and "10-11"
    or checkDistance(unit, 1) and "11-28" or "28+"
  return string.format(ns.L.TARGET_RANGE_DISTANCE, band)
end

local frame = CreateFrame("Frame", ns.GlobalName("TargetRange"), UIParent)
frame:SetSize(70, 20)
frame:SetClampedToScreen(true)
frame:Hide()

local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
text:SetPoint("CENTER", frame, "CENTER", 0, 0)
ns.Widgets.SetTextIfChanged(text, "")

TargetRange.frame = frame
TargetRange.text = text

function TargetRange.Frame()
  return frame
end

function TargetRange.Text()
  return text:GetText()
end

-- Fürs Debug-Log (LT-661): gewählter Platz und letztes Event
function TargetRange.RangeState()
  return { slot = rangeSlot, yards = rangeYards, inRange = inRange, lastEvent = lastRangeEvent, lastPoll = lastPoll }
end

local previewing = false

function TargetRange.Update()
  if previewing then return end
  if not ns.db or not ns.db.showTargetRange then
    frame:Hide()
    return
  end
  if slotsDirty and not InCombatLockdown() then chooseRangeSlot() end
  local range = TargetRange.Estimate("target")
  if not range then
    frame:Hide()
  else
    ns.Widgets.SetTextIfChanged(text, range)
    frame:Show()
  end
end

local function preview(editing)
  previewing = editing
  if editing then
    ns.Widgets.SetTextIfChanged(text, "10-11 m")
    frame:Show()
  else
    TargetRange.Update()
  end
end

ns.Frames.Register({
  id = "targetRange",
  frame = frame,
  label = "COMFORT_TARGET_RANGE",
  labelKey = "COMFORT_TARGET_RANGE",
  default = { "CENTER", "CENTER", 0, -120 },
  defaultScale = 1,
  settingsPage = "COMFORT_PAGE_FRAMES",
  clickable = true,
  dragWhenUnlocked = true,
  actionsTip = true,
  preview = preview,
  hide = function() ns.Set("showTargetRange", false) end,
})

-- feuert für alle Leistenknöpfe mit Reichweitenprüfung: nur angemeldet, solange die Anzeige an ist
local rangeEvents = ns.NewEventGroup()
rangeEvents.Add("ACTION_RANGE_CHECK_UPDATE", nil, function(slot, isInRange, checksRange)
  if ns.IsSecret(slot) or slot ~= rangeSlot then return end
  lastRangeEvent.inRangeSecret, lastRangeEvent.checksRangeSecret = ns.IsSecret(isInRange), ns.IsSecret(checksRange)
  lastRangeEvent.inCombat, lastRangeEvent.time = InCombatLockdown(), GetTime()
  if not readable(isInRange) or not readable(checksRange) or not checksRange then
    inRange = nil
  else
    inRange = isInRange == true
  end
end)
for _, event in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" }) do
  ns.RegisterEvent(event, function() slotsDirty = true end)
end

ns.RegisterEvent("PLAYER_TARGET_CHANGED", function()
  inRange = nil  -- neues Ziel: bis zum nächsten Event gilt IsActionInRange
  if ns.db and ns.db.showTargetRange then
    TargetRange.Update()
  end
end)

ns.Every(0.25, function()
  TargetRange.Update()
end, function(db) return db.showTargetRange end)

ns.RegisterApply(function(db)
  rangeEvents.SetActive(db.showTargetRange == true)
  if not db.showTargetRange then
    inRange = nil
    frame:Hide()
  else
    TargetRange.Update()
  end
end)
