-- Aura-Leiste: eine verschiebbare Anzeige mit zwei Zeilen, oben eigene Buffs (Voreinstellung je Klasse), darunter eigene
-- Debuffs/DoTs auf dem Ziel. Je Symbol Swipe, Restzeit (Blizzards Zahl auf dem Cooldown) und Stapel.
-- Lesbarer Pfad (ohne Aura-Sperre): Lua liest die Auren (GetPlayerAuraBySpellID, Ziel-Scan mit "HARMFUL|PLAYER"),
--   zeigt vorhandene Symbole ohne Lücken und, wenn eingeschaltet, "fehlt"-Symbole (abgedunkelt) für Selbst-Buffs.
-- Sperre (Forever/Retail im Kampf, Auren geheim): Lua liest nichts. Je Zeile baut Blizzard einen Aura-Container
--   (CustomAuraContainerTemplate, gebaut nur ohne Sperre) mit Filter auf die Voreinstellungs-IDs; Symbol, Swipe, Zahl
--   und Stapel schreibt Blizzard selbst. Nur Anzeige: kein "fehlt"-Symbol, keine Prüfung, keine Anpassung im Kampf.
-- Umgeschaltet wird bei Events (UNIT_AURA, Zielwechsel, Kampfbeginn/-ende, Sperrwechsel), keine OnUpdate-Schleife.
-- Der Sperr-Test kommt aus Assist/AuraRules.lua (Level Times Lib/Auras.lua gibt es hier nicht, Cooldown Time läuft allein).
-- shortcut: Rang-IDs aus Classic Era, in Forever nicht gegengeprüft (wie Assist/CooldownSpells.lua); Container-Symbole
--   übernehmen eine neue Größe erst nach /reload (wie Assist/AuraAlerts.lua).
local _, ns = ...
if ns.INERT then return end

local Rules = ns.AuraRules

local AuraBar = {}
ns.AuraBar = AuraBar

local MAX_PER_ROW = 8
local MAX_SCAN = 40
local MISSING_ALPHA = 0.45
local GROW = {  -- Wachstumsrichtung -> Ankerpunkt, Schritt in x/y; Flow-Richtung und Achse des Containers
  right = { "TOPLEFT", 1, 0, "Right", "Down", false }, left = { "TOPRIGHT", -1, 0, "Left", "Down", false },
  down = { "TOPLEFT", 0, -1, "Right", "Down", true }, up = { "BOTTOMLEFT", 0, 1, "Right", "Up", true },
}

