-- Gold-Tooltip in den Taschen: Überfahren des Goldbetrags im Rucksack zeigt Einnahmen und Ausgaben des Bereichs,
-- den das Hauptfenster gerade zeigt (ns.db.windowScope), wie der Tooltip der Gold-Zeile dort (ns.MoneyBalanceTip).
-- Blizzards Goldanzeige: ContainerFrame1MoneyFrame (Rucksack, alle Clients) und ContainerFrameCombinedBags.MoneyFrame
-- (kombinierte Taschen, Mainline-Vorlage, auch Forever). Die Münzknöpfe (Gold/Silber/Kupfer) haben eigene
-- OnEnter-Handler, die nur mit showTooltip etwas zeigen (in den Taschen aus); wir hängen uns per HookScript dahinter.
local _, ns = ...

local BagMoneyTooltip = {}
ns.BagMoneyTooltip = BagMoneyTooltip

local COIN_BUTTONS = { "GoldButton", "SilverButton", "CopperButton" }

local hooked = {}  -- [Münzknopf] = true

local function showTooltip(button)
  if not ns.db then return end
  local scope = ns.db.windowScope
  GameTooltip:SetOwner(button, "ANCHOR_TOPRIGHT")
  GameTooltip:SetText(ns.DISPLAY_NAME .. ": " .. ns.WindowModel.ScopeText(scope), 1, 1, 1)
  GameTooltip:AddLine(ns.MoneyBalanceTip(scope), 1, 1, 1, true)
  GameTooltip:Show()
end

local function hideTooltip(button)
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

-- Goldanzeigen der Taschen, die es in diesem Client gibt
local function moneyFrames()
  local frames = { _G.ContainerFrame1MoneyFrame }
  local combined = _G.ContainerFrameCombinedBags
  if combined and combined.MoneyFrame then frames[#frames + 1] = combined.MoneyFrame end
  return frames
end

-- Münzknöpfe einhaken; jeder Knopf nur einmal, erneuter Aufruf ändert nichts
function BagMoneyTooltip.Hook()
  for _, frame in ipairs(moneyFrames()) do
    for _, key in ipairs(COIN_BUTTONS) do
      local name = frame:GetName()
      local button = frame[key] or (name and _G[name .. key])
      if type(button) == "table" and button.HookScript and not hooked[button] then
        hooked[button] = true
        button:HookScript("OnEnter", showTooltip)
        button:HookScript("OnLeave", hideTooltip)
      end
    end
  end
end

ns.OnLogin(BagMoneyTooltip.Hook)
