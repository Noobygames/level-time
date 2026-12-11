-- Notfall bei wenig Leben (Roadmap 267, Einstellung emergencyHighlight, Standard aus), wie RXP: sobald das Leben unter
-- die Beinahe-Tod-Schwelle fällt (NearDeath.LOW_HEALTH), leuchten die Aktionsknöpfe mit Heiltrank, Gesundheitsstein oder
-- Notfallzauber, und der Bildschirmrand wird rot. Aus, sobald das Leben über EXIT_HEALTH steigt oder man stirbt.
-- Wo UnitHealth lesbar ist (NearDeath.IsAvailable: Classic Era und TBC), entscheidet der Wert mit Abstand (Hysterese).
-- In Retail und WoW Forever ist das Leben des Spielers immer geheim (generierte Doku, SecretReturns). Dort nur Anzeige
-- (LT-660): Rand und Knopf-Rahmen sind dauerhaft gezeigt, ihre Alpha kommt ungelesen aus UnitHealthPercent mit einer
-- Stufenkurve (1 unter der Schwelle, sonst 0; SetAlpha nimmt geheime Werte, AllowedWhenTainted). Ohne Vergleich gibt es
-- dort keinen Abstand und keinen Zähler (Beinahe-Tode bleiben aus).
-- Quellen (Blizzard_ActionBar/Shared/ActionButton.lua, alle Clients): Knöpfe tragen ihren Aktionsplatz in button.action,
-- GetActionInfo(platz) liefert Art ("item", "spell", "macro") und ID. Makros werden nicht ausgewertet.
-- Die Markierungen sind eigene, ungeschützte Kind-Frames der Knöpfe (wie Glow-Bibliotheken); zeigen/verstecken geht
-- auch im Kampf, Blizzards Knöpfe selbst werden nicht verändert.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    emergencyHighlight = false,
  },
})

local Emergency = {}
ns.Emergency = Emergency

local EXIT_HEALTH = 0.15   -- Abstand zur Schwelle, damit schwankendes Leben nicht flackert
local EDGE_SIZE = 48       -- Breite des roten Rands in Pixeln
local EDGE_ALPHA = 0.35
local GLOW_SIZE = 3        -- Rahmenstärke um markierte Knöpfe
local GLOW_ALPHA = 0.9
local STEP_OFFSET = 0.001  -- Stufenkurven springen schon bei Gleichheit auf den nächsten Punkt: Schwelle selbst zählt mit

-- Eigene Liste: Heiltränke und Gesundheitssteine (Classic Era, TBC), Item-IDs
Emergency.ITEMS = {
  118, 858, 929, 1710, 3928, 13446, 4596, 17348, 17349,  -- Heiltränke von schwach bis erheblich, Heiltränke (PvP)
  22829, 32947,                                          -- TBC: Superheiltrank, Auchenai-Heiltrank
  5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009,  -- Gesundheitssteine (auch mit Talent verbessert)
  5510, 19010, 19011, 9421, 19012, 19013, 22103, 22104, 22105,
}
-- Notfallzauber (Rang 1; verglichen wird über den Namen, damit alle Ränge passen)
Emergency.SPELLS = {
  642, 498, 633, 1022,   -- Paladin: Gottesschild, Göttlicher Schutz, Handauflegung, Segen des Schutzes
  13908, 17,             -- Priester: Verzweifeltes Gebet, Machtwort: Schild
  11958, 45438,          -- Magier: Eisblock (Classic-Talent, TBC)
  5277, 1856,            -- Schurke: Entrinnen, Verschwinden
  5384,                  -- Jäger: Totstellen
  871, 12975,            -- Krieger: Schildwall, Letztes Gefecht
  6789,                  -- Hexenmeister: Todesmantel
  22842, 22812,          -- Druide: Rasende Regeneration, Baumrinde
  16188,                 -- Schamane: Schnelligkeit der Natur
}

local itemSet = {}
for _, itemId in ipairs(Emergency.ITEMS) do itemSet[itemId] = true end
local spellNames  -- [Name] = true, beim ersten Gebrauch aus der Client-Sprache

