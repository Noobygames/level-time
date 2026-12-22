-- Leuchten auf der Aktionsleiste (LT-754): Ein Alarm kann einen Zauber der Aktionsleiste golden leuchten lassen (z.B.
-- Waffe des Mahlstroms ab 5 Stapeln: Blitzschlag). Gewählt je Regel im Alarm-Editor (RuleConfig "glowSpell" = Spell-ID
-- eines Rangs oder "none"); gesucht wird über den Zaubernamen, damit alle Ränge (auch neu gelernte) leuchten.
-- Eigenes Leuchten statt Blizzards ActionButtonSpellAlertManager (dessen Aufruf aus Addon-Code verseucht die
-- Aktionsknöpfe): Aussehen wie Blizzard_ActionBar/Shared/ActionButtonSpellAlerts.xml (Flipbook-Atlas, 6x5 Bilder,
-- 1,4-fache Knopfgröße); fehlt der Atlas, pulsiert ein einfacher Rand.
-- Ohne Sperre (Auren lesbar): Lua wertet die Regel aus (wie AuraAlerts: aktiv, Bedingungen) und zeigt das Leuchten.
-- Im Kampf (Auren geheim): je Regel und gefundenem Knopf ein Halter über dem Knopf mit Blizzards Aura-Container
-- (AuraAlerts.CreateContainer); Blizzard zeigt den Container-Knopf nur bei vorhandener Aura, bei Stapel-Regeln die
-- Leiste (SetApplicationBar) erst ab der Schwelle; das Leuchten hängt daran. Der Halter wechselt nur die Deckkraft
-- (gleiche Gründe wie in AuraAlerts.lua). Gebaut wird nur ohne Sperre.
-- Leuchtet Blizzards eigenes Proc-Leuchten (SPELL_ACTIVATION_OVERLAY_GLOW_SHOW) schon auf dem Zauber, bleibt unseres aus.
-- shortcut: nur Blizzards Aktionsleisten (keine Bartender/Dominos/ElvUI-Knöpfe); Aufwertung, wenn Spieler danach fragen
-- shortcut: Leisten-Wechsel im Kampf versetzt nur vorhandene Halter (pcall, gezählt); neue Knöpfe erst nach dem Kampf
-- shortcut: nur die Schleife des Flipbooks, ohne die Start-Animation
-- Ungeprüft im Spiel: Leuchten im Kampf, Versetzen im Kampf (Prüfungen LT754.glow.*).
CooldownTimeCore.Define("Assist/ActionGlow", function(_, ns)

local Rules, Config, Alerts = ns.AuraRules, ns.RuleConfig, ns.AuraAlerts

local ActionGlow = {}
ns.ActionGlow = ActionGlow

local CHECK_INTERVAL = 0.25
local GLOW_SCALE = 1.4  -- Blizzard: 150er Leuchten um 45er Knopf (ActionButtonSpellAlertManager)
local HOLDER_LEVEL = 10
local LOOP_ATLAS = "UI-HUD-ActionBar-Proc-Loop-Flipbook"
local FLIPBOOK_ROWS, FLIPBOOK_COLUMNS, FLIPBOOK_FRAMES, FLIPBOOK_SECONDS = 6, 5, 30, 1
local FALLBACK_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local FALLBACK_SECONDS, FALLBACK_LOW_ALPHA = 0.5, 0.3
local GOLD = { 1, 0.85, 0.2 }
-- Era und ältere Clients ohne ActionButtonUtil: Blizzards Leisten-Namen
local FALLBACK_BAR_NAMES = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
  "MultiBarRightButton", "MultiBarLeftButton" }
local DEFAULT_BUTTONS_PER_BAR = 12

local entries = {}  -- je Regel: { rule, slots = { { button, glow, holder, container, bar, builtStacks } }, reanchor }
local overlayed = {}  -- Spell-ID -> true, solange Blizzards Proc-Leuchten sie zeigt
local overlaySeen = {}  -- zuletzt gemeldete Spell-IDs (Prüfung LT754.glow.nativeOverlay)
local dirty = true
local filterRevision
local reanchor = { attempts = 0, failures = 0 }

