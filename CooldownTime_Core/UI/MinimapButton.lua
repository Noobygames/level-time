-- Minimap-Knopf von Cooldown Time: Klick öffnet die Einstellungen, Ziehen verschiebt ihn; Winkel in db.minimap.angle,
-- ausblenden mit db.minimap.hide. Der Knopf von Level Time gehört zu dessen Fenstern: darum ein eigener. Mit Level Time
-- (ns.hostApi) ist er zunächst aus, denn /ct und Level Time führen zum Reiter; einschalten mit db.minimap.showHosted.
CooldownTimeCore.Define("UI/MinimapButton", function(_, ns)
local L = ns.L

local ICON = ns.CT_OPTS.icon or "Interface\\Icons\\INV_Misc_PocketWatch_01"  -- Symbol des Addons (CT_OPTS.icon)

local button = ns.MinimapButton.New({
  name = ns.GlobalName("MinimapButton"),
  icon = ICON,
  getAngle = function() return ns.db.minimap.angle end,
  setAngle = function(angle) ns.db.minimap.angle = angle end,
  onClick = function() ns.ToggleOptions() end,
  tooltip = function(tooltip)
    tooltip:AddLine(ns.DISPLAY_NAME)
    tooltip:AddLine(L.CT_TOOLTIP_CLICK, 1, 1, 1)
    tooltip:AddLine(L.TOOLTIP_DRAG, 1, 1, 1)
  end,
})

function ns.MinimapHidden()
  if ns.hostApi then return not ns.db.minimap.showHosted end
  return ns.db.minimap.hide
end

function ns.StoreMinimapHidden(hidden)
  if ns.hostApi then ns.db.minimap.showHosted = not hidden else ns.db.minimap.hide = hidden end
end

-- Standard: mit Level Time aus, allein an
function ns.MinimapHiddenDefault()
  return ns.hostApi ~= nil
end

function ns.SetMinimapHidden(hidden)
  ns.StoreMinimapHidden(hidden)
  ns.ApplySettings()
  if hidden then ns.Print(L.CT_MINIMAP_HIDDEN) end
end

ns.RegisterApply(function()
  button.SetShown(not ns.MinimapHidden())
end)

ns.MinimapButtonFrame = button.frame  -- Tests
end)
