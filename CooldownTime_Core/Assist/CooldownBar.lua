-- Abklingzeit-Leiste: eine verschiebbare Reihe Symbole mit den Zaubern aus Assist/CooldownSpells.lua. Swipe, Restzeit
-- und Ladungen kommen als Duration-Objekte von Blizzard und gehen ungelesen an die Widgets (Lib/SecretDisplay.lua):
-- das gilt in Forever auch im Kampf, wenn Cooldown-Werte geheim sind (dort nur Anzeige, kein Vergleichen).
-- Der globale Cooldown fehlt, weil ignoreGCD das Objekt leer lässt. Ohne Duration-API (Classic Era) zeigt der Rückfall
-- lesbare Start/Dauer-Zahlen und Blizzards eigene Zahl auf dem Symbol.
-- Aktualisiert wird nur bei Events (SPELL_UPDATE_COOLDOWN/CHARGES), es gibt keine OnUpdate-Schleife.
-- Lesbarer Pfad (außerhalb des Kampfs): Bereit-Leuchten, Sortierung nach Restzeit, "nur bei Abklingzeit" ohne Lücken.
-- Sind Cooldown-Werte geheim (Forever im Kampf), bleiben feste Plätze: Restzeit/Bereit-Zustand sind dann nicht
--   lesbar, also gibt es dort weder Umsortieren noch Leuchten, nur Anzeige über die Widgets.
-- Einträge (entries): Zauber (kind "spell"), Schmuck-Plätze 13/14 mit Benutzen-Effekt ("slot") und Gegenstände der
-- eigenen Liste ("item"). Gegenstände: Start/Dauer kommen aus GetItemCooldown, in Forever gehen sie (auch geheim)
-- ungelesen in ein Duration-Objekt (SetTimeFromStart); Blizzard hat dort keine fertigen Objekte für Gegenstände.
-- Gruppen (Assist/CooldownSpells.lua): mehrere Zauber mit gemeinsamer Abklingzeit sind ein Symbol; Symbol und Duration-Objekt
-- kommen vom ersten gelernten Mitglied (entry.members = alle Spell-IDs), es wird nichts verglichen.
-- shortcut: im Kampf bereit gewordene Zauber leuchten nicht.
CooldownTimeCore.Define("Assist/CooldownBar", function(_, ns)

local Display = ns.SecretDisplay

local CooldownBar = {}
ns.CooldownBar = CooldownBar

local MAX_ICONS = 12
local ACTIVE_FROM_SECONDS = 0.05  -- darunter gilt der Zauber als bereit ("nur bei Abklingzeit")
local FALLBACK_GCD_SECONDS = 1.5  -- Rückfall ohne ignoreGCD: kürzere Abklingzeiten sind der globale Cooldown
local COLORS = { { 0, 1, 0.25, 0.25 }, { 2, 1, 0.82, 0.2 }, { 5, 1, 1, 1 } }  -- Restzeit ab: rot, gelb, weiß
local GROW = {  -- Wachstumsrichtung -> Ankerpunkt des Symbols an der Leiste, Schritt in x/y
  right = { "TOPLEFT", 1, 0 }, left = { "TOPRIGHT", -1, 0 }, down = { "TOPLEFT", 0, -1 }, up = { "BOTTOMLEFT", 0, 1 },
}

local anchor = CreateFrame("Frame", ns.GlobalName("Cooldowns"), UIParent)
local buttons = {}
local entries = {}
local previewing = false
local geometry = { point = "TOPLEFT", stepX = 1, stepY = 0, size = 32, gap = 4 }
local GLOW_SECONDS = 0.6
local colorCurve, activeCurve

local TRINKET_SLOTS = { 13, 14 }

local function createButton(index)
  local button = CreateFrame("Frame", nil, anchor)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetAllPoints()
  button.cooldown:SetHideCountdownNumbers(Display.Supported())  -- die Zahl schreibt dann unsere Textbindung
  button.time = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.time:SetPoint("CENTER")
  button.charges = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.charges:SetPoint("BOTTOMRIGHT", -2, 2)
  button.glow = button:CreateTexture(nil, "OVERLAY")
  button.glow:SetAllPoints()
  button.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  button.glow:SetBlendMode("ADD")
  button.glow:Hide()
  button.glowAnim = button.glow:CreateAnimationGroup()
  local fade = button.glowAnim:CreateAnimation("Alpha")
  fade:SetFromAlpha(1)
  fade:SetToAlpha(0)
  fade:SetDuration(GLOW_SECONDS)
  button.glowAnim:SetScript("OnFinished", function() button.glow:Hide() end)
  buttons[index] = button
  return button
end

local function placeButton(button, slot)
  local step = slot * (geometry.size + geometry.gap)
  button:ClearAllPoints()
  button:SetPoint(geometry.point, anchor, geometry.point, geometry.stepX * step, geometry.stepY * step)
end

-- Lesbarer Zustand { active, remaining } oder nil, wenn ein Wert geheim/unbekannt ist (dann nichts vergleichen)
-- Start und Dauer (können geheim sein) eines Eintrags, nil ohne Angabe
local function plainCooldown(entry)
  if entry.kind == "spell" then
    local info = C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(entry.id)
    if info then return info.startTime, info.duration end
  elseif entry.kind == "slot" then
    if GetInventoryItemCooldown then return GetInventoryItemCooldown("player", entry.id) end
  elseif C_Container and C_Container.GetItemCooldown then
    return C_Container.GetItemCooldown(entry.id)
  end
end

local function readableState(entry)
  local start, duration = plainCooldown(entry)
  if start == nil or duration == nil or ns.IsSecret(start) or ns.IsSecret(duration) then return nil end
  local charges = entry.kind == "spell" and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(entry.id)
  if charges then
    if ns.IsSecret(charges.currentCharges) or ns.IsSecret(charges.maxCharges) or ns.IsSecret(charges.cooldownStartTime)
      or ns.IsSecret(charges.cooldownDuration) then
      return nil
    end
    -- Ladungszauber: aktiv, solange eine Ladung fehlt (Aufladezeit, nicht der Zauber-Cooldown)
    start, duration = charges.cooldownStartTime, charges.cooldownDuration
    local active = charges.currentCharges < charges.maxCharges
    return { active = active, remaining = active and math.max(start + duration - GetTime(), 0) or 0 }
  end
  local active = duration > FALLBACK_GCD_SECONDS
  return { active = active, remaining = active and math.max(start + duration - GetTime(), 0) or 0 }
end

local function playGlow(button)
  button.glow:Show()
  button.glowAnim:Stop()
  button.glowAnim:Play()
end

local function entryTexture(entry)
  local texture
  if entry.kind == "spell" then
    texture = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry.id)
  elseif entry.kind == "slot" then
    texture = GetInventoryItemTexture and GetInventoryItemTexture("player", entry.id)
  else
    texture = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id)
  end
  return texture or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function itemCount(entry)
  if entry.kind ~= "item" or not (C_Item and C_Item.GetItemCount) then return 0 end
  return C_Item.GetItemCount(entry.id)
