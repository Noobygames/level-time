-- Ausrüstungssets in den Taschen (Forever): Rüstung/Waffen im Set zeigen das Set-Symbol, ohne Set ein Fragezeichen;
-- andere Gegenstände nichts; ohne eigene Sets keine Markierung; der Tooltip eines Taschenplatzes nennt die Sets;
-- Einstellung aus entfernt alles.
local L = addon.L
local NO_SET = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local FALLBACK = "Interface\\RaidFrame\\ReadyCheck-Ready"

wow.state.itemIcons[11] = 1001
wow.state.itemIcons[12] = 1002
wow.state.itemIcons[13] = 1003
wow.state.itemIcons[14] = 1004
wow.state.itemClasses = { [13] = { 7, 0 } }  -- Handwerkswaren
wow.state.bagSlots = 4
wow.state.bags = { [0] = {
  { itemID = 11, itemName = "Schild", stackCount = 1, sets = "PvP, Tank" },
  { itemID = 12, itemName = "Stiefel", stackCount = 1 },
  { itemID = 13, itemName = "Leinenstoff", stackCount = 5 },
  { itemID = 14, itemName = "Helm", stackCount = 1, sets = "Unbekannt" },
} }

local buttons, textures = {}, {}
for slot = 1, 4 do
  buttons[slot] = CreateFrame("Button", "TestSetBagButton" .. slot)
  buttons[slot]:SetID(slot)
  buttons[slot].CreateTexture = function()
    textures[slot] = CreateFrame("Frame")
    textures[slot].SetTexture = function(self, path) self._texture = path end
    return textures[slot]
  end
  buttons[slot].GetBagID = function() return 0 end
end
local bag = CreateFrame("Frame", "ContainerFrame1")
bag:SetID(0)
bag.EnumerateValidItems = function()
  local i = 0
  return function() i = i + 1; return buttons[i] and i, buttons[i] end
end
ContainerFrame1 = bag

wow.login({ level = 20 })
local function mark(slot)
  local texture = textures[slot]
  return texture and texture._shown and texture._texture or nil
end

expectTrue("verfügbar", addon.BagSetMarks.IsAvailable())
wow.fire("BAG_UPDATE_DELAYED")
expect("ohne eigene Sets: keine Markierung", mark(2), nil)

wow.state.equipmentSets = { { name = "Tank", icon = 501 }, { name = "PvP", icon = 502 } }
wow.fire("EQUIPMENT_SETS_CHANGED")
expect("im Set: Symbol des ersten Sets aus der Set-Liste", mark(1), 501)
expect("ohne Set: Fragezeichen", mark(2), NO_SET)
expect("keine Ausrüstung: nichts", mark(3), nil)
expect("Set-Name unbekannt: Häkchen", mark(4), FALLBACK)

-- Teil wandert ins Set
wow.state.bags[0][2].sets = "Tank"
wow.fire("EQUIPMENT_SETS_CHANGED")
expect("jetzt im Set", mark(2), 501)
wow.state.bags[0][2].sets = nil
wow.fire("BAG_UPDATE_DELAYED")
expect("wieder ohne Set", mark(2), NO_SET)

-- Tooltip über dem Taschenknopf
GameTooltip:SetOwner(buttons[1], "ANCHOR_RIGHT")
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
expect("Tooltip nennt die Sets", GameTooltip._lines[1], string.format(L.BAG_SET_TOOLTIP, "PvP, Tank"))
GameTooltip:SetOwner(buttons[2], "ANCHOR_RIGHT")
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
expect("ohne Set: keine Tooltipzeile", GameTooltip._lines[1], nil)

-- Besitzer mit GetBagID, aber ohne Taschenplatz (z. B. Taschenleiste): kein Fehler, keine Zeile
local bagBarButton = CreateFrame("Button", "TestBagBarButton")
bagBarButton.GetBagID = function() return nil end
GameTooltip:SetOwner(bagBarButton, "ANCHOR_RIGHT")
GameTooltip._scripts.OnTooltipSetItem(GameTooltip)
expect("Taschenleiste: keine Tooltipzeile", GameTooltip._lines[1], nil)

addon.Set("bagSetMarks", false)
expect("Einstellung aus: keine Markierung", mark(1), nil)
expect("Einstellung aus: kein Fragezeichen", mark(2), nil)
expect("Fehler?", #wow.errors, 0)
