-- Zeilen an Item-Tooltips (Taschen, Beute, Links): TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)
-- mit dem Tooltip-Datensystem (Retail, Forever), sonst HookScript("OnTooltipSetItem") an GameTooltip und ItemRefTooltip
-- (danach Show, damit die Größe zur neuen Zeile passt). fn(tooltip) prüft selbst, ob es etwas anzuhängen gibt.
local _, ns = ...

local ItemTooltip = {}
ns.ItemTooltip = ItemTooltip

-- true, wenn angeschlossen (sonst später erneut versuchen)
function ItemTooltip.OnItem(fn)
  if not GameTooltip then return false end
  local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and itemType then
    TooltipDataProcessor.AddTooltipPostCall(itemType, function(tooltip) ns.SafeCall(fn, tooltip) end)
    return true
  end
  for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
    tooltip:HookScript("OnTooltipSetItem", function(self)
      ns.SafeCall(fn, self)
      self:Show()
    end)
  end
  return true
end