end

-- Alpha je Symbol: immer 1 oder (nur bei Abklingzeit) aus der Restzeit-Kurve, auch mit geheimem Wert
local function applyVisibility(button, obj)
  if previewing or not ns.db.cdOnlyActive then
    button:SetAlpha(1)
  elseif obj and activeCurve then
    Display.AlphaFromCurve(button, obj, activeCurve)
  else
    button:SetAlpha(0)
  end
end

local function refreshModern(button, entry)
  local obj
  if entry.kind == "spell" then
    local info = C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(entry.id)
    if info then  -- nil = kein Ladungszauber; die Felder selbst dürfen geheim sein und gehen ungelesen weiter
      obj = C_Spell.GetSpellChargeDuration(entry.id)
      button.charges:SetText(info.currentCharges)
    else
      obj = C_Spell.GetSpellCooldownDuration(entry.id, true)
      button.charges:SetText("")
    end
  else
    local start, duration = plainCooldown(entry)
    if start ~= nil and duration ~= nil then
      obj = C_DurationUtil.CreateDuration()
      obj:SetTimeFromStart(start, duration)  -- Werte gehen ungelesen hinein, auch wenn sie geheim sind
    end
    local count = itemCount(entry)
    button.charges:SetText(count > 1 and count or "")
  end
  Display.BindSwipe(button.cooldown, obj)
  Display.BindCountdown(button.time, obj, colorCurve)
  applyVisibility(button, obj)
end

-- Rückfall ohne Duration-API: nur lesbare Zahlen (Classic Era)
local function refreshReadable(button, entry, state)
  local start, duration = plainCooldown(entry)
  local active = false
  if start ~= nil and duration ~= nil and not ns.IsSecret(duration) and duration > FALLBACK_GCD_SECONDS then
    button.cooldown:SetCooldown(start, duration)
    active = true
  else
    button.cooldown:Clear()
  end
  local charges = entry.kind == "spell" and C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(entry.id)
  local count = itemCount(entry)
  button.charges:SetText(charges and not ns.IsSecret(charges.currentCharges) and charges.currentCharges
    or count > 1 and count or "")
  button:SetAlpha((previewing or active or state and state.active or not ns.db.cdOnlyActive) and 1 or 0)
