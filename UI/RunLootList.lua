-- Beuteliste eines Laufs (Lauf-Fenster und Dungeon-Recap, LT-797): eine Zeile je Gegenstand mit Symbol im Qualitätsrahmen
-- (C_Item.GetItemQualityColor, in Forever, Era und Retail dokumentiert; unbekannte Qualität = neutraler Rahmen), Link mit
-- Item-Tooltip, "Dein Wurf" und Ergebnis (grün gewonnen, rot verloren: Status, nie Zeitabstand). Wurfdaten aus
-- InstanceRuns.Loot (Würfe zuerst, dann Beute).
--   local list = RunLootList.Create(parent, width)
--   local bottom = list:Set(items, ownName, x, y)    -- ownName = Kurzname des Charakters; Rückgabe: y unter der Liste
--   list:Hide(); list.rows
--   RunLootList.RollResult(roll, ownName)            -- Ergebnistext eines Wurfs
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local Theme = ns.Theme
if ns.CORE_MISSING then return end  -- veraltete Basis (Core/Bootstrap.lua)

local RunLootList = {}
ns.RunLootList = RunLootList

local GAP, SECTION_GAP = Widgets.GROUP_GAP, Widgets.SECTION_GAP
local ROW_HEIGHT = Widgets.ROW_LIST
local ICON_SIZE = 24
local RESULT_SHARE = 3  -- das Ergebnis bekommt ein Drittel der Breite

local function colored(colorName, text)
  return Theme.Hex(colorName) .. text .. "|r"
end

-- Ergebnis eines Wurfs aus Sicht des Charakters (ownName = Kurzname): gewonnen grün, verloren rot, sonst der Gewinner
function RunLootList.RollResult(roll, ownName)
  local Report = ns.LootRollReport
  local number = roll.ownRoll and string.format(" (%s)", roll.ownRoll) or ""
  if roll.winner and roll.winner == ownName then
    local kind = roll.ownChoice or roll.winnerChoice
    return colored("good", string.format(L.DUNGEON_RUNS_ROLL_WON, kind and Report.KindLabel(kind) or "") .. number)
  elseif roll.ownChoice and roll.ownChoice ~= ns.LootRolls.PASS then
    return colored("bad", string.format(L.DUNGEON_RUNS_ROLL_LOST, Report.KindLabel(roll.ownChoice)) .. number)
  elseif roll.winner then
    return colored("muted", string.format(L.DUNGEON_RUNS_ROLL_WINNER, roll.winner))
  end
  return ""
end

-- Gegenstands-ID aus dem Link; nil bei Platzhaltertexten
local function itemIDOf(link)
  return link and tonumber((link:match("item:(%d+)")))
end

local function newRow(parent, width)
  local row = Widgets.CreateListRow(parent, ROW_HEIGHT)
  row:SetWidth(width)
  row.itemIcon = Widgets.CreateItemIcon(row, ICON_SIZE)
  row.itemIcon:SetPoint("LEFT", GAP, 0)
  row.result = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  row.result:SetPoint("RIGHT", -GAP, 0)
  row.result:SetWidth(width / RESULT_SHARE)
  row.result:SetJustifyH("LEFT")
  row.result:SetWordWrap(false)
  row.roll = row:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  row.roll:SetPoint("RIGHT", row.result, "LEFT", -SECTION_GAP, 0)
  row.roll:SetJustifyH("RIGHT")
  row.roll:SetWordWrap(false)
  row.roll:SetTextColor(Theme.RGB("textSecondary"))
  row.text:ClearAllPoints()
  row.text:SetPoint("LEFT", row.itemIcon, "RIGHT", GAP, 0)
  row.text:SetPoint("RIGHT", row.roll, "LEFT", -GAP, 0)
  row.text:SetWordWrap(false)
  row:HookScript("OnEnter", function(self)
    if not (self.link and self.link:find("|H", 1, true)) then return end  -- Platzhaltertexte ohne Link: kein Tooltip
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(self.link)
    GameTooltip:Show()
  end)
  row:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

function RunLootList.Create(parent, width)
  local list = { rows = {}, width = width }
  list.empty = parent:CreateFontString(nil, "OVERLAY", Theme.Font("body"))
  list.empty:SetJustifyH("LEFT")

  function list:Hide()
    for _, row in ipairs(self.rows) do row:Hide() end
    self.empty:Hide()
  end

  function list:Set(items, ownName, x, y)
    for index, item in ipairs(items) do
      local row = self.rows[index]
      if not row then
        row = newRow(parent, self.width)
        self.rows[index] = row
      end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y - (index - 1) * ROW_HEIGHT)
      row.link = item.link
      local text = item.link
      if not item.roll and (item.quantity or 1) > 1 then text = text .. " x" .. item.quantity end
      row.text:SetText(text)
      local itemID = itemIDOf(item.link)
      local icon = itemID and ns.Items.GetIcon(itemID)
      row.itemIcon:SetItem(icon, itemID and ns.Items.GetQualityColor(itemID))
      local roll = item.roll
      local kind = roll and roll.ownChoice and ns.LootRollReport.KindLabel(roll.ownChoice)
      row.roll:SetText(kind and (kind .. (roll.ownRoll and (" " .. roll.ownRoll) or "")) or "")
      row.result:SetText(roll and RunLootList.RollResult(roll, ownName) or "")
      row:Show()
    end
    for index = #items + 1, #self.rows do self.rows[index]:Hide() end
    self.empty:SetShown(#items == 0)
    if #items == 0 then
      self.empty:ClearAllPoints()
      self.empty:SetPoint("TOPLEFT", parent, "TOPLEFT", x + GAP, -y)
      self.empty:SetText(colored("muted", L.DUNGEON_RUNS_NO_LOOT))
      return y + ROW_HEIGHT
    end
    return y + #items * ROW_HEIGHT
  end

  return list
end
