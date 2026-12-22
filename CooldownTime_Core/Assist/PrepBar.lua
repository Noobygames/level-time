-- Vorbereitung (Essen, Elixier/Fläschchen, Waffenöl) nach docs/clickdummy/project/CooldownTimeHudV2.dc.html (LT-801):
-- eine verschiebbare Zeile in Nebenzeilen-Größe (Assist/IconFrame.lua), nur außerhalb des Kampfs und nur mit lesbaren
-- Auren (Forever verbirgt sie im Kampf, dann bleibt die Zeile weg). Fehlt etwas: entsättigt mit rotem Innenrand; die Zahl
-- erscheint erst unter 5 Minuten (Verbrauchsgüter). Dazu eine Zeile oben (Toast), die beim Betreten eines Dungeons einmal
-- nennt, was fehlt.
-- Erkennung: Essen = Buff mit dem Namen des Zaubers 19705 ("Satt", wie Level Times Assist/BuffReminder.lua); Elixier/
--   Fläschchen = Buff mit dem Zauber eines Elixiers/Fläschchens aus den Taschen (Verbrauchsgut, Unterklasse 2/3,
--   C_Item.GetItemSpell), sonst ein Wortteil der vier Sprachen im Buffnamen (letztes Elixier schon getrunken). Ohne
--   Elixier in den Taschen und ohne Elixier-Buff entfällt der Platz (kein Hinweis auf etwas, das man nicht dabei hat).
--   Waffenöl = Assist/WeaponImbue.lua.
-- shortcut: Waffenöl nur Haupthand; die Symbole der drei Plätze sind feste Platzhalter, bis der Buff ein eigenes Symbol
--   liefert.
CooldownTimeCore.Define("Assist/PrepBar", function(_, ns)

local PrepBar = {}
ns.PrepBar = PrepBar

local WELL_FED_SPELL_ID = 19705
local TIME_BELOW_SECONDS = 300  -- 5-Minuten-Regel: Restzeit erst darunter zeigen
local SIDE_SIZE_OFFSET = 8  -- wie die Nebenzeile der Abklingzeiten
local TICK_SECONDS = 1
local TOAST_SECONDS = 8
local TOAST_HEIGHT = 32
local TOAST_PADDING = 12
local TOAST_TOP = -96
local TOAST_COLOR = "|cffff9a3c"
local CONSUMABLE_CLASS = 0  -- Enum.ItemClass.Consumable
local ELIXIR_SUBCLASSES = { [2] = true, [3] = true }  -- Enum.ItemConsumableSubclass: Elixir, Flasksphials
local BAG_FIRST, BAG_LAST = 0, 4  -- Rucksack und vier Taschen
local ELIXIR_PARTS = { "lixir", "lixier", "flask", "schchen", "flacon", "frasco" }  -- en/fr/es, de, Fläschchen je Sprache
-- Symbol eines fehlenden Platzes über die Spell-ID wie in Level Times UI/Alerts.lua (keine Dateipfade raten):
-- Satt, Felsbeißerwaffe (Waffen-Verzauberung), Elixier des Mungos; das Elixier nimmt sonst das getragene Elixier
local ICON_SPELLS = { food = WELL_FED_SPELL_ID, weapon = 8017, elixir = 17538 }
local SAMPLE = {  -- Vorschau im Edit-Modus
  { key = "food", present = true, remaining = 760, duration = 900 }, { key = "elixir", present = false },
  { key = "weapon", present = true, remaining = 1325, duration = 1800 },
}
local LABELS = { food = "CT_PREP_FOOD", elixir = "CT_PREP_ELIXIR", weapon = "CT_PREP_WEAPON" }

local anchor = CreateFrame("Frame", ns.GlobalName("Prep"), UIParent)
local buttons = {}
local previewing = false
local inCombat = false
local announced = false  -- im aktuellen Dungeon schon gemeldet
local pendingAnnounce = false  -- beim Betreten im Kampf: nach dem Kampf melden
local toast
local carried  -- { spells = { [spellID] = true }, any = bool } der Elixiere in den Taschen; nil = neu lesen

local function remainingOf(aura)
  local expires, duration = aura.expirationTime, aura.duration
  if type(expires) ~= "number" or ns.IsSecret(expires) or expires <= 0 then return nil end
  return expires - GetTime(), type(duration) == "number" and not ns.IsSecret(duration) and duration or nil
end

local function isElixir(name)
  local lower = name:lower()
  for _, part in ipairs(ELIXIR_PARTS) do
    if lower:find(part, 1, true) then return true end
  end
  return false
end

-- Elixiere und Fläschchen in den Taschen (Zauber-IDs); nur bei BAG_UPDATE_DELAYED neu gelesen
local function carriedElixirs()
  if carried then return carried end
  carried = { spells = {}, any = false }
  if not (C_Container and C_Item and C_Item.GetItemInfoInstant) then return carried end
  for bag = BAG_FIRST, BAG_LAST do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local itemID = C_Container.GetContainerItemID(bag, slot)
      local classID, subclassID
      local icon
      if itemID then icon, classID, subclassID = select(5, C_Item.GetItemInfoInstant(itemID)) end
      if classID == CONSUMABLE_CLASS and ELIXIR_SUBCLASSES[subclassID] then
        carried.any, carried.icon = true, carried.icon or icon
        local _, spellID = C_Item.GetItemSpell(itemID)
        if spellID then carried.spells[spellID] = true else carried.retry = true end  -- Zauber noch nicht geladen
      end
    end
  end
  return carried
end
ns.RegisterEvent("BAG_UPDATE_DELAYED", function() carried = nil end)

-- Stand der drei Plätze { { key, present, remaining, duration, icon } ... } oder nil, wenn Auren nicht lesbar sind
-- (Sperre); der Waffenplatz fehlt ohne Waffe in der Haupthand
function PrepBar.Scan()
  local wellFed = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(WELL_FED_SPELL_ID)
  wellFed = wellFed and wellFed:lower()
  local found = { food = { key = "food", present = false }, elixir = { key = "elixir", present = false } }
  local elixirs = carriedElixirs()
  local readable = ns.AuraRules.ForEachBuff(function(aura)
    if type(aura.name) ~= "string" then return end
    local key = wellFed and aura.name:lower() == wellFed and "food"
      or (elixirs.spells[aura.spellId] or isElixir(aura.name)) and "elixir"
    local entry = key and found[key]
    if entry and not entry.present then
      entry.present, entry.icon = true, aura.icon
      entry.remaining, entry.duration = remainingOf(aura)
    end
  end)
  if not readable then return nil end
  if elixirs.retry then carried = nil end  -- nächstes Mal neu lesen
  local list = { found.food }
  if found.elixir.present or elixirs.any then
    found.elixir.icon = found.elixir.icon or elixirs.icon
    list[#list + 1] = found.elixir
  end
  local enchanted, seconds = ns.WeaponImbue.MainHand()
  if enchanted ~= nil then
    list[#list + 1] = { key = "weapon", present = enchanted, remaining = seconds }
  end
  return list
end

local function createButton(index)
  local button = CreateFrame("Frame", nil, anchor)
  button.icon, button.ring = ns.IconFrame.Build(button)
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetAllPoints()
  button.cooldown:SetHideCountdownNumbers(true)  -- die Zahl schreiben wir selbst (erst unter 5 Minuten)
  button.time = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  buttons[index] = button
  return button
end

local function showEntry(button, entry, size)
  button:SetSize(size, size)
  local spell = ICON_SPELLS[entry.key]
  button.icon:SetTexture(entry.icon or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)))
  ns.IconFrame.StyleTexts(size, button.time)
  ns.IconFrame.SetMissing(button.icon, not entry.present)
  ns.IconFrame.SetRing(button.ring, not entry.present and ns.Theme.COLORS.bad or nil)
  local remaining = entry.present and entry.remaining
  if remaining and entry.duration then
    button.cooldown:SetCooldown(GetTime() + remaining - entry.duration, entry.duration)
  else
    button.cooldown:Clear()
  end
  button.time:SetText(remaining and remaining < TIME_BELOW_SECONDS and ns.AlertConditions.FormatTime(remaining) or "")
  button:Show()
end

function PrepBar.Refresh()
  if not ns.db then return end
  -- Klasse bei einem Klassen-Addon (oder reines Klassen-Addon für eine andere): das zeigt die Zeile
  local list = ns.ClassSets.Active() and ns.db.cdPrepShow and not inCombat and (previewing and SAMPLE or PrepBar.Scan()) or nil
  if not list then
    anchor:Hide()
    return
  end
  local size = math.max(ns.db.cdIconSize - SIDE_SIZE_OFFSET, 1)
  local gap = ns.db.cdSpacing
  for index, entry in ipairs(list) do
    local button = buttons[index] or createButton(index)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", anchor, "TOPLEFT", (index - 1) * (size + gap), 0)
    showEntry(button, entry, size)
  end
  for index = #list + 1, #buttons do buttons[index]:Hide() end
  anchor:SetSize(#list * size + (#list - 1) * gap, size)
  anchor:Show()
end

-- Zustand für Tests
function PrepBar.State()
  return { shown = anchor:IsShown(), buttons = buttons, anchor = anchor, toast = toast }
end

---------------------------------------------------------------------------
-- Erinnerung beim Betreten eines Dungeons
---------------------------------------------------------------------------
local function buildToast()
  toast = CreateFrame("Frame", ns.GlobalName("PrepToast"), UIParent)
  toast:SetHeight(TOAST_HEIGHT)
  toast:SetPoint("TOP", UIParent, "TOP", 0, TOAST_TOP)
  toast:EnableMouse(true)
  toast:SetFrameStrata("HIGH")
  local back = toast:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(unpack(ns.Theme.COLORS.background))
  toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  toast.text:SetPoint("CENTER")
  toast:SetScript("OnMouseUp", function(self) self:Hide() end)  -- Klick schließt
  toast:Hide()
end

-- Namen dessen, was fehlt (leer = alles da), oder nil, wenn nichts lesbar ist
function PrepBar.Missing()
  local list = PrepBar.Scan()
  if not list then return nil end
  local names = {}
  for _, entry in ipairs(list) do
    if not entry.present then names[#names + 1] = ns.L[LABELS[entry.key]] end
  end
  return names
end

function PrepBar.ShowToast(names)
  if not toast then buildToast() end
  toast.names = names  -- für Tests
  toast.text:SetText(TOAST_COLOR .. ns.L.CT_PREP_TOAST:format(table.concat(names, ", ")) .. "|r")
  toast:SetWidth(toast.text:GetStringWidth() + 2 * TOAST_PADDING)
  toast:Show()
  local shownAt = GetTime()
  toast.shownAt = shownAt
  C_Timer.After(TOAST_SECONDS, function()  -- nur das Anzeigen von damals schließen
    if toast:IsShown() and toast.shownAt == shownAt then toast:Hide() end
  end)
end

local function inDungeon()
  local instanced, kind = IsInInstance()
  return instanced and (kind == "party" or kind == "raid")
end

-- Einmal je Betreten, nur außerhalb des Kampfs; Auren brauchen nach dem Ladebildschirm einen Moment
local function announce()
  pendingAnnounce = false
  if not ns.db or not ns.db.cdPrepRemind or announced or inCombat or not inDungeon() then return end
  if not ns.ClassSets.Active() then return end
  local names = PrepBar.Missing()
  if not names then return end
  announced = true
  if #names > 0 then PrepBar.ShowToast(names) end
end

local function onWorldChange()
  if not inDungeon() then
    announced, pendingAnnounce = false, false
    if toast then toast:Hide() end
    return
  end
  if announced then return end
  if inCombat then pendingAnnounce = true return end
  C_Timer.After(2, announce)
end

local function onCombatChange(entering)
  inCombat = entering
  if not entering and pendingAnnounce then C_Timer.After(2, announce) end
  PrepBar.Refresh()
end

ns.Frames.Register({
  id = "prep", frame = anchor, label = "CT_PREP_FRAME", default = { "CENTER", "CENTER", 0, -298 },
  preview = function(on)
    previewing = on and true or false
    PrepBar.Refresh()
  end,
  hide = function() ns.Set("cdPrepShow", false) end,
})

ns.OnLogin(function()
  local fighting = UnitAffectingCombat("player")
  inCombat = ns.IsSecret(fighting) or fighting == true  -- geheim heißt Kampf
  PrepBar.Refresh()
end)
ns.RegisterApply(PrepBar.Refresh)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", onWorldChange)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function() onCombatChange(true) end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() onCombatChange(false) end)
ns.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", PrepBar.Refresh)
ns.RegisterUnitEvent("UNIT_AURA", "player", PrepBar.Refresh)
ns.RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player", PrepBar.Refresh)
ns.Every(TICK_SECONDS, PrepBar.Refresh, function(db) return db.cdPrepShow end)  -- Restzeit unter 5 Minuten und Waffenöl
end)