end

-- Plätze vergeben: nur mit lesbaren Werten umsortieren (Restzeit) und Lücken bereiter Zauber schließen
local function arrange(states, readable)
  local order = {}
  local collapse = ns.db.cdOnlyActive and not previewing
  for index in ipairs(entries) do
    if not (readable and not previewing and collapse and not states[index].active) then order[#order + 1] = index end
  end
  if readable and not previewing and ns.db.cdSortByRemaining then
    table.sort(order, function(a, b)
      local sa, sb = states[a], states[b]
      if sa.active ~= sb.active then return sa.active end
      if sa.active and sa.remaining ~= sb.remaining then return sa.remaining < sb.remaining end
      return a < b
    end)
  end
  local placed = {}
  for slot, index in ipairs(order) do
    placeButton(buttons[index], slot - 1)
    placed[index] = true
  end
  for index in ipairs(entries) do
    if not placed[index] then placeButton(buttons[index], index - 1) end
  end
end

function CooldownBar.Refresh()
  if not ns.db then return end
  ns.Conditions.Apply(anchor, "bar:cooldowns", previewing)
  local modern = C_Spell.GetSpellCooldownDuration and Display.Supported()
  local states, readable = {}, true
  for index, entry in ipairs(entries) do
    states[index] = readableState(entry)
    if not states[index] then readable = false end
  end
  for index, entry in ipairs(entries) do
    local button, state = buttons[index], states[index]
    if modern then
      refreshModern(button, entry)
    else
      refreshReadable(button, entry, state)
    end
    if state then
      if button.wasActive and not state.active and not previewing and ns.db.cdReadyGlow then playGlow(button) end
      button.wasActive = state.active
    else
      button.wasActive = nil
    end
  end
  arrange(states, readable)
end

-- Gruppenmitglieder zu einem Eintrag am Platz des ersten (Leiste) zusammenziehen; Vorrang hat die Reihenfolge der Gruppe
function CooldownBar.MergeGroups(list)
  for _, group in ipairs(ns.CooldownSpells.Groups()) do
    local present = {}
    for position, key in ipairs(group) do
      for index, entry in ipairs(list) do
        if entry.kind == "spell" and entry.key == key then present[#present + 1] = { index = index, rank = position } break end
      end
    end
    if #present >= 2 then
      table.sort(present, function(a, b) return a.rank < b.rank end)
      local members, firstSlot = {}, #list + 1
      for _, item in ipairs(present) do
        members[#members + 1] = list[item.index].id
        firstSlot = math.min(firstSlot, item.index)
      end
      local merged = { kind = "spell", id = members[1], key = list[present[1].index].key, members = members }
      for _, item in ipairs(present) do list[item.index] = false end
      list[firstSlot] = merged
      local compact = {}
      for _, entry in ipairs(list) do compact[#compact + 1] = entry or nil end
      for index = #list, 1, -1 do list[index] = compact[index] end
    end
  end
end

-- Einträge der Leiste: Zauber der Klasse, Schmuck mit Benutzen-Effekt, eigene Zauber und Gegenstände (nur im Besitz)
function CooldownBar.BuildEntries()
  local result, seen = {}, {}
  local function add(kind, id, key)
    if not seen[kind .. id] then
      seen[kind .. id] = true
      result[#result + 1] = { kind = kind, id = id, key = key }
    end
  end
  for _, spellId in ipairs(ns.CooldownSpells.ForPlayer(previewing)) do add("spell", spellId, ns.CooldownSpells.KeyOf(spellId)) end
  for _, spellId in ipairs(ns.CooldownSpells.PickedIds()) do add("spell", spellId, ns.CooldownSpells.KeyOf(spellId)) end
  CooldownBar.MergeGroups(result)
  if ns.db.cdTrinkets and ns.ClassSets.Active() then  -- sonst zeigt ihn das Klassen-Addon
    local getSpell = C_Item and C_Item.GetItemSpell or GetItemSpell
    for _, slot in ipairs(TRINKET_SLOTS) do
      local itemId = GetInventoryItemID and GetInventoryItemID("player", slot)
      if itemId and getSpell and getSpell(itemId) then add("slot", slot) end
    end
  end
  for _, spellId in ipairs(ns.db.cdSpells) do
    if previewing or ns.CooldownSpells.IsKnown(spellId) then add("spell", spellId) end
  end
  for _, itemId in ipairs(ns.db.cdItems) do
    if previewing or (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemId) > 0) then add("item", itemId) end
  end
  return result
end

-- Eigenen Zauber (ID oder Name) oder Gegenstand (ID) zur Leiste hinzufügen; false bei unbekanntem Eintrag
function CooldownBar.AddCustom(kind, text)
  text = tostring(text):match("^%s*(.-)%s*$")
  local id = tonumber(text)
  if not id and kind == "spell" and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(text)
    id = info and info.spellID
  end
  if not id or id <= 0 or id % 1 ~= 0 then return false end
  local known
  if kind == "spell" then
    known = C_Spell.GetSpellName and C_Spell.GetSpellName(id)
  else
    known = C_Item and C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(id)
  end
  if not known then return false end
  local list = kind == "spell" and ns.db.cdSpells or ns.db.cdItems
  for _, existing in ipairs(list) do
    if existing == id then return true end
  end
  list[#list + 1] = id
  ns.ApplySettings()
  return true
end

function CooldownBar.RemoveCustom(kind, id)
  local list = kind == "spell" and ns.db.cdSpells or ns.db.cdItems
  for index, existing in ipairs(list) do
    if existing == id then
      table.remove(list, index)
      ns.ApplySettings()
      return
    end
  end
end

-- Symbole, Größe und Anordnung neu aufbauen (Einstellungen, gelernte Zauber)
function CooldownBar.Layout()
  if not ns.db then return end
  entries = CooldownBar.BuildEntries()
  while #entries > MAX_ICONS do table.remove(entries) end
  local size, gap = ns.db.cdIconSize, ns.db.cdSpacing
  local point, stepX, stepY = unpack(GROW[ns.db.cdGrow] or GROW.right)
  geometry.point, geometry.stepX, geometry.stepY, geometry.size, geometry.gap = point, stepX, stepY, size, gap
  local count = #entries
  for index = 1, math.max(count, #buttons) do
    local button = buttons[index] or createButton(index)
    if index <= count then
      button:SetSize(size, size)
      button.icon:SetTexture(entryTexture(entries[index]))
      button:Show()
    else
      button:Hide()
    end
  end
  local extent = math.max(count, 1) * size + math.max(count - 1, 0) * gap
  anchor:SetSize(stepX ~= 0 and extent or size, stepY ~= 0 and extent or size)
  anchor:SetShown((ns.db.cdBarShow or previewing) and count > 0)
  CooldownBar.Refresh()
end

-- Zustand für Tests
function CooldownBar.State()
  local ids = {}
  for index, entry in ipairs(entries) do ids[index] = entry.id end
  return { spellIds = ids, entries = entries, buttons = buttons, shown = anchor:IsShown(), anchor = anchor }
end

-- Standardlage unter der Stapel-Aura (Reihenfolge siehe AuraAlerts.lua)
ns.Frames.Register({
  id = "cooldowns", frame = anchor, label = "CT_COOLDOWNS_FRAME", default = { "CENTER", "CENTER", 0, -152 },
  preview = function(on)
    previewing = on and true or false
    CooldownBar.Layout()
  end,
  hide = function() ns.Set("cdBarShow", false) end,
})

ns.OnLogin(function()
  colorCurve = Display.ColorStepCurve(COLORS)
  activeCurve = Display.StepCurve({ { 0, 0 }, { ACTIVE_FROM_SECONDS, 1 } })
  CooldownBar.Layout()
end)
ns.RegisterApply(CooldownBar.Layout)
ns.Conditions.OnChange(CooldownBar.Refresh)
ns.RegisterEvent("SPELL_UPDATE_COOLDOWN", CooldownBar.Refresh)
ns.RegisterEvent("SPELL_UPDATE_CHARGES", CooldownBar.Refresh)
ns.RegisterEvent("SPELLS_CHANGED", CooldownBar.Layout)
ns.RegisterEvent("BAG_UPDATE_COOLDOWN", CooldownBar.Refresh)
ns.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", CooldownBar.Layout)
ns.RegisterEvent("BAG_UPDATE_DELAYED", function()  -- Gegenstand der Liste verbraucht oder neu im Besitz
  if ns.db and #ns.db.cdItems > 0 then CooldownBar.Layout() end
end)
end)
