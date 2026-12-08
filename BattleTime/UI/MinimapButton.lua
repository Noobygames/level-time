-- Minimap-Knopf von Battle Time allein (ohne Level Time, das seinen eigenen hat): Linksklick Verlauf, Rechtsklick
-- Einstellungen, Ziehen verschiebt ihn; Winkel in db.minimap.angle, ausblenden mit db.minimap.hide.
local _, ns = ...
if ns.HOSTED then return end
local L = ns.L

local button = ns.MinimapButton.New({
  name = ns.GlobalName("MinimapButton"),
  icon = ns.Widgets.ICON,
  getAngle = function() return ns.db.minimap.angle end,
  setAngle = function(angle) ns.db.minimap.angle = angle end,
  onClick = function(mouseButton)
    if mouseButton == "RightButton" then ns.ToggleOptions() else ns.ToggleHistory() end
  end,
  tooltip = function(tooltip)
    tooltip:AddLine(ns.DISPLAY_NAME)
    tooltip:AddLine(L.BT_TOOLTIP_LEFT, 1, 1, 1)
    tooltip:AddLine(L.BT_TOOLTIP_RIGHT, 1, 1, 1)
    tooltip:AddLine(L.TOOLTIP_DRAG, 1, 1, 1)
  end,
})

function ns.SetMinimapHidden(hidden)
  ns.db.minimap.hide = hidden
  ns.ApplySettings()
  if hidden then ns.Print(L.BT_MINIMAP_HIDDEN) end
end

ns.RegisterApply(function(db)
  button.SetShown(not db.minimap.hide)
end)

ns.MinimapButtonFrame = button.frame  -- Tests