-- Je Klasse: buffs = eigene Buffs mit Dauer, debuffs = eigene DoTs auf dem Ziel; ein Eintrag ist die Liste der Rang-IDs
local PRESETS = {
  WARRIOR = { buffs = { { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },
    debuffs = { { 772, 6546, 6547, 6548, 11572, 11573, 11574 }, { 7386, 7405, 8380, 11596, 11597 } } },
  HUNTER = { buffs = { { 13165, 14318, 14319, 14320, 14321, 14322 } },
    debuffs = { { 1978, 13549, 13550, 13551, 13552, 13553, 13554 }, { 1130, 14323, 14324, 14325 } } },
  ROGUE = { buffs = { { 5171, 6774 } }, debuffs = { { 1943, 8639, 8640, 11273, 11274, 11275 } } },
  PRIEST = { buffs = { { 588, 7128, 602, 1006, 10951, 10952 } },
    debuffs = { { 589, 594, 970, 992, 2767, 10892, 10893, 10894 } } },
  SHAMAN = { buffs = { { 324, 325, 905, 945, 8134, 10431, 10432 }, { 408510 } }, debuffs = { { 8050, 8052, 8053, 10447, 10448, 29228 } } },
  MAGE = { buffs = { { 168, 7300, 7301, 7302, 7320, 10219, 10220 } }, debuffs = {} },
  WARLOCK = { buffs = { { 687, 696, 706 } },
    debuffs = { { 172, 6222, 6223, 7648, 11671, 11672, 25311 }, { 980, 1014, 6217, 11711, 11712, 11713 },
      { 348, 707, 1094, 2941, 11665, 11667, 11668, 25309 } } },
  DRUID = { buffs = { { 1126, 5232, 6756, 5234, 8907, 9884, 9885 } },
    debuffs = { { 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 } } },
  PALADIN = { buffs = { { 21084 } }, debuffs = {} },
}

local anchor = CreateFrame("Frame", ns.GlobalName("Auras"), UIParent)
local previewing = false
local geometry = { point = "TOPLEFT", stepX = 1, stepY = 0, size = 32, gap = 4 }
local rows = {  -- unit/filter für den Container; presets, buttons, holder, container füllt Layout
  buffs = { unit = "player", filter = "HELPFUL", enabledKey = "abShowBuffs", line = 0, presets = {}, buttons = {} },
  debuffs = { unit = "target", filter = "HARMFUL|PLAYER", enabledKey = "abShowDebuffs", line = 1, presets = {}, buttons = {} },
}
local ROW_ORDER = { "buffs", "debuffs" }

local function highestKnown(ids)
  for index = #ids, 1, -1 do
    if ns.CooldownSpells.IsKnown(ids[index]) then return ids[index] end
  end
end

-- Einträge der Zeile: { ids = Rang-IDs, icon = Zauber für Symbol und "fehlt" } (nur gelernte; Vorschau: alle)
local function buildPresets(row, kind)
  local list = PRESETS[select(2, UnitClass("player"))]
  local result = {}
  for _, ids in ipairs(list and list[kind] or {}) do
    local known = highestKnown(ids)
    if known or previewing then result[#result + 1] = { ids = ids, icon = known or ids[1] } end
  end
  while #result > MAX_PER_ROW do table.remove(result) end
  row.presets = result
end

local function createButton(row, index)
  local button = CreateFrame("Frame", nil, anchor)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetAllPoints()
  button.stacks = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.stacks:SetPoint("BOTTOMRIGHT", -2, 2)
  row.buttons[index] = button
  return button
end

-- Ecke und Versatz für Platz slot in Zeile line (Zeilen liegen quer zur Wachstumsrichtung untereinander)
local function slotOffset(slot, line)
  local step = slot * (geometry.size + geometry.gap)
  local lineStep = line * (geometry.size + geometry.gap)
  local acrossX, acrossY = geometry.stepY ~= 0 and 1 or 0, geometry.stepX ~= 0 and -1 or 0
  return geometry.stepX * step + acrossX * lineStep, geometry.stepY * step + acrossY * lineStep
end

local function placeButton(row, button, slot)
  local x, y = slotOffset(slot, row.line)
  button:ClearAllPoints()
  button:SetPoint(geometry.point, anchor, geometry.point, x, y)
end

---------------------------------------------------------------------------
-- Lesbarer Pfad
---------------------------------------------------------------------------
-- Aura zur Voreinstellung oder nil; zweiter Wert false = nicht lesbar (Fehler, geheimer Wert)
local function findOwnBuff(preset)
  for _, id in ipairs(preset.ids) do
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
    if not ok or (aura and ns.IsSecret(aura.spellId)) then return nil, false end
    if aura then return aura, true end
  end
  return nil, true
end

-- Einmal über die eigenen Debuffs des Ziels: { [Voreinstellung] = Aura } oder nil, wenn nicht lesbar
local function scanTarget(row)
  local found = {}
  if not UnitExists("target") then return found end
  local byId = {}
  for index, preset in ipairs(row.presets) do
    for _, id in ipairs(preset.ids) do byId[id] = index end
  end
  for index = 1, MAX_SCAN do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", index, row.filter)
    if not ok or (aura and ns.IsSecret(aura.spellId)) then return nil end
    if not aura then break end
    local presetIndex = byId[aura.spellId]
    if presetIndex and not found[presetIndex] then found[presetIndex] = aura end
  end
  return found
end

local function showAura(button, texture, aura)
  button.icon:SetTexture(texture)
  button.icon:SetDesaturated(aura == nil)
  button:SetAlpha(aura and 1 or MISSING_ALPHA)
  local duration, expiration = aura and aura.duration, aura and aura.expirationTime
  if duration and expiration and not ns.IsSecret(duration) and not ns.IsSecret(expiration) and duration > 0 then
    button.cooldown:SetCooldown(expiration - duration, duration)
  else
    button.cooldown:Clear()
  end
  local count = aura and aura.applications
  if ns.IsSecret(count) then
    button.stacks:SetText(count)  -- geheim: ungelesen an die Anzeige
  else
    button.stacks:SetText(count and count > 1 and count or "")
  end
  button:Show()
end

-- Zeile aus gelesenen Auren füllen: vorhandene ohne Lücken, "fehlt" nur bei Selbst-Buffs und eingeschaltetem Schalter
local function updateRow(row, kind)
  local auras = {}
  local readable = true
  if previewing then
    for index in ipairs(row.presets) do auras[index] = {} end  -- Vorschau: Symbole ohne Zeit
  elseif kind == "buffs" then
    for index, preset in ipairs(row.presets) do
      local aura, ok = findOwnBuff(preset)
      if not ok then readable = false end
      auras[index] = aura
    end
  else
    auras = scanTarget(row)
    readable = auras ~= nil
  end
  for index = #row.presets + 1, #row.buttons do row.buttons[index]:Hide() end
  local slot = 0
  for index, preset in ipairs(row.presets) do
    local button = row.buttons[index]
    local aura = readable and auras[index]
    local missing = readable and not aura and kind == "buffs" and ns.db.abShowMissing
    if readable and (aura or missing) then
      showAura(button, C_Spell.GetSpellTexture(preset.icon), aura or nil)
      placeButton(row, button, slot)
      slot = slot + 1
    else
      button:Hide()
    end
  end
end

---------------------------------------------------------------------------
-- Container für die Sperre
---------------------------------------------------------------------------
-- Läuft in Blizzards Umgebung für jeden Knopf der Zeile; nur hier dürfen wir ihn gestalten
local function initializeButton(button)
  local size = ns.db.abIconSize
  button:SetSize(size, size)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints(button)
  button:SetIcon(icon)
  local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  cooldown:SetAllPoints(button)
  cooldown:SetUseAuraDisplayTime(true)
  button:SetDurationCooldown(cooldown)
  local stacks = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  stacks:SetPoint("BOTTOMRIGHT", -2, 2)
  button:SetApplicationCount(stacks)
end

local function layoutOptions()
  return { elementSpacing = ns.db.abSpacing }
end

local function createContainer(row)
  local holder = CreateFrame("Frame", nil, anchor)
  holder:SetSize(ns.db.abIconSize, ns.db.abIconSize)
  local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
  container:SetUnit(row.unit)
  local ids = {}
  for _, preset in ipairs(row.presets) do
    for _, id in ipairs(preset.ids) do ids[id] = true end
  end
  container:AddAuraGroup(row.enabledKey, row.filter, { maxFrameCount = MAX_PER_ROW, layout = layoutOptions(),
    candidateFilters = { includeSpellIDs = ids }, initializeFrame = initializeButton })
  row.holder, row.container = holder, container
end

-- Richtung und Ankerpunkt des Containers (Fehler hier dürfen die Leiste nicht stoppen)
local function layoutContainer(row)
  local point, _, _, horizontal, vertical, isVertical = unpack(GROW[ns.db.abGrow] or GROW.right)
  row.holder:ClearAllPoints()
  local x, y = slotOffset(0, row.line)
  row.holder:SetPoint(point, anchor, point, x, y)
  row.container:ClearAllPoints()
  row.container:SetPoint(point, row.holder, point)
  row.container:SetFlowLayoutAnchorPoint(point)
  row.container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[horizontal], AnchorUtil.FlowDirection[vertical])
  if AnchorUtil.FlowLayoutAxis and row.container.SetFlowLayoutAxis then
    row.container:SetFlowLayoutAxis(isVertical and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
  end
  if row.container.SetAuraGroupLayout then row.container:SetAuraGroupLayout(row.enabledKey, layoutOptions()) end
end

-- Nur ohne Sperre: Container einmal je Zeile bauen, Anordnung nachziehen
local function prepareContainers()
  if not CustomAuraContainerGroupDefaultOptions or InCombatLockdown() then return end
  for _, kind in ipairs(ROW_ORDER) do
    local row = rows[kind]
    if #row.presets > 0 and ns.db[row.enabledKey] then
      if not row.container and not row.containerFailed then
        local ok, err = pcall(createContainer, row)
        if not ok then
          row.containerFailed = true
          ns.Debug("auraBar", "container for %s failed: %s", kind, err)
        end
      end
      if row.container then
        local ok, err = pcall(layoutContainer, row)
        if not ok then ns.Debug("auraBar", "layout for %s failed: %s", kind, err) end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
function AuraBar.Refresh()
  if not ns.db then return end
  local restricted = Rules.Restricted() and not previewing
  prepareContainers()
  for _, kind in ipairs(ROW_ORDER) do
    local row = rows[kind]
    local enabled = (ns.db[row.enabledKey] or previewing) and #row.presets > 0
    -- Halter nie verstecken, nur durchsichtig: Blizzards Container hört UNIT_AURA nur sichtbar, ein Show() im Kampf
    -- liefe sein OnShow-Update mit unserem Taint (vorhandene Buffs fehlten bis zur nächsten Änderung)
    if row.holder then row.holder:SetAlpha((enabled and restricted == true) and 1 or 0) end
    if enabled and not restricted then
      updateRow(row, kind)
    else
      for _, button in ipairs(row.buttons) do button:Hide() end
    end
  end
end

-- Zeilen, Größe und Anordnung neu aufbauen (Einstellungen, gelernte Zauber, Vorschau)
function AuraBar.Layout()
  if not ns.db then return end
  local size, gap = ns.db.abIconSize, ns.db.abSpacing
  local point, stepX, stepY = unpack(GROW[ns.db.abGrow] or GROW.right)
  geometry.point, geometry.stepX, geometry.stepY, geometry.size, geometry.gap = point, stepX, stepY, size, gap
  local longest, lines = 0, 0
  for _, kind in ipairs(ROW_ORDER) do
    local row = rows[kind]
    buildPresets(row, kind)
    row.line = (kind == "debuffs" and ns.db.abShowBuffs) and 1 or 0
    for index = 1, math.max(#row.presets, #row.buttons) do
      local button = row.buttons[index] or createButton(row, index)
      button:SetSize(size, size)
    end
    if ns.db[row.enabledKey] and #row.presets > 0 then
      longest, lines = math.max(longest, #row.presets), lines + 1
    end
  end
  local along = math.max(longest, 1) * size + math.max(longest - 1, 0) * gap
  local across = math.max(lines, 1) * size + math.max(lines - 1, 0) * gap
  anchor:SetSize(stepX ~= 0 and along or across, stepX ~= 0 and across or along)
  anchor:SetShown(lines > 0 or previewing)
  AuraBar.Refresh()
end

-- Aura-Gruppen der Leiste für die Töne (Assist/AuraSounds.lua): { key, ids, unit, icon }; key = erste Rang-ID
function AuraBar.SoundTargets()
  local list = {}
  for _, kind in ipairs(ROW_ORDER) do
    local row = rows[kind]
    for _, preset in ipairs(row.presets) do
      list[#list + 1] = { key = tostring(preset.ids[1]), ids = preset.ids, unit = row.unit, icon = preset.icon }
    end
  end
  return list
end

-- Zustand für Tests
function AuraBar.State()
  return { rows = rows, anchor = anchor, shown = anchor:IsShown() }
end

ns.Frames.Register({
  id = "auras", frame = anchor, label = "CT_AURAS_FRAME", default = { "CENTER", "CENTER", 0, -170 },
  preview = function(on)
    previewing = on and true or false
    AuraBar.Layout()
  end,
  hide = function()
    ns.SetBatch(function(db) db.abShowBuffs, db.abShowDebuffs = false, false end)
  end,
})

ns.OnLogin(AuraBar.Layout)
ns.RegisterApply(AuraBar.Layout)
ns.RegisterEvent("SPELLS_CHANGED", AuraBar.Layout)
ns.RegisterUnitEvent("UNIT_AURA", { "player", "target" }, AuraBar.Refresh)

-- Im Kampf verliert Blizzards Container Buffs von vor dem Pull, sobald sie sich ändern (Ladung verbraucht: Symbol weg
-- oder falsche Ladungen bis zum Neuzaubern; vermutlich passen die Instanz-IDs vor und im Kampf nicht zusammen).
-- UpdateAllAuras (für Addons gedacht, Blizzard_AuraContainer.lua) baut die Zeile komplett neu auf; einmal je Frame.
local rebuildPending = false
local function rebuildContainers()
  rebuildPending = false
  for _, row in pairs(rows) do
    if row.container then
      local ok, err = pcall(row.container.UpdateAllAuras, row.container)
      if not ok then ns.Debug("auraBar", "container rebuild failed: %s", err) end
    end
  end
end
ns.RegisterUnitEvent("UNIT_AURA", "player", function()
  if rebuildPending or previewing or not Rules.Restricted() then return end
  rebuildPending = true
  C_Timer.After(0, rebuildContainers)
end)
ns.RegisterEvent("PLAYER_TARGET_CHANGED", AuraBar.Refresh)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", AuraBar.Refresh)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", AuraBar.Refresh)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", AuraBar.Refresh)
