-- DialogKey-Tastensteuerung für Quests und Gespräche (Roadmap 445): Leertaste drückt bei offenem QuestFrame
-- oder GossipFrame Weiter, Annehmen oder Abschließen; Zifferntasten 1-9 wählen Optionen und Belohnungen.
-- SetOverrideBindingClick bindet Leertaste und 1-9 an verdeckte Buttons auf LevelTimerDialogKeyFrame.
-- Bei Schließen des Dialogs, Kampfbeginn (PLAYER_REGEN_DISABLED) oder Deaktivieren werden alle Bindings gelöst.
local _, ns = ...

ns.RegisterDefaults({
  settings = {
    dialogKeys = false,
  },
})

local DialogKey = {}
ns.DialogKey = DialogKey

local dialogOpen = nil
local bindingsActive = false

local ownerFrame = CreateFrame("Frame", "LevelTimerDialogKeyFrame", UIParent)
ownerFrame:Hide()
DialogKey.ownerFrame = ownerFrame

local spaceButton = CreateFrame("Button", "LevelTimerDialogKeySpaceButton", ownerFrame)
spaceButton:SetScript("OnClick", function()
  DialogKey.PressSpace()
end)

-- Ziffern-Buttons; SetOverrideBindingClick findet sie über ihren globalen Namen
for i = 1, 9 do
  local btn = CreateFrame("Button", "LevelTimerDialogKeyButton" .. i, ownerFrame)
  local keyIndex = i
  btn:SetScript("OnClick", function()
    DialogKey.PressKey(keyIndex)
  end)
end

-- Override-Bindings sind geschützt: in der Kampfsperre (InCombatLockdown) blockiert WoW sie (ADDON_ACTION_BLOCKED)
local function setBindings()
  if bindingsActive or InCombatLockdown() then return end
  if not SetOverrideBindingClick then return end
  SetOverrideBindingClick(ownerFrame, true, "SPACE", "LevelTimerDialogKeySpaceButton")
  for i = 1, 9 do
    SetOverrideBindingClick(ownerFrame, true, tostring(i), "LevelTimerDialogKeyButton" .. i)
  end
  bindingsActive = true
end

-- Nur gesetzte Bindings lösen (Kampfbeginn hat sie schon gelöst); in der Kampfsperre erst nach dem Kampf
local function clearBindings()
  dialogOpen = nil
  if not bindingsActive or InCombatLockdown() then return end
  if ClearOverrideBindings then ClearOverrideBindings(ownerFrame) end
  bindingsActive = false
end

local function isBlocked()
  if not ns.db or not ns.db.dialogKeys then return true end
  if not dialogOpen then return true end
  if ns.InCombat() then return true end
  if IsShiftKeyDown and IsShiftKeyDown() then return true end
  if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() ~= nil then return true end
  return false
end

-- Annehmen wie Blizzards Knopf (QuestDetailAcceptButton_OnClick): bei PvP-Quests fragt Blizzard nach
-- (CONFIRM_ACCEPT_PVP_QUEST), da tut die Taste nichts; automatisch angenommene Quests werden nur bestätigt
local function acceptQuest()
  if QuestFlagsPVP and QuestFlagsPVP() then return false end
  if QuestGetAutoAccept and QuestGetAutoAccept() then
    AcknowledgeAutoAcceptQuest()
  else
    AcceptQuest()
  end
  return true
end

-- Abgeben wie QuestRewardCompleteButton_OnClick: kostet die Abgabe Gold, fragt Blizzard nach
-- (CONFIRM_COMPLETE_EXPENSIVE_QUEST), da tut die Taste nichts
local function takeReward(choice)
  local money = GetQuestMoneyToGet and GetQuestMoneyToGet()
  if money and money > 0 then return false end
  GetQuestReward(choice)
  return true
end

-- Gesprächsoption wählen: gossipOptionID kann fehlen (laut API-Doku nilable), dann über orderIndex wie Blizzards
-- GossipFrame (SelectOptionByIndex)
local function selectOption(option)
  if option.gossipOptionID and C_GossipInfo.SelectOption then
    C_GossipInfo.SelectOption(option.gossipOptionID)
    return true
  elseif option.orderIndex and C_GossipInfo.SelectOptionByIndex then
    C_GossipInfo.SelectOptionByIndex(option.orderIndex)
    return true
  end
  return false
end

-- Gesprächsoptionen in der Reihenfolge, in der Blizzard sie zeigt (GossipFrameSharedMixin:HandleShow sortiert
-- aufsteigend nach orderIndex); GetOptions liefert sie nicht immer so
local function sortedOptions()
  local options = C_GossipInfo.GetOptions and C_GossipInfo.GetOptions() or {}
  table.sort(options, function(left, right) return (left.orderIndex or 0) < (right.orderIndex or 0) end)
  return options
end