local function spellName(spellId)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
  return GetSpellInfo and (GetSpellInfo(spellId)) or nil
end

-- Name des gewählten Zaubers einer Regel (nil = aus oder unbekannt)
local function targetName(rule)
  local spellId = Config.Get(rule, "glowSpell")
  if type(spellId) ~= "number" then return nil end
  local name = spellName(spellId)
  return name ~= "" and name or nil
end

-- Leuchten nur für Buff-Regeln (fehlt/Gegenstand haben keine Aura, an der es hängen kann)
local function canGlow(rule)
  return not Rules.Warns(rule) and not rule.imbue and not rule.itemID
end

---------------------------------------------------------------------------
-- Knöpfe finden
---------------------------------------------------------------------------
local function forEachBarButton(visit)
  local names = ActionButtonUtil and ActionButtonUtil.ActionBarButtonNames or FALLBACK_BAR_NAMES
  for _, prefix in ipairs(names) do
    for index = 1, NUM_ACTIONBAR_BUTTONS or DEFAULT_BUTTONS_PER_BAR do
      local button = _G[prefix .. index]
      if button then visit(button) end
    end
  end
end

-- Spell-ID auf dem Knopf (nil = kein Zauber); Makros zählen mit ihrem Zauber (wie Blizzards Proc-Leuchten:
-- "macro" mit subType "spell" liefert die Spell-ID, ActionButton.lua)
local function buttonSpell(button)
  local slot = button.action
  if type(slot) ~= "number" or not GetActionInfo then return nil end
  local kind, id, subType = GetActionInfo(slot)
  local isSpell = kind == "spell" or (kind == "macro" and subType == "spell")
  if not isSpell or ns.IsSecret(id) or type(id) ~= "number" then return nil end
  return id
end

