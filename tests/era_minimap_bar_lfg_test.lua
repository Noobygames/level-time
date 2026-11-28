-- Minimap-Leiste (LT-500): das Gruppensuche-Auge von Classic Era (LFGMinimapFrame) bleibt an der Minimap.
local MinimapBar = addon.MinimapBar

local eye = CreateFrame("Button", "LFGMinimapFrame", Minimap)
eye:SetSize(33, 33)
local other = CreateFrame("Button", "FremdesAddonMinimapButton", Minimap)
other:SetSize(31, 31)

wow.login()
expectTrue("fremder Knopf wird erkannt", MinimapBar.IsMinimapButton(other))
expect("Gruppensuche-Auge ignoriert", MinimapBar.IsMinimapButton(eye), false)
addon.Set("minimapButtonBar", true)
expect("Auge bleibt an der Minimap", eye:GetParent(), Minimap)
