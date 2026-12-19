-- Ausrüstungssets in den Taschen (Einstellung bagSetMarks im Reiter "Komfort" > Automatik, an; nur Clients mit
-- C_Container.GetContainerItemEquipmentSetInfo, also Forever und Retail): ausrüstbare Rüstung und Waffen bekommen
-- unten links das Symbol ihres Sets, Teile ohne Set ein gelbes Fragezeichen, damit nicht zugeordnete Teile auffallen.
-- Ohne eigenes Set markiert nichts. Der Tooltip eines Taschenplatzes nennt die Sets ("Ausrüstungssets: Tank, PvP").
-- setList ist Blizzards Text mit den Set-Namen (durch ", " getrennt); das Symbol gehört zum ersten Set aus
-- C_EquipmentSet.GetEquipmentSetIDs, dessen Name darin steht, sonst ein allgemeines Häkchen.
-- Taschenplätze über Lib/BagButtons.lua; zusätzlich bei EQUIPMENT_SETS_CHANGED aktualisiert.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    bagSetMarks = true,
  },
})

local BagSetMarks = {}
ns.BagSetMarks = BagSetMarks

local MARK_KEY = "equipmentSet"
local MARK_SIZE = 14
local MARK_INSET = 2
local NO_SET_TEXTURE = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local SET_FALLBACK_TEXTURE = "Interface\\RaidFrame\\ReadyCheck-Ready"
local SET_SEPARATOR = ", "
local GEAR_CLASSES = {
  [Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2] = true,
  [Enum and Enum.ItemClass and Enum.ItemClass.Armor or 4] = true,
}
local NOT_EQUIPPABLE = { [""] = true, INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true }

local readable = ns.Readable
local BagButtons = ns.BagButtons

function BagSetMarks.IsAvailable()
  return C_Container ~= nil and C_Container.GetContainerItemEquipmentSetInfo ~= nil
    and C_EquipmentSet ~= nil and C_EquipmentSet.GetEquipmentSetIDs ~= nil
end

-- Eigene Sets in Blizzards Reihenfolge { { name, icon } }; neu nach EQUIPMENT_SETS_CHANGED
local sets
local function knownSets()
  if not sets then
    sets = {}
    for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
      local name, icon = C_EquipmentSet.GetEquipmentSetInfo(setID)
      if name then sets[#sets + 1] = { name = name, icon = icon } end
    end
  end
  return sets
end

local function isGear(itemID)
  local _, _, _, equipLoc, _, classID = C_Item.GetItemInfoInstant(itemID)
  return GEAR_CLASSES[classID] == true and not NOT_EQUIPPABLE[equipLoc or ""]
end

-- Sets eines Taschenplatzes: setList (Text) oder nil; false, wenn dort keine Ausrüstung liegt
-- oder bag/slot keine Zahlen sind (Tooltip-Besitzer mit GetBagID ohne Taschenplatz, z. B. Taschenleiste)
function BagSetMarks.SetsOf(bag, slot)
  if type(bag) ~= "number" or type(slot) ~= "number" then return false end
  local info = C_Container.GetContainerItemInfo(bag, slot)
  local itemID = info and readable(info.itemID)
  if type(itemID) ~= "number" or not isGear(itemID) then return false end
  local inSet, setList = C_Container.GetContainerItemEquipmentSetInfo(bag, slot)
  inSet, setList = readable(inSet), readable(setList)
  if inSet ~= true or type(setList) ~= "string" or setList == "" then return nil end
  return setList
end

local function iconOf(setList)
  local padded = SET_SEPARATOR .. setList .. SET_SEPARATOR
  for _, set in ipairs(knownSets()) do
    if padded:find(SET_SEPARATOR .. set.name .. SET_SEPARATOR, 1, true) then return set.icon end
  end
  return SET_FALLBACK_TEXTURE
end

local function setupMark(mark, button)
  mark:SetSize(MARK_SIZE, MARK_SIZE)
  mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", MARK_INSET, MARK_INSET)
end

local function updateButton(button, bag, slot)
  local texture
  if ns.db.bagSetMarks and bag and slot and BagSetMarks.IsAvailable() and #knownSets() > 0 then
    local setList = BagSetMarks.SetsOf(bag, slot)
    if setList then
      texture = iconOf(setList)
    elseif setList == nil then
      texture = NO_SET_TEXTURE
    end
  end
  local mark = texture and BagButtons.Overlay(button, MARK_KEY, setupMark) or BagButtons.ExistingOverlay(button, MARK_KEY)
  if not mark then return end
  if texture then mark:SetTexture(texture) end
  mark:SetShown(texture ~= nil)
end

-- Tooltip eines Taschenplatzes: Besitzer ist der Taschenknopf
local function onItemTooltip(tooltip)
  if not (ns.db and ns.db.bagSetMarks) or type(tooltip) ~= "table" or not tooltip.GetOwner then return end
  local owner = tooltip:GetOwner()
  if type(owner) ~= "table" or not owner.GetBagID or not owner.GetID then return end
  local setList = BagSetMarks.SetsOf(owner:GetBagID(), owner:GetID())
  if setList then
    local r, g, b = ns.Theme.RGB("note")
    tooltip:AddLine(string.format(ns.L.BAG_SET_TOOLTIP, setList), r, g, b, true)
  end
end

local hooked = false
ns.RegisterApply(function(db)
  if db.bagSetMarks and not hooked and BagSetMarks.IsAvailable() then hooked = ns.ItemTooltip.OnItem(onItemTooltip) end
end)

BagButtons.Register(updateButton)
ns.RegisterEvent("EQUIPMENT_SETS_CHANGED", function()
  sets = nil
  BagButtons.Refresh()
end)