-- Sichtbare Knöpfe, deren Zauber so heißt wie name (alle Ränge)
local function findButtons(name)
  local found = {}
  forEachBarButton(function(button)
    local spellId = buttonSpell(button)
    if spellId and button:IsVisible() and spellName(spellId) == name then found[#found + 1] = button end
  end)
  return found
end

local function isOverlayed(spellId)
  if not spellId then return false end
  if overlayed[spellId] then return true end
  local api = C_SpellActivationOverlay
  if api and api.IsSpellOverlayed then
    local ok, on = pcall(api.IsSpellOverlayed, spellId)
    return ok and not ns.IsSecret(on) and on == true
  end
  return false
end

---------------------------------------------------------------------------
-- Leuchten
---------------------------------------------------------------------------
-- Leuchten auf parent (füllt ihn); läuft ab dem Bau in Schleife
local function buildGlow(parent)
  local texture = parent:CreateTexture(nil, "OVERLAY")
  texture:SetAllPoints(parent)
  local group = texture:CreateAnimationGroup()
  group:SetLooping("REPEAT")
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(LOOP_ATLAS) then
    texture:SetAtlas(LOOP_ATLAS)
    local flip = group:CreateAnimation("FlipBook")
    flip:SetFlipBookRows(FLIPBOOK_ROWS)
    flip:SetFlipBookColumns(FLIPBOOK_COLUMNS)
    flip:SetFlipBookFrames(FLIPBOOK_FRAMES)
    flip:SetDuration(FLIPBOOK_SECONDS)
  else
    texture:SetTexture(FALLBACK_TEXTURE)
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    group:SetLooping("BOUNCE")
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(FALLBACK_LOW_ALPHA)
    alpha:SetDuration(FALLBACK_SECONDS)
  end
  group:Play()
  return texture, group
end

-- Rahmen über den Knopf legen (Maßstab der Leiste übernommen, da Kind von UIParent)
local function placeOver(frame, button)
  frame:ClearAllPoints()
  frame:SetScale(button:GetEffectiveScale() / UIParent:GetEffectiveScale())
  frame:SetSize(button:GetWidth() * GLOW_SCALE, button:GetHeight() * GLOW_SCALE)
  frame:SetPoint("CENTER", button, "CENTER")
  frame:SetFrameStrata(button:GetFrameStrata() or "MEDIUM")
  frame:SetFrameLevel(button:GetFrameLevel() + HOLDER_LEVEL)
end

local function newLuaGlow()
  local frame = CreateFrame("Frame", nil, UIParent)
  local group
  frame.texture, group = buildGlow(frame)
  frame:SetScript("OnShow", function() group:Play() end)  -- Schleife sicher neu starten, wenn das Leuchten erscheint
  frame:Hide()
  return frame
end

---------------------------------------------------------------------------
-- Blizzards Aura-Container für den Kampf
---------------------------------------------------------------------------
local function candidateFilters(rule)
  local map = {}
  for spellId in pairs(Rules.Ids(rule)) do map[spellId] = true end
  return { includeSpellIDs = map }
end

-- Läuft in Blizzards Umgebung für den Container-Knopf; nur hier (ohne Sperre) dürfen wir ihn gestalten
local function initializeSlot(entry, slot, auraButton)
  local holder = slot.holder
  auraButton:SetSize(holder:GetWidth(), holder:GetHeight())
  auraButton:EnableMouse(false)  -- liegt über dem Aktionsknopf: keine Klicks fangen (Rechtsklick bräche den Buff ab)
  local parent = auraButton
  if entry.rule.condition == "stacks" then
    local bar = CreateFrame("StatusBar", nil, auraButton)
    bar:SetAllPoints(auraButton)
    local stacks = Config.Get(entry.rule, "stacks")
    auraButton:SetApplicationBar(bar, { minApplications = stacks, maxApplications = stacks })
    slot.auraButton, slot.bar, slot.builtStacks, parent = auraButton, bar, stacks, bar
  end
  -- eigener Rahmen wie in AuraAlerts.lua: die StatusBar trägt nach SetApplicationBar geheime Aspekte, HookScript dort
  -- sperrt der Client ("blocked by secret aspects")
  local root = CreateFrame("Frame", nil, parent)
  root:SetAllPoints(parent)
  local _, group = buildGlow(root)
  group:Play()
  -- Blizzard zeigt/versteckt: Schleife neu starten; scheitert der Hook, leuchtet es ohne Neustart weiter
  local ok, err = pcall(root.HookScript, root, "OnShow", function() group:Play() end)
  if not ok then ns.Debug("actionGlow", "glow restart hook failed: %s", err) end
end

local function groupKey(entry, index) return "actionGlow" .. entry.rule.id .. index end

local function newHolderSlot(entry, index)
  local slot = {}
  slot.holder = CreateFrame("Frame", nil, UIParent)
  slot.holder:SetAlpha(0)  -- sichtbar erst mit der Sperre; nie verstecken, siehe AuraAlerts.lua
  slot.holderShown = false
  return slot, function()
    slot.container = Alerts.CreateContainer(slot.holder, groupKey(entry, index), candidateFilters(entry.rule),
      function(auraButton) initializeSlot(entry, slot, auraButton) end)
  end
end

-- Stapel-Schwelle des Editors und neu gelernte IDs nachziehen (nur ohne Sperre)
local function refreshContainers(entry)
  local stacks = Config.Get(entry.rule, "stacks")
  for index, slot in ipairs(entry.slots) do
    if slot.auraButton and slot.builtStacks ~= stacks then
      slot.builtStacks = stacks
      pcall(slot.auraButton.SetApplicationBar, slot.auraButton, slot.bar, { minApplications = stacks, maxApplications = stacks })
    end
    if slot.container and filterRevision ~= Rules.Revision() then
      local ok, err = pcall(slot.container.SetAuraGroupCandidateFilters, slot.container, groupKey(entry, index),
        candidateFilters(entry.rule))
      if not ok then ns.Debug("actionGlow", "filter update failed: %s", err) end
    end
  end
end

---------------------------------------------------------------------------
-- Zuordnung Regel -> Knöpfe
---------------------------------------------------------------------------
local function ensureEntries()
  if #entries > 0 then return end
  for _, rule in ipairs(Rules.ForPlayer()) do
    if canGlow(rule) then entries[#entries + 1] = { rule = rule, slots = {} } end
  end
end

local function setHolderAlpha(slot, shown)
  if slot.holderShown == shown then return end
  if pcall(slot.holder.SetAlpha, slot.holder, shown and 1 or 0) then slot.holderShown = shown end
end

-- Zaubername, auf dessen Knöpfen die Regel leuchten soll; nil, wenn Hauptschalter oder Regel aus ist
local function wantedName(rule)
  return ns.db.actionGlow and Rules.IsEnabled(rule) and targetName(rule) or nil
end

-- Ohne Sperre: Knöpfe suchen, Halter und Lua-Leuchten zuordnen, fehlende Container bauen
local function assign(entry)
  -- ohne Namen: keine Knöpfe, vorhandene Halter blenden sich aus
  local name = wantedName(entry.rule)
  local buttons = name and findButtons(name) or {}
  for index, button in ipairs(buttons) do
    local slot = entry.slots[index]
    if not slot then
      local build
      slot, build = newHolderSlot(entry, index)
      slot.glow = newLuaGlow()
      entry.slots[index] = slot
      placeOver(slot.holder, button)
      if CustomAuraContainerGroupDefaultOptions and not entry.containerFailed then
        local ok, err = pcall(build)
        if not ok then
          entry.containerFailed = true
          ns.Debug("actionGlow", "container for %s failed: %s", entry.rule.id, err)
        end
      end
    end
    slot.button = button
    placeOver(slot.holder, button)
    placeOver(slot.glow, button)
  end
  for index = #buttons + 1, #entry.slots do
    local slot = entry.slots[index]
    slot.button = nil
    slot.glow:Hide()
    setHolderAlpha(slot, false)
  end
  ns.Debug("actionGlow", "%s: %s buttons for %s", entry.rule.id, #buttons, name)
end

-- Im Kampf: vorhandene Halter auf die neuen Knöpfe versetzen (geschützt, gezählt für LT754.glow.combatReanchor)
local function reanchorInCombat(entry)
  local name = wantedName(entry.rule)
  local buttons = name and findButtons(name) or {}
  for index, slot in ipairs(entry.slots) do
    local button = buttons[index]
    if button ~= slot.button then
      reanchor.attempts = reanchor.attempts + 1
      if button and pcall(placeOver, slot.holder, button) then
        slot.button = button
        pcall(placeOver, slot.glow, button)
      elseif button then
        reanchor.failures = reanchor.failures + 1
      else
        slot.button = nil
        setHolderAlpha(slot, false)
      end
    end
  end
  if #buttons > #entry.slots then reanchor.missing = (reanchor.missing or 0) + #buttons - #entry.slots end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
local function anySlot()
  for _, entry in ipairs(entries) do
    for _, slot in ipairs(entry.slots) do
      if slot.button then return true end
    end
  end
  return false
end

-- Einmal je Leisten-Ereignis; nach dem Kampf ordnet PLAYER_REGEN_ENABLED neu zu (dann auch neue Container)
local function rebuild()
  dirty = false
  local combat = InCombatLockdown() or Rules.Restricted()  -- Container nur ohne Sperre bauen (wie AuraAlerts.prepare)
  for _, entry in ipairs(entries) do
    if combat then reanchorInCombat(entry) else assign(entry) end
  end
end

function ActionGlow.Update()
  if #entries == 0 then return end
  if dirty then rebuild() end
  local restricted = Rules.Restricted()
  local results = not restricted and anySlot() and Rules.Scan()
  if not restricted then
    for _, entry in ipairs(entries) do refreshContainers(entry) end
    filterRevision = Rules.Revision()
  end
  for _, entry in ipairs(entries) do
    local rule = entry.rule
    local active = false
    if results then
      local result = results[rule.id]
      active = result and Rules.IsActive(rule, result) and Rules.Shown(rule) and ns.AlertConditions.Met(rule) or false
    end
    local holderOn = restricted and Alerts.HolderShown(rule)
    for _, slot in ipairs(entry.slots) do
      local native = slot.button and isOverlayed(buttonSpell(slot.button))
      if not restricted and results then slot.glow:SetShown(slot.button ~= nil and active and not native) end
      if restricted then slot.glow:Hide() end
      setHolderAlpha(slot, slot.button ~= nil and holderOn and not native or false)
    end
  end
end

local function markDirty()
  dirty = true
end

-- Blizzards Proc-Leuchten an/aus (Ereignis-Argument spellID)
local OVERLAY_SEEN_MAX = 10
local function setOverlay(spellId, on)
  if ns.IsSecret(spellId) or type(spellId) ~= "number" then return end
  overlayed[spellId] = on or nil
  if on then
    overlaySeen[#overlaySeen + 1] = spellId
    if #overlaySeen > OVERLAY_SEEN_MAX then table.remove(overlaySeen, 1) end
  end
  ns.Debug("actionGlow", "native overlay %s %s", spellId, on)
  ActionGlow.Update()
end

-- Zustand für die Prüfungen LT754.glow.*: je Regel Zauber, Ränge im Zauberbuch, gefundene Knöpfe, Halter
function ActionGlow.State()
  local list = {}
  for _, entry in ipairs(entries) do
    local name, ranks = targetName(entry.rule), {}
    if name then
      ns.CooldownSpells.ForEachSpellBookSpell(function(spellId)
        if spellName(spellId) == name then ranks[#ranks + 1] = spellId end
      end)
    end
    local slots = {}
    for _, slot in ipairs(entry.slots) do
      local info = { button = slot.button and slot.button:GetName(), container = slot.container ~= nil,
        glowShown = slot.glow:IsShown(), holderAlpha = slot.holder:GetAlpha() }
      local ok, shown, visible = pcall(function() return slot.holder:IsShown(), slot.holder:IsVisible() end)
      info.holderShown, info.holderVisible = ok and shown, ok and visible
      local okCenter, x, y = pcall(slot.holder.GetCenter, slot.holder)
      info.holderX, info.holderY = okCenter and x, okCenter and y
      if slot.button then
        local bx, by = slot.button:GetCenter()
        info.buttonX, info.buttonY = bx, by
      end
      slots[#slots + 1] = info
    end
    list[#list + 1] = { id = entry.rule.id, spell = Config.Get(entry.rule, "glowSpell"), name = name, ranks = ranks,
      failed = entry.containerFailed == true, slots = slots }
  end
  return { restricted = Rules.Restricted(), inCombat = InCombatLockdown(), overlaySeen = overlaySeen,
    reanchorAttempts = reanchor.attempts, reanchorFailures = reanchor.failures, reanchorMissing = reanchor.missing or 0,
    rules = list }
end

ns.OnLogin(function()
  ensureEntries()
  dirty = true
  ActionGlow.Update()
end)
ns.RegisterApply(function()
  dirty = true
  ActionGlow.Update()
end)
ns.Every(CHECK_INTERVAL, ActionGlow.Update)
for _, event in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED",
    "PLAYER_REGEN_ENABLED" }) do
  ns.RegisterEvent(event, markDirty)
end
ns.RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", function(spellId) setOverlay(spellId, true) end)
ns.RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", function(spellId) setOverlay(spellId, false) end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", ActionGlow.Update)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
  markDirty()  -- Sperre vorbei: neu zuordnen und fehlende Container bauen
  ActionGlow.Update()
end)
ns.Conditions.OnChange(ActionGlow.Update)
end)