function DialogKey.PressSpace()
  if isBlocked() then return false end

  if dialogOpen == "detail" then
    return acceptQuest()
  elseif dialogOpen == "progress" then
    if IsQuestCompletable and IsQuestCompletable() then
      if CompleteQuest then CompleteQuest() end
      return true
    end
  elseif dialogOpen == "complete" then
    local numChoices = GetNumQuestChoices and GetNumQuestChoices() or 0
    if numChoices <= 1 then
      return takeReward(numChoices)  -- ohne Auswahl 0, wie Blizzards QuestInfoFrame.itemChoice
    end
  elseif dialogOpen == "gossip" then
    if C_GossipInfo then
      local active = C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}
      for _, quest in ipairs(active) do
        if quest.isComplete then
          if C_GossipInfo.SelectActiveQuest then
            C_GossipInfo.SelectActiveQuest(quest.questID)
            return true
          end
        end
      end
      local available = C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}
      if #available > 0 then
        if C_GossipInfo.SelectAvailableQuest then
          C_GossipInfo.SelectAvailableQuest(available[1].questID)
          return true
        end
      end
      local options = C_GossipInfo.GetOptions and C_GossipInfo.GetOptions() or {}
      if #options == 1 then return selectOption(options[1]) end
    end
  elseif dialogOpen == "greeting" then
    local numActive = GetNumActiveQuests and GetNumActiveQuests() or 0
    if numActive > 0 and GetActiveTitle and SelectActiveQuest then
      for i = 1, numActive do
        local _, isComplete = GetActiveTitle(i)
        if isComplete then
          SelectActiveQuest(i)
          return true
        end
      end
    end
    local numAvailable = GetNumAvailableQuests and GetNumAvailableQuests() or 0
    if numAvailable > 0 and SelectAvailableQuest then
      SelectAvailableQuest(1)
      return true
    end
  end
  return false
end

function DialogKey.PressKey(index)
  if isBlocked() then return false end
  if not index or index < 1 or index > 9 then return false end

  if dialogOpen == "complete" then
    local numChoices = GetNumQuestChoices and GetNumQuestChoices() or 0
    if index <= numChoices then return takeReward(index) end
  elseif dialogOpen == "gossip" then
    if C_GossipInfo then
      -- Reihenfolge wie Blizzards Gesprächsfenster (GossipFrameSharedMixin:Update): verfügbare Quests, aktive
      -- Quests, dann Optionen
      local available = C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}
      local numAvailable = #available
      if index <= numAvailable then
        local q = available[index]
        if q and q.questID and C_GossipInfo.SelectAvailableQuest then
          C_GossipInfo.SelectAvailableQuest(q.questID)
          return true
        end
      end
      local active = C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}
      local numActive = #active
      if index <= numAvailable + numActive then
        local q = active[index - numAvailable]
        if q and q.questID and C_GossipInfo.SelectActiveQuest then
          C_GossipInfo.SelectActiveQuest(q.questID)
          return true
        end
      end
      local options = sortedOptions()
      local numOptions = #options
      if index <= numActive + numAvailable + numOptions then
        local optIndex = index - numActive - numAvailable
        local option = options[optIndex]
        if option then return selectOption(option) end
      end
    end
  elseif dialogOpen == "greeting" then
    local numActive = GetNumActiveQuests and GetNumActiveQuests() or 0
    if index <= numActive then
      if SelectActiveQuest then
        SelectActiveQuest(index)
        return true
      end
    end
    local numAvailable = GetNumAvailableQuests and GetNumAvailableQuests() or 0
    if index <= numActive + numAvailable then
      local availIndex = index - numActive
      if SelectAvailableQuest then
        SelectAvailableQuest(availIndex)
        return true
      end
    end
  end
  return false
end

function DialogKey.GetDialogOpen()
  return dialogOpen
end

local function onDialogOpen(kind)
  dialogOpen = kind
  if ns.db and ns.db.dialogKeys and not ns.InCombat() then
    setBindings()
  end
end

ns.RegisterEvent("QUEST_DETAIL", function()
  onDialogOpen("detail")
end)

ns.RegisterEvent("QUEST_PROGRESS", function()
  onDialogOpen("progress")
end)

ns.RegisterEvent("QUEST_COMPLETE", function()
  onDialogOpen("complete")
end)

ns.RegisterEvent("QUEST_GREETING", function()
  onDialogOpen("greeting")
end)

ns.RegisterEvent("GOSSIP_SHOW", function()
  onDialogOpen("gossip")
end)

ns.RegisterEvent("QUEST_FINISHED", function()
  clearBindings()
end)

ns.RegisterEvent("GOSSIP_CLOSED", function()
  clearBindings()
end)

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  clearBindings()
end)

-- In der Kampfsperre liegen gebliebene Bindings nachholen
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if not dialogOpen then clearBindings() end
end)

ns.RegisterApply(function(db)
  if not db.dialogKeys then
    clearBindings()
  elseif dialogOpen and not ns.InCombat() then
    setBindings()
  end
end)
