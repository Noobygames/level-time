-- Voreinstellung der Abklingzeit-Leiste: je Klasse die auffälligen Zauber mit Abklingzeit über dem globalen Cooldown.
-- Ein Eintrag ist die Liste der Rang-IDs (niedrigster Rang zuerst); angezeigt wird der höchste gelernte Rang.
-- Fehlt ein Zauber im Client (z. B. in Forever anders), fällt der Eintrag still weg.
-- shortcut: Rang-IDs aus Classic Era, in Forever nicht gegengeprüft; Aufwertung mit den Forever-Rangdaten
--   (Sammel-Ticket, gleiche Quelle wie die Aura-Regeln).
local _, ns = ...
if ns.INERT then return end

local Spells = {}
ns.CooldownSpells = Spells

local PRESETS = {
  WARRIOR = { { 100, 6178, 11578 }, { 2687 }, { 355 }, { 871 }, { 6552, 6554 } },
  PALADIN = { { 853, 5588, 5589, 10308 }, { 642, 1020 }, { 633, 2800, 10310 }, { 498, 5573 } },
  HUNTER = { { 5384 }, { 3045 }, { 1499, 14310, 14311 }, { 781, 14272, 14273 }, { 5116 } },
  ROGUE = { { 5277 }, { 2983, 8696, 11305 }, { 1766, 1767, 1768, 1769 }, { 1856, 1857 }, { 2094 } },
  PRIEST = { { 8122, 8124, 10888, 10890 }, { 586, 9578, 9579, 9592, 10941, 10942 }, { 14751 } },
  SHAMAN = { { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, { 8056, 8058, 10472, 10473 },
    { 1535, 8498, 8499, 11314, 11315 }, { 8050, 8052, 8053, 10447, 10448, 29228 },
    -- Sturmschlag, Elementarbeherrschung, Schnelligkeit der Natur, Schamanistische Wut, Kampfrausch, Heldentum (ungeprüft);
    -- Schamanistische Wut mit Zorn des Scharfsehers (Forever, 425336); Totem der Manaflut Rang 1-3 (Wiederherstellung)
    { 17364, optional = true }, { 16166, optional = true }, { 16188, optional = true },
    { 30823, 425336, optional = true }, { 2825, optional = true }, { 32182, optional = true },
    { 16190, 17354, 17359, optional = true } },
  MAGE = { { 1953 }, { 122, 865, 6131, 10230 }, { 2139 }, { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, { 12051 } },
  WARLOCK = { { 6789, 17925, 17926 }, { 5484, 17928 }, { 18708 } },
  DRUID = { { 22812 }, { 29166 }, { 20484, 20739, 20742, 20747, 20748 }, { 5211, 6798, 8983 }, { 6795 } },
}

local function isKnown(spellId)
  if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spellId) end
  return IsPlayerSpell and IsPlayerSpell(spellId)
end

Spells.IsKnown = isKnown

-- Einträge mit optional (Talente, Zauber nur einer Fraktion oder Erweiterung) gibt es nur, wenn ein Rang bekannt ist
local function isOffered(ranks)
  if not ranks.optional then return true end
  for _, spellId in ipairs(ranks) do
    if isKnown(spellId) then return true end
  end
  return false
end

-- Ausblenden je Voreinstellung (db.cdHidden) gilt über den niedrigsten Rang: bleibt beim Rangaufstieg erhalten.
-- Liste { { key = Rang-ID zum Ausblenden, spellId = Zauber für Namen und Symbol } } für die Einstellungen
function Spells.PresetList()
  local result = {}
  for _, ranks in ipairs(PRESETS[select(2, UnitClass("player"))] or {}) do
    if isOffered(ranks) then
      local shown = ranks[1]
      for index = #ranks, 1, -1 do
        if isKnown(ranks[index]) then shown = ranks[index] break end
      end
      result[#result + 1] = { key = ranks[1], spellId = shown }
    end
  end
  return result
end

-- Spell-IDs der Leiste (höchster gelernter Rang je Eintrag); includeAll = auch Ungelernte (Vorschau): niedrigster Rang
function Spells.ForPlayer(includeAll)
  local class = select(2, UnitClass("player"))
  local result = {}
  for _, ranks in ipairs(PRESETS[class] or {}) do
    local found
    for index = #ranks, 1, -1 do
      if isKnown(ranks[index]) then found = ranks[index] break end
    end
    local hidden = ns.db and ns.db.cdHidden[ranks[1]]
    if (found or (includeAll and not ranks.optional)) and not hidden then result[#result + 1] = found or ranks[1] end
  end
  return result
end

-- Zauberbuch-Auswahl: alle aktiven Zauber des Spielers, Ränge gleichen Namens zu einem Eintrag (höchster Rang gilt).
-- Mit GetSpellBaseCooldown (nicht in allen Clients) nur Zauber mit Abklingzeit; ohne die Funktion alle nicht passiven.
-- shortcut: ohne GetSpellBaseCooldown erscheinen auch Zauber ohne Abklingzeit, Aufwertung nach In-Game-Check
--   ct.picker.baseCooldown (siehe Ticket).
-- visit(spellId) für jeden Eintrag des Zauberbuchs (Forever: C_SpellBook, Era/TBC: alte Globals mit Reitern)
local function forEachSpellBookSpell(visit)
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookSpellBank then
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
      for slot = info and (info.itemIndexOffset + 1) or 1, info and (info.itemIndexOffset + info.numSpellBookItems) or 0 do
        local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
        if item and item.spellID then visit(item.spellID) end
      end
    end
  elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
    for tab = 1, GetNumSpellTabs() do
      local _, _, offset, numSlots = GetSpellTabInfo(tab)
      for slot = offset + 1, offset + numSlots do
        local _, _, spellId = GetSpellBookItemName(slot, "spell")
        if spellId then visit(spellId) end
      end
    end
  end
end

Spells.ForEachSpellBookSpell = forEachSpellBookSpell

local function hasCooldown(spellId)
  if C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(spellId) then return false end
  if GetSpellBaseCooldown then return (GetSpellBaseCooldown(spellId) or 0) > 0 end
  return true
end

-- Liste { { name, spellId } } in Zauberbuch-Reihenfolge
function Spells.SpellBook()
  local result, byName = {}, {}
  forEachSpellBookSpell(function(spellId)
    local name = C_Spell.GetSpellName and C_Spell.GetSpellName(spellId)
    if not name or name == "" or not hasCooldown(spellId) then return end
    if byName[name] then
      byName[name].spellId = spellId
    else
      byName[name] = { name = name, spellId = spellId }
      result[#result + 1] = byName[name]
    end
  end)
  return result
end

local function className() return select(2, UnitClass("player")) end

-- Zeilen der Auswahl: Voreinstellungen (Ausblenden über cdHidden) und übrige Zauberbuch-Zauber (Auswahl in cdPicked)
function Spells.PickerList()
  local result, presetNames = {}, {}
  for _, preset in ipairs(Spells.PresetList()) do
    local name = C_Spell.GetSpellName(preset.spellId)
    if name then presetNames[name] = true end
    result[#result + 1] = { preset = true, key = preset.key, spellId = preset.spellId }
  end
  for _, spell in ipairs(Spells.SpellBook()) do
    if not presetNames[spell.name] then result[#result + 1] = { key = spell.name, spellId = spell.spellId } end
  end
  return result
end

function Spells.IsTracked(row)
  if row.preset then return not ns.db.cdHidden[row.key] end
  local picked = ns.db.cdPicked[className()]
  return picked ~= nil and picked[row.key] == true
end

-- Gruppen (db.cdGroups[Klasse]): Listen von Zeilenschlüsseln (Rang-ID der Voreinstellung oder Zaubername), die als
-- ein Symbol erscheinen; Reihenfolge = Vorrang für Symbol und Abklingzeit. Entfällt ein Mitglied, löst sich eine Gruppe
-- unter zwei Mitgliedern auf.
function Spells.Groups()
  local class = className()
  ns.db.cdGroups[class] = ns.db.cdGroups[class] or {}
  return ns.db.cdGroups[class]
end

local function groupIndexOf(key)
  for index, group in ipairs(Spells.Groups()) do
    for _, member in ipairs(group) do
      if member == key then return index end
    end
  end
end

Spells.GroupIndexOf = groupIndexOf

local function dropSmallGroups()
  local groups = Spells.Groups()
  for index = #groups, 1, -1 do
    if #groups[index] < 2 then table.remove(groups, index) end
  end
end

-- Zeile keyA mit keyB zusammenfassen (beide können schon in Gruppen sein: dann werden die Gruppen eins)
function Spells.Combine(keyA, keyB)
  local groups = Spells.Groups()
  local indexA, indexB = groupIndexOf(keyA), groupIndexOf(keyB)
  if keyA == keyB or (indexA and indexA == indexB) then return end
  local target = indexA and groups[indexA] or { keyA }
  if not indexA then groups[#groups + 1] = target end
  for _, member in ipairs(indexB and groups[indexB] or { keyB }) do target[#target + 1] = member end
  if indexB then table.remove(groups, indexB) end
  ns.ApplySettings()
end

function Spells.Dissolve(index)
  table.remove(Spells.Groups(), index)
  ns.ApplySettings()
end

-- Schlüssel des Eintrags einer Spell-ID (Voreinstellung: niedrigster Rang, sonst der Zaubername), nil ohne Schlüssel
function Spells.KeyOf(spellId)
  for _, ranks in ipairs(PRESETS[className()] or {}) do
    for _, rank in ipairs(ranks) do
      if rank == spellId then return ranks[1] end
    end
  end
  return C_Spell.GetSpellName and C_Spell.GetSpellName(spellId)
end

function Spells.SetTracked(row, tracked)
  if not tracked then
    local index = groupIndexOf(row.key)
    if index then
      local group = Spells.Groups()[index]
      for position, member in ipairs(group) do
        if member == row.key then table.remove(group, position) break end
      end
      dropSmallGroups()
    end
  end
  if row.preset then
    ns.db.cdHidden[row.key] = (not tracked) or nil
  else
    local class = className()
    ns.db.cdPicked[class] = ns.db.cdPicked[class] or {}
    ns.db.cdPicked[class][row.key] = tracked or nil
  end
  ns.ApplySettings()
end

-- Spell-IDs der gewählten Nicht-Voreinstellungen (höchster Rang)
function Spells.PickedIds()
  local picked = ns.db and ns.db.cdPicked[className()]
  local result = {}
  if not picked then return result end
  for _, spell in ipairs(Spells.SpellBook()) do
    if picked[spell.name] then result[#result + 1] = spell.spellId end
  end
  return result
end