local active = false
local dirty = true      -- Leisten neu durchsuchen (Platz, Seite oder Haltung geändert)
local marked = {}       -- markierte Knöpfe
local glows = {}        -- [Knopf] = eigener Rahmen
local edge              -- roter Bildschirmrand
local displayAlpha = 1  -- Alpha von Rand und Rahmen; im Nur-Anzeige-Modus geheim, wird nie gelesen
local lowHealthCurve

-- Leben geheim, aber per Kurve anzeigbar (Retail, Forever)
local function isDisplayOnly()
  return not ns.NearDeath.IsAvailable() and UnitHealthPercent ~= nil and C_CurveUtil ~= nil
    and C_CurveUtil.CreateCurve ~= nil and Enum ~= nil and Enum.LuaCurveType ~= nil
end
Emergency.IsDisplayOnly = isDisplayOnly

function Emergency.IsAvailable()
  return ns.NearDeath.IsAvailable() or isDisplayOnly()
end

-- 1 unter der Beinahe-Tod-Schwelle, sonst 0, als (geheimer) Wert direkt für SetAlpha
local function lowHealthAlpha()
  if not lowHealthCurve then
    lowHealthCurve = C_CurveUtil.CreateCurve()
    lowHealthCurve:SetType(Enum.LuaCurveType.Step)
    lowHealthCurve:AddPoint(0, 1)
    lowHealthCurve:AddPoint(ns.NearDeath.LOW_HEALTH + STEP_OFFSET, 0)
  end
  local ok, alpha = pcall(UnitHealthPercent, "player", true, lowHealthCurve)
  if ok then return alpha end
  ns.Debug("emergency", "UnitHealthPercent failed: %s", alpha)
  return 0
end

local function spellName(spellId)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
  return GetSpellInfo and (GetSpellInfo(spellId)) or nil
end

local function emergencySpellNames()
  if spellNames then return spellNames end
  spellNames = {}
  for _, spellId in ipairs(Emergency.SPELLS) do
    local name = spellName(spellId)
    if type(name) == "string" and not ns.IsSecret(name) then spellNames[name] = true end
  end
  return spellNames
end

-- Gehört die Aktion auf diesem Platz in den Notfall?
function Emergency.IsEmergencyAction(slot)
  if type(slot) ~= "number" or not GetActionInfo then return false end
  local actionType, id = GetActionInfo(slot)
  if ns.IsSecret(actionType) or ns.IsSecret(id) then return false end
  if actionType == "item" then return itemSet[id] == true end
  if actionType == "spell" then
    local name = spellName(id)
    return type(name) == "string" and not ns.IsSecret(name) and emergencySpellNames()[name] == true
  end
  return false
end

-- Vier gleich breite Linien um den Knopf
local function glowFor(button)
  if glows[button] then return glows[button] end
  local glow = CreateFrame("Frame", nil, button)
  glow:SetAllPoints(button)
  glow:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
  local sides = {
    { "TOPLEFT", "TOPRIGHT", 0, GLOW_SIZE }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, GLOW_SIZE },
    { "TOPLEFT", "BOTTOMLEFT", GLOW_SIZE, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", GLOW_SIZE, 0 },
  }
  for _, side in ipairs(sides) do
    local line = glow:CreateTexture(nil, "OVERLAY")
    local glowColor = ns.Theme.COLORS.good
    line:SetColorTexture(glowColor[1], glowColor[2], glowColor[3], GLOW_ALPHA)
    line:SetPoint(side[1])
    line:SetPoint(side[2])
    if side[3] > 0 then line:SetWidth(side[3]) else line:SetHeight(side[4]) end
  end
  glow:Hide()
  glows[button] = glow
  return glow
end

