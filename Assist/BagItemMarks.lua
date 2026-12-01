-- Quest-Gegenstände in den Taschen markieren (Einstellung bagQuestItemMarks im Reiter "Komfort" > Quests, an):
-- Blizzards Ausrufezeichen (TEXTURE_ITEM_QUEST_BANG) oben auf dem Taschenplatz für
--   * Gegenstände eines offenen Sammelziels ("Wolfsfleisch: 3/5"; QuestItemTooltip.IsOpenQuestItem, erfüllte Ziele
--     und abgegebene Quests zählen nicht mehr) und
--   * Gegenstände, für die der Client eine Quest meldet (C_Container.GetContainerItemQuestInfo: questID oder
--     isQuestItem; ItemQuestInfo in classic_era und forever).
-- Forever (ContainerFrameItemButtonMixin) zeigt für den zweiten Fall schon selbst IconQuestTexture: dann keine
-- Doppelmarkierung. Classic-ContainerFrame (Era) blendet sie in ContainerFrame_UpdateQuestItem immer aus.
-- Taschenplätze über Lib/BagButtons.lua; zusätzlich bei QUEST_LOG_UPDATE aktualisiert.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    bagQuestItemMarks = true,
  },
})

local BagItemMarks = {}
ns.BagItemMarks = BagItemMarks

-- Gelbes Ausrufezeichen wie über Questgebern (auch in Assist/QuestMarks.lua), klein in der Ecke gut lesbar
local BANG_TEXTURE = "Interface\\GossipFrame\\AvailableQuestIcon"
local MARK_SIZE = 16
local MARK_INSET = 1
local MARK_KEY = "quest"

local readable = ns.Readable
local BagButtons = ns.BagButtons

local function isQuestRelevant(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  if not info then return false end
  local questInfo = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
  if type(questInfo) == "table" and (readable(questInfo.questID) or readable(questInfo.isQuestItem) == true) then
    return true
  end
  local itemID = readable(info.itemID)
  if type(itemID) ~= "number" then return false end
  local name = readable(info.itemName) or ns.Items.GetName(itemID)
  return ns.QuestItemTooltip.IsOpenQuestItem(itemID, name)
end

-- Klein oben links, damit Symbol und Stapelzahl sichtbar bleiben
local function setupMark(mark, button)
  mark:SetTexture(BANG_TEXTURE)
  mark:SetSize(MARK_SIZE, MARK_SIZE)
  mark:SetPoint("TOPLEFT", button, "TOPLEFT", MARK_INSET, -MARK_INSET)
end

local function updateButton(button, bag, slot)
  local show = false
  if ns.db.bagQuestItemMarks and bag and slot then
    -- Blizzards eigenes Ausrufezeichen/Rahmen (Forever) nicht doppeln
    local own = button.IconQuestTexture
    show = not (type(own) == "table" and own.IsShown and own:IsShown()) and isQuestRelevant(bag, slot)
  end
  local mark = show and BagButtons.Overlay(button, MARK_KEY, setupMark) or BagButtons.ExistingOverlay(button, MARK_KEY)
  if mark then mark:SetShown(show) end
end

BagButtons.Register(updateButton)
ns.RegisterEvent("QUEST_LOG_UPDATE", BagButtons.Refresh)
