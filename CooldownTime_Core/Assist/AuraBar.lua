-- Aura-Leiste: eine verschiebbare Zeile (Aussehen nach docs/clickdummy/project/CooldownTimeHudV2.dc.html, Assist/IconFrame.lua):
-- links eigene Buffs (Voreinstellung je Klasse), rechts eigene Debuffs/DoTs auf dem Ziel, 24 px Abstand. Je Symbol Swipe,
-- Restzeit und Stapel. Lesbarer Pfad: Restzeit nur unter 60 s, fehlt = entsättigt, abgedunkelt, roter Innenrand;
-- Container (Sperre): Blizzards Zahl immer, kein "fehlt".
-- Lesbarer Pfad (ohne Aura-Sperre): Lua liest die Auren (GetPlayerAuraBySpellID, Ziel-Scan mit "HARMFUL|PLAYER"),
--   zeigt vorhandene Symbole ohne Lücken und, wenn eingeschaltet, "fehlt"-Symbole (abgedunkelt) für Selbst-Buffs.
-- Sperre (Forever/Retail im Kampf, Auren geheim): Lua liest nichts. Je Zeile baut Blizzard einen Aura-Container
--   (CustomAuraContainerTemplate, gebaut nur ohne Sperre) mit Filter auf die Voreinstellungs-IDs; Symbol, Swipe, Zahl
--   und Stapel schreibt Blizzard selbst. Nur Anzeige: kein "fehlt"-Symbol, keine Prüfung, keine Anpassung im Kampf.
-- Umgeschaltet wird bei Events (UNIT_AURA, Zielwechsel, Kampfbeginn/-ende, Sperrwechsel), keine OnUpdate-Schleife.
-- Der Sperr-Test kommt aus Assist/AuraRules.lua (Level Times Lib/Auras.lua gibt es hier nicht, Cooldown Time läuft allein).
-- shortcut: Rang-IDs aus Classic Era, in Forever nicht gegengeprüft (wie Assist/CooldownSpells.lua); Container-Symbole
--   übernehmen eine neue Größe erst nach /reload (wie Assist/AuraAlerts.lua).
CooldownTimeCore.Define("Assist/AuraBar", function(_, ns)

local Rules = ns.AuraRules

local AuraBar = {}
ns.AuraBar = AuraBar

local MAX_PER_ROW = 8
local MAX_SCAN = 40
local GROUP_GAP = 24  -- Abstand zwischen Buffs und Debuffs
AuraBar.GROUP_GAP = GROUP_GAP  -- auch für UI/BarPreview.lua
local TIME_TICK_SECONDS = 1
local TIME_BELOW_SECONDS = 60  -- Restzeit erst darunter zeigen (lesbarer Pfad)
local GROW = {  -- Wachstumsrichtung -> Ankerpunkt, Schritt in x/y; Flow-Richtung und Achse des Containers
  right = { "TOPLEFT", 1, 0, "Right", "Down", false }, left = { "TOPRIGHT", -1, 0, "Left", "Down", false },
  down = { "TOPLEFT", 0, -1, "Right", "Down", true }, up = { "BOTTOMLEFT", 0, 1, "Right", "Up", true },
}

local anchor = CreateFrame("Frame", ns.GlobalName("Auras"), UIParent)
local previewing = false
local timeCurve  -- Alpha der Restzeit: 1 unter der Schwelle, sonst 0
local geometry = { point = "TOPLEFT", stepX = 1, stepY = 0, size = 32, gap = 4 }
local rows = {  -- unit/filter für den Container; presets, buttons, holder, container, lead füllt Layout
  buffs = { unit = "player", filter = "HELPFUL", enabledKey = "abShowBuffs", lead = 0, presets = {}, buttons = {} },
  debuffs = { unit = "target", filter = "HARMFUL|PLAYER", enabledKey = "abShowDebuffs", lead = 0, presets = {}, buttons = {} },
}
local ROW_ORDER = { "buffs", "debuffs" }
local containerIcons = setmetatable({}, { __mode = "k" })  -- [Blizzards Knopf] = unser Symbol (nur für ContainerStyle)

local function highestKnown(ids)
  for index = #ids, 1, -1 do
    if ns.CooldownSpells.IsKnown(ids[index]) then return ids[index] end
  end
end

-- Einträge der Zeile: { ids = Rang-IDs, icon = Zauber für Symbol und "fehlt" } (nur gelernte; Vorschau: alle)
local function buildPresets(row, kind)
  local result = {}
  for _, ids in ipairs(ns.ClassSets.ForPlayer("auraBar", kind)) do
    local known = highestKnown(ids)
    if known or previewing then result[#result + 1] = { ids = ids, icon = known or ids[1] } end
  end
  while #result > MAX_PER_ROW do table.remove(result) end
  row.presets = result
end

local function createButton(row, index)
  local button = CreateFrame("Frame", nil, anchor)
  button.icon, button.ring = ns.IconFrame.Build(button)
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetAllPoints()
  button.cooldown:SetHideCountdownNumbers(ns.SecretDisplay.Supported())  -- dann schreibt button.time die Zahl (unter 60 s)
  button.time = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.stacks = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  ns.IconFrame.StyleTexts(geometry.size, button.time, button.stacks)
  row.buttons[index] = button
  return button
end

-- Versatz für Platz slot einer Gruppe, die lead px (Buffs davor samt Gruppenabstand) entlang der Wachstumsrichtung beginnt
local function slotOffset(slot, lead)
  local step = lead + slot * (geometry.size + geometry.gap)
  return geometry.stepX * step, geometry.stepY * step
end

local function placeButton(row, button, slot)
  local x, y = slotOffset(slot, row.lead)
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

-- Restzeit unter der Schwelle über Blizzards Textbindung (nur lesbarer Pfad); ohne Duration-API zeigt der Cooldown sie
local function showTime(button, start, duration)
  if not ns.SecretDisplay.Supported() then return end
  local obj
  if start then
    obj = C_DurationUtil.CreateDuration()
    obj:SetTimeFromStart(start, duration)
  end
  ns.SecretDisplay.BindCountdown(button.time, obj)
  button.timeObj = obj or false
  if obj and timeCurve then ns.SecretDisplay.AlphaFromCurve(button.time, obj, timeCurve) end
end

-- Die Kurve wird nur beim Aufruf gelesen: ohne Aura-Ereignis bliebe die Zahl unter der Schwelle unsichtbar
local function refreshTimeAlpha()
  if not timeCurve then return end
  for _, row in pairs(rows) do
    for _, button in ipairs(row.buttons) do
      if button.timeObj and button:IsShown() then ns.SecretDisplay.AlphaFromCurve(button.time, button.timeObj, timeCurve) end
    end
  end
end

local function showAura(button, texture, aura)
  button.icon:SetTexture(texture)
  ns.IconFrame.SetMissing(button.icon, aura == nil)
  ns.IconFrame.SetRing(button.ring, aura == nil and ns.Theme.COLORS.bad or nil)
  local duration, expiration = aura and aura.duration, aura and aura.expirationTime
  local timed = duration and expiration and not ns.IsSecret(duration) and not ns.IsSecret(expiration) and duration > 0
  if timed then
    button.cooldown:SetCooldown(expiration - duration, duration)
  else
    button.cooldown:Clear()
  end
  showTime(button, timed and expiration - duration, timed and duration)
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
  local icon = ns.IconFrame.Build(button)
  containerIcons[button] = icon
  button:SetIcon(icon)
  local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  cooldown:SetAllPoints(button)
  cooldown:SetUseAuraDisplayTime(true)
  button:SetDurationCooldown(cooldown)
  local stacks = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  ns.IconFrame.StyleTexts(size, nil, stacks)
  button:SetApplicationCount(stacks)
end

local function layoutOptions()
  return { elementSpacing = ns.db.abSpacing }
end

-- Filter auf die Voreinstellungs-IDs der Zeile samt Schlüssel (ändert sich, wenn ein Zauber dazugelernt wird)
local function candidateFilters(row)
  local ids, keys = {}, {}
  for _, preset in ipairs(row.presets) do
    for _, id in ipairs(preset.ids) do ids[id] = true keys[#keys + 1] = id end
  end
  return { includeSpellIDs = ids }, table.concat(keys, ",")
end

local function createContainer(row)
  local holder = CreateFrame("Frame", nil, anchor)
  holder:SetSize(ns.db.abIconSize, ns.db.abIconSize)
  local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
  container:SetUnit(row.unit)
  local filters, key = candidateFilters(row)
  container:AddAuraGroup(row.enabledKey, row.filter, { maxFrameCount = MAX_PER_ROW, layout = layoutOptions(),
    candidateFilters = filters, initializeFrame = initializeButton })
  row.filterKey = key
  row.holder, row.container = holder, container
  ns.AuraAlerts.RebuildOnAuraChange(container)
end

-- Richtung und Ankerpunkt des Containers (Fehler hier dürfen die Leiste nicht stoppen)
local function layoutContainer(row)
  local point, _, _, horizontal, vertical, isVertical = unpack(GROW[ns.db.abGrow] or GROW.right)
  row.holder:ClearAllPoints()
  local x, y = slotOffset(0, row.lead)
  row.holder:SetPoint(point, anchor, point, x, y)
  row.container:ClearAllPoints()
  row.container:SetPoint(point, row.holder, point)
  row.container:SetFlowLayoutAnchorPoint(point)
  row.container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[horizontal], AnchorUtil.FlowDirection[vertical])
  if AnchorUtil.FlowLayoutAxis and row.container.SetFlowLayoutAxis then
    row.container:SetFlowLayoutAxis(isVertical and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
  end
  if row.container.SetAuraGroupLayout then row.container:SetAuraGroupLayout(row.enabledKey, layoutOptions()) end
  -- später gelernte Zauber (neue Voreinstellungen) in den Filter übernehmen
  local filters, key = candidateFilters(row)
  if key ~= row.filterKey and row.container.SetAuraGroupCandidateFilters then
    row.filterKey = key
    row.container:SetAuraGroupCandidateFilters(row.enabledKey, filters)
  end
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
  ns.Conditions.Apply(anchor, "bar:auras", previewing)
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
  local along = 0  -- Länge der Zeile: Buffs, Abstand, Debuffs
  for _, kind in ipairs(ROW_ORDER) do
    local row = rows[kind]
    buildPresets(row, kind)
    for index = 1, math.max(#row.presets, #row.buttons) do
      local button = row.buttons[index] or createButton(row, index)
      button:SetSize(size, size)
      ns.IconFrame.StyleTexts(size, button.time, button.stacks)
    end
    row.lead = along > 0 and along + GROUP_GAP or 0
    if ns.db[row.enabledKey] and #row.presets > 0 then along = row.lead + #row.presets * size + (#row.presets - 1) * gap end
  end
  anchor:SetSize(stepX ~= 0 and math.max(along, size) or size, stepX ~= 0 and size or math.max(along, size))
  anchor:SetShown(along > 0 or previewing)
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

-- Zuschnitt und Randversatz unseres Symbols auf den Knöpfen von Blizzards Containern (Prüfung LT798.auras.containerStyle):
-- bleiben sie nach UpdateAllAuras im Kampf erhalten? Liste { row, size, crop = { l, r, t, b }, inset }
-- oder { row, denied = true }, wenn der Client den Zugriff sperrt
function AuraBar.ContainerStyle()
  local list = {}
  for kind, row in pairs(rows) do
    for _, child in ipairs(row.container and { row.container:GetChildren() } or {}) do
      local icon = containerIcons[child]
      if icon then
        -- unter Sperre verweigert der Client den Zugriff auf Blizzards Knopf: dann nur die Zeile
        local ok, info = pcall(function()
          local left, top, _, bottom, right = icon:GetTexCoord()  -- Ecken: oben links, unten links, oben rechts
          local _, _, _, inset = icon:GetPoint(1)
          return { row = kind, size = child:GetWidth(), crop = { left, right, top, bottom }, inset = inset }
        end)
        list[#list + 1] = ok and info or { row = kind, denied = true }
      end
    end
  end
  return list
end

-- Zustand für Tests
function AuraBar.State()
  return { rows = rows, anchor = anchor, shown = anchor:IsShown() }
end

-- Standardlage oberste Zeile des HUD-Blocks, darunter die Abklingzeiten (Reihenfolge siehe AuraAlerts.lua)
ns.Frames.Register({
  id = "auras", frame = anchor, label = "CT_AURAS_FRAME", default = { "CENTER", "CENTER", 0, -152 },
  preview = function(on)
    previewing = on and true or false
    AuraBar.Layout()
  end,
  hide = function()
    ns.SetBatch(function(db) db.abShowBuffs, db.abShowDebuffs = false, false end)
  end,
})

ns.OnLogin(function()
  timeCurve = ns.SecretDisplay.StepCurve({ { 0, 1 }, { TIME_BELOW_SECONDS, 0 } })
  AuraBar.Layout()
end)
ns.RegisterApply(AuraBar.Layout)
ns.Every(TIME_TICK_SECONDS, refreshTimeAlpha)
ns.Conditions.OnChange(AuraBar.Refresh)
ns.RegisterEvent("SPELLS_CHANGED", AuraBar.Layout)
ns.RegisterUnitEvent("UNIT_AURA", { "player", "target" }, AuraBar.Refresh)

-- Zielwechsel im Kampf: Blizzards Container der Debuff-Zeile (Ziel) baut sich nicht selbst neu auf, der Addon-Aufruf
-- ist dafür vorgesehen (Blizzard_AuraContainer.lua)
local function rebuildTargetContainer()
  local row = rows.debuffs
  if not (row.container and Rules.Restricted()) or previewing then return end
  local ok, err = pcall(row.container.UpdateAllAuras, row.container)
  if not ok then ns.Debug("auraBar", "target container rebuild failed: %s", err) end
end
ns.RegisterEvent("PLAYER_TARGET_CHANGED", function()
  AuraBar.Refresh()
  rebuildTargetContainer()
end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", AuraBar.Refresh)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", AuraBar.Refresh)
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", AuraBar.Refresh)
end)