local function edgeFrame()
  if edge then return edge end
  edge = CreateFrame("Frame", ns.GlobalName("Emergency"), UIParent)
  edge:SetAllPoints(UIParent)
  edge:SetFrameStrata("BACKGROUND")
  local sides = {
    { "TOPLEFT", "TOPRIGHT", nil, EDGE_SIZE }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, EDGE_SIZE },
    { "TOPLEFT", "BOTTOMLEFT", EDGE_SIZE, nil }, { "TOPRIGHT", "BOTTOMRIGHT", EDGE_SIZE, nil },
  }
  for _, side in ipairs(sides) do
    local bar = edge:CreateTexture(nil, "BACKGROUND")
    local edgeColor = ns.Theme.COLORS.bad
    bar:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], EDGE_ALPHA)
    bar:SetPoint(side[1])
    bar:SetPoint(side[2])
    if side[3] then bar:SetWidth(side[3]) else bar:SetHeight(side[4]) end
  end
  edge:Hide()
  return edge
end

local function applyAlpha()
  if edge then edge:SetAlpha(displayAlpha) end
  for button in pairs(marked) do glows[button]:SetAlpha(displayAlpha) end
end

local function clearMarks()
  for button in pairs(marked) do
    if glows[button] then glows[button]:Hide() end
  end
  marked = {}
end

local function markButtons()
  clearMarks()
  local names = {}
  for _, button in ipairs(ns.ActionBars.Buttons()) do
    if Emergency.IsEmergencyAction(button.action) then
      marked[button] = true
      glowFor(button):Show()
      names[#names + 1] = ns.Overrides.NameOf(button) .. "=" .. tostring(button.action)
    end
  end
  ns.Debug("emergency", "marked %s", table.concat(names, ", "))
  dirty = false
  applyAlpha()
end

local function setActive(on)
  if on == active then
    if on and dirty then markButtons() end
    return
  end
  active = on
  ns.Debug("emergency", "active %s", on)
  if on then
    markButtons()
    edgeFrame():Show()
    applyAlpha()
  else
    clearMarks()
    if edge then edge:Hide() end
  end
end

function Emergency.IsActive()
  return active
end

local function isDead()
  local dead = UnitIsDeadOrGhost("player")
  return not ns.IsSecret(dead) and not not dead
end

local function update()
  if not (ns.db and ns.db.emergencyHighlight) or not Emergency.IsAvailable() or isDead() then
    setActive(false)
    return
  end
  if isDisplayOnly() then
    displayAlpha = lowHealthAlpha()
    setActive(true)
    applyAlpha()
    return
  end
  local fraction = ns.NearDeath.HealthFraction()
  if not fraction then
    setActive(false)
    return
  end
  if fraction <= ns.NearDeath.LOW_HEALTH then
    setActive(true)
  elseif fraction >= EXIT_HEALTH then
    setActive(false)
  else
    setActive(active)  -- dazwischen bleibt der Zustand, nur geänderte Leisten neu markieren
  end
end

-- Vorschau (Testen-Knopf): Markierung und Rand ein paar Sekunden zeigen, danach gilt wieder der echte Zustand
function Emergency.Preview()
  displayAlpha = 1
  setActive(true)
  applyAlpha()
  C_Timer.After(ns.Frames.PREVIEW_SECONDS, update)
end

-- Ereignisse kommen gebündelt: höchstens einmal pro Frame neu markieren
local remarkPending = false
local function onSlotsChanged()
  dirty = true
  if not active or remarkPending then return end
  remarkPending = true
  C_Timer.After(0, function()
    remarkPending = false
    if active and dirty then ns.SafeCall(markButtons) end
  end)
end

-- Lebens-Events nur für den Spieler und nur, solange der Hinweis an und verfügbar ist
local healthEvents = ns.NewEventGroup()
for _, event in ipairs({ "UNIT_HEALTH", "UNIT_HEALTH_FREQUENT", "UNIT_MAXHEALTH" }) do
  healthEvents.Add(event, "player", update)
end
ns.RegisterEvent("PLAYER_DEAD", update)
for _, event in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" }) do
  ns.RegisterEvent(event, onSlotsChanged)
end
ns.RegisterApply(function(db)
  healthEvents.SetActive(db.emergencyHighlight and Emergency.IsAvailable())
  update()
end)
